class_name Commentary
extends RefCounted
## 播報與解說。依錄製資料產生整場的台詞，但每一句只使用當下已經發生的事，不會提前劇透。
## 輸出 lines：[{t, dur, who, text, heat, clips}]，clips 為要接著播放的日語錄音。台詞在 TalkBook。
## who 0 播報員、1 解說員；heat 0 到 1 為語氣激動程度。

const LEN := 2.4                 ## 一個馬身（公尺）
const REPEAT := 40.0             ## 同一句話至少隔幾秒

var rec: RaceRecording
var odds: Odds
var mine := -1
var lines: Array[Dictionary] = []
var _q: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _home := 0.0
var _pace_t := 0.0

func _init(r: RaceRecording, o: Odds, d: Director) -> void:
	rec = r
	odds = o
	mine = d.mine
	_rng.seed = hash([r.setup.race_seed, "talk"])
	_home = d.time_at(r.setup.course.home)
	_before()
	_events(d)
	_running(d)
	_straight(d)
	_after(d)
	_schedule(d.live_end)

## 指定的馬還在正常跑
func _up(i: int, t: float) -> bool:
	return i >= 0 and rec.state_at(i, t) <= RaceSim.State.STUMBLE

func nm(i: int) -> String:
	return rec.setup.entries[i].name

## 差距在 TalkBook.GAP_ZH 中的位置
static func gap_i(m: float) -> int:
	if m < 0.12: return 0
	if m < 0.35: return 1
	if m < 0.8: return 2
	if m < 1.8: return 3
	return mini(3 + int(round(m / LEN)), 12)

## opts：[[台詞編號, 參數], ...]，同一件事的不同說法
func _say(t: float, p: float, ttl: float, opts: Array, heat := 0.3) -> void:
	_q.append({"t": t, "p": p, "ttl": ttl, "opts": opts, "heat": heat, "who": TalkBook.who(opts[0][0])})

func _before() -> void:
	var r := rec.setup
	var g := Odds.grade(r)
	_say(-25.6, 90, 3, [["open", {"course": RaceCalendar.VENUES.find(r.course.name), "surf": int(r.course.surface), "dist": int(r.distance), "grade": g, "n": rec.n}]], 0.3 + g * 0.1)
	var f := odds.by_rank[0]
	var x := {"a": f, "o": clampi(int(odds.odds[f]), 1, 30), "odds": "%.1f" % odds.odds[f]}
	var title := TalkBook.RACE_SAY.keys().find(r.title)
	_say(-21.6, 84, 3, [["title", {"race": title}]] if title >= 0 else [["paddock", {}]], 0.2 + 0.3 * float(title >= 0))
	_say(-18.8, 85, 3, [["fav1", x], ["fav2", x]], 0.35)
	var tale: Array = r.story.get("pre", [])
	if tale.size() > 0:
		_say(-13.4, 87, 2, [tale[0]], 0.35)
	if tale.size() > 1:
		_say(-7.8, 82, 1.5, [tale[1]], 0.35)
	if mine >= 0 and mine != f:
		_say(-13.2, 86, 2, [["mine_fav", {"a": mine, "p": odds.rank[mine]}]], 0.35)
	else:
		_say(-13.2, 80, 2, [["fav_2nd", {"a": odds.by_rank[1]}]], 0.3)
	_say(-16.0, 83, 2, [["canter", {}]], 0.45)
	_say(-10.4, 82, 2, [["loading", {}]], 0.3)
	var W := RaceSetup.Weather
	var note := "fog" if r.weather == W.FOG else ("snow" if r.weather == W.SNOW else ("wet" if r.wetness > 0.3 else ("head_wind" if r.wind < -4.0 else ("tail_wind" if r.wind > 4.0 else ""))))
	if note != "":
		_say(-7.8, 81, 1.5, [[note, {}]], 0.2)
	_say(-2.3, 88, 1.0, [["loaded", {}]], 0.4)
	if r.turn_at > 0.0:
		_say(r.turn_at + 3.0, 63, 9, [[{W.RAIN: "rain_on" if r.weather == W.CLOUDY else "clear_up", W.HEAVY_RAIN: "rain_hard", W.SNOW: "snow_on"}.get(r.turn_to, "clear_up"), {}]], 0.25)
	_say(0.15, 95, 1.5, [["start1", {}], ["start2", {}]], 0.7)

