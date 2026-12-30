class_name RaceSim
extends RefCounted
## 逐步比賽模擬。固定步長、只用自己的亂數，因此同設定同種子結果相同。
##
## 體力模型：每匹馬有可長時間維持的「臨界速度」cs，和一筆有限的體力 w。
## 超過 cs 會扣 w，超越越多扣得越兇；w 用完就只能跑到略低於 cs。

enum State { RUN, STUMBLE, DOWN, LOOSE, DONE }

const DT := 0.1
const LEN := 2.4             ## 馬體長
const SIDE := 1.1            ## 並排所需寬度
const LOOK := 24.0           ## 往前看的距離
const BASE_CS := 15.95
const BASE_VMAX := 18.5
const BASE_W := 138.0
const DRAFT := 0.36           ## 跟在後面省下的等效速度
const KEEP := [0.63, 0.58, 0.52, 0.48]    ## 各跑法巡航時願意動用的體力比例
const EARLY := [2.1, 1.4, 0.75, 0.0]    ## 各跑法出閘後的加碼速度
const OFFSETS: Array[float] = [0.0, -0.8, 0.8, -1.7, 1.7, -3.2, 3.2, 5.0, 7.0]
const GAP := [0.0, 5.0, 11.0, 24.0]       ## 各跑法想保持的落後距離

## 事故機率，用 tools/batch_stats.gd 校準
const P_CLIP := 0.0023        ## 碰到前馬後蹄時踉蹌
const P_BUMP := 0.0002      ## 擦撞後踉蹌
const P_MISSTEP := 2.6e-7   ## 每步自己踩失
const P_FALL := 0.10        ## 踉蹌後跌倒
const P_UNSEAT := 0.10      ## 踉蹌後落馬

var setup: RaceSetup
var rec: RaceRecording
var rng := RandomNumberGenerator.new()
var n := 0
var D := 0.0
var c: Course
var t := 0.0

var s := PackedFloat32Array()
var lat := PackedFloat32Array()
var v := PackedFloat32Array()
var vl := PackedFloat32Array()      ## 橫向速度
var w := PackedFloat32Array()
var w0 := PackedFloat32Array()
var cs := PackedFloat32Array()
var vmax := PackedFloat32Array()
var acc := PackedFloat32Array()
var agi := PackedFloat32Array()     ## 0 到 1
var need := PackedFloat32Array()    ## 願意通過的空隙寬度
var bend_k := PackedFloat32Array()  ## 彎道速度損失
var react := PackedFloat32Array()
var goal := PackedFloat32Array()    ## 想去的橫向位置
var kick := PackedByteArray()
var st := PackedByteArray()
var timer := PackedFloat32Array()
var cool := PackedFloat32Array()    ## 接觸事件冷卻
var block := PackedFloat32Array()   ## 連續被擋秒數
var burst := PackedFloat32Array()   ## 末腳剩餘秒數，-1 未使用
var judge := PackedFloat32Array()   ## 出手時機的判斷倍率
var rs := PackedInt32Array()        ## 採用跑法
var fl := PackedByteArray()
var ord: Array[int] = []            ## 前到後
var tr: Array[Dictionary] = []
var fighting := PackedByteArray()
var said := {}
var demote: Array = []              ## [加害馬, 受害馬]
var leader := -1
var escapes := 0
var away := PackedByteArray()       ## 正在大逃的馬
var pack := -1                      ## 馬群的領頭馬。沒有大逃時就是 leader
var chase := PackedFloat32Array()   ## 有大逃時騎師的判斷：負的是放著不追，正的是太早去追
var told := false
const AWAY_FROM := 1400.0           ## 太短的比賽拉不開
const TAX := 0.08                   ## 獨自頂風跑多花的體力比例
const LIMP := 0.9                   ## 體力用完時腿軟的程度（公尺／秒）
const AWAY_MAX := 75.0              ## 領先馬群到這個距離就不再加碼

static func run(setup_: RaceSetup) -> RaceRecording:
	var sim := RaceSim.new()
	sim._prepare(setup_)
	while sim._step():
		pass
	sim._result()
	return sim.rec

