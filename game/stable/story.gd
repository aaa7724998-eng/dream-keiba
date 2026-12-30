class_name Story
## 播報員會提到的背景：自己的馬的經歷與宿敵。只挑最值得說的，台詞在 TalkBook。

const Cls := RaceCalendar.Cls

## 還差這一場就能完成的三冠
static func _crown(s: Stable, h: Horse, race: String) -> bool:
	for k in RaceCalendar.SERIES:
		var q: Array = RaceCalendar.SERIES[k][0]
		if q.has(race) and q.all(func(n): return n == race or s.trophies.any(func(t): return t.year == s.year and t.horse == h.name and t.name == n)):
			return true
	return false

static func _streak(h: Horse) -> int:
	var k := 0
	while k < h.record.size() and h.record[-1 - k].place == 1:
		k += 1
	return k

static func _defends(s: Stable, h: Horse, race: String) -> bool:
	return s.trophies.any(func(t): return t.year == s.year - 1 and t.horse == h.name and t.name == race)

static func before(s: Stable, x: RaceSetup, i: int, r: Dictionary) -> Dictionary:
	var h := s.horse
	var a := {"a": i}
	var foes := []
	for k in x.entries.size():
		if k != i and s.is_foe(x.entries[k].name):
			foes.append(k)
	foes.sort_custom(func(p, q): return s.faced[x.entries[p].name][1] > s.faced[x.entries[q].name][1])
	var o := []
	if _crown(s, h, r.name):
		o.append(["s_crown", a])
	if _defends(s, h, r.name):
		o.append(["s_defend", a])
	if h.record.is_empty():
		o.append(["s_debut", a])
	if not foes.is_empty():
		o.append(["s_foe", {"a": i, "b": foes[0]}])
	if h.wins(Cls.G1) > 0:
		o.append(["s_champ", a])
	elif r.cls == Cls.G1 and not h.record.any(func(q): return q.cls == Cls.G1):
		o.append(["s_first_g1", a])
	elif r.cls == Cls.GRADED and not h.record.any(func(q): return q.cls >= Cls.GRADED):
		o.append(["s_first_big", a])
	if not h.record.is_empty():
		var last: Dictionary = h.record[-1]
		var k := x.entries.find_custom(func(e): return e.name == last.get("winner", ""))
		if last.place != 1 and k >= 0 and k != i and not foes.has(k):
			o.append(["s_revenge", {"a": i, "b": k}])
		if last.place == 1:
			o.append(["s_streak", a])
		if h.idle >= 9:
			o.append(["s_back", a])
	if h.sire != "" and s.studs.any(func(q): return q.name in [h.sire, h.dam] and q.wins(Cls.GRADED) > 0):
		o.append(["s_blood", a])
	var star := stars(s, x, r, i)
	if not star.is_empty() and not o.any(func(q): return q[0] == "s_foe"):
		o.insert(mini(1, o.size()), star[0])
	var big := legend(x)
	if not big.is_empty():
		o.push_front(big)
	return {"pre": o.slice(0, 2), "post": [], "foes": foes}

## 傳說名馬登場的介紹
static func legend(x: RaceSetup) -> Array:
	var k := x.entries.find_custom(func(e): return Legends.has(e.name))
	return ["s_legend", {"a": k}] if k >= 0 else []

## 重賞裡值得介紹的對手：去年的冠軍、贏過 G1 的馬
static func stars(s: Stable, x: RaceSetup, r: Dictionary, skip: int) -> Array:
	var o := []
	if r.cls < Cls.GRADED:
		return o
	if skip < 0 and not legend(x).is_empty():
		o.append(legend(x))
	for k in x.entries.size():
		var n: String = x.entries[k].name
		if k == skip or Legends.has(n):
			continue
		if s.champs.get(r.name, []) == [s.year - 1, n, Rivals.seed_of(s, n)]:
			o.push_front(["s_defend", {"a": k}])
		elif Rivals.of(s, n).get("g1", 0) > 0:
			o.append(["s_champ", {"a": k}])
	return o

## 在戰績與獎盃更新之後呼叫
static func after(s: Stable, rec: RaceRecording, i: int, r: Dictionary, place: int) -> Array:
	var h := s.horse
	var foes: Array = rec.setup.story.foes
	var a := {"a": i}
	if place != 1:
		var w: int = rec.order[0]
		return [["e_lost_foe", {"a": i, "b": w}]] if foes.has(w) and place > 0 else []
	if not legend(rec.setup).is_empty():
		return [["e_legend", a]]
	if s.trophies.any(func(t): return t.year == s.year and t.cls == 6 and t.horse == h.name and RaceCalendar.SERIES.has(t.name) and RaceCalendar.SERIES[t.name][0].has(r.name)):
		return [["e_crown", a]]
	if r.cls == Cls.G1 and h.wins(Cls.G1) == 1:
		return [["e_first_g1", a]]
	if _defends(s, h, r.name):
		return [["e_defend", a]]
	if h.wins() == 1:
		return [["e_first", a]]
	if not foes.is_empty():
		return [["e_revenge", {"a": i, "b": foes[0]}]]
	var k := _streak(h)
	return [["e_streak", {"a": i, "w": mini(k, 10)}]] if k >= 2 else []
