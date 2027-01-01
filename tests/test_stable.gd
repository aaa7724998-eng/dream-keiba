extends SceneTree
## 用簡單的電腦玩家玩完整的生涯，檢查能玩、能存檔、難度合理。
## godot --headless --path . -s res://tests/test_stable.gd -- [種子] [生涯數] [年數]
var bad := 0
func check(ok: bool, what: String) -> void:
	print("通過  " if ok else "失敗  ", what)
	bad += int(not ok)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var base := int(a[0]) if a.size() > 0 else 1
	var many := int(a[1]) if a.size() > 1 else 6
	var years := int(a[2]) if a.size() > 2 else 3
	Stable.path = "user://test_%d.save" % base
	_saves()
	var yr := {}
	var broke := 0
	var hurts := 0
	var retired := 0
	var bred := 0
	var weeks := 0
	var pops := [0, 0]
	var plan := [0, 0]
	for g in many:
		var s := Stable.fresh(base * 1000 + g)
		s.buy(1)
		s.set_name(["櫻花吹雪", "小麻糬"][g % 2])
		var guard := 0
		while s.year <= years and guard < 2500:
			guard += 1
			for h: Horse in s.horses.duplicate():
				if h.retired:
					retired += 1
					if h.wins() > 0 and s.studs.size() < 5:
						s.keep_as_stud(h)
					else:
						s.part(h, "測試")
			while s.must_sell():
				s.part((s.studs + s.nursery + s.horses)[0], "沒錢")
			if s.over():
				broke += 1
				break
			for h in s.horses:
				if h.name == "":
					s.cur = s.horses.find(h)
					s.set_name("馬%d" % (s.past.size() * 10 + s.year * 100 + s.horses.size() + guard * 1000))
			if s.horses.is_empty() or (not s.full() and s.money > 2500 and s.nursery.is_empty()):
				var w := 1 if s.money > 700 else 0
				if s.offers.size() > w and s.offers[w].price <= s.money:
					s.buy(w)
				elif s.horses.is_empty():
					s.next_week()
				continue
			if s.money > 9000:
				for id in ["track", "farm", "barn", "vet"]:
					if s.money > 9000:
						s.upgrade(id)
			if s.week == 30 and s.money > 4000 and s.foals.is_empty():
				var dad: Horse = s.sires()[0]
				var mum: Horse = s.dams()[0]
				if s.refuse_breed(dad, mum) != "":
					dad = s.sires()[-1]
				if s.refuse_breed(dad, mum) == "":
					s.breed(dad, mum)
					bred += 1
			var y := s.year
			var wk := s.week
			var was := s.horse.hurt
			_play(s)
			weeks += int(s.week != wk)
			if not s.horse and s.horses.size() > 0:
				check(false, "目前的馬不存在")
			if not yr.has(y):
				yr[y] = {"starts": 0, "wins": 0, "earned": 0, "big": 0, "g1": 0, "money": 0, "level": 0.0, "n": 0, "honor": 0}
			if not s.summary.is_empty():
				yr[y].starts += s.summary.starts
				yr[y].wins += s.summary.wins
				yr[y].earned += s.summary.earned
				yr[y].big += s.summary.trophies.filter(func(t): return t.cls <= 5).size()
				yr[y].g1 += s.summary.trophies.filter(func(t): return t.cls == RaceCalendar.Cls.G1).size()
				yr[y].honor += s.summary.trophies.filter(func(t): return t.cls == 6).size()
				yr[y].money += s.money
				var top := 0.0
				for h in s.horses:
					top = maxf(top, h.overall())
				yr[y].level += top
				yr[y].n += 1
				s.summary = {}
			if s.horse:
				hurts += int(s.horse.hurt > 0 and was == 0)
	print("\n%d 個生涯，%d 週，受傷 %d 次，引退 %d，配種 %d，破產 %d" % [many, weeks, hurts, retired, bred, broke])
	for y in yr:
		var q: Dictionary = yr[y]
		var n := maxf(1.0, q.n)
		print("第 %d 年：出賽 %.1f　勝 %.1f　重賞以上 %.2f　其中 G1 %.2f　榮譽 %.2f　獎金 %d　年底資金 %d　實力 %.1f" % [y, q.starts / n, q.wins / n, q.big / n, q.g1 / n, q.honor / n, q.earned / n, q.money / n, q.level / n])
	check(yr.has(years) and yr[years].n > 0, "能玩完 %d 年" % years)
	check(yr[1].starts / maxf(1.0, yr[1].n) >= 4.0, "第一年出賽場數足夠")
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)