func _prepare(r: RaceSetup) -> void:
	setup = r
	c = r.course
	D = r.distance
	n = r.entries.size()
	rng.seed = r.race_seed
	rec = RaceRecording.new()
	rec.setup = r
	rec.n = n
	rec.dt = DT
	for a in [s, lat, v, vl, w, w0, cs, vmax, acc, agi, need, bend_k, react, goal, timer, cool, block, burst, judge]:
		a.resize(n)
	for a in [kick, st, fl, fighting]:
		a.resize(n)
	rs.resize(n)
	rec.times.resize(n)
	rec.times.fill(-1.0)
	wet_now = r.wetness
	var dirt := c.surface == Course.Surface.DIRT
	var far := clampf((D - 1000.0) / 1600.0, 0.0, 1.2)
	for i in n:
		var e := r.entries[i]
		var q := {}
		for k in e.traits:
			q[k] = true
		tr.append(q)
		ord.append(i)
		rs[i] = e.run_style()
		if rs[i] == RaceEntry.Style.ESCAPE:
			escapes += 1
		var sp := (e.speed - 50.0) / 10.0
		var sta := (e.stamina - 50.0) / 10.0
		var pw := (e.power - 50.0) / 10.0
		var form := e.condition * 0.07 + rng.randfn(0.0, 0.075)
		var ac := (e.accel - 50.0) / 10.0
		var ob := (e.obedience - 50.0) / 10.0
		# 短途靠速度與爆發，長途靠耐力與服從
		cs[i] = BASE_CS + sp * lerpf(0.056, 0.030, far) + sta * lerpf(0.006, 0.040, far) + ac * lerpf(0.034, 0.008, far) + ob * lerpf(0.004, 0.012, far) + pw * 0.008 + form
		vmax[i] = BASE_VMAX + sp * 0.17 + ac * 0.05 + (e.spirit - 50.0) * 0.009 + e.stride * 0.10 + form + (e.j_push - 50.0) * 0.004
		w0[i] = BASE_W * (1.0 + sta * lerpf(0.012, 0.038, far) + (e.j_judge - 50.0) * 0.0008)
		if e.position != RaceEntry.Position.DEFAULT:      # 位置違反個性會不自在，越聽話影響越小
			w0[i] *= 1.0 - absi(rs[i] - e.style) * (0.016 - e.obedience * 0.00014)
		acc[i] = (0.62 + (e.accel - 50.0) * 0.006) * (1.0 - e.stride * 0.12)
		agi[i] = clampf(e.agility / 100.0 - e.stride * 0.08, 0.05, 1.0)
		need[i] = 1.45 - (e.j_nerve + e.spirit - 100.0) * 0.003
		bend_k[i] = 0.030 - agi[i] * 0.022 + e.stride * 0.004
		# 場地
		var wet := r.wetness * (1.0 - pw * 0.12 + e.stride * 0.2)
		var soft := (0.10 if dirt else 0.45) * (1.0 - pw * 0.12 + e.stride * 0.2)
		if q.has("mudder"):
			wet *= 0.65
			soft *= 0.65
		wet_k.append(soft)
		cs[i] -= wet * (0.10 if dirt else 0.45)
		vmax[i] -= wet * (0.15 if dirt else 0.65)
		if dirt:
			cs[i] += pw * 0.03 - 0.22
			vmax[i] += pw * 0.02 - 0.25
		if q.has("dirt_tank"):
			cs[i] += 0.12 if dirt else -0.03
		if q.has("grinder"):
			w0[i] *= 1.05
			vmax[i] -= 0.22
			acc[i] *= 0.8
		if q.has("timid"):
			need[i] += 0.15
		if q.has("threader"):
			need[i] -= 0.25
		if q.has("corner"):
			bend_k[i] *= 0.5
		if q.has("star"):
			cs[i] += clampf((r.crowd - 0.45) * 0.16, -0.05, 0.08)
		if q.has("nervous"):
			w0[i] *= 1.0 - 0.07 * smoothstep(0.4, 1.0, r.crowd)
		need[i] = clampf(need[i], 1.12, 2.1)
		w[i] = w0[i]
		burst[i] = -1.0
		react[i] = clampf(rng.randfn(0.22 - (e.gate - 50.0) * 0.003, 0.08), 0.03, 0.6)
		if q.has("rocket"):
			react[i] = 0.14
		if q.has("slow_start") and rng.randf() < 0.35:
			react[i] += rng.randf_range(0.6, 1.3)
			_trait(i, "slow_start")
		judge[i] = [0.80, 1.0, 1.18][e.timing] * [1.0, 0.98, 0.90, 0.80][rs[i]] * (1.0 + rng.randfn(0.0, 0.16 - e.j_judge * 0.0012))
		if q.has("grinder"):
			judge[i] *= 0.88
		lat[i] = 1.0 + i * 1.15
		goal[i] = lat[i]
	_plan_away()
	_record()

