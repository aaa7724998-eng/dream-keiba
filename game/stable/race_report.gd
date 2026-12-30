class_name RaceReport
extends RefCounted
## 賽後報告：路線、關鍵時刻、騎師感想與建議。只用可以存檔的資料型別。

## 沒有自己的馬時，只有名次
static func brief(rec: RaceRecording, odds: Odds, i := -1) -> Dictionary:
	var r := rec.setup
	var o := {"notes": [], "n": rec.n, "course": r.course.name, "dist": r.distance, "weather": r.weather, "bets": [], "top": []}
	for k in mini(5, rec.order.size()):
		var a: int = rec.order[k]
		o.top.append({"num": a + 1, "name": r.entries[a].name, "time": rec.times[a], "pop": odds.rank[a], "me": a == i})
	return o

static func make(rec: RaceRecording, i: int, odds: Odds, h: Horse) -> Dictionary:
	var r := rec.setup
	var e := r.entries[i]
	var place := rec.order.find(i) + 1
	var end: float = rec.times[i] if rec.times[i] > 0.0 else rec.length()
	var o := brief(rec, odds, i)
	o.merge({"horse": e.name, "num": i + 1, "place": place, "pop": odds.rank[i], "odds": odds.odds[i], "time": rec.times[i], "state": rec.state_at(i, rec.length())})
	# 路線：每半秒一點 [離終點, 離內欄]；順位：每 1/20 賽程一點
	var path := PackedVector2Array()
	var t := 0.0
	while t < end:
		path.append(Vector2(r.distance - rec.sample(rec.s, i, t), rec.sample(rec.lat, i, t)))
		t += 0.5
	o.path = path
	var ranks := PackedInt32Array()
	var tick := 1
	t = 0.0
	while t <= end and tick <= 20:
		if rec.sample(rec.s, i, t) >= r.distance * tick / 20.0 - 0.5:
			ranks.append(rec.ranking(t).find(i) + 1)
			tick += 1
		t += 0.1
	o.ranks = ranks
	o.last3f = end - _when(rec, i, r.distance - 600.0) if rec.times[i] > 0.0 else -1.0
	o.best3f = 999.0
	for a in rec.finish_order:
		o.best3f = minf(o.best3f, rec.times[a] - _when(rec, a, r.distance - 600.0))
	var f := facts(rec, i)
	o.moments = _moments(rec, i, f)
	var say := _talk(rec, i, f, place, h)
	o.comment = say[0]
	o.advice = say[1]
	return o

static func _when(rec: RaceRecording, i: int, s: float) -> float:
	for f in rec.frames:
		if rec.s[f * rec.n + i] >= s:
			return f * rec.dt
	return rec.length()

static func facts(rec: RaceRecording, i: int) -> Dictionary:
	var r := rec.setup
	var end: float = rec.times[i] if rec.times[i] > 0.0 else rec.length()
	var f := {"end": end, "blocked": 0.0, "wide": 0.0, "empty": -1.0, "cover": 0.0, "bends": 0.0, "late_blocked": 0.0}
	var home := _when(rec, i, r.distance - r.course.home)
	var t := 0.0
	var secs := 0.0
	while t < end:
		var rem := r.distance - rec.sample(rec.s, i, t)
		var fl := rec.flag_at(i, t)
		if fl & 1:
			f.blocked += 0.1
			if t > home:
				f.late_blocked += 0.1
		if fl & 4:
			f.cover += 0.1
		if r.course.radius_at(rem) > 0.0:
			f.wide += rec.sample(rec.lat, i, t) * 0.1
			secs += 0.1
		if f.empty < 0.0 and rem > 0.0 and rec.sample(rec.reserve, i, t) < 0.03:
			f.empty = rem
		t += 0.1
	f.wide = f.wide / secs if secs > 1.0 else 0.0
	f.left = rec.sample(rec.reserve, i, end)
	f.kick = -1.0
	f.slow = false
	f.hit = ""
	for e in rec.events:
		if e.a == i and e.type == "kick":
			f.kick = r.distance - e.s
		elif e.a == i and e.type == "interference" and f.hit == "":
			f.hit = "途中被 %d 號嚴重干擾" % (e.b + 1)
		elif e.a == i and e.type == "stumble":
			f.hit = "途中踉蹌了一下"
		elif e.a == i and e.type == "trait" and e.trait == "slow_start":
			f.slow = true
	f.turn_rank = rec.ranking(home).find(i) + 1
	f.home = home
	return f

