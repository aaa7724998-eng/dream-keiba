class_name Commentary
extends RefCounted
## 播報與解說。依錄製資料產生整場的台詞，但每一句只使用當下已經發生的事，不會提前劇透。
## 輸出 lines：[{t, dur, who, text, heat}]。who 0 播報員、1 解說員；heat 0 到 1 為語氣激動程度。

const CPS := 5.6                 ## 每秒幾個字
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
	_after()
	_schedule(d.live_end)

## 指定的馬還在正常跑
func _up(i: int, t: float) -> bool:
	return i >= 0 and rec.state_at(i, t) <= RaceSim.State.STUMBLE

func nm(i: int) -> String:
	return rec.setup.entries[i].name

static func gap_text(m: float) -> String:
	if m < 0.12: return "鼻差"
	if m < 0.35: return "頭差"
	if m < 0.8: return "頸差"
	if m < 1.8: return "半個馬身"
	var k := int(round(m / LEN))
	return "%s個馬身" % ["", "一", "兩", "三", "四", "五", "六", "七", "八"][k] if k <= 8 else "一大截"

## opts：不同說法，第 k 個變體共用同一個 key，避免重複
func _say(t: float, p: float, ttl: float, opts: Array, heat := 0.3, who := 0) -> void:
	_q.append({"t": t, "p": p, "ttl": ttl, "opts": opts, "heat": heat, "who": who})

func _before() -> void:
	var r := rec.setup
	var g := Odds.grade(r)
	var kind := "泥地" if r.course.surface else "草地"
	_say(-11.8, 90, 3, ["%s競馬場，%s%d公尺，%s，%d匹馬出賽。" % [r.course.name, kind, r.distance, Odds.GRADES[g], rec.n]], 0.3 + g * 0.1)
	var f := odds.by_rank[0]
	_say(-8.0, 85, 3, ["一號人氣是%s，賠率%.1f倍。" % [nm(f), odds.odds[f]], "最受期待的是%s，賠率%.1f倍。" % [nm(f), odds.odds[f]]], 0.35)
	if mine >= 0 and mine != f:
		_say(-5.2, 86, 2.5, ["%s今天是第%d人氣。" % [nm(mine), odds.rank[mine]]], 0.35)
	elif r.wetness > 0.3:
		_say(-5.2, 80, 2.5, ["場地濕滑，力量型的馬比較有利。"], 0.2, 1)
	else:
		_say(-5.2, 80, 2.5, ["第二人氣是%s。" % nm(odds.by_rank[1])], 0.3)
	_say(-2.3, 88, 1.5, ["全部入閘完成。"], 0.4)
	_say(0.15, 95, 1.5, ["開閘！各馬一齊衝出！", "起跑！"], 0.7)

func _events(d: Director) -> void:
	var lead_t := 0.0
	for e in rec.events:
		var a := nm(e.a)
		var b: String = nm(e.b) if e.b >= 0 else ""
		var my: float = 14.0 if e.a == mine else 0.0
		var pos: int = rec.ranking(e.t).find(e.a)
		match e.type:
			"fall": if not d._tripped(e): _say(e.t + 0.2, 100, 4, ["啊！%s跌倒了！" % a], 1.0)
			"pileup": _say(e.t + 0.2, 99, 5, ["後面的%s也被絆倒了！" % a], 1.0)
			"unseated": _say(e.t + 0.2, 98, 4, ["%s的騎師落馬了！" % a], 0.95)
			"jump_over": _say(e.t + 0.3, 97, 5, ["%s驚險地跳了過去！" % a], 0.9)
			"interference": _say(e.t + 0.3, 80 + my, 3, ["%s受到嚴重干擾！" % a, "%s被狠狠撞了一下！" % a], 0.75)
			"stumble": _say(e.t + 0.3, 78 + my, 2.5, ["%s絆了一下！" % a, "%s踉蹌了！" % a], 0.7)
			"lead":
				if e.t > 5.0 and e.t - lead_t > 5.0:
					lead_t = e.t
					_say(e.t + 0.2, 62 + my, 2.5, ["%s搶到領先！" % a, "%s超過%s，換牠領頭！" % [a, b] if b != "" else "%s來到第一！" % a, "領先換成%s！" % a], 0.55 if e.t < _home else 0.85)
			"cut_off":
				if e.a == mine or pos < 5:
					_say(e.t + 0.3, 46 + my, 2, ["%s切進來，%s被迫收韁。" % [b, a]], 0.5)
			"contact":
				if e.sev > 0.3:
					_say(e.t + 0.3, 44 + my, 2, ["%s和%s撞在一起！" % [a, b], "%s與%s發生擦撞！" % [a, b]], 0.55)
			"blocked":
				if e.t > _home - 6.0 and (pos < 9 or e.a == mine):
					_say(e.t + 0.3, 52 + my, 2, ["%s前面沒有路！" % a, "%s被包住了，出不來！" % a, "%s還在找縫隙！" % a], 0.7)
			"trait":
				_trait(e, a, pos, my)