## 有馬要大逃時，其他騎師賽前就有各自的打算；判斷力越好，誤判越小
func _plan_away() -> void:
	away.resize(n)
	chase.resize(n)
	for i in n:
		away[i] = int(tr[i].has("runaway") and rs[i] == 0 and D >= AWAY_FROM)
	if not away.has(1):
		return
	for i in n:
		if away[i]:
			w0[i] *= 1.0 - TAX
			w[i] = w0[i]
	var mood := rng.randfn(0.0, 0.7)      # 全場的氣氛：互相牽制，或是一起去追
	for i in n:
		if not away[i]:
			chase[i] = clampf(mood + rng.randfn(0.0, 0.5), -1.5, 1.5) * (1.3 - setup.entries[i].j_judge * 0.008)

func _event(type: String, a: int, b := -1, sev := 0.0, extra := "") -> void:
	rec.events.append({"t": t, "type": type, "a": a, "b": b, "sev": sev, "s": s[a], "trait": extra})

func _trait(i: int, id: String) -> void:
	var k := id + str(i)
	if not said.has(k):
		said[k] = true
		_event("trait", i, -1, 1.0, id)

func _drain(i: int, ve: float) -> float:
	var e := ve - cs[i]
	return e + 0.10 * e * e if e > 0.0 else e * 0.25

## 用掉 frac 比例的體力、等速跑完剩餘距離的速度
func _even(i: int, rem: float, frac: float) -> float:
	var tm := maxf(1.0, (rem - w[i] * frac * 0.88) / cs[i])
	return minf(rem / tm, vmax[i])

func _step() -> bool:
	t += DT
	if setup.turn_at >= 0.0:      # 比賽中變天，場地跟著改變
		var d := setup.wet_at(t) - wet_now
		wet_now += d
		for i in n:
			cs[i] -= d * wet_k[i]
			vmax[i] -= d * wet_k[i] * 1.45
	# 近乎有序，插入排序即可
	for x in range(1, n):
		var i := ord[x]
		var k := x - 1
		while k >= 0 and s[ord[k]] < s[i]:
			ord[k + 1] = ord[k]
			k -= 1
		ord[k + 1] = i
	_lead()
	var tick := int(round(t / DT))
	for x in n:
		var i := ord[x]
		match st[i]:
			State.DOWN:
				v[i] = maxf(0.0, v[i] - 14.0 * DT)
				s[i] += v[i] * DT
				timer[i] -= DT
				if timer[i] <= 0.0:
					goal[i] = c.width + 2.0
					lat[i] = move_toward(lat[i], goal[i], 1.2 * DT)
			State.DONE:
				v[i] = maxf(6.0, v[i] - 0.9 * DT)
				_drive(i, x, v[i], tick)
			_:
				_drive(i, x, _wish(i), tick)
	_contacts()
	var alive := false
	for i in n:
		if st[i] < State.DOWN and s[i] >= D:
			var over := s[i] - D
			rec.times[i] = t - over / maxf(v[i], 1.0)
			rec.finish_order.append(i)
			st[i] = State.DONE
			timer[i] = 0.0
		elif st[i] < State.DOWN:
			alive = true
	_record()
	if alive:
		return t < 400.0
	timer[0] = 0.0
	_tail += DT
	return _tail < 6.0