## 電腦玩家：累了就休息，體力滿就練強的，狀態調整好才選最有勝算的比賽，其餘練最弱的能力
func _play(s: Stable) -> void:
	var h := s.horse
	if h.done or h.auto:
		s.next_week()
		return
	if h.hurt == 0 and h.form() > 0.15 and h.idle >= 2:
		var ok := s.races().filter(func(r): return s.refuse(h, r) == "" and s.money > 200)
		ok = ok.filter(func(r): return h.overall() > r.level + s.rival_up(r.cls) - 6.0 and (r.dist < 2300 or h.now.stamina > 50.0))
		if not ok.is_empty():
			var r: Dictionary = ok[0]
			s.jockey = "小野遙"
			for j in Jockeys.LIST:
				if Jockeys.usable(j, h) and s.money > Jockeys.LIST[j][4] * 12:
					s.jockey = j
			var x := s.prepare(r)
			if s.sd % 2 == 0:
				s.bet(r, Odds.new(x), s.week % 4, [0, 1, 2].slice(0, Betting.PICKS[s.week % 4]), 10)
			_check_report(s, s.run(r, x))
			return
	var kind := Training.choose(h)
	s.train("rest" if h.hurt > 0 or h.fatigue > 38.0 else kind, 2 if h.fatigue < 14.0 else 1)

var said := {}
func _check_report(s: Stable, rec: RaceRecording) -> void:
	var r := s.report
	if r.comment == "" or r.advice == "" or r.moments.size() < 2 or r.path.size() < 20 or (rec.times[int(r.num) - 1] > 0.0 and r.ranks.size() < 19):
		check(false, "報告不完整：%s" % [r])
	s.report = {}

func _saves() -> void:
	for x in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + x)
	check(not Stable.exists() and Stable.load_file() == null, "沒有存檔時不會出錯")
	var s := Stable.fresh(77)
	check(s.rivals.size() == Stable.RIVALS and s.offers.size() == 4, "新遊戲")
	s.buy(0)
	var taken: String = s.rivals[3].name
	s.set_name(taken)
	check(not s.rivals.any(func(r): return r.name == taken), "選了對手的名字，對手會改名")
	check(s.check_name("") != "" and s.check_name("一二三四五六七八九十") != "" and s.check_name("小麻糬") == "", "名字檢查")
	for k in 5:
		s.train("speed", 1)
	var r: Dictionary = s.races().filter(func(q): return RaceCalendar.refuse(s.horse, q) == "")[0]
	var x := s.prepare(r)
	check(s.me(x) >= 0 and x.entries.size() >= 9, "比賽有自己的馬")
	var names := x.entries.map(func(e): return e.name)
	check(names.all(func(n): return names.count(n) == 1), "同場馬名不重複")
	var rec := s.run(r, x)
	var u := Stable.load_file()
	check(u != null and u.money == s.money and u.week == s.week and u.horse.now == s.horse.now and u.report.moments.size() == s.report.moments.size() and u.report.path == s.report.path, "存檔內容一致")
	check(u.rng.state == s.rng.state and u.horse.traits == s.horse.traits and u.horse.record == s.horse.record, "亂數與戰績一致")
	var same := RaceSim.run(x)
	check(same.times == rec.times, "同一場可以重現")
	s.save()
	var f := FileAccess.open(Stable.path, FileAccess.WRITE)      # 模擬檔案毀損
	f.store_string("xx")
	f.close()
	u = Stable.load_file()
	check(u != null and u.week == s.week, "存檔毀損時改用備份")
	var look := s.horse.entry().look
	s.horse.now.speed += 5.0
	check(s.horse.entry().look == look and look != 0, "能力成長不改變外觀")
	for q in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + q)
	_systems()
	_world()
	_rivals()
	_extras()
	_japan()
	_plans()
	_auctions()
	_studs()
	_legends()
	_odds()

func _systems() -> void:
	var s := Stable.fresh(5)
	s.money = 60000
	s.buy(1)
	s.set_name("甲")
	s.buy(0)
	s.set_name("乙")
	check(s.horses.size() == 2 and s.full(), "同時養兩匹，馬房滿")
	s.cur = 0
	s.train("speed", 1)
	check(s.week == Stable.START and s.horse.name == "乙", "第一匹行動後輪到第二匹，還沒換週")
	s.train("rest", 1)
	check(s.week == Stable.START + 1 and s.horses.all(func(h): return not h.done), "全部行動後進入下一週")
	s.horses[1].auto = true
	s.cur = 0
	s.train("speed", 1)
	check(s.week == Stable.START + 2 and s.log_lines.size() == 1, "助手自動訓練")
	s.horses[0].auto = true
	s.next_week()
	check(s.week == Stable.START + 3 and s.log_lines.size() == 2, "全部交給助手也能推進")
	check(s.upgrade("barn") and not s.full() and s.level_of.barn == 1, "升級馬房")
	var before := s.money
	check(s.refuse_breed(s.public_studs[0], s.public_studs[3]) != "", "不能只用外面的馬配種")
	var h := s.horses[0]
	h.female = true
	Training.retire(h, "測試")
	s.keep_as_stud(h)
	check(s.studs.has(h) and s.horses.size() == 1, "引退後留在牧場")
	s.breed(s.sires()[0], h)
	check(s.foals.size() == 1 and s.money < before and s.refuse_breed(s.sires()[0], h) != "", "配種，一年一次")
	Stable.path = "user://sys_test_%d.save" % OS.get_process_id()
	s.save()
	var u := Stable.load_file()
	check(u.foals.size() == 1 and u.studs.size() == 1 and u.horses.size() == 1 and u.level_of.barn == 1 and u.foals[0].horse.cap == s.foals[0].horse.cap, "牧場資料存檔一致")
	for q in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + q)
	s.week = 48
	s.next_week()
	var kid: Array = s.horses.filter(func(q): return q.sire != "")
	check(kid.size() == 1 and kid[0].age == 2 and RaceCalendar.refuse(kid[0], s.races()[-1]) != "", "幼駒隔年 2 歲加入，還不能出賽")
	# 三冠與年度代表馬
	var x := s.horses[0]
	s.report = {"notes": []}
	for n in RaceCalendar.SERIES["三冠"][0]:
		s.trophies.append({"year": s.year, "name": n, "cls": 5, "horse": x.name})
	before = s.money
	s._series(x)
	check(s.money == before + 10000 and s.trophies[-1].name == "三冠", "三冠獎金")
	s._series(x)
	check(s.money == before + 10000, "三冠只發一次")
	s._awards()
	check(s.trophies[-1].name == "年度代表馬", "年度代表馬")
	# 賽程
	for y in [1, 2]:
		for w in range(1, 49):
			for r in RaceCalendar.week(9, y, w):
				if not Course.LIST[r.course].dists.has(r.dist):
					check(false, "%s 的距離不存在於賽場" % r.name)
	var all := RaceList.BIG.map(func(q): return q[0])
	check(RaceCalendar.SERIES.values().all(func(q): return q[0].all(func(n): return all.has(n))), "三冠賽事都在賽程上")

