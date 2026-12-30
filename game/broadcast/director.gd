class_name Director
extends RefCounted
## 導播：比賽已經算完，所以能預先排好整場的鏡頭，事件發生前就切過去。
## 輸出 program：[{t0, t1, rate, kind, focus, replay, tag}]，依序播放。kind 的取景在 RaceCamera。
## kind 為 pre、post 時由美術端的 PreRace、PostRace 演出，u 是該段從第幾秒開始

const INTRO := 26.0
const STEP := 0.1
const MIN_SHOT := 1.4
## 事件：[優先度, 提前秒數, 停留秒數]
const EVENTS := {
	"fall": [100, 1.6, 3.4], "pileup": [98, 1.0, 3.0], "unseated": [95, 1.4, 3.2], "jump_over": [92, 1.0, 1.6],
	"interference": [80, 1.2, 2.4], "stumble": [75, 1.0, 2.2], "trait": [60, 0.8, 2.6], "lead": [55, 1.4, 2.4], "contact": [40, 1.0, 1.8]}

const SPAN := {"close": 3.6, "rider": 3.6, "rear": 3.6, "low": 3.0, "pass": 3.2, "duel": 4.0, "chase": 3.6}      ## 各種鏡頭停留多久
const CRASH := ["fall", "pileup", "unseated"]

var rec: RaceRecording
var odds: Odds
var mine := -1
var program: Array[Dictionary] = []
var live_end := 0.0               ## 實況結束、開始重播的時間
var post_air := 0.0               ## 賽後演出開始時的轉播時間
var _shots: Array[Dictionary] = []
var _paint := PackedInt32Array()

func _init(r: RaceRecording, o: Odds, my := -1) -> void:
	rec = r
	odds = o
	mine = my
	var win: int = rec.finish_order[0]
	live_end = minf(rec.times[win] + 7.0, rec.length() - 0.05)
	_paint.resize(int((INTRO + live_end) / STEP) + 1)
	_base(win)
	_events()
	_collect()
	_replays(win)

## 領先馬離終點 rem 公尺的時間
func time_at(rem: float) -> float:
	var goal := rec.setup.distance - rem
	for f in rec.frames:
		for i in rec.n:
			if rec.s[f * rec.n + i] >= goal and rec.state[f * rec.n + i] < RaceSim.State.DOWN:
				return f * rec.dt
	return rec.length()

func _shot(a: float, b: float, kind: String, focus: int, tag := "", u := 0.0) -> void:
	_shots.append({"kind": kind, "focus": focus, "tag": tag, "u": u})
	for k in range(maxi(0, int(round((a + INTRO) / STEP))), mini(_paint.size(), int(round((b + INTRO) / STEP)))):
		_paint[k] = _shots.size() - 1

func _base(win: int) -> void:
	var c := rec.setup.course
	var fav := odds.by_rank[0]
	var star := mine if mine >= 0 else fav
	_shot(-INTRO, live_end + 1.0, "front", -1)
	_shot(-INTRO, -22.5, "crowd", -1)
	_shot(-22.5, -16.5, "pre", -1, "", 1.0)      # 圍場
	_shot(-16.5, -10.5, "pre", -1, "", 17.6)     # 看台前慢跑
	_shot(-10.5, -5.0, "pre", -1, "", 37.0)      # 最後幾匹入閘
	_shot(-5.0, -2.5, "gate_face", star, "mine" if star == mine else "fav")
	_shot(-2.5, 4.2, "gate", -1)
	var turn := time_at(c.home + 130.0)
	var home := time_at(c.home - 40.0)
	var r200 := maxf(time_at(200.0), home)
	var line := time_at(45.0)
	var t := 4.2
	var k := 0
	# 霧天看不到遠處，只用近的鏡頭
	var fog := rec.setup.weather == RaceSetup.Weather.FOG
	var cycle := ["side", "low", "close", "front", "duel", "side", "chase", "rider"] if fog else ["side", "low", "close", "aerial", "pass", "duel", "front", "rider", "side", "chase", "close", "rear"]
	while t < turn - 2.0:
		var kind: String = cycle[k % cycle.size()]
		var span: float = SPAN.get(kind, 5.5)
		var who := -1
		if kind in ["close", "rider", "chase"]:
			who = mine if mine >= 0 and k % 8 != 7 else rec.ranking(t)[[0, 1, 3][k % 3] if kind != "chase" else 3]
		elif kind == "rear":
			who = _last_running(t)
		if rec.state_at(maxi(who, 0), t + span) in [RaceSim.State.DOWN, RaceSim.State.LOOSE]:
			who = -1
			kind = "side"
		_shot(t, minf(t + span, turn), kind, who, "mine" if who >= 0 and who == mine else "")
		t += span
		k += 1
	for e in rec.events:      # 大逃時用遠景交代差距
		if e.type == "runaway":
			for from: float in [e.t + 0.2, e.t + 19.0, e.t + 40.0]:
				if from + 5.0 < turn:
					_shot(from, from + 6.0, "gap", -1, "gap")
	_shot(turn, home + 1.2, "sweep", -1)
	_home(home + 1.2, line, fog)
	_shot(rec.times[win] + 2.6, live_end + 1.0, "close", win, "winner")