var _tail := 0.0

## 落馬的騎師會往前滾一小段才停下，後面的馬要繞開
const ROLL := 0.97           ## 以落馬時的速度再滑幾秒的距離
const JOCKEY_ROOM := 1.9     ## 馬身中線要離騎師多遠
var leapt := {}              ## 馬 -> [剛跳過哪匹, 時間]
var fallen: Array = []       ## 地上的騎師 [里程, 橫向位置, 馬]

var wet_now := 0.0
var wet_k := PackedFloat32Array()      ## 每匹馬受濕度影響的程度

func _lead() -> void:
	for i in ord:
		if st[i] <= State.STUMBLE:
			if leader != i and s[i] > 60.0 and (leader < 0 or s[i] > s[leader] + 0.4 or st[leader] == State.DOWN or st[leader] == State.LOOSE):
				_event("lead", i, leader)
				leader = i
			break
	pack = leader
	if not away.has(1):
		return
	for i in ord:
		if st[i] <= State.STUMBLE and not away[i]:
			pack = i
			break
	if not told and leader >= 0 and away[leader] and s[leader] - s[pack] > 10.0 * LEN and D - s[leader] > 500.0:
		told = true
		_event("runaway", leader, pack)
		_trait(leader, "runaway")

## 騎師與馬當下想跑的速度
func _wish(i: int) -> float:
	if t < react[i]:
		return 0.0
	var rem := D - s[i]
	if st[i] == State.LOOSE:
		return cs[i] - 0.6 + sin(t * 0.4 + i) * 0.8
	if st[i] == State.STUMBLE:
		timer[i] -= DT
		if timer[i] <= 0.0:
			st[i] = State.RUN
		return v[i]
	var e := setup.entries[i]
	var q := tr[i]
	var top := vmax[i]
	var frac := w[i] / w0[i]
	fighting[i] = 0
	# 決定何時開始衝刺：剩餘體力撐得到終點就出手
	if kick[i] == 0 and rem < 800.0:
		if w[i] >= _drain(i, top) * rem / top * judge[i] or rem < 260.0:
			kick[i] = 1
			_event("kick", i)
	var target := 0.0
	var ref := leader if away[i] else pack      # 馬群以自己的領頭馬為準，不跟著大逃的馬
	if kick[i] == 1:
		target = top
		if q.has("burst") and rem < c.home and rem < 420.0:
			if burst[i] < 0.0:
				burst[i] = 6.0
				_trait(i, "burst")
			if burst[i] > 0.0:
				burst[i] -= DT
				target += 0.55
		if q.has("loafer") and rem < 400.0 and i == leader and _margin(i) > 5.0:
			target -= 0.7
			_trait(i, "loafer")
	else:
		var style := rs[i]
		var lead_v := v[ref] if ref >= 0 else 16.0
		var gap := s[ref] - s[i] if ref >= 0 else 0.0
		if style == 0 and e.avoid_duel and escapes > 1:
			style = 1
		if s[i] < 320.0:
			target = cs[i] + EARLY[style] + clampf((1600.0 - D) / 1000.0, -0.6, 0.6) + 0.35 * away[i]
			# 位置已經超前就不再搶
			if i != ref and gap < GAP[style] * 0.5 and style > 0:
				target = minf(target, lead_v - [0.0, 0.1, 0.7, 1.1][style])
		else:
			var plan := _even(i, rem, KEEP[style] + (50.0 - e.j_pace) * 0.0015)
			if away[i]:
				# 不留末腳：配速好的騎師留一點給直線，暴衝的馬早早用光
				var wild := q.has("puller")
				var till := 700.0 if wild else 420.0
				target = _even(i, maxf(rem - till, 250.0), (0.98 if wild else 0.80) - (e.j_pace - 50.0) * 0.001)
				if s[i] - s[pack] > AWAY_MAX:
					target = minf(target, cs[i])
			elif i == ref:
				target = plan + chase[i] * 0.10
				if s[i] < 1000.0 and _should_yield(i, style):
					target = minf(plan, cs[i] - 0.1)
			elif style == 0 and gap < 14.0 and s[i] < 900.0 and rs[ref] > 0:
				target = minf(lead_v + 0.8, cs[i] + 1.7)
			elif style == 0 and gap < 5.0 and s[i] < 700.0:
				target = minf(lead_v + 0.3, cs[i] + 1.4)
			else:
				var want: float = GAP[style] * (0.75 + n * 0.018)
				if style == 0:
					want = 2.5
				target = clampf(lead_v + (gap - want) * 0.12, cs[i] - [0.5, 0.7, 1.1, 1.3][style], plan + 0.12 + chase[i] * 0.10)
		if q.has("rocket") and s[i] < 400.0:
			target += 0.20
			_trait(i, "rocket")
		if q.has("puller") and s[i] > 150.0 and rem > D * 0.45:
			target += (0.55 if style == 0 else 0.35) - e.obedience * 0.003
			_trait(i, "puller")
	# 並排
	if rem < 700.0 and frac > 0.03:
		var near := _neighbors(i)
		if near.x + near.y > 0 and q.has("fighter"):
			top += 0.16
			target += 0.16
			fighting[i] = 1
			if rem < 400.0:
				_trait(i, "fighter")
		elif near.x > 0 and near.y > 0 and q.has("timid"):
			target -= 0.35
			_trait(i, "timid")
	# 力竭
	var cap := lerpf(cs[i] * (0.935 + e.spirit * 0.0002), top + 0.6, smoothstep(0.0, 0.10, frac))
	if away[i]:
		cap -= LIMP * (1.0 - smoothstep(0.0, 0.08, frac))
	return minf(target, cap)