func _events(d: Director) -> void:
	var lead_t := 0.0
	for e in rec.events:
		var x := {"a": e.a, "b": e.b}
		var my: float = 14.0 if e.a == mine else 0.0
		var pos: int = rec.ranking(e.t).find(e.a)
		match e.type:
			"fall": if not d._tripped(e): _say(e.t + 0.2, 100, 4, [["fall", x]], 1.0)
			"pileup": _say(e.t + 0.2, 99, 5, [["pileup", x]], 1.0)
			"unseated": _say(e.t + 0.2, 98, 4, [["unseated", x]], 0.95)
			"jump_over": _say(e.t + 0.3, 97, 5, [["jump_over", x]], 0.9)
			"interference": _say(e.t + 0.3, 80 + my, 3, [["hit1", x], ["hit2", x]], 0.75)
			"stumble": _say(e.t + 0.3, 78 + my, 2.5, [["stumble1", x], ["stumble2", x]], 0.7)
			"lead":
				if e.t > 5.0 and e.t - lead_t > 5.0:
					lead_t = e.t
					_say(e.t + 0.2, 62 + my, 2.5, [["lead1", x], ["lead2", x] if e.b >= 0 else ["lead3", x], ["lead4", x]], 0.55 if e.t < _home else 0.85)
			"cut_off":
				if e.a == mine or pos < 5:
					_say(e.t + 0.3, 46 + my, 2, [["cut_off", x]], 0.5)
			"contact":
				if e.sev > 0.3:
					_say(e.t + 0.3, 44 + my, 2, [["contact1", x], ["contact2", x]], 0.55)
			"blocked":
				if e.t > _home - 6.0 and (pos < 9 or e.a == mine):
					_say(e.t + 0.3, 52 + my, 2, [["blocked1", x], ["blocked2", x], ["blocked3", x]], 0.7)
			"runaway":
				_away(e, d)
			"trait":
				_trait(e, pos, my)

var _runner := -1            ## 這場大逃的馬

## 大逃：甩開馬群、兩邊的盤算、直線撐不撐得住
func _away(e: Dictionary, d: Director) -> void:
	_runner = e.a
	var x := {"a": e.a}
	_say(e.t + 0.3, 79, 6, [["away1", x]], 0.7)
	_say(e.t + 5.5, 58, 6, [["away3", {}]], 0.25)
	var turn := d.time_at(rec.setup.course.home + 150.0)
	var t: float = e.t + 13.0
	while t < turn - 3.0:
		var g := _lead_of(e.a, t) / LEN
		if g >= 10.0:
			_say(t, 57, 4, [["away2", {"a": e.a, "far": mini(int(g / 5.0) * 5, 30)}]], 0.45)
		t += 14.0
	var win_t := rec.times[rec.finish_order[0]]
	t = _home + 1.0
	if _lead_of(e.a, t) > 5.0 * LEN:
		_say(t, 76, 2, [["away4", x]], 0.8)
	while t < win_t - 2.0:
		if rec.sample(rec.reserve, e.a, t) < 0.06 and _lead_of(e.a, t) < 4.0 * LEN and _lead_of(e.a, t) > 0.0:
			_say(t, 77, 2, [["away5", x]], 0.95)
			break
		t += 0.4

## 領先第二名幾公尺，不是第一時為負
func _lead_of(i: int, t: float) -> float:
	var o := rec.ranking(t)
	return rec.sample(rec.s, i, t) - rec.sample(rec.s, o[1] if o[0] == i else o[0], t)

const TRAITS := {"rocket": ["rocket"], "slow_start": ["slow1", "slow2"], "burst": ["burst1", "burst2"], "grinder": ["grinder"],
	"fighter": ["fighter1", "fighter2"], "timid": ["timid"], "threader": ["threader"], "puller": ["puller"], "loafer": ["loafer"], "corner": ["corner"]}