func _trait(e: Dictionary, a: String, pos: int, my: float) -> void:
	var talk := {
		"rocket": ["%s出閘特別快！"], "slow_start": ["%s出閘慢了！", "%s慢了半拍！"],
		"burst": ["%s的末腳爆發了！", "%s一口氣加速上來！"], "grinder": ["%s很早就開始推進，這是牠的跑法。"],
		"fighter": ["%s被貼住，反而更拚！", "%s不肯認輸！"], "timid": ["%s不喜歡被夾在中間，往後縮了。"],
		"threader": ["%s從縫隙鑽過去了！"], "puller": ["%s不聽指揮，一直想往前衝。"],
		"loafer": ["%s領先太多，好像鬆懈下來了。"], "corner": ["%s過彎速度很快！"]}
	if not talk.has(e.trait):
		return
	var early: bool = e.trait in ["rocket", "slow_start", "puller", "loafer", "corner", "timid"]
	if pos > 8 and e.a != mine and not early:
		return
	var hot := 0.8 if e.t > _home else 0.35
	_say(e.t + 0.3, (66.0 if e.trait == "burst" else 48.0) + my, 2.5, talk[e.trait].map(func(x): return x % a), hot, 1 if e.trait in ["grinder", "puller", "loafer", "timid"] else 0)

