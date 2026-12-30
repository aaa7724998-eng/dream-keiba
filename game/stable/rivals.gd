class_name Rivals
## 對手馬的生涯。只記公開賽以上；低等級比賽的對手是依實力湊的，記戰績會自相矛盾。
## 玩家沒參加的比賽不跑完整模擬，直接用人氣模型抽名次。

const REST := 2          ## 跑完要休息幾週

static func _blank() -> Dictionary:
	return {"starts": 0, "wins": 0, "big": 0, "g1": 0, "earned": 0, "last": -99, "best": "", "best_cls": -1}

static func of(s: Stable, n: String) -> Dictionary:
	for q in s.rivals:
		if q.name == n:
			return q.get("cv", {})
	return {}

## 名字會被下一代沿用，用種子確認是不是同一匹。自己的馬為 0，已引退為 -1
static func seed_of(s: Stable, n: String) -> int:
	for q in s.rivals:
		if q.name == n:
			return q.seed
	return 0 if s.horses.any(func(h): return h.name == n) else -1

static func _now(s: Stable) -> int:
	return s.year * RaceCalendar.WEEKS + s.week

## 記下一場比賽。order：由第一名開始的馬名，沒跑完的不在內
static func note(s: Stable, r: Dictionary, order: Array, field: Array) -> void:
	if r.cls < RaceCalendar.Cls.OPEN:
		return
	var big: bool = r.cls >= RaceCalendar.Cls.GRADED
	if big and not order.is_empty():
		s.champs[r.name] = [s.year, order[0], seed_of(s, order[0])]
	for q in s.rivals:
		var place := order.find(q.name) + 1
		if place == 0 and not field.has(q.name):
			continue
		if not q.has("cv"):
			q.cv = _blank()
		var c: Dictionary = q.cv
		c.starts += 1
		c.last = _now(s)
		c.earned += RaceCalendar.prize(r.cls, place)
		if place == 1:
			c.wins += 1
			c.big += int(big)
			c.g1 += int(r.cls == RaceCalendar.Cls.G1)
			if big and r.cls >= c.best_cls:
				c.best_cls = r.cls
				c.best = r.name
			if q.has("sire"):
				var t := StudBook.result(s, [q.sire], q.name, r, 1)
				if t != "":
					s.proud.append(t)

## 補完本週玩家沒看的比賽，回傳重賞新聞
static func week(s: Stable) -> Array:
	var o := []
	var g := RandomNumberGenerator.new()
	g.seed = hash([s.sd, s.year, s.week, "rivals"])
	var all := s.races().filter(func(r): return r.cls >= RaceCalendar.Cls.OPEN and not s.used.has(r.id))
	all.sort_custom(func(a, b): return a.cls > b.cls)      # 強馬優先跑大比賽
	for k in all.size():
		var r: Dictionary = all[k]
		var pool := []
		for q in s.rivals:
			if _now(s) - q.get("cv", {}).get("last", -99) > REST:
				pool.append([absf(q.level - r.level) + g.randf() * 5.0, q])
		pool.sort_custom(func(a, b): return a[0] < b[0])
		var run := []
		for z in 12:      # 重賞很多，常出場的馬不夠時由其他馬房的馬補上
			pool.append([g.randf() * 6.0 + 4.0, {"name": HorseNames.other(g), "seed": g.randi(), "level": r.level + g.randf_range(-5.0, 4.0)}])
		pool.sort_custom(func(a, b): return a[0] < b[0])
		for q in pool.slice(0, g.randi_range(10, 14)):
			var x := Odds.rating(Stable.rival_entry(q[1], g, s.rival_up(r.cls)), r.dist) * 0.72
			run.append([x - log(-log(clampf(g.randf(), 1e-6, 1.0 - 1e-6))), q[1].name])
		var star := Legends.at(s, r)
		if star >= 0:
			run[-1] = [Odds.rating(Legends.entry(star, s.rival_up(r.cls)), r.dist) * 0.72 - log(-log(clampf(g.randf(), 1e-6, 1.0 - 1e-6))), Legends.LIST[star][0]]
		run.sort_custom(func(a, b): return a[0] > b[0])
		if run.is_empty():
			continue
		var order := run.map(func(q): return q[1])
		note(s, r, order, order)
		if star >= 0:
			o.push_front("傳說名馬%s現身%s，跑出第 %d 名！" % [Legends.title(star), r.name, order.find(Legends.LIST[star][0]) + 1])
		if r.cls >= RaceCalendar.Cls.GRADED:
			o.append("%s%s由%s獲勝" % [r.name, "（%s）" % r.grade, order[0]])
	return o

## 出馬表上的一行，沒有成績回傳空字串
static func line(s: Stable, n: String) -> String:
	var c := of(s, n)
	var dad := StudBook.sire_of(s, n)
	dad = "父 %s　" % dad if dad != "" else ""
	if c.is_empty():
		return dad.strip_edges()
	var t := dad + "公開賽以上 %d 戰 %d 勝" % [c.starts, c.wins]
	if c.g1 > 0:
		t += "　G1 %d 勝" % c.g1
	elif c.big > 0:
		t += "　重賞 %d 勝" % c.big
	return t + ("　" + c.best if c.best != "" else "")

## 名馬榜：對手與自己的現役馬一起排
static func ranking(s: Stable, top := 15) -> Array:
	var o := []
	for q in s.rivals:
		if q.has("cv"):
			var c: Dictionary = q.cv.duplicate()
			c.merge({"name": q.name, "mine": false})
			o.append(c)
	for h in s.horses:
		var c := _blank()
		for q in h.record:
			if q.cls >= RaceCalendar.Cls.OPEN:
				c.starts += 1
				c.earned += q.prize
				if q.place == 1:
					c.wins += 1
					c.big += int(q.cls >= RaceCalendar.Cls.GRADED)
					c.g1 += int(q.cls == RaceCalendar.Cls.G1)
					if q.cls >= RaceCalendar.Cls.GRADED and q.cls >= c.best_cls:
						c.best_cls = q.cls
						c.best = q.name
		if c.starts > 0:
			c.merge({"name": h.name, "mine": true})
			o.append(c)
	o.sort_custom(func(a, b): return [a.g1, a.big, a.earned] > [b.g1, b.big, b.earned])
	return o.slice(0, top)
