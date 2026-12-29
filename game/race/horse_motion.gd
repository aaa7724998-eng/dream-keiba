class_name HorseMotion
extends RefCounted
## 把比賽錄製結果轉成動作參數，欄位對應 docs/art_interface.md 第 4 節。
## 完全由錄製資料推算，任意時間取值都一致，可重播、倒轉、慢動作。

enum Gait { STAND, WALK, CANTER, GALLOP, STUMBLE, FALL, JUMP, START }
enum Jockey { CRUISE, PUSH, WHIP, PULL, OFF, CELEBRATE }

class Sample:
	var speed := 0.0
	var gait := Gait.STAND
	var gait_time := 0.0         ## 一次性動作（踉蹌、跌倒、跳躍）開始後的秒數
	var distance := 0.0          ## 離開閘門後前進的公尺數
	var fall_side := 0           ## 0 向前絆倒；-1 向左、1 向右側倒
	var stride_length := 7.0
	var stride_phase := 0.0
	var lead := 1.0              ## 1 左領先腳，-1 右；換腳時連續變化
	var lean := 0.0              ## -1 向右傾，1 向左傾
	var head_height := 0.0
	var head_turn := 0.0         ## 1 看向左側
	var knee_action := 0.5
	var ears := 0.0              ## -1 貼後，1 朝前
	var effort := 0.0
	var fatigue := 0.0
	var dirt := 0.0
	var jockey := Jockey.CRUISE
	var jockey_time := 0.0       ## 落馬後的秒數

const MAX_STRIDE_V := 17.0
## 與美術端約定（art/README.md）：出閘動作涵蓋 19 公尺；跳躍佔三步，第 1.45 步在障礙正上方
const START_LENGTH := 19.0
const JUMP_STRIDES := 3.0
const JUMP_APEX := 1.45

var rec: RaceRecording
var _phase := PackedFloat32Array()
var _lead := PackedFloat32Array()
var _dirt := PackedFloat32Array()
var _ears := PackedFloat32Array()
var _effort := PackedFloat32Array()
var _once: Array[Dictionary] = []     ## 每匹馬 {stumble:[t], fall:t, off:t, jump:[t]}
var _puller := PackedByteArray()

func _init(r: RaceRecording) -> void:
	rec = r
	var n := r.n
	for _i in n:
		_once.append({"stumble": [], "jump": [], "fall": -1.0, "off": -1.0, "side": 0})
	for e in r.events:
		match e.type:
			"stumble": _once[e.a].stumble.append(e.t)
			"jump_over": _once[e.a].jump.append(_pass_time(e.a, e.b, e.t))
			"unseated": _once[e.a].off = e.t
			"fall":
				_once[e.a].fall = e.t
				_once[e.a].side = _fall_side(e)
				if _once[e.a].off < 0.0:
					_once[e.a].off = e.t + 0.25
	var total := r.frames * n
	for a in [_phase, _lead, _dirt, _ears, _effort]:
		a.resize(total)
	_puller.resize(n)
	for i in n:
		_puller[i] = 1 if r.setup.entries[i].has("puller") else 0
		_build(i)
		for x in _once[i].jump:
			_align_jump(i, x)

## 奔跑步幅隨速度變化：低速時步幅短，高速時接近每匹馬的個性步幅
static func stride_at(nominal: float, v: float, fatigue := 0.0) -> float:
	var k := clampf(v / MAX_STRIDE_V, 0.0, 1.15)
	if v < 2.6:
		return 1.75
	return nominal * (0.30 + 0.70 * k) * (1.0 - 0.07 * fatigue)

static func nominal_stride(e: RaceEntry) -> float:
	return 7.1 + e.stride * 0.55

static func start_phase(d: float) -> float:
	return (sqrt(2.56 + 1.76 * maxf(d, 0.0)) - 1.6) / 0.88

## 馬 i 的身體通過倒地馬 b 正上方的時間
func _pass_time(i: int, b: int, t: float) -> float:
	for f in range(int(t / rec.dt), mini(int(t / rec.dt) + 20, rec.frames)):
		if rec.s[f * rec.n + i] >= rec.s[f * rec.n + b]:
			return f * rec.dt
	return t

## 被擦撞而跌倒時倒向另一側；絆到前馬則向前
func _fall_side(e: Dictionary) -> int:
	for x in rec.events:
		if x.type == "contact" and absf(x.t - e.t) < 0.06 and (x.a == e.a or x.b == e.a):
			var o: int = x.b if x.a == e.a else x.a
			var d := rec.sample(rec.lat, o, e.t) - rec.sample(rec.lat, e.a, e.t)
			# lat 越大越外側；左回時外側在右
			return int(-signf(d)) * rec.setup.course.dir
	return 0