## 最後直線的分鏡：遠景交代全局，之後在領先、追趕、並排之間來回切，越接近終點切得越快
func _home(a: float, b: float, fog: bool) -> void:
	var beats := ["front" if fog else "tv", "chase", "side", "low", "duel", "mine", "side", "face", "chase", "pass", "duel", "side"]
	var t := a
	var k := 0
	var prev := ""
	while t < b - 0.8:
		var u := (t - a) / maxf(b - a, 1.0)
		var span := lerpf(3.0, 1.9, u)
		var kind: String = beats[k % beats.size()]
		var who := -1
		match kind:
			"mine":
				kind = "side"
				if mine >= 0 and rec.ranking(t).find(mine) < rec.n / 2 and _running(mine, t + span):
					kind = "close"
					who = mine
			"chase":
				who = _charger(t)
			"face":
				who = rec.ranking(t)[0]
		if who >= 0 and not _running(who, t + span):
			who = -1
			kind = "side"
		if kind == "duel":      # 第二名離太遠就不拍並排，改拍追趕的馬
			var o := rec.ranking(t + span * 0.5)
			if o.size() < 2 or rec.sample(rec.s, o[0], t + span * 0.5) - rec.sample(rec.s, o[1], t + span * 0.5) > 5.0:
				kind = "close"
				who = _charger(t)
		if kind == "chase" and who < 0:
			kind = "front"
		if kind == "side" and (prev == "side" or b - t - span < 3.0):      # 同樣的側面不連續用
			who = rec.ranking(t)[0]
			kind = "low" if prev != "low" and _running(who, t + span) else "front"
			who = -1
		if b - t - span < 1.5:      # 最後一段留給側面，一直跟到衝線鏡頭
			span = b - t
			kind = "side"
			who = -1
		_shot(t, minf(t + span, b), kind, who, "mine" if who >= 0 and who == mine else "")
		t += span
		k += 1
		prev = kind

func _running(i: int, t: float) -> bool:
	return rec.state_at(i, t) <= RaceSim.State.STUMBLE

## 正在追上來的馬：第二到第八位之中，比領先馬快最多的
func _charger(t: float) -> int:
	var o := rec.ranking(t)
	var best := -1
	var top := -9.0
	for k in range(1, mini(8, o.size())):
		var x := rec.sample(rec.v, o[k], t) - k * 0.04 + (0.3 if o[k] == mine else 0.0)
		if _running(o[k], t) and x > top:
			top = x
			best = o[k]
	return best

func _last_running(t: float) -> int:
	var o := rec.ranking(t)
	for k in range(o.size() - 1, -1, -1):
		if rec.state_at(o[k], t) <= RaceSim.State.STUMBLE:
			return o[k]
	return o[0]

