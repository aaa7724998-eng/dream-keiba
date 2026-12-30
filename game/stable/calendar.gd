class_name RaceCalendar
extends RefCounted
## 賽程。一年 48 週（每月 4 週）。重賞與 G1 每年固定，其他比賽由種子決定。

enum Cls { MAIDEN, ONE, TWO, OPEN, GRADED, G1 }
const WEEKS := 48
const NAMES := ["未勝利賽", "一勝級", "二勝級", "公開賽", "重賞", "G1"]
const LEVEL := [40.0, 43.5, 47.5, 52.5, 58.0, 63.5]      ## 對手的平均實力
const PURSE := [500, 800, 1200, 2000, 4000, 12000]       ## 第一名獎金（萬）
const FEE := [0, 0, 5, 10, 40, 150]
const CROWD := [0.1, 0.25, 0.35, 0.45, 0.65, 0.95]
const SHARE := [1.0, 0.4, 0.25, 0.15, 0.1]
const G1_NEED := 2500      ## 報名 G1 需要的總獎金（萬），或曾在重賞前三名

## [週, 名稱, 賽場, 距離, 限三歲, 對手實力]
const G1S := [[7, "冬星盃", 3, 1600], [13, "櫻花大賞", 0, 1600, true, 56.0], [17, "翠原春季盃", 0, 3200], [21, "翠原德比", 0, 2400, true, 59.0], [27, "海風短途盃", 1, 1000],
	[30, "砂丘王座", 4, 2000], [36, "嶺山秋季盃", 2, 2000], [41, "翠原國際賽", 0, 2400], [43, "北原菊花盃", 5, 3000, true, 61.0], [44, "星夜冠軍賽", 3, 2100],
	[45, "北原速度王", 5, 1400], [47, "年度大獎賽", 2, 2500]]
const GRADED := [[2, "新春紀念", 2, 1600], [3, "砂丘新年盃", 4, 1600], [4, "港灣金盃", 1, 2100], [6, "早春錦標", 0, 1400], [9, "雪解賞", 5, 2000], [11, "三月短途賞", 1, 1000],
	[12, "若葉錦標", 0, 2400], [15, "翠原錦標", 0, 1600], [16, "長途紀念", 1, 2400], [18, "砂塵賞", 4, 1200], [19, "五月盃", 2, 2000], [20, "星夜皇冠", 3, 1600],
	[23, "雨季紀念", 1, 1700], [25, "夏至盃", 5, 2000], [26, "疾風賞", 0, 1200], [28, "北原夏季盃", 5, 2400], [29, "砂丘前哨", 4, 1800], [31, "嶺山紀念", 2, 1600],
	[32, "沙塵錦標", 3, 1400], [34, "晚夏盃", 0, 1600], [35, "九月賞", 0, 2400], [38, "金秋紀念", 2, 1800], [39, "星夜前哨", 3, 2100],
	[40, "北原前哨", 5, 1400], [42, "菊月長途賞", 0, 3200], [46, "閃電賞", 1, 1000]]
## 同一匹馬同一年全部拿下就有獎金（萬）
const SERIES := {"三歲三冠": [["櫻花大賞", "翠原德比", "北原菊花盃"], 10000], "秋季三冠": [["嶺山秋季盃", "翠原國際賽", "年度大獎賽"], 15000],
	"泥地三冠": [["冬星盃", "砂丘王座", "星夜冠軍賽"], 12000]}