## 在障礙前約 30 公尺微調步伐，讓跳躍頂點落在障礙正上方
func _align_jump(i: int, x: float) -> void:
	var f1 := clampi(int(round(x / rec.dt)), 1, rec.frames - 1)
	var f0 := maxi(f1 - 18, 1)
	var err := fposmod(JUMP_APEX - _phase[f1 * rec.n + i] + 0.5, 1.0) - 0.5
	for f in range(f0, rec.frames):
		var k := f * rec.n + i
		_phase[k] = fposmod(_phase[k] + err * clampf(float(f - f0) / (f1 - f0), 0.0, 1.0), 1.0)

func _build(i: int) -> void:
	var e := rec.setup.entries[i]
	var c := rec.setup.course
	var D := rec.setup.distance
	var n := rec.n
	var nom := nominal_stride(e)
	var ph := fmod(i * 0.377, 1.0)
	var lead := float(e.lead_pref)
	var want := lead
	var change := 0.0            # 距離上次換腳的秒數
	var dirt := 0.0
	var ears := 0.3
	var eff := 0.0
	var wet := rec.setup.wetness
	var soil := 1.0 if c.surface == Course.Surface.DIRT else 0.25 + 0.75 * wet
	for f in rec.frames:
		var k := f * n + i
		var v := rec.v[k]
		var tired := 1.0 - rec.reserve[k]
		var rem := D - rec.s[k]
		if rec.s[k] < START_LENGTH:
			ph = fmod(start_phase(rec.s[k]), 1.0)
		else:
			ph = fmod(ph + v * rec.dt / stride_at(nom, v, tired), 1.0)
		# 彎道用內側腳；進直線後換回慣用腳，累了會再換一次
		change += rec.dt
		var target := want
		if c.radius_at(rem) > 0.0:
			target = float(c.dir)
		elif c.radius_at(rem + 45.0) == 0.0:
			target = -float(c.dir) if rem < c.home and rem > 0.0 else float(e.lead_pref)
			if rem < 160.0 and tired > 0.88:
				target = float(c.dir)
		if target != want and change > 2.5:
			want = target
			change = 0.0
		lead = move_toward(lead, want, rec.dt * 4.5)
		var fl := rec.flags[k]
		# 跟在馬群後面會被噴泥
		if fl & 4 and v > 10.0:
			dirt = minf(1.0, dirt + rec.dt * 0.02 * soil)
		var ear := 0.35
		if fl & 2:
			ear = -0.6
		if fl & 1:
			ear = -0.3
		if e.has("fighter") and fl & 2:
			ear = -1.0
		if e.has("timid") and fl & 5:
			ear = sin(f * 0.9 + i) * 0.8
		if e.has("loafer") and fl & 2 == 0:
			ear = 1.0
		if e.has("nervous") and f < 100:
			ear = sin(f * 1.3 + i)
		if rec.state[k] == RaceSim.State.DONE:
			ear = 0.5
		ears = lerpf(ears, ear, 0.15)
		var ef := clampf((v - 13.0) / 6.0, 0.0, 1.0) * 0.5
		if fl & 2 and rec.state[k] == RaceSim.State.RUN:
			ef += 0.5
		eff = lerpf(eff, ef, 0.08)
		_phase[k] = ph
		_lead[k] = lead
		_dirt[k] = dirt
		_ears[k] = ears
		_effort[k] = eff

