class_name Stable
extends RefCounted
## 一份存檔：時間、資金、馬、對手、牧場與設施。畫面只呼叫這裡的函式。

const VERSION := 3
const PATH := "user://stable.save"
const START_MONEY := 2000
const UPKEEP := 15          ## 每匹現役馬每週開銷（萬）
const STUD_UPKEEP := 3      ## 每匹種馬、繁殖牝馬每週開銷
const RIVALS := 40
const SOLD_OUT := -200      ## 資金低於這個數字就必須賣馬
const STUD_MAX := 8
## 設施：[名稱, 效果, 各級價格]
const FACILITY := {
	"track": ["訓練場", "訓練效果每級 +8%", [2000, 6000, 15000]],
	"vet": ["獸醫室", "受傷機會每級 -20%，休養加快", [1200, 3500, 8000]],
	"barn": ["馬房", "每級多養一匹現役馬", [1500, 5000, 12000]],
	"farm": ["育成牧場", "自家幼駒每級更早熟、更有潛力", [2000, 6000, 15000]]}

static var path := PATH      ## 測試時改用別的檔案
static var current: Stable
## 要在轉播畫面播放的比賽；空的代表自由觀賽
static var showing: RaceRecording
static var showing_me := -1
static var showing_bets: Array = []      ## 正在播的比賽有買哪些馬

var sd := 1
var year := 1
var week := 1
var money := START_MONEY
var horses: Array[Horse] = []
var cur := 0
var horse: Horse:            ## 目前選到的馬
	get: return horses[cur] if cur < horses.size() else null
var studs: Array[Horse] = []     ## 引退後留在牧場繁殖
var nursery: Array[Horse] = []   ## 等待空馬房的幼駒
var foals: Array = []        ## 已配種、隔年加入 [{horse, year}]
var public_studs: Array[Horse] = []      ## 外面牧場可以配種的馬，每年更新；前三匹公、後三匹母
var rivals: Array = []       ## [{name, seed, level, cv}]，cv 見 Rivals
var champs := {}             ## 重賞名 -> 最近的冠軍 [年, 馬名, 種子]
var news: Array = []         ## 上週沒參加的重賞結果
var faced := {}              ## 對手名 -> [同場次數, 輸給牠幾次]
var legends := {}            ## 同場過的傳說名馬 -> [次數, 贏過幾次, 第一次遇到的年份]
var past: Array = []         ## 離開馬房的馬 [{name, age, starts, wins, big, earned, why}]
var trophies: Array = []     ## [{year, name, cls, horse}]，cls 6 為榮譽
var report := {}             ## 最近一場的賽後報告，看過後清空
var tactic := {"position": 0, "route": 0, "timing": 1, "avoid_duel": false}
var jockey := "小野遙"
var offers: Array = []       ## 可以買的馬 [{horse, price}]
var level_of := {"track": 0, "vet": 0, "barn": 0, "farm": 0}
var bets: Array = []         ## 還沒開獎的馬券 [{race, kind, picks, amount, price}]
var staked := 0              ## 本週已下注
var out := {}                ## 受傷的騎師 -> 還要休養幾週
var used: Array = []         ## 本週已跑完的比賽 id
var log_lines: Array = []    ## 上週發生的事（助手訓練等）
var year_log := {}
var summary := {}            ## 上一年的總結，看過後清空
var sale := {}               ## 這場拍賣的進度 {at: [年, 週], done: [編號], checked: [編號]}
var proud: Array = []        ## 本週自家種馬的孩子在別的馬房贏得重賞
var book := {}               ## 自家種馬與繁殖牝馬的後代成績，見 StudBook
var taught: Array = []       ## 看過的新手提示，見 Coach
var rng := RandomNumberGenerator.new()

static func _blank_log() -> Dictionary:
	return {"starts": 0, "wins": 0, "earned": 0, "spent": 0, "bet": 0, "back": 0}