## 日本賽程、2 歲賽、牝馬限定、舊存檔轉換
func _japan() -> void:
	var font: Font = load("res://assets/ui_font.tres")
	var lost := ""
	for x in RaceList.BIG + RaceList.OPEN:
		check_quiet(Course.find(x[2]) >= 0 and Course.LIST[Course.find(x[2])].dists.has(x[3]), "%s 的跑道與距離" % x[0])
		for ch in x[0]:
			if not font.has_char(ch.unicode_at(0)):
				lost += ch
	check(lost == "", "賽名的字都顯示得出來 %s" % lost)
	check(RaceList.BIG.all(func(x): return TalkBook.RACE_SAY.has(x[0])) and TalkBook.RACE_SAY.size() == RaceList.BIG.size(), "每場重賞都有讀音")
	var low := {}
	for w in range(1, 49):
		for r in RaceCalendar.week(5, 1, w):
			low[[r.cls, r.age == 2]] = low.get([r.cls, r.age == 2], 0) + 1
	print("一年的比賽 [等級, 2 歲]：", low)
	var s := Stable.fresh(77)
	s.buy(0)
	var h := s.horses[0]
	var derby: Dictionary = RaceCalendar.week(5, 1, 20).filter(func(r): return r.name == "日本ダービー")[0]
	check(derby.grade == "GI" and derby.no == 11 and derby.dist == 2400 and RaceCalendar.limit(derby) == "限 3 歲", "日本ダービー")
	h.earned = 3000
	h.age = 4
	check(RaceCalendar.refuse(h, derby) == "只限 3 歲馬", "德比只限 3 歲")
	h.age = 3
	h.female = false
	var oaks: Dictionary = RaceCalendar.week(5, 1, 19).filter(func(r): return r.name == "オークス")[0]
	check(RaceCalendar.refuse(h, oaks) == "只限牝馬" and RaceCalendar.refuse(h, derby) == "", "オークス只限牝馬")
	h.age = 2
	var june := RaceCalendar.week(5, 1, 22)
	check(june.filter(func(r): return RaceCalendar.refuse(h, r) == "").size() == 2 and RaceCalendar.week(5, 1, 20).all(func(r): return RaceCalendar.refuse(h, r) != ""), "2 歲馬 6 月出道，只能跑 2 歲賽")
	# 舊存檔
	h.age = 4
	h.set("record", [{"year": 1, "week": 21, "name": "翠原德比", "cls": 5, "place": 1, "n": 16, "course": 0, "dist": 2400, "time": 146.0, "pop": 1, "prize": 12000, "jockey": "大岩剛", "winner": "甲"},
		{"year": 1, "week": 3, "name": "星夜一勝級", "cls": 1, "place": 1, "n": 10, "course": 3, "dist": 1400, "time": 85.0, "pop": 1, "prize": 800, "jockey": "大岩剛", "winner": "甲"}])
	s.trophies = [{"year": 1, "name": "翠原德比", "cls": 5, "horse": "甲"}, {"year": 1, "name": "三歲三冠", "cls": 6, "horse": "甲"}]
	s.champs = {"年度大獎賽": [1, "乙", 3]}
	s.bets = [{"race": 1, "kind": 0, "picks": [1], "amount": 40, "price": 3.0}]
	var money := s.money
	OldWorld.convert(s)
	check(h.record[0].name == "日本ダービー" and Course.LIST[h.record[0].course].name == "東京" and h.record[1].name == "大井 1勝クラス" and s.trophies[1].name == "三冠" and s.champs.has("有馬記念") and s.money == money + 40, "舊存檔換成日本的賽場與比賽")