## [{t, rem, lat, text}]
static func _moments(rec: RaceRecording, i: int, f: Dictionary) -> Array:
	var r := rec.setup
	var o := []
	var add := func(t: float, text: String, weight: int) -> void:
		o.append({"t": t, "rem": r.distance - rec.sample(rec.s, i, t), "lat": rec.sample(rec.lat, i, t), "text": text, "w": weight})
	var early := minf(12.0, f.end * 0.15)
	add.call(early, "%s起跑後排在第 %d" % ["出閘慢了，" if f.slow else "", rec.ranking(early).find(i) + 1], 5)
	var seen := {}
	for e in rec.events:
		var b: String = "%d 號" % (e.b + 1) if e.b >= 0 else ""
		var text := ""
		var w := 4
		if e.a == i:
			match e.type:
				"lead": text = "取得領先"
				"runaway": text = "大逃，甩開馬群"; w = 7
				"kick": text = "剩 %d 公尺開始衝刺" % snappedi(int(r.distance - e.s), 10)
				"blocked": text = "被 %s 擋住，等不到出路" % b; w = 6
				"cut_off": text = "%s 切進來，被迫收韁" % b; w = 6
				"interference": text = "受到 %s 嚴重干擾" % b; w = 8
				"stumble": text = "踉蹌，失去速度"; w = 8
				"fall", "pileup": text = "跌倒，無法繼續"; w = 9
				"unseated": text = "騎師落馬"; w = 9
				"jump_over": text = "跳過倒地的 %s" % b; w = 7
				"demoted": text = "審議後降到 %s 之後" % b; w = 9
				"trait": text = "發揮「%s」" % Traits.label(e.trait) if e.trait != "slow_start" else ""; w = 5
				"contact": text = "和 %s 擦撞" % b if e.sev > 0.25 else ""
		elif e.b == i and e.type == "contact" and e.sev > 0.25:
			text = "和 %d 號擦撞" % (e.a + 1)
		if text != "" and not seen.has(text.left(5)) and e.t <= f.end + 6.0:
			seen[text.left(5)] = true
			add.call(minf(e.t, f.end), text, w)
	if rec.times[i] > 0.0:
		add.call(f.home, "進入直線時排在第 %d" % f.turn_rank, 7)
		if f.empty > 60.0:
			var t := _when(rec, i, r.distance - f.empty)
			add.call(t, "剩 %d 公尺用完體力" % snappedi(int(f.empty), 10), 8)
	# 太多時只留重要的
	o.sort_custom(func(a, b): return a.w > b.w)
	o = o.slice(0, 7)
	o.sort_custom(func(a, b): return a.t < b.t)
	return o