const START := 17          ## 新遊戲從 5 月開始，一個月後就是 2 歲馬出道的時候
static func fresh(seed_value: int) -> Stable:
	var s := Stable.new()
	s.sd = seed_value
	s.rng.seed = seed_value
	s.year_log = _blank_log()
	s.week = START
	for k in RIVALS:
		s.rivals.append({"name": HorseNames.NAMES[k], "seed": s.rng.randi(), "level": 37.0 + 34.0 * k / (RIVALS - 1)})
	for k in range(RIVALS - 1, 0, -1):      # 名字和實力不要固定對應
		var j := s.rng.randi() % (k + 1)
		var x = s.rivals[k].name
		s.rivals[k].name = s.rivals[j].name
		s.rivals[j].name = x
	s.make_offers()
	s.make_public_studs()
	return s

# ---------- 存檔 ----------
const KEYS := ["sd", "year", "week", "money", "cur", "rivals", "faced", "past", "trophies", "report", "tactic", "jockey", "level_of", "bets", "staked", "used", "log_lines", "year_log", "summary", "out", "champs", "news", "taught", "legends", "sale", "book", "proud"]
const HERDS := ["horses", "studs", "nursery", "public_studs"]

static func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

func save() -> bool:
	var d := {"version": VERSION, "rng": [rng.seed, rng.state],
		"offers": offers.map(func(o): return {"horse": o.horse.to_dict(), "price": o.price}),
		"foals": foals.map(func(o): return {"horse": o.horse.to_dict(), "year": o.year, "bought": o.get("bought", false)})}
	for k in KEYS:
		d[k] = get(k)
	for k in HERDS:
		d[k] = Array(get(k)).map(func(h): return h.to_dict())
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
	s.year_log = _blank_log()
	for k in KEYS:
		if d.has(k):
			s.set(k, d[k])
	if d.version < 3:
		OldWorld.convert(s)
	if not d.has("taught") and (d.get("year", 1) > 1 or d.get("week", 1) > 4):      # 加入新手提示前的存檔
		Coach.skip_all(s)
	s.year_log.merge(_blank_log())
	s.rng.seed = d.rng[0]
	s.rng.state = d.rng[1]
	for k in HERDS:
		for q in d.get(k, []):
			s.get(k).append(Horse.from_dict(q))
			if k == "studs" and not q.has("at_stud"):      # 種馬系統之前的存檔
				s.studs[-1].at_stud = true
	if d.has("horse") and not d.horse.is_empty():      # 第 1 版只有一匹馬
		s.horses.append(Horse.from_dict(d.horse))
	for o in d.offers:
		s.offers.append({"horse": Horse.from_dict(o.horse), "price": o.price})
	for o in d.get("foals", []):
		s.foals.append({"horse": Horse.from_dict(o.horse), "year": o.year, "bought": o.get("bought", false)})
	if s.public_studs.is_empty():
		s.make_public_studs()
	if s.offers.is_empty():
		s.make_offers()
	return s

# ---------- 備份碼 ----------
## 把存檔變成一段文字，貼到備忘錄保管；換手機或重裝後可以貼回來
const CODE := "DREAMKEIBA1."

static func backup_code() -> String:
	var b := FileAccess.get_file_as_bytes(path)
	if b.is_empty():
		return ""
	var z := PackedByteArray()
	z.resize(4)
	z.encode_u32(0, b.size())
	z.append_array(b.compress(FileAccess.COMPRESSION_DEFLATE))
	var t := Marshalls.raw_to_base64(z)
	return CODE + t + "." + t.md5_text().left(8)

## 檢查備份碼並讀出內容，不會動到現在的存檔。有問題回傳 null
static func read_code(text: String) -> Stable:
	var t := ""
	for x in text.split("\n"):      # 有些備忘錄會換行或補空白
		t += x.strip_edges().replace(" ", "")
	var at := t.find(CODE)
	if at < 0:
		return null
	var q := t.substr(at + CODE.length()).split(".")
	if q.size() < 2 or q[0].md5_text().left(8) != q[1].left(8):
		return null
	var z := Marshalls.base64_to_raw(q[0])
	if z.size() < 12 or z.decode_u32(0) > 8000000:
		return null
	var f := FileAccess.open(path + ".code", FileAccess.WRITE)
	if f == null:
		return null
	f.store_buffer(z.slice(4).decompress(z.decode_u32(0), FileAccess.COMPRESSION_DEFLATE))
	f.close()
	var s := _read(path + ".code")
	DirAccess.remove_absolute(path + ".code")
	return s

