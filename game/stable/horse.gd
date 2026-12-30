class_name Horse
extends RefCounted
## 玩家的馬：能力、上限、特性、身體狀況與戰績。

const ABILITIES := ["speed", "accel", "stamina", "power", "agility", "spirit", "obedience", "gate"]
const LABELS := {"speed": "極速", "accel": "加速", "stamina": "耐力", "power": "力量", "agility": "靈活", "spirit": "鬥志", "obedience": "服從", "gate": "起跑"}
const RETIRE_AGE := 8      ## 滿這個歲數就必須引退

var name := ""
var say := []              ## 自訂的讀音 [假名, 重音]，空的表示照查到的唸
var look := 1              ## 毛色與彩衣的種子，能力改變時外觀不變
var coat := ""             ## 指定毛色，空的由 look 決定
var female := false
var age := 3
var now := {}
var cap := {}
var style := RaceEntry.Style.STALK
var stride := 0.0
var head := 0.0
var knee := 0.5
var lead_pref := 1
var traits: Array[String] = []
var known: Array[String] = []       ## 已發現的特性
var fatigue := 0.0         ## 0 到 100
var mood := 65.0           ## 0 到 100
var sharp := 55.0          ## 仕上：0 鈍、100 銳利。操練會提高，休息與時間會降低
var fat := 0.0             ## 比理想體重多幾公斤
var weight := 480          ## 理想體重
var hurt := 0              ## 還要休養幾週
var hurt_name := ""
var retired := false
var why_retired := ""
var last_kind := ""        ## 上次的訓練
var same := 0              ## 連續做同一種訓練幾週
var idle := 0              ## 幾週沒出賽
var earned := 0            ## 總獎金（萬）
var rides := {}            ## 騎師名 -> 合作次數
var done := false          ## 本週已行動
var auto := false          ## 交給助手安排訓練
var sire := ""             ## 父
var dam := ""              ## 母
var tree: Array = []       ## 祖父母 [父父, 父母, 母父, 母母]
var at_stud := false       ## 開放別的牧場來配種
var mated := 0             ## 最近一次配種的年份
var mentors := {}          ## 同場過的傳說名馬 -> 次數
var record: Array = []     ## [{year, week, name, cls, place, n, course, dist, time, pop, prize, jockey}]

const SAVED := ["name", "say", "look", "coat", "female", "age", "now", "cap", "style", "stride", "head", "knee", "lead_pref", "fatigue", "mood", "sharp", "fat", "weight",
	"hurt", "hurt_name", "retired", "why_retired", "last_kind", "same", "idle", "earned", "rides", "record", "done", "auto", "sire", "dam", "mated", "mentors", "tree", "at_stud"]

static func create(rng: RandomNumberGenerator, level: float, room: float) -> Horse:
	var e := RaceEntry.random(rng, level)
	var h := Horse.new()
	for k in ["style", "stride", "head", "knee", "lead_pref"]:
		h.set(k, e.get(k))
	h.traits = e.traits.duplicate()
	h.look = rng.randi_range(1, 1 << 30)
	h.female = rng.randf() < 0.45
	h.weight = rng.randi_range(446, 512)
	for k in ABILITIES:
		h.now[k] = lerpf(e.get(k), level, 0.35)
		h.cap[k] = clampf(h.now[k] + maxf(6.0, rng.randfn(room, 7.0)), 30.0, 97.0)
	return h

