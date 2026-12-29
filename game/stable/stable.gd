class_name Stable
extends RefCounted
## 一份存檔：時間、資金、現在的馬、對手與過去的馬。畫面只呼叫這裡的函式。

const VERSION := 1
const PATH := "user://stable.save"
const START_MONEY := 1700
const UPKEEP := 15          ## 每週馬房開銷（萬）
const RIVALS := 40
const SOLD_OUT := -200      ## 資金低於這個數字就必須賣馬

static var path := PATH      ## 測試時改用別的檔案
static var current: Stable
## 要在轉播畫面播放的比賽；空的代表自由觀賽
static var showing: RaceRecording
static var showing_me := -1

var sd := 1
var year := 1
var week := 1
var money := START_MONEY
var horse: Horse
var rivals: Array = []       ## [{name, seed, level}]
var past: Array = []         ## 引退或賣出的馬 [{name, age, starts, wins, big, earned, why}]
var trophies: Array = []     ## [{year, name, cls, horse}]
var report := {}             ## 最近一場的賽後報告，看過後清空
var tactic := {"position": 0, "route": 0, "timing": 1, "avoid_duel": false}
var jockey := "小野遙"
var offers: Array = []       ## 可以買的馬 [{horse, price}]
var year_log := {"starts": 0, "wins": 0, "earned": 0, "spent": 0}
var summary := {}            ## 上一年的總結，看過後清空
var rng := RandomNumberGenerator.new()

static func fresh(seed_value: int) -> Stable:
	var s := Stable.new()
	s.sd = seed_value
	s.rng.seed = seed_value
	for k in RIVALS:
		s.rivals.append({"name": HorseNames.NAMES[k], "seed": s.rng.randi(), "level": 37.0 + 34.0 * k / (RIVALS - 1)})
	s._mix_names()
	s.make_offers()
	return s