## 領先的馬不是逃馬，而後面有更想領放的馬時，讓出位置
func _should_yield(i: int, style: int) -> bool:
	for j in n:
		if j != i and not away[j] and st[j] == State.RUN and rs[j] < style and s[i] - s[j] < 14.0:
			return true
	return false

func _margin(i: int) -> float:
	var best := 99.0
	for j in ord:
		if j != i and st[j] <= State.STUMBLE:
			best = minf(best, absf(s[i] - s[j]))
	return best

## 左右兩側貼身的馬數
func _neighbors(i: int) -> Vector2i:
	var r := Vector2i.ZERO
	for j in n:
		if j != i and st[j] <= State.STUMBLE and absf(s[j] - s[i]) < 2.6:
			var d := lat[j] - lat[i]
			if d > 0.0 and d < 2.4:
				r.x += 1
			elif d <= 0.0 and d > -2.4:
				r.y += 1
	return r

func _drive(i: int, x: int, target: float, tick: int) -> void:
	var rem := D - s[i]
	var R := c.radius_at(rem)
	# 收集附近的馬
	var near: Array[int] = []
	var k := x - 1
	while k >= 0 and s[ord[k]] - s[i] < LOOK:
		near.append(ord[k])
		k -= 1
	k = x + 1
	while k < n and s[i] - s[ord[k]] < 8.0:
		near.append(ord[k])
		k += 1
	# 前方限制
	var lim := 99.0
	var by := -1
	var cover := false
	for j in near:
		var ds := s[j] - s[i]
		if ds < 1.6:
			continue
		var dl := absf(lat[j] - lat[i])
		if dl < 0.95:
			var x2 := _limit(j, ds)
			if x2 < lim:
				lim = x2
				by = j
		if dl < 1.2 and ds < 8.0:
			cover = true
	var held := lim < target - 0.25 and st[i] == State.RUN
	fl[i] = (1 if held else 0) | (2 if kick[i] == 1 and st[i] <= State.STUMBLE else 0) | (4 if cover else 0)
	if held:
		var b := block[i]
		block[i] += DT
		if b < 1.5 and block[i] >= 1.5 and kick[i] == 1:
			_event("blocked", i, by)
	else:
		block[i] = maxf(0.0, block[i] - DT * 2.0)
	if (tick + i) % 3 == 0:
		_choose(i, near, target, R, rem)
	# 縱向
	var want := minf(target, lim)
	if R > 0.0:
		want = minf(want, vmax[i] * (1.0 - bend_k[i] * 120.0 / R) + 0.1)
	# 出閘時各馬差距小，加速能力主要用在變速
	var a := (acc[i] if s[i] > 250.0 else lerpf(acc[i], 0.64, 0.65)) * (6.5 * (1.0 - v[i] / 18.5) + 0.35)
	if s[i] < 150.0:
		a *= 1.0 + (setup.entries[i].gate - 50.0) * 0.002
	if burst[i] > 0.0:
		a *= 1.6
	if tr[i].has("rocket") and s[i] < 150.0:
		a *= 1.05
	if v[i] < want:
		v[i] = minf(want, v[i] + a * DT)
	else:
		# 前方突然減速時才會用力收韁；平常只是放鬆
		var hard := v[i] - want > 1.0 and want == lim
		if hard and st[i] == State.RUN and v[i] - lim > 1.2 and by >= 0 and absf(vl[by]) > 0.5 and st[by] == State.RUN and cool[i] <= 0.0:
			var sev := clampf((v[i] - lim - 1.2) * 0.7, 0.0, 1.0)
			cool[i] = 3.0
			_event("cut_off", i, by, sev)
			if sev > 0.35:
				_interfere(by, i, sev)
		v[i] = maxf(want, v[i] - (2.8 if want == lim else 0.7) * DT)
	# 體力
	if st[i] <= State.STUMBLE:
		var short := clampf(1700.0 / D, 0.6, 1.5)      # 長途時各種跑法的省力差距不會越滾越大
		var ve := v[i] + c.slope_at(rem) * (29.0 - setup.entries[i].power * 0.18)
		if R > 0.0:
			ve += bend_k[i] * 900.0 / R
		if fighting[i] == 1:
			ve -= 0.12
		if i == leader and kick[i] == 0 and rs[i] == 0:
			ve -= 0.13 * short      # 自己掌握節奏的逃馬跑得輕鬆
		elif kick[i] == 0 and rs[i] >= 2:
			ve -= (0.07 if rs[i] == 2 else 0.36) * short      # 後方的馬遠離競爭，跑得放鬆
		if cover:
			ve -= DRAFT
		if setup.wind != 0.0 and R == 0.0:
			var home := fposmod(rem, c.lap) < c.home
			ve -= setup.wind * 0.025 * (1.0 if home else -1.0) * (0.6 if cover else 1.0)
		ve += setup.rail_wear * 0.20 * smoothstep(5.0, 1.5, lat[i])
		if kick[i] == 1 and rem < 400.0:      # 最後靠鬥志撐住
			ve -= (setup.entries[i].spirit - 50.0) * 0.012
		if v[i] > 12.0:
			w[i] = clampf(w[i] - _drain(i, ve) * DT, 0.0, w0[i])
		var tired := 1.0 - w[i] / w0[i]
		if st[i] == State.RUN and s[i] > 80.0 and rng.randf() < P_MISSTEP * (1.0 + 4.0 * tired) * (1.0 + wet_now):
			_stumble(i, -1, 0.5)
	# 橫向
	var vmaxl := (0.7 + agi[i] * 0.9) * smoothstep(3.0, 12.0, v[i])
	var wl := clampf((goal[i] - lat[i]) * 1.2, -vmaxl, vmaxl)
	vl[i] = move_toward(vl[i], wl, 1.6 * DT)
	lat[i] = clampf(lat[i] + vl[i] * DT, 0.5, c.width - 0.5)
	var f := v[i]
	if R > 0.0:
		f *= R / (R + lat[i])
	s[i] += f * DT
	cool[i] = maxf(0.0, cool[i] - DT)