## 訓練：規劃過的練法要勝過助手和硬操，賽前狀態也要更好
func _plans() -> void:
	var o := {}
	for p in ["plan", "helper", "hard", "light"]:
		var grew := 0.0
		var form := 0.0
		var hurt := 0
		for q in 150:
			var g := RandomNumberGenerator.new()
			g.seed = q
			var h := Horse.create(g, 43.0, 33.0)
			var was := h.overall()
			for w in 60:
				var left := 4 - w % 5      # 每五週比賽一次
				if h.retired:
					break
				if h.hurt > 0:
					hurt += 1
					Training.heal(h)
				elif left == 0:
					form += h.form() / (150.0 * 12.0)
					h.fatigue = minf(100.0, h.fatigue + 34.0)
					h.sharp = maxf(0.0, h.sharp - 18.0)
					h.idle = 0
				else:
					var k: String = ["speed", "stamina", "hill", "corner", "pair", "gate"][w % 6]
					match p:
						"plan": Training.apply(h, "rest" if left == 4 else k, [0, 0, 1, 2, 0][left], g)
						"helper": Training.apply(h, Training.choose(h), 1, g)
						"hard": Training.apply(h, k, 2, g)
						"light": Training.apply(h, k, 0, g)
			grew += (h.overall() - was) / 150.0
		o[p] = [grew, form, hurt / 150.0]
	print("練法 [成長, 賽前狀態, 傷休週數]：", o)
	check(o.plan[0] > o.helper[0] and o.plan[1] > o.helper[1], "有規劃的練法勝過助手")
	check(o.plan[0] > o.hard[0] and o.hard[2] > o.plan[2] * 5.0 and o.plan[0] > o.light[0], "硬操會受傷，只練輕的進步慢")
	check(o.plan[1] > 0.5, "認真調整可以到絕佳")
	var h := Horse.create(RandomNumberGenerator.new(), 43.0, 33.0)
	h.fatigue = 20.0
	for k in ["speed", "rest"]:
		var d := Training.change(h, k, 2)
		var was := [h.fatigue, h.mood, h.sharp]
		Training.apply(h, k, 2, RandomNumberGenerator.new())
		check(h.hurt > 0 or (is_equal_approx(h.fatigue, was[0] - d.power) and is_equal_approx(h.mood, was[1] + d.mood) and is_equal_approx(h.sharp, was[2] + d.sharp)), "按鈕上的預告和實際相同")

## 種馬系統：現役也能留後代、外面的收入、孩子成為對手、血統限制
func _studs() -> void:
	var s := Stable.fresh(51)
	s.money = 100000
	s.buy(1)
	s.set_name("銀河旅人")
	var h := s.horses[0]
	h.female = false
	h.age = 4
	check(not s.sires().has(h), "成績不夠的現役馬不能配種")
	for k in 2:
		h.record.append({"year": 1, "week": 3, "name": "有馬記念", "cls": RaceCalendar.Cls.G1, "place": 1, "n": 16, "prize": 0})
	check(s.sires().has(h) and StudBook.fee(s, h) == 300, "贏過 G1 的現役馬可以配種，身價 %d 萬" % StudBook.fee(s, h))
	var mum: Horse = s.dams()[-1]
	var tired := h.fatigue
	s.breed(h, mum)
	check(s.foals.size() == 1 and s.foals[0].horse.sire == "銀河旅人" and h.fatigue > tired and s.horses.has(h), "現役配種後留在馬房，稍微變累")
	h.at_stud = true
	h.auto = true
	s.week = 5
	var paid := 0
	for k in 16:
		h.fatigue = 0.0
		s.next_week()
	paid = s.book[h.name].income
	var n: int = s.book[h.name].crop.get(s.year, 0)
	check(n >= 4 and n <= 14 and paid == n * 300, "一季接了 %d 匹，收入 %d 萬" % [n, paid])
	var got := s.book[h.name].income as int
	s.next_week()
	check(s.book[h.name].income == got, "季節過了就沒有人來配")
	s.save()
	var t := Stable.load_file()
	check(t.book == s.book and t.horses[0].at_stud, "種馬資料能存檔")
	s.week = 48
	s.next_week()
	var heirs := s.rivals.filter(func(r): return r.get("sire", "") == h.name)
	check(heirs.size() >= 1 and s.book[h.name].runners == heirs.size(), "隔年有 %d 匹孩子成為對手" % heirs.size())
	var fee := StudBook.fee(s, h)
	Rivals.note(s, {"name": "天皇賞・春", "cls": RaceCalendar.Cls.G1}, [heirs[0].name], [heirs[0].name])
	check(StudBook.fee(s, h) > fee and s.proud.size() == 1 and Rivals.line(s, heirs[0].name).contains("父 銀河旅人"), "孩子贏 G1，身價從 %d 變 %d 萬" % [fee, StudBook.fee(s, h)])
	s.week = 26
	var sold := 0
	for y in 12:
		s.sd = 1000 + y
		sold += Auction.lots(s).filter(func(q): return q.horse.sire == h.name).size()
	check(sold > 5, "拍賣會看得到自家種馬的孩子（%d 匹）" % sold)
	var kid: Horse = s.horses.filter(func(q): return q.sire == h.name)[0]
	kid.name = "女兒"
	kid.female = true
	check(s.refuse_breed(h, kid) == "血緣太近，不能配種", "父女不能配種")
	var far := Horse.create(s.rng, 45.0, 30.0)
	far.name = "外孫"
	far.tree = ["銀河旅人", "", "", ""]
	check(not StudBook.too_close(far, kid) and StudBook.crossed(far, kid) == "銀河旅人", "祖父母輩重複會有加成")
	h.hurt = 3
	check(s.refuse_breed(h, mum) != "", "養傷時不能配種")
	h.hurt = 0
	h.at_stud = false
	got = s.book[h.name].income
	s.week = 8
	s.next_week()
	check(s.book[h.name].income == got, "關掉就不接外面的牝馬")
	Training.retire(h, "測試")
	s.cur = s.horses.find(h)
	s.keep_as_stud(h)
	h.age = StudBook.OLD
	s.week = 48
	s.next_week()
	check(not s.studs.has(h) and s.past.any(func(p): return p.name == h.name), "年老後離開牧場安享晚年")

