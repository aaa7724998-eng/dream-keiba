class_name Training
extends RefCounted
## 每週訓練。效果隨離上限的距離、體力、心情、年齡改變；疲勞累積會提高受傷風險。
## 三個數字的分工：體力越少進步越慢也越容易受傷；心情影響進步；狀態靠操練變銳利，賽前要收操讓體力回來。

## [名稱, 說明, {能力: 比重}, 疲勞]
const KINDS := {
	"speed": ["速度", "短距離全力跑", {"speed": 1.0, "accel": 0.5}, 14.0],
	"stamina": ["耐力", "長距離慢跑", {"stamina": 1.0, "spirit": 0.3}, 13.0],
	"hill": ["坡道", "爬坡練後腿", {"power": 1.0, "accel": 0.6}, 15.0],
	"corner": ["過彎", "彎道與換腳", {"agility": 1.0, "obedience": 0.3}, 10.0],
	"gate": ["閘門", "練習出閘", {"gate": 1.1, "obedience": 0.4}, 8.0],
	"pair": ["並走", "和別的馬並排跑", {"spirit": 0.8, "obedience": 0.6, "speed": 0.3}, 12.0],
	"rest": ["休息", "放牧，恢復體力和心情", {}, 0.0]}
## [名稱, 效果倍率, 疲勞倍率, 心情, 體重, 銳利]
const LEVELS := [["輕", 0.5, 0.4, 2.0, 0.0, 8.0], ["中", 0.95, 1.0, -2.0, -1.0, 13.0], ["強", 1.7, 1.9, -6.0, -2.5, 27.0]]
const REST := 35.0           ## 休息一週恢復的體力
const DAILY := 14.0          ## 訓練週自然恢復的體力
const DULL := 5.0            ## 每週自然變鈍
const RATE := 0.081
const AGE := {2: 0.8, 3: 1.0, 4: 0.95, 5: 0.7, 6: 0.3, 7: 0.1}
## 訓練時較容易看出的特性
const SHOWS := {"speed": ["burst", "puller"], "stamina": ["grinder", "loafer"], "hill": ["dirt_tank", "mudder"], "corner": ["corner", "threader"],
	"gate": ["rocket", "slow_start", "runaway"], "pair": ["fighter", "timid", "loafer"]}

## safe：獸醫室降低受傷機會的倍率
static func risk(h: Horse, kind: String, level: int, safe := 1.0) -> float:
	if kind == "rest":
		return 0.0
	var f: float = h.fatigue + KINDS[kind][3] * LEVELS[level][2]
	return (0.002 + pow(maxf(0.0, f - 50.0), 2.0) * 0.00007) * [0.5, 1.0, 1.6][level] * safe

static func risk_name(x: float) -> String:
	return "幾乎沒有" if x < 0.01 else ("低" if x < 0.04 else ("中" if x < 0.10 else "高"))

## 練完之後的變化，介面會先顯示出來
static func change(h: Horse, kind: String, level: int) -> Dictionary:
	if kind == "rest":
		return {"power": minf(h.fatigue, REST), "mood": minf(100.0 - h.mood, 10.0), "sharp": -minf(h.sharp, 12.0)}
	var lv: Array = LEVELS[level]
	var same := h.same + 1 if h.last_kind == kind else 1
	return {"power": h.fatigue - clampf(h.fatigue + KINDS[kind][3] * lv[2] - DAILY, 0.0, 100.0),
		"mood": clampf(h.mood + lv[3] - (4.0 if same >= 3 else 0.0), 0.0, 100.0) - h.mood, "sharp": clampf(h.sharp + lv[5] - DULL, 0.0, 100.0) - h.sharp}

## 體力與心情對進步的影響
static func zest(h: Horse) -> float:
	return lerpf(1.2, 0.45, clampf((h.fatigue - 15.0) / 60.0, 0.0, 1.0)) * lerpf(0.65, 1.25, h.mood / 100.0)