func _trait(e: Dictionary, pos: int, my: float) -> void:
	if not TRAITS.has(e.trait):
		return
	var early: bool = e.trait in ["rocket", "slow_start", "puller", "loafer", "corner", "timid"]
	if pos > 8 and e.a != mine and not early:
		return
	_say(e.t + 0.3, (66.0 if e.trait == "burst" else 48.0) + my, 2.5, TRAITS[e.trait].map(func(k): return [k, {"a": e.a}]), 0.8 if e.t > _home else 0.35)

## 途中的位置播報、配速解說
func _running(d: Director) -> void:
	var t := 7.0
	var k := 0
	var turn := d.time_at(rec.setup.course.home + 150.0)
	while t < turn - 1.5:
		var o := rec.ranking(t)
		var fav := odds.by_rank[0]
		var h: int = rec.n / 2
		var last := d._last_running(t)
		var s0 := rec.sample(rec.s, o[0], t)
		var x := {"a": o[0], "b": o[1], "c": o[2], "gap": gap_i(s0 - rec.sample(rec.s, o[1], t))}
		match k % 3:
			0:
				var opts := [["run1", x], ["run3", x], ["run4", x], ["run5", x]]
				if x.gap < 8:      # 差太多時不說「緊跟在後」
					opts.insert(1, ["run2", x])
				_say(t, 40, 3, opts, 0.35)
			1:
				var opts := [["mid2", {"a": o[h - 1], "b": o[h]}], ["mid3", {"a": o[3], "b": o[4]}]]
				if not fav in [o[h], o[h + 1]] and _up(fav, t):
					opts.append(["mid1", {"a": o[h], "b": o[h + 1], "c": fav, "p": o.find(fav) + 1}])
				_say(t, 39, 3, opts, 0.3)
			2:
				var m := maxi(100, int((rec.setup.distance - s0) / 100.0) * 100)
				_say(t, 39, 3, [["last1", {"k": clampi(int((s0 - rec.sample(rec.s, last, t)) / LEN), 1, 50), "a": last}], ["last2", {"a": last, "b": o[0]}]] + ([["left1", {"m": m, "a": o[0]}], ["left2", {"m": m}]] if m <= 3200 else []), 0.3)      # 距離只錄到 3200
		if _up(mine, t) and k % 3 == 1:
			var me := {"a": mine, "p": o.find(mine) + 1}
			_say(t + 4.0, 47, 4, [["mine1", me], ["mine2", me]], 0.35)
		t += 6.5
		k += 1
	# 配速：領先馬跑完四成時剩下的體力
	_pace_t = d.time_at(rec.setup.distance * 0.58)
	_say(_pace_t, 56, 7, [[["pace_slow", "pace_mid", "pace_fast"][pace(_pace_t) + 1], {}]], 0.25)
	_say(turn, 60, 3, [["turn1", {}], ["turn2", {}]], 0.55)
	var u := turn + 3.2
	while u < _home - 2.0:
		var o := rec.ranking(u)
		var x := {"a": o[0], "b": o[1], "c": o[2]}
		_say(u, 45, 3, [["bend1", x], ["bend2", x], ["bend3", x]], 0.6)
		u += 4.5

## -1 慢、0 中等、1 快。以前三名剩餘體力和這段距離的一般值比較
func pace(t: float) -> int:
	var o := rec.ranking(t)
	var x := 0.0
	for i in 3:
		x += rec.sample(rec.reserve, o[i], t) / 3.0
	return 1 if x < PACE_FAST else (-1 if x > PACE_SLOW else 0)
## 取自 280 場統計的第 25 與第 75 百分位
const PACE_FAST := 0.635
const PACE_SLOW := 0.70