## [騎師感想, 下次建議]
static func _talk(rec: RaceRecording, i: int, f: Dictionary, place: int, h: Horse) -> Array:
	var r := rec.setup
	var e := r.entries[i]
	var P := RaceEntry.Position
	var T := RaceEntry.Timing
	if rec.times[i] <= 0.0:
		return ["抱歉，沒能把牠平安帶回終點。", "先讓牠好好休息，再決定下一場。"]
	var win: int = rec.order[0]
	var gap: float = rec.times[i] - rec.times[win]
	var why := ""
	var tip := ""
	if f.hit != "" and place > 1:
		why = f.hit + "，節奏全亂了，這場不能代表牠的實力。"
		tip = "運氣成分比較大，戰術可以不變。" if e.route == RaceEntry.Route.OUTSIDE else "想避開混亂，可以走外側，或早點跑到前面。"
	elif f.late_blocked > 1.5 and f.left > 0.06:
		why = "直線一直被擋住，力氣還沒用完就到終點了。"
		tip = "路線改成「走外側」，或把位置往前移，避免被包住。"
	elif f.empty > 120.0:
		if h.now.stamina < 50.0 and r.distance >= 2000.0:
			why = "這個距離對牠來說太長了，最後完全沒力。"
			tip = "先跑短一點的距離，同時加強耐力訓練。"
		elif e.timing == T.EARLY or f.kick > 550.0:
			why = "衝刺得太早，剩 %d 公尺就沒力了。" % snappedi(int(f.empty), 10)
			tip = "出手時機改「標準」或「晚」。" if e.timing != T.LATE else "多練耐力，或選短一點的距離。"
		elif e.run_style() == 0:
			why = "一路在前面帶，消耗太大，最後撐不住。"
			tip = "如果逃馬很多，試試「跟前」，或打開「有人搶頭就退到第二排」。"
		else:
			why = "體力提早用完，最後維持不住速度。"
			tip = "加強耐力，或請配速比較好的騎師。"
	elif f.left > 0.10 and place > 1:
		why = "到終點時還有餘力，出手晚了一點。"
		tip = "出手時機改「早」。" if e.timing != T.EARLY else "位置再往前一點，不要離領先的馬太遠。"
	elif f.wide > 6.5:
		why = "彎道一直跑在外側，多繞了不少路。"
		tip = "路線改成「貼內」試試看。"
	elif f.slow:
		why = "出閘慢了，一開始就要追。"
		tip = "可以安排閘門訓練。"
	elif r.wetness > 0.4 and e.power < 50.0:
		why = "場地太濕，牠踩不穩，發揮不出速度。"
		tip = "練坡道增加力量，或避開雨天的比賽。"
	else:
		why = "該做的都做了，今天就是對手比較快。"
		var low := "speed"
		for k in ["speed", "stamina", "accel", "power"]:
			if h.now[k] < h.now[low]:
				low = k
		tip = "目前最弱的是%s，可以優先加強。" % Horse.LABELS[low]
	if place == 1:
		var how := "全程順利，" if f.blocked < 1.0 else "中間被擋了一下，但"
		why = how + ("贏得很輕鬆，還有餘力！" if f.left > 0.10 else "最後拚盡全力，牠很努力！")
		tip = "可以挑戰更高等級的比賽。" if f.left > 0.05 else "這場消耗很大，下週先休息。"
	elif place <= 3:
		why = "只差一點！" + why if gap < 0.35 else why
	if e.condition < -0.3:
		tip = "牠今天狀態不好，先恢復體力和心情再出賽。" + tip
	if e.position != P.DEFAULT and absi(e.run_style() - e.style) >= 2:
		tip += "另外，這個位置和牠的個性差很多，牠跑得不自在。"
	return [why, tip]

## 這場比賽看得出來的特性
static func revealed(rec: RaceRecording, i: int, rng: RandomNumberGenerator) -> Array:
	var r := rec.setup
	var o := []
	for e in rec.events:
		if e.type == "trait" and e.a == i and not o.has(e.trait):
			o.append(e.trait)
	var odds := {"corner": 0.35, "threader": 0.25, "grinder": 0.35, "star": 0.5 if r.crowd > 0.6 else 0.0, "nervous": 0.6 if r.crowd > 0.6 else 0.0,
		"mudder": 0.6 if r.wetness > 0.3 else 0.0, "dirt_tank": 0.5 if r.course.surface == Course.Surface.DIRT else 0.0}
	for t in r.entries[i].traits:
		if not o.has(t) and rng.randf() < odds.get(t, 0.0):
			o.append(t)
	return o