## 拍賣會：重開一樣、能買能放棄、流標不收錢、1 歲馬隔年入廄
func _auctions() -> void:
	var s := Stable.fresh(31)
	s.money = 500000
	s.week = 26
	var a := Auction.lots(s)
	var b := Auction.lots(s)
	check(a.size() == Auction.LOTS and range(a.size()).all(func(k): return a[k].horse.to_dict() == b[k].horse.to_dict() and a[k].worth == b[k].worth), "同一場拍賣重開內容相同")
	check(a.all(func(q): return q.start <= q.worth and q.horse.sire != "" and Legends.has(q.horse.sire)), "每匹馬都有父親和起標價")
	var won := 0
	var back := 0
	var lost := 0
	for k in Auction.LOTS:
		var m := s.money
		var n := s.foals.size()
		var d := Auction.new(s, k)
		var cap: float = [0.0, d.lot.worth * 3.0][k % 2]      # 單號一路加價，雙號只看不出價
		var guard := 0
		while not d.over and guard < 500:
			guard += 1
			d.tick()
			if not d.over and d.who != -1 and d.ask() < cap:
				d.bid(guard % 5 == 0)
		check_quiet(guard < 500, "競標會結束")
		if Auction.settle(s, k, d):
			won += 1
			check_quiet(s.money == m - d.price and s.foals.size() == n + 1, "得標付款並登記幼駒")
		else:
			check_quiet(s.money == m and s.foals.size() == n, "沒得標不收錢")
			back += int(not d.sold())
			lost += int(d.sold())
	check(won >= 1 and lost >= 1, "得標 %d、被別人買走 %d、流標 %d" % [won, lost, back])
	check(s.sale_now().done.size() == Auction.LOTS, "拍過的不能重來")
	check(s.refuse_breed(s.public_studs[0], s.public_studs[3]) == "至少要有一匹是自己的馬", "買來的 1 歲馬不佔配種名額")
	s.buy(0)
	s.set_name("銀河旅人")
	s.save()
	var t := Stable.load_file()
	check(t.foals.size() == s.foals.size() and t.foals[0].get("bought", false) and t.sale == s.sale, "拍賣進度能存檔")
	var y := s.year
	var guard := 0
	while s.year == y and guard < 60:
		guard += 1
		s.train("rest", 0)
	check((s.horses + s.nursery).any(func(h): return h.name == "" and h.age == 2), "1 歲馬隔年滿 2 歲加入")
	var u := Stable.fresh(32)
	u.week = 15
	u.money = 90000
	var c := Auction.new(u, 0)
	c.limits = {}
	c.lot.reserve = 0
	c.bid()
	while not c.over:
		c.tick()
	check(Auction.settle(u, 0, c) and u.horses.size() == 1 and u.horses[0].age == 2, "2 歲馬買下馬上入廄")