# ---------- 買賣與取名 ----------
func stalls() -> int:
	return 2 + int(level_of.barn)

func full() -> bool:
	return horses.size() >= stalls()

func make_offers() -> void:
	offers.clear()
	# [價格, 現在的實力, 成長空間, 年齡]。大多是 2 歲新馬，另有一匹馬上能出賽的 3 歲馬
	for q in [[200, 37.0, 27.0, 2], [450, 42.0, 27.0, 3], [800, 41.0, 35.0, 2], [3000, 45.0, 39.0, 2]]:
		var h := Horse.create(rng, q[1], q[2])
		h.age = q[3]
		offers.append({"horse": h, "price": q[0]})

func buy(i: int) -> void:
	horses.append(offers[i].horse)
	cur = horses.size() - 1
	_pay(offers[i].price)
	offers.remove_at(i)

## 拍賣的進度，換了一場就重新開始
func sale_now() -> Dictionary:
	if sale.get("at", []) != [year, week]:
		sale = {"at": [year, week], "done": [], "checked": []}
	return sale

func sale_done(k: int) -> void:
	sale_now().done.append(k)

func sale_check(k: int) -> void:
	sale_now().checked.append(k)
	_pay(Auction.CHECK_FEE)

## 買下拍賣的馬。1 歲馬先留在育成牧場，隔年入廄
func welcome(h: Horse, price: int, yearling: bool) -> void:
	_pay(price)
	if yearling:
		foals.append({"horse": h, "year": year + 1, "bought": true})
	else:
		nursery.append(h)
		_fill()

func _pay(x: int) -> void:
	money -= x
	year_log.spent += x

func check_name(s: String) -> String:
	s = s.strip_edges()
	if s == "":
		return "請輸入名字"
	if s.length() > 9:
		return "名字最多 9 個字"
	if past.any(func(p): return p.name == s) or (horses + studs + nursery + public_studs).any(func(h): return h.name == s):
		return "這個名字已經有馬用了"
	if Legends.has(s):
		return "這是傳說名馬的名字"
	return ""

func set_name(s: String) -> void:
	s = s.strip_edges()
	horse.name = s
	for r in rivals:
		if r.name == s:
			faced.erase(s)
			r.name = spare_name()

func spare_name() -> String:
	var famous := champs.values().map(func(q): return q[1])      # 冠軍的名字先不要沿用，免得認錯
	for skip in [famous, []]:
		for n in HorseNames.NAMES:
			if check_name(n) == "" and not skip.has(n) and not rivals.any(func(r): return r.name == n):
				return n
	for k in 99:      # 名字用完時加上世代
		var n := "%s%d世" % [HorseNames.NAMES[(sd + k) % HorseNames.NAMES.size()], 2 + k / 10]
		if check_name(n) == "" and not rivals.any(func(r): return r.name == n):
			return n
	return "無名之星"

func _drop(h: Horse) -> void:
	for herd in [horses, studs, nursery]:
		herd.erase(h)
	cur = clampi(cur, 0, maxi(0, horses.size() - 1))
	_fill()
	_advance()

## 賣價。牡馬加上種馬的身價
func worth(h: Horse) -> int:
	return h.value() + (StudBook.fee(self, h) * 30 if not h.female and h.age <= StudBook.OLD else 0)

## 馬離開，回傳收入
func part(h: Horse, why: String) -> int:
	var v := worth(h)
	money += v
	year_log.earned += v
	if h.name != "":
		past.append({"name": h.name, "age": h.age, "starts": h.record.size(), "wins": h.wins(), "big": h.wins(RaceCalendar.Cls.GRADED), "earned": h.earned, "why": why})
	_drop(h)
	return v