## 回傳 {title, gains: {能力: 增加量}, notes: [文字]}
static func apply(h: Horse, kind: String, level: int, rng: RandomNumberGenerator, boost := 1.0, safe := 1.0) -> Dictionary:
	var o := {"title": "", "gains": {}, "notes": []}
	var d := change(h, kind, level)
	h.same = h.same + 1 if h.last_kind == kind else 1
	h.last_kind = kind
	h.idle += 1
	if kind == "rest":
		o.title = "放牧休息"
		h.fatigue -= d.power
		h.mood += d.mood
		h.sharp += d.sharp
		h.fat += 3.5
		if h.fat > 8.0:
			o.notes.append("休息太久，體重增加了。")
		return o
	var k: Array = KINDS[kind]
	var lv: Array = LEVELS[level]
	o.title = "%s訓練（%s）" % [k[0], lv[0]]
	var great := rng.randf() < 0.05 + h.mood * 0.001
	var mult: float = lv[1] * zest(h) * AGE.get(h.age, 0.1) * (1.6 if great else 1.0) * boost
	if h.fatigue > 60.0:
		o.notes.append("太累了，效果打折。")
	if great:
		o.notes.append("動作特別好，效果大增！")
	for a in k[2]:
		var g: float = maxf(0.0, h.cap[a] - h.now[a]) * RATE * k[2][a] * mult * rng.randf_range(0.8, 1.2)
		h.now[a] += g
		o.gains[a] = g
	var p := risk(h, kind, level, safe)
	h.fatigue -= d.power
	h.mood += d.mood
	h.sharp += d.sharp
	if h.same >= 3:
		o.notes.append("連續三週以上做同樣的訓練，牠有點膩了。")
	h.fat = h.fat * 0.9 + lv[4]
	if rng.randf() < p:
		o.notes.append(injure(h, rng, 1.0))
	for t in SHOWS[kind]:
		if h.traits.has(t) and not h.known.has(t) and rng.randf() < 0.13:
			h.known.append(t)
			o.notes.append("發現特性「%s」：%s。" % [Traits.label(t), Traits.INFO[t][1]])
	return o

## 助手的安排：累了就休息，否則練最弱的一項
static func choose(h: Horse) -> String:
	if h.fatigue > 46.0 or h.mood < 40.0:
		return "rest"
	var best := "speed"
	var low := 999.0
	var ease := {"speed": -6.0, "stamina": -6.0, "power": 2.0, "agility": 4.0, "gate": 6.0, "spirit": 6.0}
	for k in KINDS:
		if k == "rest" or (k == h.last_kind and h.same >= 2):
			continue
		var a: String = KINDS[k][2].keys()[0]
		if h.cap[a] - h.now[a] < 3.0:
			continue
		if h.now[a] + ease[a] < low:
			low = h.now[a] + ease[a]
			best = k
	return best

## heavy：嚴重程度。訓練 1，比賽跌倒 3
static func injure(h: Horse, rng: RandomNumberGenerator, heavy: float) -> String:
	var r := rng.randf() / heavy
	h.mood = maxf(0.0, h.mood - 15.0)
	if r < 0.012:
		h.hurt_name = "重度肌腱傷"
		retire(h, "因傷引退")
		return "傷勢很重，已經不能再比賽。牠將引退，回牧場生活。"
	if r < 0.16:
		h.hurt_name = "肌腱炎"
		h.hurt = rng.randi_range(8, 14)
	else:
		h.hurt_name = ["肌肉拉傷", "蹄部挫傷", "關節發炎"][rng.randi() % 3]
		h.hurt = rng.randi_range(2, 5)
	return "受傷了：%s，需要休養 %d 週。" % [h.hurt_name, h.hurt]

static func retire(h: Horse, why: String) -> void:
	h.retired = true
	h.why_retired = why
	h.hurt = 0

## 比賽後的心情：[變化, 原因]。前三名一定開心；沒進前三名，只要盡力或跑贏人氣也會加。left：剩下的體力，0 到 1
static func cheer(place: int, pop: int, left: float) -> Array:
	if place == 0:
		return [-8.0, "沒能跑完，有點沮喪"]
	if place <= 3:
		return [[16.0, 11.0, 8.0][place - 1], ["贏了，非常得意", "跑進第二名，很開心", "跑進第三名，很開心"][place - 1]]
	var beat := place < pop
	var all_out := left < 0.1
	if beat and all_out:
		return [6.0, "名次比人氣好，也盡力了"]
	if beat:
		return [4.0, "名次比人氣好"]
	if all_out:
		return [3.0, "沒進前三名，但牠盡力了"]
	return [-3.0, "還有力氣沒使出來，跑得不痛快"]

## 休養中的一週
static func heal(h: Horse) -> Dictionary:
	h.hurt -= 1
	h.idle += 1
	h.fatigue = maxf(0.0, h.fatigue - 25.0)
	h.sharp = maxf(15.0, h.sharp - 7.0)
	h.mood = move_toward(h.mood, 55.0, 4.0)
	h.fat = minf(14.0, h.fat + 1.0)
	return {"title": "休養中", "gains": {}, "notes": ["%s痊癒了，可以重新訓練。" % h.hurt_name if h.hurt == 0 else "還需要休養 %d 週。" % h.hurt]}