## 傳說名馬與名鑑
func _legends() -> void:
	var font: Font = load("res://assets/ui_font.tres")
	for x in Legends.LIST:
		for ch in x[0] + x[1] + x[12]:
			check_quiet(font.has_char(ch.unicode_at(0)), "%s 缺字 %s" % [x[0], ch])
		check_quiet(x[11].all(func(r): return RaceList.BIG.any(func(q): return q[0] == r and (q[6] == 0 or x[2]))), "%s 的比賽都存在" % x[0])
		check_quiet(RaceHorse.COATS.has(x[3]) and x[10].all(func(t): return Traits.INFO.has(t)) and x[9].all(func(k): return Horse.ABILITIES.has(k)), "%s 的資料" % x[0])
	var s := Stable.fresh(5)
	s.buy(0)
	s.set_name("銀河旅人")
	check(s.check_name("ディープインパクト") != "", "不能取傳說名馬的名字")
	var seen := 0
	var all := 0
	var hit := {}
	for y in range(1, 9):
		for w in range(1, 49):
			s.year = y
			s.week = w
			for r in s.races():
				if Legends.LIST.any(func(x): return x[11].has(r.name)):
					all += 1
				var i := Legends.at(s, r)
				if i >= 0:
					seen += 1
					check_quiet(Legends.LIST[i][11].has(r.name), "只出現在成名的比賽")
					if hit.is_empty() and r.age == 0 and not r.filly:
						hit = {"year": y, "week": w, "race": r, "i": i}
	check(seen > all * 0.06 and seen < all * 0.2, "傳說名馬偶爾出現：%d 場中 %d 場" % [all, seen])
	s.year = hit.year
	s.week = hit.week
	var h := s.horse
	h.age = 4
	h.earned = 9000
	var x := s.prepare(hit.race)
	var n: String = Legends.LIST[hit.i][0]
	check(x.entries.filter(func(e): return e.name == n).size() == 1 and s.me(x) >= 0 and s.prepare(hit.race).entries.any(func(e): return e.name == n), "名馬在出馬表上，重看也一樣")
	var before: float = h.now[Legends.LIST[hit.i][9][0]]
	var rec := s.run(hit.race, x)
	check(s.legends.has(n) and s.report.has("legend") and h.now[Legends.LIST[hit.i][9][0]] > before, "同場後能力成長：%s" % " ".join(s.report.legend.lines))
	check(rec.setup.story.pre[0][0] == "s_legend", "播報會介紹傳說名馬")
	check(Dossier.open(s, n) == 2, "同場一次，名鑑解鎖兩項")
	var foe: String = x.entries.filter(func(e): return e.name != n and e.name != h.name)[0].name
	check(Dossier.open(s, foe) == 1 and Dossier.brief(s, foe).begins_with("實力"), "對手的資料解鎖一項")
	# 打敗名馬必定學會特性，相反的缺點會被克服
	h.traits.assign(["timid"])
	h.known.assign(["timid"])
	var k := Legends.find("オルフェーヴル")
	Legends.learn(h, k, 1, true, s.rng)
	check(h.traits.has("fighter") and h.known.has("fighter") and not h.traits.has("timid"), "打敗名馬學會特性，克服缺點")
	var a: float = h.cap.accel
	for q in 30:
		Legends.learn(h, k, 1, true, s.rng)
	check(h.traits.size() <= Legends.MAX_TRAITS and h.cap.accel <= 99.0 and h.now.accel <= h.cap.accel and h.cap.accel >= a, "重複同場不會無限成長")
	s.save()
	var t := Stable.load_file()
	check(t.legends == s.legends and t.horse.mentors == h.mentors and Array(t.horse.traits) == Array(h.traits), "傳說名馬的紀錄能存檔")

func check_quiet(ok: bool, text: String) -> void:
	if not ok:
		check(false, text)

## 馬券機率加總正確、限額有效、開獎正確
func _odds() -> void:
	var s := Stable.fresh(8)
	var r: Dictionary = s.races()[0]
	var x := s.prepare(r, false)
	check(s.me(x) == -1, "觀賽時沒有自己的馬")
	var o := Odds.new(x)
	var n := x.entries.size()
	var sum := [0.0, 0.0, 0.0, 0.0]
	for a in n:
		sum[0] += Betting.chance(o.p, 0, [a])
		sum[1] += Betting.chance(o.p, 1, [a])
		for b in range(a + 1, n):
			sum[2] += Betting.chance(o.p, 2, [a, b])
			for c in range(b + 1, n):
				sum[3] += Betting.chance(o.p, 3, [a, b, c])
	check(absf(sum[0] - 1.0) < 0.001 and absf(sum[1] - 3.0) < 0.001 and absf(sum[2] - 1.0) < 0.001 and absf(sum[3] - 1.0) < 0.001, "四種馬券的機率加總正確")
	check(Betting.hit([3, 1, 2], 2, [1, 3]) and not Betting.hit([3, 1, 2], 2, [1, 2]) and Betting.hit([3, 1, 2], 3, [2, 3, 1]) and Betting.hit([3, 1, 2], 1, [2]) and not Betting.hit([3, 1, 2], 0, [1]), "中獎判定")
	check(range(1, 4).all(func(k): return Training.cheer(k, 1, 0.5)[0] >= 8.0) and Training.cheer(9, 5, 0.03)[0] > 0.0 and Training.cheer(5, 9, 0.5)[0] > 0.0 and Training.cheer(9, 5, 0.5)[0] < 0.0 and Training.cheer(0, 1, 0.0)[0] < 0.0, "前三名、盡力、跑贏人氣都加心情")
	# 特性的有利不利看當天條件，賠率跟著變
	var e := x.entries[0]
	e.traits.assign(["dirt_tank"])
	x.course = Course.load_index(Course.LIST.find_custom(func(c): return c.surface == Course.Surface.DIRT))
	var dirt := Odds.new(x).p[0]
	check(FormGuide.fit(x, e, "dirt_tank")[0] == 1, "泥地坦克在泥地有利")
	x.course = Course.load_index(Course.LIST.find_custom(func(c): return c.surface == Course.Surface.TURF))
	check(FormGuide.fit(x, e, "dirt_tank")[0] == -1 and Odds.new(x).p[0] < dirt, "在草地不利，賠率也反映")
	for t in Traits.INFO:
		check(FormGuide.edge(x, e, t).size() == 2, "%s有賽前說明" % t)
	x = s.prepare(r, false)
	o = Odds.new(x)
	var mine := Horse.create(s.rng, 50, 20)
	mine.name = "自己的"
	mine.traits.assign(["burst", "corner"])
	mine.known.assign(["corner"])
	s.horses.append(mine)
	check(Dossier.traits(s, mine.entry()) == ["corner"] and Dossier.hidden(s, mine.entry()), "自己的馬只列出已發現的特性")
	s.horses.erase(mine)
	var before := s.money
	check(s.bet(r, o, 1, [o.by_rank[0]], 60) == "" and s.bet(r, o, 0, [0], 50) != "" and s.money == before - 60, "每週下注上限")
	var rec := s.watch(r, x)
	var b: Dictionary = s.report.bets[0]
	check(b.win == (rec.order.find(o.by_rank[0]) in [0, 1, 2]) and s.bets.is_empty() and s.races().size() > 0 and s.refuse(Horse.create(s.rng, 50, 20), r) != "", "觀賽後開獎，不能重看重買")