## 引退後留在牧場
func keep_as_stud(h: Horse) -> void:
	studs.append(h)
	h.at_stud = true
	StudBook.entry(self, h)
	horses.erase(h)
	h.hurt = 0
	cur = clampi(cur, 0, maxi(0, horses.size() - 1))
	_fill()
	_advance()

func must_sell() -> bool:
	return money < SOLD_OUT and not (horses + studs + nursery).is_empty()

func over() -> bool:      ## 沒有馬也買不起
	return (horses + studs + nursery).is_empty() and foals.is_empty() and money < 200

# ---------- 設施 ----------
func upgrade_price(id: String) -> int:
	var l: int = level_of[id]
	return FACILITY[id][2][l] if l < 3 else -1

func upgrade(id: String) -> bool:
	var x := upgrade_price(id)
	if x < 0 or money < x:
		return false
	_pay(x)
	level_of[id] += 1
	_fill()
	return true

func boost() -> float: return 1.0 + 0.08 * level_of.track
func safe() -> float: return 1.0 - 0.2 * level_of.vet
func upkeep() -> int: return UPKEEP * horses.size() + STUD_UPKEEP * studs.size() + 5 * nursery.size()

# ---------- 配種 ----------
const STUD_FEE := [400, 1500, 5000]
func make_public_studs() -> void:
	public_studs.clear()
	# 種馬是傳說名馬，費用依實力分三級；每年輪替
	var pool := Auction.sires()
	pool.sort_custom(func(a, b): return Legends.LIST[a][8] < Legends.LIST[b][8])
	for k in 3:
		var part := pool.slice(pool.size() * k / 3, pool.size() * (k + 1) / 3)
		public_studs.append(_legend_stud(part[rng.randi() % part.size()], k))
	for k in 3:
		var h := Horse.create(rng, 45.0, [24.0, 31.0, 38.0][k])
		h.female = true
		h.age = 6
		h.name = "%s牧場的牝馬" % ["青葉", "白樺", "皇家"][k]
		public_studs.append(h)

func _legend_stud(i: int, k: int) -> Horse:
	var x: Array = Legends.LIST[i]
	var h := Horse.create(rng, 45.0, [24.0, 30.0, 36.0][k])
	h.name = x[0]
	h.female = false
	h.age = 10
	h.coat = x[3]
	h.style = x[4]
	h.stride = x[5]
	for a in x[9]:
		h.cap[a] = minf(97.0, h.cap[a] + 5.0)
	h.traits.assign(x[10])
	h.known.assign(x[10])
	return h

func stud_fee(h: Horse) -> int:
	var k := public_studs.find(h)
	return STUD_FEE[k % 3] if k >= 0 else (StudBook.SURROGATE if h.female and horses.has(h) else 0)

func sires() -> Array: return StudBook.mine(self, false) + public_studs.slice(0, 3)
func dams() -> Array: return StudBook.mine(self, true) + public_studs.slice(3)

func refuse_breed(dad: Horse, mum: Horse) -> String:
	if public_studs.has(dad) and public_studs.has(mum):
		return "至少要有一匹是自己的馬"
	for h in [dad, mum]:
		if not public_studs.has(h) and StudBook.refuse(self, h) != "":
			return StudBook.refuse(self, h)
	if StudBook.too_close(dad, mum):
		return "血緣太近，不能配種"
	if mum.mated == year:
		return "%s今年已經配過種了" % mum.name
	if money < stud_fee(dad) + stud_fee(mum) + 100:
		return "資金不足"
	if foals.filter(func(o): return not o.get("bought", false)).size() >= 3:
		return "一年最多三匹幼駒"
	return ""

func breed(dad: Horse, mum: Horse) -> void:
	_pay(stud_fee(dad) + stud_fee(mum) + 100)
	mum.mated = year
	for q in [dad, mum]:
		if not public_studs.has(q):
			StudBook.entry(self, q)
		if horses.has(q):      # 現役馬會分心
			q.fatigue = minf(100.0, q.fatigue + 8.0)
			q.sharp = maxf(0.0, q.sharp - 6.0)
	var l: int = level_of.farm
	var h := Horse.foal(rng, dad, mum, l * 1.5)
	for k in Horse.ABILITIES:
		h.cap[k] = minf(97.0, h.cap[k] + l * 1.2)
	foals.append({"horse": h, "year": year + 1})

