class_name RaceCalendar
extends RefCounted
## 賽程。一年 48 週（每月 4 週）。重賞與 G1 每年固定，其他比賽由種子決定。

enum Cls { MAIDEN, ONE, TWO, OPEN, GRADED, G1 }
const WEEKS := 48
const NAMES := ["未勝利賽", "一勝級", "二勝級", "公開賽", "重賞", "G1"]
const LEVEL := [41.0, 46.0, 50.5, 55.0, 60.0, 66.0]      ## 對手的平均實力
const PURSE := [500, 800, 1200, 2000, 4000, 12000]       ## 第一名獎金（萬）
const FEE := [0, 0, 5, 10, 40, 150]
const CROWD := [0.1, 0.25, 0.35, 0.45, 0.65, 0.95]
const SHARE := [1.0, 0.4, 0.25, 0.15, 0.1]
const G1_NEED := 2500      ## 報名 G1 需要的總獎金（萬），或曾在重賞前三名

## [週, 名稱, 賽場, 距離]
const G1S := [[7, "冬星盃", 3, 1600], [13, "櫻花大賞", 0, 1600], [17, "翠原春季盃", 0, 3200], [21, "翠原德比", 0, 2400], [27, "海風短途盃", 1, 1000],
	[36, "嶺山秋季盃", 2, 2000], [41, "翠原國際賽", 0, 2400], [44, "星夜冠軍賽", 3, 2100], [47, "年度大獎賽", 2, 2500]]
const GRADED := [[2, "新春紀念", 2, 1600], [4, "港灣金盃", 1, 2100], [6, "早春錦標", 0, 1400], [9, "雪解賞", 2, 1800], [11, "三月短途賞", 1, 1000],
	[12, "若葉錦標", 0, 2400], [15, "翠原錦標", 0, 1600], [16, "長途紀念", 1, 2400], [19, "五月盃", 2, 2000], [20, "星夜皇冠", 3, 1600],
	[23, "雨季紀念", 1, 1700], [25, "夏至盃", 2, 1800], [26, "疾風賞", 0, 1200], [29, "港灣夏季賞", 1, 2100], [31, "嶺山紀念", 2, 1600],
	[32, "沙塵錦標", 3, 1400], [34, "晚夏盃", 0, 1600], [35, "九月賞", 0, 2400], [38, "金秋紀念", 2, 1800], [39, "星夜前哨", 3, 2100],
	[40, "翠原前哨", 0, 1600], [43, "菊月長途賞", 0, 3200], [45, "冬將軍盃", 2, 2500], [46, "閃電賞", 1, 1000]]

## 某一週的全部比賽：{id, week, name, cls, course, dist}
static func week(sd: int, year: int, w: int) -> Array:
	var o := []
	for x in G1S:
		if x[0] == w:
			o.append({"name": x[1], "cls": Cls.G1, "course": x[2], "dist": x[3]})
	for x in GRADED:
		if x[0] == w:
			o.append({"name": x[1], "cls": Cls.GRADED, "course": x[2], "dist": x[3]})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sd, year, w, "card"])
	for cls in [Cls.OPEN, Cls.TWO, Cls.ONE, Cls.MAIDEN]:
		var a := rng.randi() % 4
		for k in (1 if cls >= Cls.TWO else 2):
			var c := (a + k * (1 + rng.randi() % 3)) % 4
			var ds: Array = Course.LIST[c].dists.filter(func(d): return d <= 2500)
			o.append({"name": "%s%s" % [Course.LIST[c].name, NAMES[cls]], "cls": cls, "course": c, "dist": ds[rng.randi() % ds.size()]})
	for k in o.size():
		o[k].week = w
		o[k].id = hash([sd, year, w, k, "race"])
	return o

## 可以報名回傳空字串，否則回傳原因
static func refuse(h: Horse, r: Dictionary) -> String:
	var n := h.wins()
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
		pool.append_array([W.WIND, W.SNOW, W.SNOW] if course == 2 else [W.CLOUDY, W.WIND, W.SNOW])
	elif w >= 21 and w <= 26:
		pool.append_array([W.RAIN, W.RAIN, W.HEAVY_RAIN, W.HEAVY_RAIN])
	elif w >= 31 and w <= 38:
		pool.append_array([W.HEAVY_RAIN, W.WIND])
	if course == 1:
		pool.append_array([W.FOG, W.WIND])
	return pool[rng.randi() % pool.size()]