## 前方 ds 公尺的馬 j 允許的最高速度
func _limit(j: int, ds: float) -> float:
	var g := ds - LEN - 0.8
	if v[j] < 8.0 and s[j] > 60.0:
		return sqrt(maxf(0.0, v[j] * v[j] + 5.0 * maxf(0.0, g)))
	return v[j] + g * 0.9

## 選擇橫向位置：比較各條路能跑多快、要多繞多少、夠不夠寬
func _choose(i: int, near: Array[int], target: float, R: float, rem: float) -> void:
	var e := setup.entries[i]
	if s[i] < 25.0:
		goal[i] = lat[i]
		return
	var here := lat[i]
	var best := -1e9
	var pick := here
	var racing := st[i] <= State.STUMBLE
	var home := rem < c.home
	var next_bend := R > 0.0 or (not home and rem < c.home + c.bend + 250.0 and c.join > c.home)      # 直線賽沒有彎道
	for off in OFFSETS:
		var g: float = here + off
		if g < 0.6 or g > c.width - 0.8:
			continue
		var reach := target
		var pen := 0.0
		for q in fallen:
			var ahead: float = q[0] - s[i]
			if q[2] != i and ahead > 0.0 and ahead < 60.0:
				pen += maxf(0.0, JOCKEY_ROOM - absf(g - q[1])) * 5.0
		for j in near:
			var ds := s[j] - s[i]
			var dl := minf(absf(lat[j] - g), absf(goal[j] - g))
			if ds < -3.4:
				# 別切到後方快馬的前面
				if dl < 1.0 and off != 0.0 and v[j] - v[i] > 0.8:
					pen += (v[j] - v[i]) * 0.8
			elif ds < 3.4:
				# 並排：目的地要夠寬，途中也不能穿過別的馬
				if dl < need[i] - 0.25:
					pen += (need[i] - 0.25 - dl) * 2.0
				if (lat[j] - here) * (lat[j] - g) < 0.0:
					pen += 5.0
			elif ds > 0.0 and dl < need[i] * 0.85:
				reach = minf(reach, _limit(j, ds))
		var sc := reach - pen
		if R > 0.0:
			sc -= reach * g / (R + g) * 0.9
		elif next_bend:
			sc -= g * 0.14
		elif not home:
			sc -= g * 0.10
		sc -= setup.rail_wear * 0.20 * smoothstep(5.0, 1.5, g)
		sc -= absf(g - here) * 0.05
		match e.route:
			RaceEntry.Route.RAIL: sc -= g * 0.05
			RaceEntry.Route.OUTSIDE: sc -= absf(g - 5.5) * 0.09
		if fighting[i] == 1:
			for j in near:
				if absf(s[j] - s[i]) < 2.6 and absf(lat[j] - g) < 1.5:
					sc += 0.12
		if tr[i].has("timid"):
			for j in near:
				if absf(lat[j] - g) < 2.2 and absf(s[j] - s[i]) < 5.0:
					sc -= 0.12
		if not racing:
			sc = -absf(g - here) - pen
		if sc > best:
			best = sc
			pick = g
	goal[i] = pick