func _fill() -> void:      # 幼駒依序搬進空馬房
	while not nursery.is_empty() and not full():
		horses.append(nursery.pop_front())

# ---------- 一週 ----------
## 目前這匹馬訓練或休養。全部的馬都行動後進入下一週
func train(kind: String, level: int) -> Dictionary:
	var o := _work(horse, kind, level)
	_advance()
	return o

func _work(h: Horse, kind: String, level: int) -> Dictionary:
	h.done = true
	if h.hurt > 0:
		var o := Training.heal(h)
		if h.hurt > 0 and rng.randf() < 0.15 * level_of.vet:      # 獸醫室讓休養縮短
			h.hurt -= 1
			o.notes = ["恢復得比預期快！" + ("可以重新訓練了。" if h.hurt == 0 else "還需要休養 %d 週。" % h.hurt)]
		return o
	return Training.apply(h, kind, level, rng, boost(), safe())

## 等玩家決定的馬
func waiting() -> Array:
	return horses.filter(func(h): return not h.done and not h.auto and not h.retired and h.name != "")

func _advance() -> void:
	var w := waiting()
	if not w.is_empty():
		if horse.done or horse.auto:
			cur = horses.find(w[0])
		return
	if horses.is_empty() or horses.all(func(h): return h.auto and not h.done):
		return      # 全部交給助手時，由玩家按「下一週」
	next_week()

func next_week() -> void:
	log_lines = []
	news = Rivals.week(self)
	log_lines = proud + StudBook.week(self)
	proud = []
	for h in horses:
		if h.auto and not h.done and not h.retired:
			var o := _work(h, Training.choose(h), 1)
			log_lines.append("%s：%s%s" % [h.name, o.title, "　" + "".join(o.notes) if not o.notes.is_empty() else ""])
	_pay(upkeep())
	week += 1
	for j in out.keys():
		out[j] -= 1
		if out[j] <= 0:
			out.erase(j)
			log_lines.append("騎師%s傷癒復出。" % j)
	for j in Jockeys.LIST:      # 在別的比賽受傷
		if rng.randf() < 0.004 and hurt_jockey(j, rng.randi_range(2, 6)):
			log_lines.append("騎師%s在別場比賽受傷，休養 %d 週。" % [j, out[j]])
	staked = 0
	used = []
	bets = []
	for h in horses:
		h.done = false
		h.mood = move_toward(h.mood, 60.0, 1.0)
	if week > RaceCalendar.WEEKS:
		_next_year()
	if (week - 1) % 4 == 0:
		make_offers()

func _next_year() -> void:
	_awards()
	summary = year_log.duplicate()
	summary.year = year
	summary.trophies = trophies.filter(func(t): return t.year == year)
	week = 1
	year += 1
	year_log = _blank_log()
	for h in horses:
		h.age += 1
		if h.age >= 6:      # 體能開始下滑
			for k in ["speed", "accel", "stamina"]:
				h.now[k] -= rng.randf_range(1.0, 3.0) * (h.age - 5)
				h.cap[k] = minf(h.cap[k], h.now[k] + 3.0)
		if h.age >= Horse.RETIRE_AGE and not h.retired:
			Training.retire(h, "年齡到了，光榮引退")
	for h in studs.duplicate():
		h.age += 1
		if h.age > StudBook.OLD:
			log_lines.append("%s %d 歲了，搬到草原牧場安享晚年。" % [h.name, h.age])
			studs.erase(h)
			past.append({"name": h.name, "age": h.age, "starts": h.record.size(), "wins": h.wins(), "big": h.wins(RaceCalendar.Cls.GRADED), "earned": h.earned, "why": "安享晚年"})
	summary.foals = 0
	for o in foals:
		if o.year <= year:
			nursery.append(o.horse)
			summary.foals += 1
	foals = foals.filter(func(o): return o.year > year)
	_fill()
	make_public_studs()
	var fresh := []
	for r in rivals:      # 對手也會世代交替
		if rng.randf() < 0.3:
			faced.erase(r.name)
			r.erase("cv")
			r.erase("sire")
			fresh.append(r)
			r.seed = rng.randi()
			r.name = spare_name()
	for k in rivals.size():
		var j := clampi(k + rng.randi_range(-4, 4), 0, rivals.size() - 1)
		var x = rivals[k].level
		rivals[k].level = rivals[j].level
		rivals[j].level = x
	log_lines.append_array(StudBook.heirs(self, fresh))