## 途中的位置播報、配速解說
func _running(d: Director) -> void:
	var t := 7.0
	var k := 0
	var turn := d.time_at(rec.setup.course.home + 150.0)
	while t < turn - 1.5:
		var o := rec.ranking(t)
		var x := func(i: int) -> float: return rec.sample(rec.s, o[i], t)
		var g1 := gap_text(x.call(0) - x.call(1))
		match k % 3:
			0: _say(t, 40, 3, ["領先的是%s，%s後是%s，%s在第三。" % [nm(o[0]), g1, nm(o[1]), nm(o[2])], "帶頭的是%s，%s緊跟在後，第三是%s。" % [nm(o[0]), nm(o[1]), nm(o[2])], "前三名依序是%s、%s、%s。" % [nm(o[0]), nm(o[1]), nm(o[2])], "%s繼續帶頭，領先%s%s。" % [nm(o[0]), nm(o[1]), g1], "還是%s跑在最前面，後面跟著%s。" % [nm(o[0]), nm(o[1])]], 0.35)
			1: _say(t, 39, 3, ["中段有%s、%s，一號人氣%s目前第%d。" % [nm(o[rec.n / 2]), nm(o[rec.n / 2 + 1]), nm(odds.by_rank[0]), o.find(odds.by_rank[0]) + 1], "%s、%s在中間的位置保留體力。" % [nm(o[rec.n / 2 - 1]), nm(o[rec.n / 2])], "第四、第五是%s和%s。" % [nm(o[3]), nm(o[4])]], 0.3)
			2: _say(t, 39, 3, ["隊伍前後拉開大約%d個馬身，最後是%s。" % [int((x.call(0) - rec.sample(rec.s, d._last_running(t), t)) / LEN), nm(d._last_running(t))], "落在最後的是%s，前面%s還在帶頭。" % [nm(d._last_running(t)), nm(o[0])], "還剩%d公尺，帶頭的是%s。" % [int((rec.setup.distance - x.call(0)) / 100.0) * 100, nm(o[0])], "距離終點還有%d公尺，各馬還在等待時機。" % (int((rec.setup.distance - x.call(0)) / 100.0) * 100)], 0.3)
		if _up(mine, t) and k % 3 == 1:
			_say(t + 4.0, 47, 4, ["%s現在排在第%d位。" % [nm(mine), o.find(mine) + 1], "%s跑在第%d位。" % [nm(mine), o.find(mine) + 1]], 0.35)
		t += 6.5
		k += 1
	# 配速：領先馬跑完四成時剩下的體力
	_pace_t = d.time_at(rec.setup.distance * 0.58)
	var p := pace(_pace_t)
	_say(_pace_t, 56, 7, [["配速偏慢，前面的馬還有餘力。"], ["配速中等，接下來看誰先出手。"], ["這個配速很快，前面的馬後段會很辛苦。"]][p + 1], 0.25, 1)
	_say(turn, 60, 3, ["準備進入最後彎道！", "來到最後彎道，各馬開始移動！"], 0.55)
	var u := turn + 3.2
	while u < _home - 2.0:
		var o := rec.ranking(u)
		_say(u, 45, 3, ["%s還在最前面，%s、%s在後面等機會。" % [nm(o[0]), nm(o[1]), nm(o[2])], "彎道中領先的是%s，第二是%s。" % [nm(o[0]), nm(o[1])], "外側的馬開始往前靠，領先的還是%s。" % nm(o[0])], 0.6)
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
	_say(_home, 82, 2, ["進入最後直線！", "轉進直線，決勝負的時刻！"], 0.75)
	var t := _home + 2.6
	var said200 := false
	while t < win_t - 1.6:
		var o := rec.ranking(t)
		var rem := rec.setup.distance - rec.sample(rec.s, o[0], t)
		var heat := lerpf(1.0, 0.75, clampf(rem / 400.0, 0.0, 1.0))
		var g := rec.sample(rec.s, o[0], t) - rec.sample(rec.s, o[1], t)
		var c := _closer(t, o)
		if rem < 210.0 and not said200:
			said200 = true
			_say(t, 74, 1.5, ["剩下兩百公尺！"], heat)
		elif g < 1.0:
			_say(t, 70, 1.8, ["%s和%s並排！" % [nm(o[0]), nm(o[1])], "%s！%s！分不出高下！" % [nm(o[0]), nm(o[1])], "兩匹馬咬在一起，%s、%s！" % [nm(o[0]), nm(o[1])]], heat)
		elif c >= 0:
			_say(t, 69, 1.8, ["%s從後面追上來了！" % nm(c), "外側的%s衝上來！" % nm(c) if rec.sample(rec.lat, c, t) > rec.sample(rec.lat, o[0], t) + 2.0 else "%s越來越近！" % nm(c), "%s的腳步最快！" % nm(c)], heat)
		else:
			_say(t, 66, 1.8, ["%s還在領先！" % nm(o[0]), "%s領先%s！" % [nm(o[0]), gap_text(g)], "%s守得住嗎！" % nm(o[0])], heat)
		if _up(mine, t) and mine != o[0] and o.find(mine) < 6 and fmod(t - _home, 7.0) < 2.4:
			_say(t + 0.3, 72, 1.6, ["%s在第%d位，加油！" % [nm(mine), o.find(mine) + 1], "%s還在拚！" % nm(mine)], heat)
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