## 貼身接觸、絆蹄與障礙
func _contacts() -> void:
	for x in n:
		var a := ord[x]
		for y in range(x + 1, n):
			var b := ord[y]          # b 在 a 後面
			var ds := s[a] - s[b]
			if ds > LEN:
				break
			var dl := lat[a] - lat[b]
			var ad := absf(dl)
			if ad >= 0.85 or s[b] < 15.0:
				continue
			if st[a] == State.DOWN and timer[a] <= 0.0 or st[b] == State.DOWN:
				continue
			if st[a] == State.DOWN:
				if ds < 1.6 and v[b] - v[a] < 4.0 and cool[b] <= 0.0:      # 已經在旁邊的馬往外閃，不可能起跳
					var away := -1.0 if dl >= 0.0 else 1.0
					vl[b] = away * 1.8
					lat[b] = clampf(lat[b] + away * (0.86 - ad) * 0.35, 0.5, c.width - 0.5)
				else:
					_hurdle(b, a)
				continue
			if ds > 1.7:
				# 前蹄碰到前馬後蹄
				var close := v[b] - v[a]
				v[b] = minf(v[b], v[a])
				s[b] = minf(s[b], s[a] - 1.7)
				if ad < 0.6 and close > 0.2 and cool[b] <= 0.0 and st[b] == State.RUN and st[a] != State.DONE:
					cool[b] = 2.0
					if close > 1.0:
						_event("clip", b, a, close)
					if rng.randf() < P_CLIP * (0.4 + close) * (1.6 if tr[b].has("threader") else 1.0) * (1.0 + wet_now * 0.5):
						_stumble(b, a, 0.8)
				continue
			var sg := 1.0 if dl >= 0.0 else -1.0
			var pa := setup.entries[a].power
			var pb := setup.entries[b].power
			var push := (0.85 - ad) * 0.5
			var share := pb / (pa + pb)
			var hit := absf(vl[a] - vl[b])
			lat[a] = clampf(lat[a] + sg * push * share, 0.5, c.width - 0.5)
			lat[b] = clampf(lat[b] - sg * push * (1.0 - share), 0.5, c.width - 0.5)
			vl[a] *= 0.4
			vl[b] *= 0.4
			if cool[a] > 0.0 or cool[b] > 0.0 or st[a] >= State.DOWN or st[b] >= State.DOWN or hit < 0.45:
				continue
			cool[a] = 2.0
			cool[b] = 2.0
			var sev := clampf((hit - 0.45) * 0.8, 0.05, 1.0)
			_event("contact", a, b, sev)
			v[a] -= sev * 0.5 * share
			v[b] -= sev * 0.5 * (1.0 - share)
			for h in [a, b]:
				if rng.randf() < P_BUMP * (0.5 + sev) * (1.6 if tr[h].has("threader") else 1.0):
					_stumble(h, b if h == a else a, sev)