## 年度代表馬：一年拿下兩座以上 G1
func _awards() -> void:
	var n := {}
	for t in trophies:
		if t.year == year and t.cls == RaceCalendar.Cls.G1:
			n[t.horse] = n.get(t.horse, 0) + 1
	var best := ""
	for k in n:
		if n[k] >= 2 and n[k] > n.get(best, 0):
			best = k
	if best != "":
		trophies.append({"year": year, "name": "年度代表馬", "cls": 6, "horse": best})
		money += 3000
		year_log.earned += 3000

func races(ahead := 0) -> Array:
	var w := week + ahead
	return RaceCalendar.week(sd, year + (w - 1) / RaceCalendar.WEEKS, (w - 1) % RaceCalendar.WEEKS + 1)

func refuse(h: Horse, r: Dictionary) -> String:
	return "這場已經跑完了" if used.has(r.id) else RaceCalendar.refuse(h, r)

## 高等級比賽的對手會逐年變強
func rival_up(cls: int) -> float:
	return clampf(year - 2, 0, 14) * (0.35 if cls >= RaceCalendar.Cls.GRADED else 0.1)

# ---------- 比賽 ----------
## 組出這場比賽。騎師與戰術之後由 run() 填入，自己的馬在 setup 的位置見 me(setup)
func prepare(r: Dictionary, with_me := true) -> RaceSetup:
	var g := RandomNumberGenerator.new()
	g.seed = r.id
	var x := RaceSetup.new()
	x.course = Course.load_index(r.course, float(r.dist))
	x.distance = float(r.dist)
	x.race_seed = g.randi()
	x.no = r.no
	x.title = r.name
	x.hour = RaceCalendar.hour(r)
	var sky := RaceCalendar.sky(sd, year, r)
	x.set_weather(sky.weather, g)
	x.wetness = sky.wetness
	x.rail_wear = clampf(((week - 1) % 12) / 14.0 + r.no * 0.025 - 0.1, 0.0, 1.0)      # 場次越後面，內側越差
	var next := RaceCalendar.may_turn(sd, year, r)
	if next >= 0 and g.randf() < 0.5:
		x.turn(next, g)
	x.crowd = RaceCalendar.CROWD[r.cls]
	var n := g.randi_range(9, 12) if r.cls < RaceCalendar.Cls.OPEN else g.randi_range(12, 16)
	var pool := []
	for k in rivals.size():
		pool.append([absf(rivals[k].level - r.level) + g.randf() * 5.0, k])
	pool.sort_custom(func(a, b): return a[0] < b[0])
	for q in pool.slice(0, n - 1 if with_me else n):
		x.entries.append(rival_entry(rivals[q[1]], g, rival_up(r.cls)))
	var star := Legends.at(self, r)
	if star >= 0:
		x.entries[-1] = Legends.entry(star, rival_up(r.cls))
	if with_me:
		x.entries.insert(g.randi() % n, horse.entry())
	return x

static func rival_entry(q: Dictionary, g: RandomNumberGenerator, up := 0.0) -> RaceEntry:
	var own := RandomNumberGenerator.new()
	own.seed = q.seed
	var e := RaceEntry.random(own)
	var d: float = q.level + up - e.overall()
	for k in Horse.ABILITIES:
		e.set(k, clampf(e.get(k) + d, 5.0, 98.0))
	e.name = q.name
	e.look = q.seed % (1 << 30) + 1
	e.condition = clampf(g.randfn(0.0, 0.4), -1.0, 1.0)
	return e