func _after() -> void:
	var f := rec.finish_order
	var w := f[0]
	var t := rec.times[w]
	var gap := (rec.times[f[1]] - t) * rec.sample(rec.v, f[1], rec.times[f[1]])
	var p := odds.rank[w]
	var close := gap < 0.35
	if close:
		_say(t + 0.05, 100, 2, ["衝線！非常接近！"], 1.0)
		_say(t + 1.8, 98, 4, ["看起來是%s，以%s獲勝！" % [nm(w), gap_text(gap)]], 0.85)
	else:
		_say(t + 0.05, 100, 2, ["%s衝線！以%s獲勝！" % [nm(w), gap_text(gap)]], 1.0)
	if p >= maxi(8, rec.n / 2):
		_say(t + 3.0, 90, 5, ["爆出大冷門！第%d人氣的%s贏了！" % [p, nm(w)]], 0.9)
	elif p == 1:
		_say(t + 3.0, 88, 5, ["一號人氣不負眾望！"], 0.7)
	else:
		_say(t + 3.0, 80, 5, ["第二是%s，第三是%s。" % [nm(f[1]), nm(f[2])]], 0.5)
	if mine >= 0 and mine != w:
		var k := f.find(mine)
		_say(t + 3.4, 87, 8, ["%s跑出第%d名。" % [nm(mine), k + 1] if k >= 0 else "%s沒有完賽。" % nm(mine)], 0.4)
	_say(t + 7.0, 70, 90, [reason(w)], 0.3, 1)
	var fav := odds.by_rank[0]
	if fav != w and (f.find(fav) > 2 or f.find(fav) < 0):
		_say(t + 7.2, 68, 90, [why_lost(fav)], 0.25, 1)
	for e in rec.events:
		if e.type == "demoted":
			_say(t + 7.0, 96, 90, ["審議結果，%s降到%s之後。" % [nm(e.a), nm(e.b)]], 0.4)

## 解說員：贏在哪裡
func reason(w: int) -> String:
	var e := rec.setup.entries[w]
	var mid := rec.times[w] * 0.5
	var pos := rec.ranking(mid).find(w) + 1
	var p := pace(_pace_t)
	var led := 0
	for k in range(2, 10):
		led += int(rec.ranking(rec.times[w] * k * 0.1)[0] == w)
	if led >= 7:
		return "%s從前面一路領到底，%s。" % [nm(w), "配速控制得很好" if p <= 0 else "這麼快的配速還能撐住，很不簡單"]
	if pos <= 3:
		return "%s始終緊跟在最前面，直線才發力，%s。" % [nm(w), "節奏掌握得很好" if p <= 0 else "快配速下還留有餘力"]
	if pos > rec.n / 2:
		return "%s中途還在第%d位，%s。" % [nm(w), pos, "前面的馬跑太快，末段正好被牠追過" if p > 0 else "末段的速度壓倒全場"]
	return "%s一直待在第%d位附近省力，出手時機抓得剛好。" % [nm(w), pos]

## 解說員：輸在哪裡
func why_lost(i: int) -> String:
	var blocked := 0
	var hit := ""
	for e in rec.events:
		if e.a == i and e.t > _home - 8.0 and e.type == "blocked":
			blocked += 1
		if e.a == i and e.type in ["fall", "pileup", "unseated", "stumble", "interference"]:
			hit = {"fall": "跌倒", "pileup": "被絆倒", "unseated": "騎師落馬", "stumble": "途中絆了一下", "interference": "途中受到干擾"}[e.type]
	if hit != "":
		return "一號人氣%s%s，很可惜。" % [nm(i), hit]
	if blocked >= 2:
		return "一號人氣%s在直線被擋住，沒有機會發揮。" % nm(i)
	if rec.times[i] > 0.0 and rec.sample(rec.reserve, i, rec.times[rec.finish_order[0]] - 3.0) < 0.06:
		return "一號人氣%s太早用完力氣，最後跑不動了。" % nm(i)
	return "一號人氣%s今天沒有跑出應有的速度。" % nm(i)

## 同一時間只有一個人說話；時間到了選最重要、還沒過期的一句
func _schedule(live_end: float) -> void:
	_q.sort_custom(func(a, b): return a.t < b.t)
	var used := {}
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
		var ok: Array = c.opts.filter(func(s): return not used.has(s) or t - used[s] > REPEAT)
		if ok.is_empty():
			continue
		var text: String = ok[_rng.randi() % ok.size()]
		var dur: float = text.length() / (CPS * (1.0 + 0.3 * c.heat)) + 0.25
		# 更重要的事發生時打斷這一句
		var cut := INF
		for x in left:
			if x.t > t and x.t < t + dur and x.p >= 95 and c.p < 95:
				cut = x.t
				break
		used[text] = t
		lines.append({"t": t, "dur": minf(dur, cut - t), "who": c.who, "text": text, "heat": c.heat})
		t = minf(t + dur, cut)