func _straight(d: Director) -> void:
	var win_t := rec.times[rec.finish_order[0]]
	_say(_home, 82, 2, [["home1", {}], ["home2", {}]], 0.75)
	var t := _home + 2.6
	var said200 := false
	while t < win_t - 1.6:
		var o := rec.ranking(t)
		var rem := rec.setup.distance - rec.sample(rec.s, o[0], t)
		var heat := lerpf(1.0, 0.75, clampf(rem / 400.0, 0.0, 1.0))
		var g := rec.sample(rec.s, o[0], t) - rec.sample(rec.s, o[1], t)
		var c := _closer(t, o)
		var x := {"a": o[0], "b": o[1], "gap": gap_i(g)}
		if rem < 210.0 and not said200:
			said200 = true
			_say(t, 74, 1.5, [["left200", {}]], heat)
		elif g < 1.0 and mine in [o[0], o[1]] and rec.setup.story.get("foes", []).has(o[1] if mine == o[0] else o[0]):
			_say(t, 71, 1.8, [["foe_duel", {}], ["duel1", x], ["duel2", x]], heat)
		elif g < 1.0:
			_say(t, 70, 1.8, [["duel1", x], ["duel2", x], ["duel3", x]], heat)
		elif c >= 0:
			_say(t, 69, 1.8, [["close1", {"a": c}], ["close2" if rec.sample(rec.lat, c, t) > rec.sample(rec.lat, o[0], t) + 2.0 else "close3", {"a": c}], ["close4", {"a": c}]], heat)
		else:
			_say(t, 66, 1.8, [["hold1", x], ["hold2", x], ["hold3", x]], heat)
		# 大勢已定時容易重複說過的話，改報前三名
		_say(t + 0.1, 50, 1.8, [["bend1", {"a": o[0], "b": o[1], "c": o[2]}], ["bend2", {"a": o[0], "b": o[1], "c": o[2]}], ["bend3", {"a": o[0], "b": o[1], "c": o[2]}], ["run2" if g < 10.0 else "run5", {"a": o[0], "b": o[1], "c": o[2], "gap": gap_i(g)}]], heat)
		if _up(mine, t) and mine != o[0] and o.find(mine) < 6 and fmod(t - _home, 7.0) < 2.4:
			_say(t + 0.3, 72, 1.6, [["mine_go1", {"a": mine, "p": o.find(mine) + 1}], ["mine_go2", {"a": mine}]], heat)
		t += 2.3

## 正在快速接近的馬
func _closer(t: float, o: Array) -> int:
	var best := -1
	var top := 0.7
	for k in range(1, mini(8, rec.n)):
		var rate := rec.sample(rec.v, o[k], t) - rec.sample(rec.v, o[0], t)
		var gap := rec.sample(rec.s, o[0], t) - rec.sample(rec.s, o[k], t)
		if gap < 14.0 and rate > top:
			top = rate
			best = o[k]
	return best

func _after(d: Director) -> void:
	var f := rec.finish_order
	var w := f[0]
	var t := rec.times[w]
	var gap := (rec.times[f[1]] - t) * rec.sample(rec.v, f[1], rec.times[f[1]])
	var p := odds.rank[w]
	var x := {"a": w, "gap": gap_i(gap), "p": p}
	if gap < 0.35:
		_say(t + 0.05, 100, 2, [["goal_close", {}]], 1.0)
		_say(t + 1.8, 98, 4, [["goal_photo", x]], 0.85)
	else:
		_say(t + 0.05, 100, 2, [["goal", x]], 1.0)
	for q in rec.setup.story.get("post", []):
		_say(t + 4.5, 89, 90, [q], 0.8 if q[0] != "e_lost_foe" else 0.5)
	if p >= maxi(8, rec.n / 2):
		_say(t + 3.0, 90, 5, [["upset", x]], 0.9)
	elif p == 1:
		_say(t + 3.0, 88, 5, [["fav_won", {}]], 0.7)
	else:
		_say(t + 3.0, 80, 5, [["second", {"a": f[1], "b": f[2]}]], 0.5)
	if mine >= 0 and mine != w:
		var k := f.find(mine)
		_say(t + 3.4, 87, 8, [["mine_end", {"a": mine, "p": k + 1}] if k >= 0 else ["mine_out", {"a": mine}]], 0.4)
	_say(t + 7.0, 70, 90, [reason(w)], 0.3)
	if _runner >= 0 and _runner != w and _up(_runner, t):
		_say(t + 7.1, 69, 90, [["lost_away", {"a": _runner}]], 0.25)
	var fav := odds.by_rank[0]
	if fav != w and fav != _runner and (f.find(fav) > 2 or f.find(fav) < 0):
		_say(t + 7.2, 68, 90, [[why_lost(fav), {"a": fav}]], 0.25)
	_say(d.post_air + 0.6, 97, 6, [["lap", {"a": w}]], 0.6)
	_say(d.post_air + 18.6, 97, 8, [["award", {}]], 0.6)
	for e in rec.events:
		if e.type == "demoted":
			_say(t + 7.0, 96, 90, [["demoted", {"a": e.a, "b": e.b}]], 0.4)