## 某一週的全部比賽：{id, week, name, cls, course, dist}
static func week(sd: int, year: int, w: int) -> Array:
	var o := []
	for x in G1S:
		if x[0] == w:
			o.append({"name": x[1], "cls": Cls.G1, "course": x[2], "dist": x[3], "young": x.size() > 4, "level": x[5] if x.size() > 5 else LEVEL[Cls.G1]})
	for x in GRADED:
		if x[0] == w:
			o.append({"name": x[1], "cls": Cls.GRADED, "course": x[2], "dist": x[3]})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, year, w, "card"])
	for cls in [Cls.OPEN, Cls.TWO, Cls.ONE, Cls.MAIDEN]:
		var N := Course.LIST.size()
		var a := rng.randi() % N
		for k in (1 if cls >= Cls.TWO else 2):
			var c := (a + k * (1 + rng.randi() % (N - 1))) % N
			var ds: Array = Course.LIST[c].dists.filter(func(d): return d <= 2500)
			o.append({"name": "%s%s" % [Course.LIST[c].name, NAMES[cls]], "cls": cls, "course": c, "dist": ds[rng.randi() % ds.size()]})
	var taken := {}
	for k in range(o.size() - 1, -1, -1):      # 等級越高越晚開賽，重賞固定第 11 場
		var no: int = [3, 5, 7, 9, 11, 11][o[k].cls]
		while taken.has([o[k].course, no]):
			no -= 1
		taken[[o[k].course, no]] = true
		o[k].no = no
	for k in o.size():
		o[k].week = w
		if not o[k].has("level"):
			o[k].level = LEVEL[o[k].cls]
			o[k].young = false
		o[k].id = hash([sd, year, w, k, "race"])
	return o

## 可以報名回傳空字串，否則回傳原因
static func refuse(h: Horse, r: Dictionary) -> String:
	var n := h.wins()
	if h.age < 3:
		return "滿 3 歲才能出賽"
	if r.young:
		if h.age != 3:
			return "只限 3 歲馬"
		return "" if n >= 2 or h.earned >= 1200 else "需要兩勝，或總獎金 1200 萬"
	match int(r.cls):
		Cls.MAIDEN: return "" if n == 0 else "只限沒贏過的馬"
		Cls.ONE: return "" if n == 1 else "只限贏過一場的馬"
		Cls.TWO: return "" if n == 2 else "只限贏過兩場的馬"
		Cls.OPEN: return "" if n >= 2 else "需要至少兩勝"
		Cls.GRADED: return "" if n >= 2 else "需要至少兩勝"
	return "" if h.earned >= G1_NEED or h.record.any(func(q): return q.cls >= Cls.GRADED and q.place in [1, 2, 3]) else "需要總獎金 %d 萬，或重賞前三名" % G1_NEED

static func prize(cls: int, place: int) -> int:
	return int(PURSE[cls] * SHARE[place - 1]) if place >= 1 and place <= SHARE.size() else 0

static func month(w: int) -> String:
	return "%d 月第 %d 週" % [(w - 1) / 4 + 1, (w - 1) % 4 + 1]

static func dist_name(d: int) -> String:
	return "短途" if d <= 1400 else ("一哩" if d <= 1800 else ("中距離" if d <= 2200 else "長途"))

## 某賽場當週的天氣，依季節
static func weather(sd: int, year: int, w: int, course: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, year, w, course, "sky"])
	var W := RaceSetup.Weather
	var pool := [W.CLEAR, W.CLEAR, W.CLEAR, W.CLEAR, W.CLOUDY, W.CLOUDY, W.RAIN, W.WIND]
	if w <= 8 or w >= 45:
		pool.append_array([W.WIND, W.SNOW, W.SNOW] if course in [2, 5] else [W.CLOUDY, W.WIND, W.SNOW])
	elif w >= 21 and w <= 26:
		pool.append_array([W.RAIN, W.RAIN, W.HEAVY_RAIN, W.HEAVY_RAIN])
	elif w >= 31 and w <= 38:
		pool.append_array([W.HEAVY_RAIN, W.WIND])
	if course == 1:
		pool.append_array([W.FOG, W.WIND])
	elif course == 4:
		pool.append_array([W.WIND, W.CLEAR])
	elif course == 5:
		pool.append(W.FOG)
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
	return day(sd, year, r.week, r.course)[r.no - 1]

## 下一場的天氣不同時，代表隨時可能變天
static func may_turn(sd: int, year: int, r: Dictionary) -> int:
	var d := day(sd, year, r.week, r.course)
	return d[r.no].weather if r.no < RACES and d[r.no].weather != d[r.no - 1].weather else -1

static func hour(r: Dictionary) -> float:
	return 16.0 + (r.no - 1) * 0.42 if Course.LIST[r.course].night else 10.0 + (r.no - 1) * 0.6

static func wet_name(x: float) -> String:
	return "乾" if x < 0.15 else ("微濕" if x < 0.35 else ("濕" if x < 0.65 else "很濕"))