func _events() -> void:
	var line := time_at(45.0)
	var win: int = rec.finish_order[0]
	var pick: Array[Dictionary] = []
	var last_lead := 4.0
	for e in rec.events:
		if not EVENTS.has(e.type) or e.t < 3.0 or e.t > live_end - 1.0:
			continue
		if e.type == "fall" and _tripped(e):   # 連環撞倒會同時記錄跌倒，只算一次
			continue
		var p: int = EVENTS[e.type][0]
		var pos: int = rec.ranking(e.t).find(e.a)
		match e.type:
			"trait":   # 只拍有競爭力或自己的馬
				if e.a != mine and (pos > 7 or e.t < time_at(rec.setup.course.home + 150.0)):
					continue
			"lead":
				if e.t - last_lead < 6.0:
					continue
				last_lead = e.t
			"contact":
				if e.sev < 0.35 and e.a != mine and e.b != mine:
					continue
			"stumble":   # 同時跌倒的由跌倒鏡頭負責
				if rec.events.any(func(x): return x.a == e.a and absf(x.t - e.t) < 0.15 and x.type in ["fall", "unseated"]):
					continue
		pick.append({"p": p + (12 if e.a == mine and p < 90 else 0), "e": e})
	pick.sort_custom(func(a, b): return a.p < b.p if a.p != b.p else a.e.t > b.e.t)
	var crash := pick.filter(func(x): return x.e.type in CRASH).map(func(x): return x.e.t)
	for x in pick:
		var q: Array = EVENTS[x.e.type]
		var kind := "side" if x.e.type == "lead" else ("close" if x.e.type == "trait" else "incident")
		var from: float = x.e.t - q[1]
		if x.e.type in CRASH:   # 接連發生時，前一起至少拍到落地瞬間
			for c in crash:
				if c < x.e.t:
					from = maxf(from, minf(c + 0.4, x.e.t - 0.1))
		_shot(from, x.e.t + q[2], kind, x.e.a, x.e.type)
	# 衝線永遠是最優先
	_shot(line, rec.times[win] + 2.6, "finish", -1, "finish")

func _tripped(e: Dictionary) -> bool:
	return rec.events.any(func(x): return x.type == "pileup" and x.a == e.a and absf(x.t - e.t) < 0.15)

func _collect() -> void:
	# 連續相同的鏡頭合成一段；太短的併入前一段
	var runs := []
	for k in _paint.size():
		if runs.is_empty() or runs[-1][2] != _paint[k]:
			runs.append([k, k + 1, _paint[k]])
		else:
			runs[-1][1] = k + 1
	var out := []
	for x in runs:
		var urgent: bool = EVENTS.has(_shots[x[2]].tag) and EVENTS[_shots[x[2]].tag][0] >= 75
		if not out.is_empty() and (x[2] == out[-1][2] or ((x[1] - x[0]) * STEP < MIN_SHOT and not urgent)):
			out[-1][1] = x[1]
		else:
			out.append(x)
	for x in out:
		var s := _shots[x[2]]
		program.append({"t0": x[0] * STEP - INTRO, "t1": x[1] * STEP - INTRO, "rate": 1.0, "kind": s.kind, "focus": s.focus, "replay": false, "tag": s.tag, "u": s.u})
	program[-1].t1 = live_end

func _replays(win: int) -> void:
	var seen := 0
	var last := -99.0
	for e in rec.events:
		# 事故必定重播；衝線前後的嚴重干擾實況拍不到，也用重播補上
		if (e.type in CRASH or (e.type == "interference" and e.t > 3.0 and not covers(e))) and seen < 3 and e.t < live_end - 1.0 and (e.t - last > 2.0 or e.type == "interference"):
			_replay(maxf(e.t - 1.6, 0.0), e.t + 1.9, 0.4, "incident", e.a, e.type)
			last = e.t
			seen += 1
	var third: int = rec.finish_order[mini(2, rec.finish_order.size() - 1)]
	var w := rec.times[win]
	_replay(w - 2.0, clampf(rec.times[third] + 0.3, w + 0.5, w + 1.6), 0.3, "line", -1, "finish")
	post_air = live_end
	for p in program:
		if p.replay:
			post_air += (p.t1 - p.t0) / p.rate
	program.append({"t0": live_end, "t1": live_end + PostRace.LENGTH, "rate": 1.0, "kind": "post", "focus": win, "replay": false, "tag": "winner", "u": 0.0})

func _replay(a: float, b: float, rate: float, kind: String, focus: int, tag: String) -> void:
	program.append({"t0": a, "t1": b, "rate": rate, "kind": kind, "focus": focus, "replay": true, "tag": tag, "u": 0.0})

## 事件發生的瞬間，實況或重播是否有鏡頭拍著這匹馬
func covers(e: Dictionary) -> bool:
	var rem := rec.setup.distance - rec.sample(rec.s, e.a, e.t)
	return program.any(func(p): return p.t0 <= e.t and p.t1 > e.t and (p.focus in [e.a, e.b] or (p.kind in ["finish", "line"] and absf(rem) < 6.0)))