## 解說員：贏在哪裡
func reason(w: int) -> Array:
	var pos := rec.ranking(rec.times[w] * 0.5).find(w) + 1
	var fast := "_fast" if pace(_pace_t) > 0 else ""
	var led := 0
	for k in range(2, 10):
		led += int(rec.ranking(rec.times[w] * k * 0.1)[0] == w)
	var x := {"a": w, "p": pos}
	if w == _runner:
		return ["why_away", x]
	if led >= 7:
		return ["why_led" + fast, x]
	if pos <= 3:
		return ["why_near" + fast, x]
	return ["why_back" + fast if pos > rec.n / 2 else "why_mid", x]

## 解說員：輸在哪裡
func why_lost(i: int) -> String:
	var blocked := 0
	var hit := ""
	for e in rec.events:
		if e.a == i and e.t > _home - 8.0 and e.type == "blocked":
			blocked += 1
		if e.a == i and e.type in ["fall", "pileup", "unseated", "stumble", "interference"]:
			hit = {"fall": "lost_fall", "pileup": "lost_fall", "unseated": "lost_unseated"}.get(e.type, "lost_hit")
	if hit != "":
		return hit
	if blocked >= 2:
		return "lost_blocked"
	if rec.times[i] > 0.0 and rec.sample(rec.reserve, i, rec.times[rec.finish_order[0]] - 3.0) < 0.06:
		return "lost_tired"
	return "lost"

## 同一時間只有一個人說話；時間到了選最重要、還沒過期的一句
func _schedule(live_end: float) -> void:
	_q.sort_custom(func(a, b): return a.t < b.t)
	var used := {}
	var names := rec.setup.entries.map(func(e): return e.name)
	var now := -INF
	var left := _q.duplicate()
	var t: float = _q[0].t
	while not left.is_empty():
		var pick := -1
		for k in left.size():
			var x: Dictionary = left[k]
			if x.t > t:
				break
			if x.t + x.ttl >= t and (pick < 0 or x.p > left[pick].p):
				pick = k
		if pick < 0:
			left = left.filter(func(x): return x.t > t)
			if left.is_empty():
				break
			t = left[0].t
			continue
		var c: Dictionary = left[pick]
		left.remove_at(pick)
		var ok: Array = c.opts.map(func(x): return [x[0], x[1], TalkBook.text(x[0], x[1], names)]).filter(func(x): return not used.has(x[2]) or t - used[x[2]] > REPEAT)
		if ok.is_empty():
			continue
		var one: Array = ok[_rng.randi() % ok.size()]
		var text: String = one[2]
		var clips := TalkBook.clips(one[0], one[1], names, c.heat)
		var dur: float = Voice.length(clips) + lerpf(0.45, 0.12, c.heat)
		# 更重要的事發生時打斷這一句
		var cut := INF
		for x in left:
			if x.t > t and x.t < t + dur and x.p >= 95 and c.p < 95:
				cut = x.t
				break
		used[text] = t
		lines.append({"t": t, "dur": minf(dur, cut - t), "who": c.who, "text": text, "heat": c.heat, "clips": clips})
		t = minf(t + dur, cut)
