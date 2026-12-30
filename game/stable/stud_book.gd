class_name StudBook
## 種牡馬事業：現役表現特別好的馬也能留後代，別的牧場付錢來配種，孩子的成績會反映在身價上。
## s.book：馬名 -> {dna, crop, runners, wins, big, g1, best, income, mares}
##   dna 是遺傳用的資料，馬離開牧場後孩子仍會繼續出現；crop 是每年別的牧場配了幾匹。

const SEASON := [5, 20]      ## 配種季節（2 月到 5 月）
const BUSY := 8              ## 現役種馬一年最多接幾匹外面的牝馬
const FULL := 24             ## 引退種馬一年最多幾匹
const OLD := 20              ## 過了這個年齡就不再配種
const SURROGATE := 500       ## 現役牝馬請代理孕母，多付的費用（萬）
const HEIRS := 4             ## 一年最多幾匹後代成為常見的對手

## 現役馬要多優秀才能留後代：贏過 G1，或贏過 3 場重賞
static func worthy(h: Horse) -> bool:
	return h.wins(RaceCalendar.Cls.G1) >= 1 or h.wins(RaceCalendar.Cls.GRADED) >= 3

static func active(s: Stable, h: Horse) -> bool:
	return s.horses.has(h)

## 自己可以配種的馬：引退的都可以，現役的要夠優秀
static func mine(s: Stable, female: bool) -> Array:
	return (s.studs + s.horses.filter(func(h): return h.name != "" and not h.retired and worthy(h))).filter(func(h): return h.female == female)

## 現在不能配種的理由
static func refuse(s: Stable, h: Horse) -> String:
	if h.age > OLD:
		return "%s年紀大了，不再配種" % h.name
	if active(s, h) and h.hurt > 0:
		return "%s正在養傷" % h.name
	return ""

static func entry(s: Stable, h: Horse) -> Dictionary:
	if not s.book.has(h.name):
		s.book[h.name] = {"crop": {}, "runners": 0, "wins": 0, "big": 0, "g1": 0, "best": "", "best_cls": -1, "income": 0, "mares": 0}
	s.book[h.name].dna = {"cap": h.cap.duplicate(), "traits": Array(h.traits), "coat": h.coat, "look": h.look, "style": h.style, "female": h.female}
	return s.book[h.name]

## 別的牧場配一次要付多少（萬）。自己的戰績打底，孩子越爭氣越貴
static func fee(s: Stable, h: Horse) -> int:
	var g1 := h.wins(RaceCalendar.Cls.G1)
	var b: Dictionary = s.book.get(h.name, {})
	var x: float = 150.0 * g1 + 40.0 * (h.wins(RaceCalendar.Cls.GRADED) - g1) + 200.0 * b.get("g1", 0) + 60.0 * (b.get("big", 0) - b.get("g1", 0)) + 3.0 * b.get("wins", 0)
	return int(snappedf(minf(x, 4000.0), 10.0))

## 預期一年有幾匹牝馬來配種
static func demand(s: Stable, h: Horse) -> float:
	if h.female or fee(s, h) <= 0 or refuse(s, h) != "":
		return 0.0
	var b: Dictionary = s.book.get(h.name, {})
	var x: float = 5.0 + 2.0 * h.wins(RaceCalendar.Cls.G1) + 2.0 * b.get("g1", 0) + 0.5 * b.get("big", 0) - maxf(0.0, h.age - 14.0)
	return clampf(x, 0.0, BUSY if active(s, h) else FULL)

## 一週：收別的牧場的種付料。回傳要顯示的訊息
static func week(s: Stable) -> Array:
	var o := []
	for h: Horse in s.horses:
		if h.name != "" and not h.retired and worthy(h) and not s.book.has(h.name):
			entry(s, h)
			o.append("%s成績出色，現役就能%s了！到「馬房→牧場與配種」看看。" % [h.name, "留後代" if h.female else "當種馬"])
	if s.week < SEASON[0] or s.week > SEASON[1]:
		return o
	for h: Horse in mine(s, false):
		if not h.at_stud:
			continue
		var b := entry(s, h)
		var x := demand(s, h) / (SEASON[1] - SEASON[0] + 1)
		var n := int(x) + int(s.rng.randf() < fposmod(x, 1.0))
		if n == 0:
			continue
		var gain := n * fee(s, h)
		s.money += gain
		s.year_log.earned += gain
		b.income += gain
		b.mares += n
		b.crop[s.year] = b.crop.get(s.year, 0) + n
		if active(s, h):      # 現役馬會分心、消耗體力
			h.fatigue = minf(100.0, h.fatigue + 6.0 * n)
			h.sharp = maxf(0.0, h.sharp - 4.0 * n)
		o.append("%s接了 %d 匹牝馬，收入 %d 萬。" % [h.name, n, gain])
	return o

## 去年有配種、今年會有孩子出道的種馬 [{name, n}]
static func crops(s: Stable) -> Array:
	var o := []
	for n in s.book:
		var c: int = s.book[n].crop.get(s.year - 1, 0)
		if c > 0:
			o.append({"name": n, "n": c})
	return o