func me(x: RaceSetup) -> int:
	for i in x.entries.size():
		if horse and x.entries[i].name == horse.name:
			return i
	return -1

## 讓騎師休養。至少要留一位誰都能請的騎師，否則回傳 false
func hurt_jockey(id: String, weeks: int) -> bool:
	if out.has(id):
		return false
	var free := Jockeys.LIST.keys().filter(func(j): return Jockeys.LIST[j][5] == 0 and not out.has(j) and j != id)
	if free.is_empty():
		return false
	out[id] = weeks
	return true

func can_ride(id: String) -> bool:
	return not out.has(id) and Jockeys.usable(id, horse)

## 原本的騎師不能騎時換一位
func pick_jockey() -> void:
	if not can_ride(jockey):
		for j in Jockeys.LIST:
			if can_ride(j):
				jockey = j
				return

## 委託騎師要付的費用加報名費
func cost(r: Dictionary) -> int:
	return RaceCalendar.FEE[r.cls] + Jockeys.LIST[jockey][4]

## 常常同場、而且常輸給牠的對手
func is_foe(n: String) -> bool:
	return faced.has(n) and not Legends.has(n) and faced[n][0] >= 3 and faced[n][1] >= 2

func bet(r: Dictionary, o: Odds, kind: int, picks: Array, amount: int) -> String:
	if amount <= 0 or money < amount:
		return "資金不足"
	if staked + amount > Betting.WEEK_LIMIT:
		return "每週最多下注 %d 萬" % Betting.WEEK_LIMIT
	_pay(amount)
	year_log.bet += amount
	staked += amount
	bets.append({"race": r.id, "kind": kind, "picks": picks.duplicate(), "amount": amount, "price": Betting.price(o, kind, picks)})
	return ""

## 這場買了哪些馬
func picked(id: int) -> Array:
	var o := []
	for b in bets:
		if b.race == id:
			for i in b.picks:
				if not o.has(int(i)):
					o.append(int(i))
	return o

func _settle(r: Dictionary, order: Array) -> Array:
	var o := []
	for b in bets:
		if b.race != r.id:
			continue
		var win := Betting.hit(order, b.kind, b.picks)
		var back := int(b.amount * b.price) if win else 0
		money += back
		year_log.earned += back
		year_log.back += back
		o.append({"text": "%s %s　%d 萬 × %.1f　%s" % [Betting.NAMES[b.kind], "-".join(b.picks.map(func(i): return str(i + 1))), b.amount, b.price, "中獎 %d 萬" % back if win else "沒中"], "win": win, "picks": b.picks.duplicate()})
	bets = bets.filter(func(b): return b.race != r.id)
	return o

