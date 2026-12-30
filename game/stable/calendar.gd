class_name RaceCalendar
extends RefCounted
## 賽程。一年 48 週（每月 4 週）。重賞與特別賽照日本真實的賽程（RaceList），低等級比賽由種子決定。

enum Cls { MAIDEN, ONE, TWO, OPEN, GRADED, G1 }
const WEEKS := 48
const NAMES := ["未勝利", "1勝クラス", "2勝クラス", "オープン", "重賞", "G1"]
const LEVEL := [40.0, 43.5, 47.5, 52.5, 58.0, 63.5]      ## 對手的平均實力
const PURSE := [500, 800, 1200, 2000, 4000, 12000]       ## 第一名獎金（萬）
const FEE := [0, 0, 5, 10, 40, 150]
const CROWD := [0.1, 0.25, 0.35, 0.45, 0.65, 0.95]
const SHARE := [1.0, 0.4, 0.25, 0.15, 0.1]
const G1_NEED := 2500      ## 報名 G1 需要的總獎金（萬），或曾在重賞前三名
const DEBUT := 21          ## 2 歲馬從這一週（6 月）開始出賽

## 同一匹馬同一年全部拿下就有獎金（萬）
const SERIES := {"三冠": [["皐月賞", "日本ダービー", "菊花賞"], 10000], "牝馬三冠": [["桜花賞", "オークス", "秋華賞"], 10000],
	"春古馬三冠": [["大阪杯", "天皇賞・春", "宝塚記念"], 12000], "秋古馬三冠": [["天皇賞・秋", "ジャパンカップ", "有馬記念"], 15000],
	"泥地三冠": [["羽田盃", "東京ダービー", "ジャパンダートクラシック"], 10000]}

const VENUES := ["東京", "中山", "京都", "阪神", "中京", "新潟", "福島", "小倉", "札幌", "函館", "大井"]
## 每個月開放的賽場，順序同真實的開催日程。大井全年都有夜賽
const OPEN_AT := [["中山", "京都"], ["東京", "京都", "小倉"], ["中山", "阪神", "中京"], ["中山", "阪神", "福島"], ["東京", "京都", "新潟"], ["東京", "阪神", "函館"],
	["福島", "小倉", "函館"], ["新潟", "中京", "札幌"], ["中山", "阪神"], ["東京", "京都", "新潟"], ["東京", "京都", "福島"], ["中山", "阪神", "中京"]]

static func venue(course: int) -> int:
	return VENUES.find(Course.LIST[course].name)

## 某一週的全部比賽：{id, week, no, name, cls, grade, course, dist, age, filly, young, level}
## age 0 不限、2 或 3 限該年齡；filly 限牝馬
static func week(sd: int, year: int, w: int) -> Array:
	var o := []
	for g1 in [true, false]:
		for x in RaceList.BIG:
			if x[4] == w and (x[1] in ["GI", "JpnI"]) == g1:
				o.append(_fixed(x, Cls.G1 if g1 else Cls.GRADED))
	o.sort_custom(func(a, b): return a.cls > b.cls or (a.cls == b.cls and a.level > b.level))
	for x in RaceList.OPEN:
		if x[4] == w:
			o.append(_fixed(x, Cls.OPEN))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, year, w, "card"])
	var at: Array = OPEN_AT[(w - 1) / 4] + ["大井"]
	var low := [Cls.TWO, Cls.ONE, Cls.ONE, Cls.MAIDEN, Cls.MAIDEN]
	for k in low.size() + (4 if w >= DEBUT else 0):
		var kid := k >= low.size()
		var cls: int = low[k] if not kid else (Cls.MAIDEN if k in [low.size(), low.size() + 3] else Cls.ONE)
		# 同級的兩場排在不同賽場、一場草地一場泥地
		var name: String = at[(rng.randi() + k) % at.size()]
		var dirt := k % 2 == 1 or name == "大井"
		var pick := []
		for c in Course.LIST.size():
			if Course.LIST[c].name == name and (Course.LIST[c].surface == Course.Surface.DIRT) == dirt:
				for d in Course.LIST[c].dists:
					if d <= (2000 if kid else 2500):
						pick.append([c, d])
		var p: Array = pick[rng.randi() % pick.size()]
		var title: String = ("2歳" if kid else "") + NAMES[cls]
		o.append({"name": "%s %s" % [name, "2歳新馬" if kid and cls == Cls.MAIDEN and w < 40 else title], "cls": cls, "grade": NAMES[cls], "course": p[0], "dist": p[1],
			"age": 2 if kid else 0, "filly": false, "level": LEVEL[cls] - (4.0 if kid else 0.0)})
	var taken := {}
	for k in o.size():      # 等級越高越晚開賽，每個賽場最大的比賽是第 11 場
		var no: int = [3, 5, 7, 9, 11, 11][o[k].cls]
		var v: String = Course.LIST[o[k].course].name
		while taken.has([v, no]):
			no = no - 1 if no > 1 else 12
		taken[[v, no]] = true
		o[k].no = no
		o[k].week = w
		o[k].young = o[k].age == 3
		o[k].id = hash([sd, year, w, k, "race"])
	return o

static func _fixed(x: Array, cls: int) -> Dictionary:
	return {"name": x[0], "cls": cls, "grade": x[1] if x[1] != "OP" else NAMES[Cls.OPEN], "course": Course.find(x[2]), "dist": x[3], "age": x[5], "filly": x[6] == 1, "level": x[7]}