func _mix_names() -> void:      # 名字和實力不要固定對應
	for k in range(rivals.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var x = rivals[k].name
		rivals[k].name = rivals[j].name
		rivals[j].name = x

# ---------- 存檔 ----------
static func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

func save() -> bool:
	var d := {"version": VERSION, "horse": horse.to_dict() if horse else {}, "rng": [rng.seed, rng.state],
		"offers": offers.map(func(o): return {"horse": o.horse.to_dict(), "price": o.price})}
	for k in KEYS:
		d[k] = get(k)
	# 先寫到暫存檔再換名，寫到一半被關掉也不會毀掉舊檔
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(d)
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return false
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK
const KEYS := ["sd", "year", "week", "money", "rivals", "past", "trophies", "report", "tactic", "jockey", "year_log", "summary"]

static func load_file() -> Stable:
	for p in [path, path + ".bak"]:
		var s := _read(p)
		if s:
			return s
	return null

static func _read(p: String) -> Stable:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return null
	var d = f.get_var()
	if not d is Dictionary or not d.has("version") or d.version > VERSION:
		return null
	var s := Stable.new()
	for k in KEYS:
		if d.has(k):
			s.set(k, d[k])
	s.rng.seed = d.rng[0]
	s.rng.state = d.rng[1]
	if not d.horse.is_empty():
		s.horse = Horse.from_dict(d.horse)
	for o in d.offers:
		s.offers.append({"horse": Horse.from_dict(o.horse), "price": o.price})
	return s

# ---------- 買賣與取名 ----------
func make_offers() -> void:
	offers.clear()
	# [價格, 現在的實力, 成長空間]
	for q in [[200, 38.0, 26.0], [450, 41.0, 29.0], [800, 43.0, 33.0]]:
		offers.append({"horse": Horse.create(rng, q[1], q[2]), "price": q[0]})

func buy(i: int) -> void:
	horse = offers[i].horse
	money -= offers[i].price
	year_log.spent += offers[i].price
	offers.clear()

## 名單上可以選的名字；對手用掉的也能選，對手會改名
static func name_list() -> Array:
	return HorseNames.NAMES

func check_name(s: String) -> String:
	s = s.strip_edges()
	if s == "":
		return "請輸入名字"
	if s.length() > 9:
		return "名字最多 9 個字"
	if past.any(func(p): return p.name == s):
		return "以前的馬用過這個名字"
	return ""

func set_name(s: String) -> void:
	s = s.strip_edges()
	horse.name = s
	for r in rivals:
		if r.name == s:
			r.name = _spare_name()

func _spare_name() -> String:
	for n in HorseNames.NAMES:
		if (horse == null or horse.name != n) and not rivals.any(func(r): return r.name == n) and not past.any(func(p): return p.name == n):
			return n
	return "無名之星"

## 目前的馬離開馬房，回傳收入
func part(why: String) -> int:
	var v := horse.value()
	money += v
	past.append({"name": horse.name, "age": horse.age, "starts": horse.record.size(), "wins": horse.wins(), "big": horse.wins(RaceCalendar.Cls.GRADED),
		"earned": horse.earned, "why": why})
	horse = null
	make_offers()
	return v

func must_sell() -> bool:
	return horse != null and money < SOLD_OUT

func over() -> bool:      ## 沒有馬也買不起
	return horse == null and not offers.is_empty() and money < offers[0].price

# ---------- 一週 ----------
func train(kind: String, level: int) -> Dictionary:
	var o := Training.heal(horse) if horse.hurt > 0 else Training.apply(horse, kind, level, rng)
	_next_week()
	return o

func _next_week() -> void:
	money -= UPKEEP
	year_log.spent += UPKEEP
	week += 1
	if horse:
		horse.mood = move_toward(horse.mood, 60.0, 1.0)
	if week > RaceCalendar.WEEKS:
		_next_year()

func _next_year() -> void:
	summary = year_log.duplicate()
	summary.year = year
	summary.trophies = trophies.filter(func(t): return t.year == year)
	week = 1
	year += 1
	year_log = {"starts": 0, "wins": 0, "earned": 0, "spent": 0}
	if horse:
		horse.age += 1
		if horse.age >= 6:      # 體能開始下滑
			for k in ["speed", "accel", "stamina"]:
				horse.now[k] -= rng.randf_range(1.0, 3.0) * (horse.age - 5)
				horse.cap[k] = minf(horse.cap[k], horse.now[k] + 3.0)
		if horse.age >= Horse.RETIRE_AGE and not horse.retired:
			Training.retire(horse, "年齡到了，光榮引退")
	for r in rivals:      # 對手也會世代交替
		if rng.randf() < 0.3:
			r.seed = rng.randi()
			if not past.any(func(p): return p.name == r.name):
				r.name = _spare_name()
	for k in rivals.size():
		var j := clampi(k + rng.randi_range(-4, 4), 0, rivals.size() - 1)
		var x = rivals[k].level
		rivals[k].level = rivals[j].level
		rivals[j].level = x

func races(ahead := 0) -> Array:
	var w := week + ahead
	return RaceCalendar.week(sd, year + (w - 1) / RaceCalendar.WEEKS, (w - 1) % RaceCalendar.WEEKS + 1)

# ---------- 比賽 ----------
## 組出這場比賽。騎師與戰術之後由 ride() 填入，自己的馬在 setup 的位置見 me(setup)
func prepare(r: Dictionary) -> RaceSetup:
	var g := RandomNumberGenerator.new()
	g.seed = r.id
	var x := RaceSetup.new()
	x.course = Course.load_index(r.course)
	x.distance = float(r.dist)
	x.race_seed = g.randi()
	x.hour = x.course.pick_hour(x.race_seed)
	x.set_weather(RaceCalendar.weather(sd, year, week, r.course), g)
	x.rail_wear = clampf(((week - 1) % 12) / 12.0 + g.randf_range(-0.1, 0.1), 0.0, 1.0)
	x.crowd = RaceCalendar.CROWD[r.cls]
	var n := g.randi_range(9, 12) if r.cls < RaceCalendar.Cls.OPEN else g.randi_range(12, 16)
	var pool := []
	for k in rivals.size():
		pool.append([absf(rivals[k].level - RaceCalendar.LEVEL[r.cls]) + g.randf() * 5.0, k])
	pool.sort_custom(func(a, b): return a[0] < b[0])
	for q in pool.slice(0, n - 1):
		x.entries.append(rival_entry(rivals[q[1]], g))
	x.entries.insert(g.randi() % n, horse.entry())
	return x

static func rival_entry(q: Dictionary, g: RandomNumberGenerator) -> RaceEntry:
	var own := RandomNumberGenerator.new()
	own.seed = q.seed
	var e := RaceEntry.random(own)
	var d: float = q.level - e.overall()
	for k in Horse.ABILITIES:
		e.set(k, clampf(e.get(k) + d, 5.0, 98.0))
	e.name = q.name
	e.look = q.seed % (1 << 30) + 1
	e.condition = clampf(g.randfn(0.0, 0.4), -1.0, 1.0)
	return e

func me(x: RaceSetup) -> int:
	for i in x.entries.size():
		if x.entries[i].name == horse.name:
			return i
	return -1

## 委託騎師要付的費用加報名費
func cost(r: Dictionary) -> int:
	return RaceCalendar.FEE[r.cls] + Jockeys.LIST[jockey][4]

## 跑完整場並立刻結算、存檔，之後才播放，所以中途關掉也不能重來
func run(r: Dictionary, x: RaceSetup) -> RaceRecording:
	var i := me(x)
	var h := horse
	var e := x.entries[i]
	Jockeys.ride(e, jockey, h)
	e.position = tactic.position
	e.route = tactic.route
	e.timing = tactic.timing
	e.avoid_duel = tactic.avoid_duel
	e.condition = clampf(e.condition + rng.randfn(0.0, 0.15), -1.0, 1.0)
	var rec := RaceSim.run(x)
	var place := rec.order.find(i) + 1
	var gain := RaceCalendar.prize(r.cls, place)
	var pay := cost(r)
	var take := int(gain * 0.8)      # 其餘分給騎師和馬房人員
	money += take - pay
	year_log.earned += take
	year_log.spent += pay
	year_log.starts += 1
	h.earned += gain
	h.rides[jockey] = h.rides.get(jockey, 0) + 1
	var odds := Odds.new(x)
	h.record.append({"year": year, "week": week, "name": r.name, "cls": r.cls, "place": place, "n": x.entries.size(), "course": r.course, "dist": r.dist,
		"time": rec.times[i], "pop": odds.rank[i], "prize": gain, "jockey": jockey})
	if place == 1:
		year_log.wins += 1
		if r.cls >= RaceCalendar.Cls.GRADED:
			trophies.append({"year": year, "name": r.name, "cls": r.cls, "horse": h.name})
	report = RaceReport.make(rec, i, odds, h)
	report.race = r.duplicate()
	report.year = year
	report.prize = gain
	report.take = take
	report.pay = pay
	_after(rec, i, place)
	_next_week()
	save()
	return rec

func _after(rec: RaceRecording, i: int, place: int) -> void:
	var h := horse
	var hard := 1.0 - rec.sample(rec.reserve, i, rec.times[i] if rec.times[i] > 0.0 else rec.length())
	h.fatigue = minf(100.0, h.fatigue + 26.0 + 12.0 * hard + rec.setup.distance * 0.003)
	h.fat = h.fat * 0.9 - 5.0
	h.idle = 0
	h.last_kind = ""
	h.same = 0
	h.mood = clampf(h.mood + (14.0 if place == 1 else (5.0 if place in [2, 3] else (-4.0 if place == 0 or place > rec.n / 2 else 0.0))), 0.0, 100.0)
	for t in RaceReport.revealed(rec, i, rng):
		if not h.known.has(t):
			h.known.append(t)
			report.notes.append("發現特性「%s」：%s。" % [Traits.label(t), Traits.INFO[t][1]])
	var st := rec.state_at(i, rec.length())
	if st == RaceSim.State.DOWN and rng.randf() < 0.6:
		report.notes.append(Training.injure(h, rng, 3.0))
	elif rng.randf() < 0.004 + pow(maxf(0.0, h.fatigue - 65.0), 2.0) * 0.00012:
		report.notes.append("賽後檢查，" + Training.injure(h, rng, 1.5))
