class_name Auction
extends RefCounted
## 拍賣會。時間與形式參考日本：春天是 2 歲馬的訓練拍賣，夏天是 1 歲馬的拍賣。
## 每匹馬由鑑定人喊價，買家輪流加價，沒人再加就落槌；沒到賣方底價則由賣方買回（主取り）。
## 上場的馬與底價由種子決定，重開也一樣；已經拍過的不能重來。

## 週：[名稱, 年齡, 說明, 上限平均, 上限起伏]
const SALES := {
	15: ["ブリーズアップセール", 2, "2 歲馬當場試跑給買家看，買下就能帶回馬房訓練。", 66.0, 6.0],
	19: ["トレーニングセール", 2, "2 歲馬當場試跑給買家看，買下就能帶回馬房訓練。", 68.0, 6.0],
	26: ["セレクトセール", 1, "良血 1 歲馬齊聚，價格也最高。明年 1 月滿 2 歲時入廄。", 78.0, 5.0],
	31: ["サマーセール", 1, "1 歲馬數量最多、價格親民，可能挖到寶。明年 1 月滿 2 歲時入廄。", 68.0, 8.0]}
const LOTS := 8
const CHECK_FEE := 20        ## 請獸醫看檢查資料（萬）
const RIVALS := ["青葉牧場", "白樺ホースクラブ", "皇家レーシング", "北斗オーナーズ", "港町商事", "大和田氏", "星野氏", "黑澤氏"]
## 傳說名馬裡可以當父親的（牡馬）。能力擅長與特性會遺傳
static func sires() -> Array:
	return range(Legends.LIST.size()).filter(func(i): return not Legends.LIST[i][2])

static func open(s: Stable) -> Array:
	return SALES.get(s.week, [])

## 距離下一場拍賣幾週，與它的名稱
static func next(s: Stable) -> Array:
	for k in 49:
		var w := (s.week - 1 + k) % RaceCalendar.WEEKS + 1
		if SALES.has(w):
			return [k, SALES[w][0]]
	return [0, ""]

## 上場的馬 [{horse, sire, worth, reserve, start, time}]。只看種子，所以可以隨時重算
static func lots(s: Stable) -> Array:
	var sale := open(s)
	var o := []
	if sale.is_empty():
		return o
	var pool := sires()
	var mine := StudBook.crops(s)
	for k in LOTS:
		var g := RandomNumberGenerator.new()
		g.seed = hash([s.sd, s.year, s.week, k, "lot"])
		var cap := clampf(g.randfn(sale[3], sale[4]), 56.0, 90.0)
		var now := g.randf_range(35.0, 41.0) + (cap - 66.0) * 0.12
		var h := Horse.create(g, now, cap - now)
		var i: int = pool[g.randi() % pool.size()]
		var x: Array = Legends.LIST[i]
		var dad := {"name": x[0], "good": x[9], "traits": x[10], "style": x[4], "coat": x[3], "fame": x[8]}
		if not mine.is_empty() and g.randf() < 0.3:      # 自家種馬的孩子也會上拍賣
			var n: String = mine[g.randi() % mine.size()].name
			var dna: Dictionary = s.book[n].dna
			var good := Horse.ABILITIES.duplicate()
			good.sort_custom(func(p, q): return dna.cap[p] > dna.cap[q])
			dad = {"name": n, "good": good.slice(0, 3), "traits": dna.traits, "style": dna.style, "coat": dna.coat, "fame": StudBook.blood(dna.cap)}
		for a in dad.good:
			h.cap[a] = minf(97.0, h.cap[a] + 3.0)
		if g.randf() < 0.35 and not dad.traits.is_empty():
			var t: String = dad.traits[g.randi() % dad.traits.size()]
			if not Traits.clashes(h.traits, t):
				h.traits.append(t)
		if g.randf() < 0.5:
			h.style = dad.style
		if g.randf() < 0.3:
			h.coat = dad.coat
		h.age = 2
		h.sire = dad.name
		h.dam = "%sの牝" % ["サクラ", "ミヤビ", "ハナ", "ルビー", "ツキ", "アオイ", "シズク", "ノゾミ"][g.randi() % 8]
		# 買家的行情：看得到血統與體格，看不準真正的潛力
		var seen: float = potential(h) + g.randfn(0.0, 3.5) + (dad.fame - 80.0) * 0.35
		var worth := _round(price_of(seen) * (0.85 if sale[1] == 1 else 1.0))
		o.append({"horse": h, "worth": worth, "reserve": _round(worth * g.randf_range(0.5, 0.85)), "start": _round(maxf(50.0, worth * 0.4)),
			"time": 23.6 - (h.now.speed + h.now.accel - 76.0) * 0.045 + g.randfn(0.0, 0.12)})
	return o

