class_name Dossier
## 現役馬名鑑：對手的資料，每次同場解鎖一項。傳說名馬難得一見，一次解鎖兩項。

const STEPS := ["跑法與距離", "實力與強項", "各項能力", "一個特性", "全部特性與詳細數值"]

static func met(s: Stable, n: String) -> int:
	return s.faced[n][0] if s.faced.has(n) else 0

static func open(s: Stable, n: String) -> int:
	var x: int = s.legends[n][0] * 2 if s.legends.has(n) else met(s, n)
	return mini(x, STEPS.size())

## 名鑑使用的能力，不含當天的狀態
static func entry(s: Stable, n: String) -> RaceEntry:
	var i := Legends.find(n)
	if i >= 0:
		return Legends.entry(i)
	for q in s.rivals:
		if q.name == n:
			return Stable.rival_entry(q, RandomNumberGenerator.new(), s.rival_up(RaceCalendar.Cls.G1))
	return null

static func reach(e: RaceEntry) -> String:
	var x := e.stamina - (e.speed + e.accel) * 0.5
	return "長途" if x > 7.0 else ("短途" if x < -7.0 else "中距離")

static func strong(e: RaceEntry, best := true) -> String:
	var o := Horse.ABILITIES.duplicate()
	o.sort_custom(func(a, b): return e.get(a) > e.get(b) if best else e.get(a) < e.get(b))
	return o[0]

## 出馬表上的一行，沒有解鎖時為空字串
static func brief(s: Stable, n: String) -> String:
	var k := open(s, n)
	if k < 1:
		return ""
	var e := entry(s, n)
	if e == null:
		return ""
	return "擅長" + reach(e) + ("　實力 %s　強項 %s" % [Horse.letter(e.overall()), Horse.LABELS[strong(e)]] if k >= 2 else "")

## 現役對手，同場越多次越前面，其次看獎金
static func rivals(s: Stable) -> Array:
	var o := s.rivals.duplicate()
	o.sort_custom(func(a, b): return [met(s, a.name), a.get("cv", {}).get("earned", 0)] > [met(s, b.name), b.get("cv", {}).get("earned", 0)])
	return o