## 限制條件的說明，沒有限制回傳空字串
static func limit(r: Dictionary) -> String:
	return ("限 %d 歲" % r.age if r.age > 0 else "") + ("牝馬" if r.filly and r.age > 0 else ("限牝馬" if r.filly else ""))

## 可以報名回傳空字串，否則回傳原因
static func refuse(h: Horse, r: Dictionary) -> String:
	var n := h.wins()
	if h.age < 3 and r.week < DEBUT:
		return "2 歲馬 6 月才開始出賽"
	if r.age > 0 and h.age != r.age:
		return "只限 %d 歲馬" % r.age
	if h.age < 3 and r.age != 2:
		return "2 歲馬只能跑 2 歲的比賽"
	if r.filly and not h.female:
		return "只限牝馬"
	match int(r.cls):
		Cls.MAIDEN: return "" if n == 0 else "只限沒贏過的馬"
		Cls.ONE: return "" if n == 1 else "只限贏過一場的馬"
		Cls.TWO: return "" if n == 2 else "只限贏過兩場的馬"
		Cls.G1:
			if r.age == 0:
				return "" if h.earned >= G1_NEED or h.record.any(func(q): return q.cls >= Cls.GRADED and q.place in [1, 2, 3]) else "需要總獎金 %d 萬，或重賞前三名" % G1_NEED
			return "" if n >= 2 or h.earned >= 1200 else "需要兩勝，或總獎金 1200 萬"
	if r.age > 0:
		return "" if n >= 1 else "需要至少一勝"
	return "" if n >= 2 else "需要至少兩勝"

static func prize(cls: int, place: int) -> int:
	return int(PURSE[cls] * SHARE[place - 1]) if place >= 1 and place <= SHARE.size() else 0

static func month(w: int) -> String:
	return "%d 月第 %d 週" % [(w - 1) / 4 + 1, (w - 1) % 4 + 1]

static func dist_name(d: int) -> String:
	return "短途" if d <= 1400 else ("一哩" if d <= 1800 else ("中距離" if d <= 2200 else "長途"))

## 某賽場（VENUES 的位置）當週的天氣，依季節
static func weather(sd: int, year: int, w: int, course: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, year, w, course, "sky"])
	var W := RaceSetup.Weather
	var at: String = VENUES[course]
	var north := at in ["札幌", "函館", "新潟", "福島"]
	var pool := [W.CLEAR, W.CLEAR, W.CLEAR, W.CLEAR, W.CLOUDY, W.CLOUDY, W.RAIN, W.WIND]
	if w <= 8 or w >= 45:
		pool.append_array([W.WIND, W.SNOW, W.SNOW] if at in ["中山", "京都", "中京"] else [W.CLOUDY, W.WIND, W.SNOW])
	elif w >= 21 and w <= 26:
		pool.append_array([W.RAIN, W.RAIN, W.CLOUDY] if north else [W.RAIN, W.RAIN, W.HEAVY_RAIN, W.HEAVY_RAIN])
	elif w >= 31 and w <= 38:
		pool.append_array([W.HEAVY_RAIN, W.WIND])
	if at in ["函館", "大井"]:
		pool.append_array([W.FOG, W.WIND])
	elif at in ["札幌", "福島"]:
		pool.append(W.FOG)
	elif at in ["中山", "新潟"]:
		pool.append(W.WIND)
	return pool[rng.randi() % pool.size()]

const RACES := 12      ## 一天的場數
## 某賽場當天每一場的 {weather, wetness}。雨會中途開始或停，場地跟著變濕、變乾
static func day(sd: int, year: int, w: int, course: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, year, w, course, "day"])
	var W := RaceSetup.Weather
	var base := weather(sd, year, w, course)
	var falls: bool = base in [W.RAIN, W.HEAVY_RAIN, W.SNOW]
	var from := rng.randi_range(-5, 9) if falls else 0
	var to := from + rng.randi_range(5, 13) if falls else (rng.randi_range(3, 12) if base == W.FOG else RACES)
	var rate: float = {W.RAIN: 0.07, W.HEAVY_RAIN: 0.14, W.SNOW: 0.09}.get(base, 0.0)
	var top: float = {W.RAIN: 0.55, W.HEAVY_RAIN: 1.0, W.SNOW: 0.8}.get(base, 0.0)
	var wet := 0.35 if not falls and rng.randf() < 0.2 else 0.0      # 前一天下過雨
	var o := []
	for k in range(mini(from, 0), RACES):
		var now := base if k >= from and k < to else W.CLOUDY
		if base == W.HEAVY_RAIN and (k == from or k == to - 1):
			now = W.RAIN
		wet = minf(top, wet + rate) if falls and k >= from and k < to else maxf(0.0, wet - 0.035)
		if k >= 0:
			o.append({"weather": now, "wetness": wet})
	return o

static func sky(sd: int, year: int, r: Dictionary) -> Dictionary:
	return day(sd, year, r.week, venue(r.course))[r.no - 1]

## 下一場的天氣不同時，代表隨時可能變天
static func may_turn(sd: int, year: int, r: Dictionary) -> int:
	var d := day(sd, year, r.week, venue(r.course))
	return d[r.no].weather if r.no < RACES and d[r.no].weather != d[r.no - 1].weather else -1

static func hour(r: Dictionary) -> float:
	return 16.0 + (r.no - 1) * 0.42 if Course.LIST[r.course].night else 10.0 + (r.no - 1) * 0.6

static func wet_name(x: float) -> String:
	return "乾" if x < 0.15 else ("微濕" if x < 0.35 else ("濕" if x < 0.65 else "很濕"))