## 看別人的比賽，只結算馬券
func watch(r: Dictionary, x: RaceSetup) -> RaceRecording:
	x.story = {"pre": Story.stars(self, x, r, -1).slice(0, 2)}
	var rec := RaceSim.run(x)
	Rivals.note(self, r, rec.order.map(func(k): return x.entries[k].name), x.entries.map(func(e): return e.name))
	used.append(r.id)
	report = RaceReport.brief(rec, Odds.new(x))
	report.race = r.duplicate()
	report.bets = _settle(r, rec.order)
	save()
	return rec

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
	x.story = Story.before(self, x, i, r)
	var rec := RaceSim.run(x)
	var place := rec.order.find(i) + 1
	var gain := RaceCalendar.prize(r.cls, place)
	var pay := cost(r)
	var take := int(gain * 0.8)      # 其餘分給騎師和馬房人員
	money += take
	_pay(pay)
	year_log.earned += take
	year_log.starts += 1
	h.earned += gain
	h.rides[jockey] = h.rides.get(jockey, 0) + 1
	var odds := Odds.new(x)
	h.record.append({"year": year, "week": week, "name": r.name, "cls": r.cls, "place": place, "n": x.entries.size(), "course": r.course, "dist": r.dist,
		"time": rec.times[i], "pop": odds.rank[i], "prize": gain, "jockey": jockey, "winner": x.entries[rec.order[0]].name})
	report = RaceReport.make(rec, i, odds, h)
	report.race = r.duplicate()
	report.prize = gain
	report.take = take
	report.pay = pay
	report.bets = _settle(r, rec.order)
	for k in rec.n:
		if k != i:
			var n := x.entries[k].name
			var q: Array = faced.get(n, [0, 0])
			var at := rec.order.find(k)
			faced[n] = [q[0] + 1, q[1] + int(at >= 0 and (place == 0 or at + 1 < place))]
			if faced[n][0] == 3 and is_foe(n):
				report.notes.append("%s已經三次同場，成了宿敵。" % n)
	if place == 1:
		year_log.wins += 1
		if r.cls >= RaceCalendar.Cls.GRADED:
			trophies.append({"year": year, "name": r.name, "cls": r.cls, "horse": h.name})
			_series(h)
	var proud := StudBook.result(self, [h.sire, h.dam], h.name, r, place)
	if proud != "":
		report.notes.append(proud)
	var star := Legends.after(self, rec, i, place)
	if not star.is_empty():
		report.legend = star
	x.story.post = Story.after(self, rec, i, r, place)
	Rivals.note(self, r, rec.order.map(func(k): return x.entries[k].name), x.entries.map(func(e): return e.name))
	_after(rec, i, place)
	used.append(r.id)
	h.done = true
	_advance()
	save()
	return rec

func _series(h: Horse) -> void:
	for k in RaceCalendar.SERIES:
		var q: Array = RaceCalendar.SERIES[k]
		var got := func(n): return trophies.any(func(t): return t.year == year and t.horse == h.name and t.name == n)
		if q[0].all(got) and not got.call(k):
			trophies.append({"year": year, "name": k, "cls": 6, "horse": h.name})
			money += q[1]
			year_log.earned += q[1]
			report.notes.append("達成「%s」！獎金 %d 萬。" % [k, q[1]])

func _after(rec: RaceRecording, i: int, place: int) -> void:
	var h := horse
	var hard := 1.0 - rec.sample(rec.reserve, i, rec.times[i] if rec.times[i] > 0.0 else rec.length())
	h.fatigue = minf(100.0, h.fatigue + 20.0 + 12.0 * hard + rec.setup.distance * 0.003)
	h.fat = h.fat * 0.9 - 4.0
	h.sharp = maxf(0.0, h.sharp - 18.0)
	h.idle = 0
	h.last_kind = ""
	h.same = 0
	var feel := Training.cheer(place, h.record[-1].pop, 1.0 - hard)
	var was := h.mood
	h.mood = clampf(h.mood + feel[0], 0.0, 100.0)
	report.mood = [roundi(h.mood) - roundi(was), roundi(h.mood), feel[1]]
	for t in RaceReport.revealed(rec, i, rng):
		if not h.known.has(t):
			h.known.append(t)
			report.notes.append("發現特性「%s」：%s。" % [Traits.label(t), Traits.INFO[t][1]])
	var st := rec.state_at(i, rec.length())
	if st in [RaceSim.State.DOWN, RaceSim.State.LOOSE]:
		if rng.randf() < 0.55 and hurt_jockey(jockey, rng.randi_range(2, 12)):
			report.notes.append("騎師%s落馬受傷，要休養 %d 週。" % [jockey, out[jockey]])
		else:
			report.notes.append("騎師%s落馬，幸好沒有大礙。" % jockey)
	if st == RaceSim.State.DOWN and rng.randf() < 0.6:
		report.notes.append(Training.injure(h, rng, 3.0))
	elif rng.randf() < (0.004 + pow(maxf(0.0, h.fatigue - 65.0), 2.0) * 0.00012) * safe():
		report.notes.append("賽後檢查，" + Training.injure(h, rng, 1.5))