## 主動切入造成嚴重干擾，可能在審議後降級
func _interfere(by: int, victim: int, sev: float) -> void:
	_event("interference", victim, by, sev)
	v[victim] -= 0.8 * sev
	demote.append([by, victim])

func _stumble(i: int, by: int, sev: float) -> void:
	if st[i] != State.RUN:
		return
	var r := rng.randf()
	var steady := 1.35 - agi[i] * 0.7
	_event("stumble", i, by, sev)
	if r < P_FALL * steady:
		_fall(i, by)
	elif r < (P_FALL + P_UNSEAT) * steady:
		st[i] = State.LOOSE
		_event("unseated", i, by)
		fallen.append([s[i] + v[i] * ROLL, lat[i], i])
	else:
		st[i] = State.STUMBLE
		timer[i] = 1.2
		v[i] *= 0.86

func _fall(i: int, by: int) -> void:
	st[i] = State.DOWN
	timer[i] = 9.0
	_event("fall", i, by)

## 後方的馬 b 遇到倒地的馬 a：跳過或被絆倒
func _hurdle(b: int, a: int) -> void:
	var last: Array = leapt.get(b, [-1, -9.0])      # 連續遇到兩匹倒地的馬時會再跳一次，但要等落地
	if (cool[b] > 0.0 and (last[0] == a or t - last[1] < 0.9)) or v[b] < 4.0 or st[b] == State.DONE:
		return
	cool[b] = 2.0
	leapt[b] = [a, t]
	if rng.randf() < 0.80 + agi[b] * 0.18:
		_event("jump_over", b, a)
		v[b] *= 0.9
	else:
		_event("pileup", b, a)
		_fall(b, a)

func _record() -> void:
	rec.frames += 1
	rec.s.append_array(s)
	rec.lat.append_array(lat)
	rec.v.append_array(v)
	rec.state.append_array(st)
	rec.flags.append_array(fl)
	for i in n:
		rec.reserve.append(w[i] / w0[i])

func _result() -> void:
	rec.finish_order.sort_custom(func(a, b): return rec.times[a] < rec.times[b])
	rec.order = rec.finish_order.duplicate()
	for d in demote:
		var a := rec.order.find(d[0])
		var b := rec.order.find(d[1])
		if a >= 0 and b >= 0 and a < b and rec.times[d[1]] - rec.times[d[0]] < 0.35:
			rec.order.remove_at(a)
			rec.order.insert(b, d[0])
			rec.events.append({"t": t, "type": "demoted", "a": d[0], "b": d[1], "sev": 1.0, "s": D, "trait": ""})
