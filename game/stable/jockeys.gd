class_name Jockeys
## 可以委託的騎師。能力同 RaceEntry 的 j_judge、j_pace、j_nerve、j_push。

## 名字: [判斷, 配速, 膽量, 推騎, 費用（萬）, 需要的總獎金（萬）, 介紹]
const LIST := {
	"小野遙": [44, 46, 62, 48, 5, 0, "新人，便宜又敢拚"],
	"石田勝": [68, 76, 42, 50, 15, 0, "老將，配速穩，不冒險"],
	"大岩剛": [48, 52, 84, 84, 30, 0, "力氣大，擅長推騎，判斷普通"],
	"風間隼": [60, 88, 66, 60, 40, 500, "控制節奏的高手，適合逃和先"],
	"黑川悠": [84, 58, 64, 76, 50, 500, "出手時機精準，適合差和追"],
	"天城蓮": [88, 86, 80, 88, 120, 2500, "頂尖騎師，只騎有成績的馬"]}

static func usable(id: String, h: Horse) -> bool:
	return h.earned >= LIST[id][5]

static func ride(e: RaceEntry, id: String, h: Horse) -> void:
	var q: Array = LIST[id]
	var bond := minf(h.rides.get(id, 0), 5.0) * 1.5      # 合作越久越了解這匹馬
	e.j_judge = q[0] + bond
	e.j_pace = q[1] + bond
	e.j_nerve = q[2]
	e.j_push = q[3]