## 平均上限
static func potential(h: Horse) -> float:
	var e := RaceEntry.new()
	for k in Horse.ABILITIES:
		e.set(k, h.cap[k])
	return e.overall()

static func price_of(cap: float) -> float:
	return 200.0 * exp((cap - 64.0) * 0.125)

static func _round(x: float) -> int:
	return int(snappedf(x, 10.0 if x < 1000.0 else (50.0 if x < 3000.0 else 100.0)))

## 每次加價的單位
static func step(price: int) -> int:
	return 10 if price < 300 else (20 if price < 600 else (50 if price < 1500 else (100 if price < 4000 else 200)))

## 看得到的評語。查過檢查資料後更準
static func comment(lot: Dictionary, checked: bool) -> Array:
	var h: Horse = lot.horse
	var o := []
	var top := Horse.ABILITIES.duplicate()
	top.sort_custom(func(a, b): return h.cap[a] > h.cap[b])
	o.append("體重 %d kg，%s" % [h.weight, "步幅大" if h.stride > 0.35 else ("步頻快" if h.stride < -0.35 else "步伐均衡")])
	o.append("牧場的人說：%s很突出。" % Horse.LABELS[top[0]])
	if checked:
		o.append("獸醫評估：潛力 %s，%s也不錯，%s偏弱。" % [Horse.letter(potential(h)), Horse.LABELS[top[1]], Horse.LABELS[top[-1]]])
		o.append("看得出的特性：%s" % (Traits.label(h.traits[-1]) if not h.traits.is_empty() else "沒有"))
	return o

# ---------- 競標 ----------
var lot: Dictionary
var price := 0
var who := -2                ## 目前最高出價的人：-1 自己，0 以上為 RIVALS，-2 還沒有人
var quiet := 0               ## 已經喊了幾次「還有嗎」
var over := false
var limits := {}             ## 買家 -> 心中的上限
var log_: Array = []         ## [誰, 金額]，新的在前
var rng := RandomNumberGenerator.new()

func _init(s: Stable, k: int) -> void:
	lot = lots(s)[k]
	rng.seed = hash([s.sd, s.year, s.week, k, "bid"])
	var names := range(RIVALS.size())
	for q in rng.randi_range(2, 5):
		var i: int = names.pop_at(rng.randi() % names.size())
		limits[i] = lot.worth * exp(rng.randfn(-0.05, 0.24))
	price = lot.start

func ask() -> int:
	return price if who == -2 else price + step(price)

## 自己出價。big 為大幅加價，可能嚇退猶豫的買家
func bid(big := false) -> void:
	var was := price
	price = ask() + (step(price) * 4 if big else 0)
	who = -1
	quiet = 0
	log_.push_front([-1, price])
	if big:
		for i in limits:
			if limits[i] < price * 1.3 and rng.randf() < 0.4:
				limits[i] = minf(limits[i], was)

## 過一小段時間：有買家願意就加價，否則鑑定人倒數，第三次落槌
func tick() -> void:
	if over:
		return
	var up := ask()
	var able := limits.keys().filter(func(i): return i != who and limits[i] >= up)
	# 越接近上限越猶豫
	able = able.filter(func(i): return rng.randf() < clampf((limits[i] / up - 1.0) * 4.0 + 0.35, 0.0, 0.9))
	if not able.is_empty():
		who = able[rng.randi() % able.size()]
		price = up
		quiet = 0
		log_.push_front([who, price])
		return
	quiet += 1
	if quiet >= 3:
		over = true

func sold() -> bool:
	return over and who != -2 and price >= lot.reserve

func call_out() -> String:
	if over:
		if sold():
			return "落槌！%s 萬，由%s買下！" % [price, "你" if who == -1 else RIVALS[who]]
		return "沒有達到賣方的底價，由賣方買回。"
	if who == -2:
		return "%s 萬起標，有人要嗎？" % price if quiet == 0 else "%s 萬，沒有人嗎？" % price
	return ["%s 萬！還有更高的嗎？", "%s 萬……還有嗎？", "%s 萬，最後一次！"][mini(quiet, 2)] % price

## 結束後記錄並交馬。買下回傳 true
static func settle(s: Stable, k: int, a: Auction) -> bool:
	s.sale_done(k)
	if not a.sold() or a.who != -1:
		return false
	s.welcome(a.lot.horse, a.price, open(s)[1] == 1)
	return true
