class_name FormGuide
## 賽前看得到的資料：跑法、特性，以及特性對這場有利還是不利。
## 數字是「實際勝率除以賠率預期勝率」取自然對數，由 6396 場模擬統計而來；改動 RaceSim 的特性規則後要重新統計。

const STYLES := ["逃　領先型", "先　跟前型", "差　中段型", "追　後方型"]
const STYLE_COLOR := [Color("ff8a4c"), Color("ffc23d"), Color("63d99a"), Color("58b2ff")]
const CLEAR := 0.18      ## 效果超過這個大小才標示有利或不利

## [效果, 原因]
static func edge(x: RaceSetup, e: RaceEntry, t: String) -> Array:
	var d := x.distance
	var dirt: bool = x.course.surface == Course.Surface.DIRT
	match t:
		"runaway":
			if e.style != RaceEntry.Style.ESCAPE:
				return [0.0, "不是逃馬，用不上"]
			return [0.7, "容易一路領先到底"] if lanes(x)[0].size() < 3 else [0.0, "太多馬搶著領先，效果有限"]
		"burst":
			return [0.38 if d <= 1400.0 else 0.25, "直線有一擊"]
		"grinder":
			return [-0.43, "距離太短，來不及發揮"] if d <= 1400.0 else ([0.23, "長途比耐力，正適合牠"] if d > 2200.0 else [-0.05, ""])
		"fighter":
			return [0.22, "最後並排時不容易輸"]
		"timid":
			return [-0.32, "容易被馬群夾住"]
		"loafer":
			return [-0.25, "領先時會鬆懈"]
		"slow_start":
			return [-0.4, "可能出閘就落後"]
		"mudder":
			return [0.42 if not dirt else 0.1, "今天場地濕"] if x.wetness >= 0.35 else [0.0, "場地不夠濕，用不上"]
		"dirt_tank":
			return [0.74, "今天跑泥地"] if dirt else [-0.34, "今天跑草地"]
		"corner":
			return [0.24, "距離長，彎道多"] if d > 1800.0 else [0.09, ""]
		"rocket":
			return [0.45, "短途起跑最重要"] if d <= 1400.0 else ([0.31, "一哩賽起跑好很有利"] if d <= 1800.0 else ([0.16, ""] if d <= 2200.0 else [0.0, "長途用處不大"]))
		"star":
			return [0.5, "大場面，牠最來勁"] if x.crowd >= 0.8 else ([0.2, "觀眾不少"] if x.crowd >= 0.6 else ([-0.1, ""] if x.crowd >= 0.4 else [-0.6, "觀眾太少，提不起勁"]))
		"nervous":
			return [-0.7, "觀眾很多，會緊張"] if x.crowd >= 0.6 else ([-0.15, ""] if x.crowd >= 0.4 else [0.0, "觀眾不多，沒有影響"])
		"threader":
			return [0.15 if d > 1800.0 else 0.0, ""]
	return [0.0, ""]

## [1 有利、0 普通、-1 不利, 原因]
static func fit(x: RaceSetup, e: RaceEntry, t: String) -> Array:
	var q := edge(x, e, t)
	return [1 if q[0] >= CLEAR else (-1 if q[0] <= -CLEAR else 0), q[1]]

static func total(x: RaceSetup, e: RaceEntry) -> float:
	var o := 0.0
	for t in e.traits:
		o += edge(x, e, t)[0]
	return o

## 每種跑法有哪些馬
static func lanes(x: RaceSetup) -> Array:
	var o := [[], [], [], []]
	for i in x.entries.size():
		o[x.entries[i].style].append(i)
	return o

static func pace(x: RaceSetup) -> String:
	var n: int = lanes(x)[0].size()
	match n:
		0: return "沒有馬喜歡領先，「差」比平常有機會。"
		1: return "只有一匹喜歡領先，沒人跟牠搶，對牠有利。"
		2: return "兩匹喜歡領先，步調普通，各種跑法機會差不多。"
	return "有 %d 匹想搶領先，會互相消耗，「追」比平常有機會。" % n