## 一天的天氣、騎師休養、播報背景
func _world() -> void:
	var W := RaceSetup.Weather
	var turned := 0
	var jumps := 0
	var bad_no := 0
	for w in range(1, 49):
		for c in RaceCalendar.VENUES.size():
			var d := RaceCalendar.day(3, 1, w, c)
			if d.size() != RaceCalendar.RACES:
				check(false, "一天要有 12 場")
			for k in range(1, 12):
				turned += int(d[k].weather != d[k - 1].weather)
				jumps += int(absf(d[k].wetness - d[k - 1].wetness) > 0.2)
		var seen := {}
		for r in RaceCalendar.week(3, 1, w):
			bad_no += int(r.no < 1 or r.no > 12 or seen.has([RaceCalendar.venue(r.course), r.no]))
			seen[[RaceCalendar.venue(r.course), r.no]] = true
	check(turned > 20 and jumps == 0, "天氣會在一天中改變 %d 次，濕度不會突然跳動" % turned)
	check(bad_no == 0, "場次編號不重複")
	var s := Stable.fresh(12)
	s.buy(0)
	s.set_name("測試馬")
	check(s.hurt_jockey("小野遙", 3) and s.hurt_jockey("石田勝", 3) and not s.hurt_jockey("大岩剛", 3), "至少留一位可以請的騎師")
	s.jockey = "小野遙"
	s.pick_jockey()
	check(s.jockey == "大岩剛", "騎師休養時自動換人")
	for k in 3:
		s.next_week()
	check(not s.out.has("小野遙"), "騎師傷癒復出")
	# 播報背景
	var r: Dictionary = s.races()[0]
	var x := s.prepare(r)
	var i := s.me(x)
	var foe := (i + 1) % x.entries.size()
	s.faced[x.entries[foe].name] = [4, 3]
	var q := Story.before(s, x, i, r)
	check(q.pre.map(func(z): return z[0]) == ["s_debut", "s_foe"] and q.foes == [foe], "介紹初次登場與宿敵")
	s.trophies.append({"year": s.year, "name": "皐月賞", "cls": 5, "horse": "測試馬"})
	s.trophies.append({"year": s.year, "name": "日本ダービー", "cls": 5, "horse": "測試馬"})
	check(Story.before(s, x, i, {"name": "菊花賞", "cls": 5}).pre[0][0] == "s_crown", "三冠只差一勝")
	x.story = q
	var rec := RaceSim.run(x)
	x.story.post = [["e_revenge", {"a": i, "b": foe}]]
	var o := Odds.new(x)
	var t := Commentary.new(rec, o, Director.new(rec, o, i)).lines.map(func(l): return l.text)
	check(t.any(func(l): return l.contains("宿敵" + x.entries[foe].name + "再次")) and t.any(func(l): return l.contains("初次登場")) and t.any(func(l): return l.contains("終於打敗")), "播報員說出背景")
	# 比賽中變天
	x.turn_at = 20.0
	x.turn_to = W.RAIN
	x.turn_wet = minf(1.0, x.wetness + 0.4)
	var wet := RaceSim.run(x)
	check(wet.times[wet.finish_order[0]] > rec.times[rec.finish_order[0]], "比賽中下雨，時間變慢 %.1f 秒" % (wet.times[wet.finish_order[0]] - rec.times[rec.finish_order[0]]))