static func blood(cap: Dictionary) -> float:
	var x := 0.0
	for k in Horse.ABILITIES:
		x += cap[k] / Horse.ABILITIES.size()
	return x

## 換年時，讓種馬的孩子加入對手的行列。news 為今年新加入的對手
## 實力是跟更強的對手交換位置，不會讓整體變難
static func heirs(s: Stable, fresh: Array) -> Array:
	var o := []
	var from := crops(s)
	from.sort_custom(func(a, b): return a.n > b.n)
	var k := 0
	for c in from:
		var b: Dictionary = s.book[c.name]
		for z in clampi(roundi(c.n / 5.0), 1, 3):
			if k >= fresh.size() or k >= HEIRS:
				return o
			var q: Dictionary = fresh[k]
			k += 1
			q.sire = c.name
			b.runners += 1
			var better := s.rivals.filter(func(r): return r.level > q.level and not r.has("sire"))
			if not better.is_empty() and s.rng.randf() < clampf((blood(b.dna.cap) - 66.0) / 20.0, 0.1, 0.8):
				var r: Dictionary = better[s.rng.randi() % better.size()]
				var x: float = r.level
				r.level = q.level
				q.level = x
			o.append("%s的孩子%s在別的馬房出道。" % [c.name, q.name])
	return o

## 孩子的比賽結果。回傳值得報導的消息
static func result(s: Stable, parents: Array, kid: String, r: Dictionary, place: int) -> String:
	if place != 1:
		return ""
	var t := ""
	for n in parents:
		if not s.book.has(n):
			continue
		var b: Dictionary = s.book[n]
		b.wins += 1
		if r.cls >= RaceCalendar.Cls.GRADED:
			b.big += 1
			b.g1 += int(r.cls == RaceCalendar.Cls.G1)
			t = "%s的孩子%s贏得%s！" % [n, kid, r.name]
			if r.cls >= b.best_cls:
				b.best_cls = r.cls
				b.best = "%s（%s）" % [kid, r.name]
	return t

## 對手的父親是不是自己的馬
static func sire_of(s: Stable, n: String) -> String:
	for q in s.rivals:
		if q.name == n:
			return q.get("sire", "")
	return ""

# ---------- 血統 ----------
## 只認得有名有姓的祖先；「某牧場的種馬」「某某の牝」不算
static func _real(n: String) -> bool:
	return n != "" and not n.contains("牧場的") and not n.ends_with("の牝")

static func family(h: Horse) -> Dictionary:      ## 祖先 -> 第幾代
	var o := {h.name: 0}
	for k in 4:
		if k < h.tree.size() and _real(h.tree[k]):
			o[h.tree[k]] = 2
	for n in [h.sire, h.dam]:
		if _real(n):
			o[n] = 1
	return o

## 雙親共同的祖先與距離總和
static func shared(dad: Horse, mum: Horse) -> Array:
	var a := family(dad)
	var b := family(mum)
	var o := []
	for n in a:
		if b.has(n):
			o.append([n, a[n] + b[n]])
	o.sort_custom(func(x, y): return x[1] < y[1])
	return o

static func too_close(dad: Horse, mum: Horse) -> bool:
	var x := shared(dad, mum)
	return not x.is_empty() and x[0][1] <= 2

## 祖父母輩重複：長處更突出，短處也更明顯
static func crossed(dad: Horse, mum: Horse) -> String:
	var x := shared(dad, mum)
	return x[0][0] if not x.is_empty() and x[0][1] > 2 else ""

static func cross(h: Horse) -> void:
	var a := Horse.ABILITIES.duplicate()
	a.sort_custom(func(x, y): return h.cap[x] > h.cap[y])
	for k in 2:
		h.cap[a[k]] = minf(97.0, h.cap[a[k]] + 4.0)
		h.cap[a[-1 - k]] = maxf(35.0, h.cap[a[-1 - k]] - 4.0)

## 配種前的預估 [說明]
static func preview(s: Stable, dad: Horse, mum: Horse) -> Array:
	var mid := {}
	for k in Horse.ABILITIES:
		mid[k] = lerpf((dad.cap[k] + mum.cap[k]) / 2.0, 66.0, 0.18) + s.level_of.farm * 1.2
	var a := Horse.ABILITIES.duplicate()
	a.sort_custom(func(x, y): return mid[x] > mid[y])
	var low := Horse.letter(blood(mid) - 4.0)
	var high := Horse.letter(blood(mid) + 6.0)
	var o := ["預估素質 %s，擅長%s、%s" % [low if low == high else "%s～%s" % [low, high], Horse.LABELS[a[0]], Horse.LABELS[a[1]]]]
	var t := {}
	for x in dad.known + mum.known:
		t[Traits.label(x)] = 1
	if not t.is_empty():
		o.append("可能遺傳：" + "、".join(t.keys()))
	var c := crossed(dad, mum)
	if c != "":
		o.append("雙方都有%s的血：長處更突出，短處也更明顯。" % c)
	return o