## 由父母產生後代：上限取自雙親並加上變化，特性與外觀有機會遺傳
static func foal(rng: RandomNumberGenerator, dad: Horse, mum: Horse, bonus: float) -> Horse:
	var h := Horse.create(rng, 37.0 + bonus, 25.0)
	var bloom := 6.0 if rng.randf() < 0.15 else 0.0      # 偶爾青出於藍
	for k in ABILITIES:
		var x: float = lerpf(dad.cap[k], mum.cap[k], rng.randf())
		h.cap[k] = clampf(lerpf(x, 66.0, 0.18) + rng.randfn(bloom, 5.0), 40.0, 97.0)
		h.now[k] = minf(h.now[k], h.cap[k] - 4.0)
	h.traits.clear()
	for t in dad.traits + mum.traits:
		if h.traits.size() < 3 and rng.randf() < 0.45 and not Traits.clashes(h.traits, t):
			h.traits.append(t)
	if h.traits.is_empty() or rng.randf() < 0.2:
		var t: String = Traits.common()[rng.randi() % Traits.common().size()]
		if not Traits.clashes(h.traits, t):
			h.traits.append(t)
	var like := dad if rng.randf() < 0.5 else mum
	if rng.randf() < 0.6:
		h.style = like.style
	h.stride = clampf((dad.stride + mum.stride) * 0.5 + rng.randfn(0.0, 0.3), -1.0, 1.0)
	if rng.randf() < 0.3:
		h.look = like.look
		h.coat = like.coat
	h.age = 2
	h.sire = dad.name
	h.dam = mum.name
	h.tree = [dad.sire, dad.dam, mum.sire, mum.dam]
	if StudBook.crossed(dad, mum) != "":
		StudBook.cross(h)
	return h

func to_dict() -> Dictionary:
	var d := {"traits": Array(traits), "known": Array(known)}
	for k in SAVED:
		d[k] = get(k)
	return d

static func from_dict(d: Dictionary) -> Horse:
	var h := Horse.new()
	for k in SAVED:
		if d.has(k):
			h.set(k, d[k])
	h.traits.assign(d.traits)
	h.known.assign(d.known)
	h.keep_say(h.say)
	return h

## 記住怎麼唸，播報員就照這樣喊
func keep_say(x: Array) -> void:
	say = x
	if say.size() == 2:
		NameCall.spoken[name] = say
	else:
		NameCall.spoken.erase(name)

func entry() -> RaceEntry:
	var e := RaceEntry.new()
	for k in ["name", "look", "coat", "style", "stride", "head", "knee", "lead_pref"]:
		e.set(k, get(k))
	for k in ABILITIES:
		e.set(k, now[k])
	e.traits = traits.duplicate()
	e.condition = form()
	return e

## 當日狀態 -1 到 1，不含比賽當天的運氣
func form() -> float:
	var x := (sharp - 50.0) / 55.0 + (mood - 60.0) / 120.0 - maxf(0.0, fatigue - 30.0) / 45.0 - maxf(0.0, absf(fat) - 7.0) / 25.0
	if idle > 10:      # 太久沒出賽，比賽感覺生疏
		x -= 0.15
	return clampf(x, -1.0, 1.0)

## 目前最拖累狀態的原因
func form_why() -> String:
	var o := [[(65.0 - sharp) / 55.0, "動作鈍"], [(50.0 - mood) / 120.0, "心情差"], [(fatigue - 32.0) / 45.0, "太累"], [(absf(fat) - 8.0) / 25.0, "太重" if fat > 0.0 else "太輕"]]
	o.sort_custom(func(a, b): return a[0] > b[0])
	return o[0][1] if o[0][0] > 0.05 else "調整到位"

func form_name() -> String:
	var x := form()
	return "絕佳" if x > 0.45 else ("良好" if x > 0.15 else ("普通" if x > -0.15 else ("不佳" if x > -0.5 else "很差")))

func overall() -> float:
	return entry().overall()

func wins(min_cls := 0) -> int:
	return record.filter(func(r): return r.place == 1 and r.cls >= min_cls).size()

func age_name() -> String:
	return "%d 歲%s" % [age, "牝馬" if female else "牡馬"]

func describe() -> String:
	return "%s　%s" % [age_name(), ["逃（喜歡領先）", "先（跟在前面）", "差（中段等待）", "追（最後才追）"][style]]

func value() -> int:      ## 賣出或引退時的收入（萬）
	var x := pow(maxf(0.0, overall() - 30.0) / 10.0, 2.2) * 45.0 * clampf((9.0 - age) / 6.0, 0.15, 1.0) + earned * 0.06
	return int(snappedf(maxf(60.0, x * (0.5 if hurt > 0 or retired else 1.0)), 10.0))

static func letter(x: float) -> String:
	for q in [[85, "S"], [75, "A"], [65, "B"], [55, "C"], [45, "D"], [35, "E"]]:
		if x >= q[0]:
			return q[1]
	return "F"
