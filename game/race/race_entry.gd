class_name RaceEntry
extends RefCounted
## 一匹出賽馬在這場比賽的完整設定。能力值 0 到 100，平均約 50。

enum Style { ESCAPE, STALK, MID, CLOSER }          ## 逃 先 差 追
enum Position { DEFAULT, FRONT, STALK, MID, BACK } ## 戰術：位置
enum Route { FREE, RAIL, OUTSIDE }                 ## 戰術：路線
enum Timing { EARLY, NORMAL, LATE }                ## 戰術：出手時機
const RUNAWAY := 0.07      ## 逃馬之中會大逃的比例
const STYLE_NAMES := ["逃", "先", "差", "追"]

var name := ""
var look := 0          ## 外觀種子；0 代表由名字與能力決定
var coat := ""         ## 指定毛色（RaceHorse.COATS 的名稱），空的由外觀種子決定
var style := Style.STALK
var speed := 50.0      ## 極速
var accel := 50.0      ## 加速
var stamina := 50.0    ## 耐力
var power := 50.0      ## 力量
var agility := 50.0    ## 靈活
var spirit := 50.0     ## 鬥志
var obedience := 50.0  ## 服從
var gate := 50.0       ## 起跑
var stride := 0.0      ## 跑姿：-1 快步頻，0 標準，1 大跨步
var head := 0.0        ## 頭頸高度：-1 低頭前伸，1 高頭
var knee := 0.5        ## 抬膝：0 貼地滑行，1 高抬腿
var lead_pref := 1     ## 慣用領先腳：1 左，-1 右
var condition := 0.0   ## 當日狀態：-1 到 1
var traits: Array[String] = []

var j_judge := 50.0    ## 騎師：判斷
var j_pace := 50.0     ## 騎師：配速
var j_nerve := 50.0    ## 騎師：膽量
var j_push := 50.0     ## 騎師：推騎

var position := Position.DEFAULT
var route := Route.FREE
var timing := Timing.NORMAL
var avoid_duel := false  ## 應變：有其他馬搶頭時退到第二排

## 實際採用的位置，戰術優先於馬的本性
func run_style() -> int:
	return style if position == Position.DEFAULT else position - 1

func has(t: String) -> bool:
	return traits.has(t)

func overall() -> float:
	return speed * 0.3 + stamina * 0.3 + accel * 0.15 + power * 0.08 + agility * 0.07 + spirit * 0.05 + gate * 0.05

static func random(rng: RandomNumberGenerator, level := 50.0) -> RaceEntry:
	var e := RaceEntry.new()
	for k in ["speed", "accel", "stamina", "power", "agility", "spirit", "obedience", "gate"]:
		e.set(k, clampf(rng.randfn(level, 9.0), 5.0, 98.0))
	for k in ["j_judge", "j_pace", "j_nerve", "j_push"]:
		e.set(k, clampf(rng.randfn(50.0, 15.0), 5.0, 98.0))
	e.stride = clampf(rng.randfn(0.0, 0.5), -1.0, 1.0)
	# 外形用獨立亂數，不影響比賽結果的亂數順序
	var look := RandomNumberGenerator.new()
	look.seed = hash([e.speed, e.stamina, e.stride])
	e.head = clampf(look.randfn(0.0, 0.5), -1.0, 1.0)
	e.knee = clampf(look.randfn(0.5 - e.stride * 0.15, 0.25), 0.0, 1.0)
	e.lead_pref = 1 if look.randf() < 0.6 else -1
	e.condition = clampf(rng.randfn(0.0, 0.45), -1.0, 1.0)
	var w := rng.randf()
	e.style = Style.ESCAPE if w < 0.13 else (Style.STALK if w < 0.43 else (Style.MID if w < 0.78 else Style.CLOSER))
	if e.style == Style.ESCAPE:   # 逃馬多半起跑較好
		e.gate = minf(98.0, e.gate + 8.0)
	var pool: Array = Traits.common()
	for _i in rng.randi_range(1, 3):
		var t: String = pool[rng.randi() % pool.size()]
		if not Traits.clashes(e.traits, t):
			e.traits.append(t)
	# 用外形的亂數決定，其他馬的能力不受影響
	if e.style == Style.ESCAPE and look.randf() < RUNAWAY and not Traits.clashes(e.traits, "runaway"):
		e.traits.append("runaway")
	return e