func sample(i: int, t: float, out: Sample = null) -> Sample:
	var o := out if out else Sample.new()
	var e := rec.setup.entries[i]
	var c := rec.setup.course
	var D := rec.setup.distance
	t = clampf(t, 0.0, rec.length() - 0.001)
	var v := rec.sample(rec.v, i, t)
	var s := rec.sample(rec.s, i, t)
	var st := rec.state_at(i, t)
	var fl := rec.flag_at(i, t)
	var once := _once[i]
	o.speed = v
	o.distance = s
	o.fall_side = once.side
	o.fatigue = 1.0 - rec.sample(rec.reserve, i, t)
	o.effort = rec.sample(_effort, i, t)
	o.ears = rec.sample(_ears, i, t)
	o.dirt = rec.sample(_dirt, i, t)
	o.lead = rec.sample(_lead, i, t)
	o.stride_length = stride_at(nominal_stride(e), v, o.fatigue)
	# 相位會繞回 0，內插前先展開
	var f := clampi(int(t / rec.dt), 0, rec.frames - 2)
	var p0 := _phase[f * rec.n + i]
	var p1 := _phase[(f + 1) * rec.n + i]
	if p1 < p0:
		p1 += 1.0
	o.stride_phase = fmod(lerpf(p0, p1, t / rec.dt - f), 1.0)
	# 過彎向內傾：tan = v² / (g R)
	var R := c.radius_at(D - s)
	var R2 := c.radius_at(D - s - 14.0)
	var R0 := c.radius_at(D - s + 14.0)
	var curve := ((1.0 / R if R > 0.0 else 0.0) + (1.0 / R2 if R2 > 0.0 else 0.0) + (1.0 / R0 if R0 > 0.0 else 0.0)) / 3.0
	o.lean = clampf(v * v * curve / 9.8 * c.dir * (3.4 if e.has("corner") else 2.6), -1.0, 1.0)
	o.knee_action = clampf(e.knee + (0.25 if e.has("dirt_tank") and c.surface else 0.0) + (0.12 if e.has("mudder") else 0.0) - o.fatigue * 0.25, 0.0, 1.0)
	# 頭：衝刺時壓低前伸，暴衝時高頭
	o.head_height = e.head * 0.7 - o.effort * 0.45
	var pulling := _puller[i] == 1 and s > 150.0 and D - s > D * 0.45
	if pulling:
		o.head_height += 0.9 + sin(t * 5.0 + i) * 0.15
	if e.has("timid") and fl & 4 and not fl & 2:
		o.head_height += 0.45
	if e.has("star") and rec.setup.crowd > 0.6 and t < 12.0:
		o.head_height += 0.3
	if o.fatigue > 0.9 and v > 12.0:
		o.head_height += sin(o.stride_phase * TAU) * 0.25 * (o.fatigue - 0.9) * 10.0
	if e.has("burst") and fl & 2:
		o.head_height -= 0.3
	o.head_height = clampf(o.head_height, -1.0, 1.0)
	o.head_turn = 0.0
	if e.has("fighter") and fl & 2:
		o.head_turn = _rival(i, t) * 0.8
	# 騎師
	o.jockey = Jockey.CRUISE
	if pulling or fl & 1 and st == RaceSim.State.RUN and s > 200.0:
		o.jockey = Jockey.PULL
	elif fl & 2:
		o.jockey = Jockey.WHIP if D - s < 280.0 and fmod(t + i * 0.7, 3.2) < 1.1 and not once.off >= 0.0 else Jockey.PUSH
	if st == RaceSim.State.DONE:
		o.jockey = Jockey.CELEBRATE if rec.order.size() and rec.order[0] == i and t > rec.times[i] + 0.6 else Jockey.PULL
	o.jockey_time = 0.0
	if once.off >= 0.0 and t >= once.off:
		o.jockey = Jockey.OFF
		o.jockey_time = t - once.off
	# 步態
	o.gait_time = 0.0
	o.gait = Gait.STAND if v < 0.25 else (Gait.WALK if v < 2.6 else (Gait.CANTER if v < 10.0 else Gait.GALLOP))
	if s < START_LENGTH and v > 0.0 and st == RaceSim.State.RUN:
		o.gait = Gait.START
		o.stride_length = minf(6.0, 1.6 + 0.88 * start_phase(s))
	for x in once.stumble:
		if t >= x and t < x + 1.3:
			o.gait = Gait.STUMBLE
			o.gait_time = t - x
	for x in once.jump:
		var one := o.stride_length / maxf(v, 8.0)      # 一步的秒數
		if t >= x - JUMP_APEX * one and t < x + (JUMP_STRIDES - JUMP_APEX) * one:
			o.gait = Gait.JUMP
			o.gait_time = t - x + JUMP_APEX * one
	if once.fall >= 0.0 and t >= once.fall:
		o.gait = Gait.FALL
		o.gait_time = t - once.fall
	return o

## 最近的並排對手在哪一側：1 左、-1 右、0 沒有
func _rival(i: int, t: float) -> float:
	var s := rec.sample(rec.s, i, t)
	var l := rec.sample(rec.lat, i, t)
	var best := 2.6
	var side := 0.0
	for j in rec.n:
		if j == i or absf(rec.sample(rec.s, j, t) - s) > 2.6:
			continue
		var d := rec.sample(rec.lat, j, t) - l
		if absf(d) < best:
			best = absf(d)
			# lat 越大越外側；左回時外側在右邊
			side = -signf(d) * rec.setup.course.dir
	return side