## 對手的生涯
func _rivals() -> void:
	var s := Stable.fresh(91)
	s.buy(0)
	s.set_name("測試小馬")
	s.money = 100000
	var news := 0
	var close := 0
	var t0 := Time.get_ticks_msec()
	for w in 48 * 3:
		s.horse.done = true
		s.next_week()
		news += s.news.size()
		s.summary = {}
		var last := []
		for q in s.rivals:
			if q.has("cv") and q.cv.last == s.year * 48 + s.week - 1:
				last.append(q.name)
		close += last.size()
	print("對手三年：新聞 %d 則、每週平均 %.1f 匹出賽、%d 毫秒" % [news, close / 144.0, Time.get_ticks_msec() - t0])
	var top := Rivals.ranking(s)
	for q in top.slice(0, 5):
		print("  %s　%d 戰 %d 勝　G1 %d　重賞 %d　%d 萬　%s" % [q.name, q.starts, q.wins, q.g1, q.big, q.earned, q.best])
	check(news >= 60 and top.size() >= 8, "對手會自己比賽、有名馬榜")
	check(top[0].g1 >= top[4].g1 and top[0].starts <= 48, "名馬榜依 G1 排序、出賽次數合理")
	check(s.champs.size() >= 15 and s.champs.values().all(func(q): return q[0] >= s.year - 1), "每場重賞都有上一屆冠軍")
	check(s.save(), "對手戰績能存檔")
	var b := Stable.load_file()
	check(b.champs == s.champs and Rivals.ranking(b) == top, "對手戰績讀檔後相同")
	for q in b.rivals:      # 舊存檔沒有戰績
		q.erase("cv")
	b.champs = {}
	b.horse.done = true
	b.next_week()
	check(Rivals.line(b, "沒有這匹") == "", "舊存檔也能接著玩")
	# 介紹去年的冠軍；看完的比賽會記進戰績
	var r := {}
	for k in 48:
		for q in s.races(k):
			if r.is_empty() and q.cls == RaceCalendar.Cls.G1:
				r = q
	var x := s.prepare(r, false)
	s.champs[r.name] = [s.year - 1, x.entries[2].name, Rivals.seed_of(s, x.entries[2].name)]
	var a := Story.stars(s, x, r, -1)
	check(not a.is_empty() and a[0] == ["s_defend", {"a": 2}], "解說會介紹上一屆冠軍")
	s.champs[r.name][2] += 1
	check(not Story.stars(s, x, r, -1).has(["s_defend", {"a": 2}]), "同名的下一代不會被當成冠軍")
	var rec := s.watch(r, x)
	check(s.champs[r.name].slice(0, 2) == [s.year, x.entries[rec.order[0]].name], "看過的比賽會更新冠軍")

## 備份碼、新手提示、順暢度保險、音樂檔
func _extras() -> void:
	var s := Stable.fresh(55)
	s.buy(1)
	s.set_name("備份小馬")
	for w in 30:
		s.train("rest", 1)
		s.summary = {}
	s.save()
	var code := Stable.backup_code()
	var was := FileAccess.get_file_as_bytes(Stable.path)
	var b := Stable.read_code("我的備份：\n" + code.insert(200, "\n").insert(500, "  \n ") + "\n謝謝")
	check(b != null and b.horse.name == "備份小馬" and b.week == s.week and b.money == s.money and b.rng.state == s.rng.state, "備份碼能還原（%d 字，換行與空白不影響）" % code.length())
	check(Stable.read_code(code.left(-30)) == null and Stable.read_code("") == null and Stable.read_code("DREAMKEIBA1.") == null, "不完整的備份碼會被拒絕")
	check(Stable.read_code(code.substr(0, 300) + ("A" if code[300] != "A" else "B") + code.substr(301)) == null, "改壞一個字會被拒絕")
	check(FileAccess.get_file_as_bytes(Stable.path) == was and not FileAccess.file_exists(Stable.path + ".code"), "檢查備份碼不會動到存檔")
	var n := Stable.fresh(56)
	check(Coach.pick(n, "offers") == "offers", "新遊戲會出現提示")
	n.buy(1)
	n.taught = ["offers", "home"]
	n.horse.age = 3
	n.horse.fatigue = 60.0
	check(Coach.pick(n, "home") == "tired", "累的時候提示休息")
	n.horse.fatigue = 0.0
	check(Coach.pick(n, "home") == "race", "狀態好時提示出賽")
	Coach.skip_all(n)
	check(Coach.TIPS.keys().all(func(k): return Coach.pick(n, k) == ""), "看過的提示不再出現")
	var q := Smooth.new()
	q.view = root
	Smooth.auto = 0
	Prefs.put_num("quality", 0)
	q.apply()
	for k in 60 * 20:
		q.watch(1.0 / 60)
	check(Smooth.auto == 0, "跑得順時不降畫質")
	for k in 30 * 12:
		q.watch(1.0 / 30 if k != 5 else 0.6)
	check(Smooth.auto >= 1 and root.scaling_3d_scale < 0.9, "跑不動時會降低解析度")
	Smooth.auto = 0
	check(Smooth.target(120.0) == 120 and Smooth.target(60.0) == 60, "螢幕支援就用 120 幀")
	Engine.max_fps = 120
	q._rest = 0.0
	for k in 120 * 8:
		q.watch(1.0 / 118)
	check(not Smooth.slow, "120 幀跑得順就維持")
	for k in 80 * 8:
		q.watch(1.0 / 80)
	check(Smooth.slow and Engine.max_fps == 60 and Smooth.auto == 0, "跟不上 120 幀先退回 60 幀，不降畫質")
	Smooth.slow = false
	Prefs.put_num("auto_level", 0)
	Smooth.auto = -1
	q.free()
	root.scaling_3d_scale = 1.0
	check(Music.BARN.all(func(m): return ResourceLoader.exists("res://assets/music/%s.ogg" % m)) and ResourceLoader.exists("res://assets/music/fanfare.ogg") and ResourceLoader.exists("res://assets/music/ceremony.ogg"), "音樂檔齊全")
