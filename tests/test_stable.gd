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
	var weeks := 0
	var pops := [0, 0]
	var plan := [0, 0]
	for g in many:
		var s := Stable.fresh(base * 1000 + g)
		s.buy(1)
		s.set_name(["櫻花吹雪", "小麻糬"][g % 2])
		var guard := 0
		while s.year <= years and guard < 400:
			guard += 1
			weeks += 1
			if s.horse.retired or s.must_sell():
				retired += int(s.horse.retired)
				s.part("測試")
				if s.over():
					broke += 1
					break
				s.buy(1 if s.money > 700 else 0)
				s.set_name("接班%d" % s.past.size())
			var y := s.year
			var was := s.horse.hurt
			_play(s)
			if not yr.has(y):
				yr[y] = {"starts": 0, "wins": 0, "earned": 0, "big": 0, "g1": 0, "money": 0, "level": 0.0, "n": 0}
			if not s.summary.is_empty():
				yr[y].starts += s.summary.starts
				yr[y].wins += s.summary.wins
				yr[y].earned += s.summary.earned
				yr[y].big += s.summary.trophies.size()
				yr[y].g1 += s.summary.trophies.filter(func(t): return t.cls == RaceCalendar.Cls.G1).size()
				yr[y].money += s.money
				yr[y].level += s.horse.overall()
				yr[y].n += 1
				s.summary = {}
			hurts += int(s.horse.hurt > 0 and was == 0)
	print("\n%d 個生涯，%d 週，受傷 %d 次，引退 %d，破產 %d" % [many, weeks, hurts, retired, broke])
	for y in yr:
		var q: Dictionary = yr[y]
		var n := maxf(1.0, q.n)
		print("第 %d 年：出賽 %.1f　勝 %.1f　重賞以上 %.2f　其中 G1 %.2f　獎金 %d　年底資金 %d　實力 %.1f" % [y, q.starts / n, q.wins / n, q.big / n, q.g1 / n, q.earned / n, q.money / n, q.level / n])
	check(yr.has(years) and yr[years].n > 0, "能玩完 %d 年" % years)
	check(yr[1].starts / maxf(1.0, yr[1].n) >= 6.0, "第一年出賽場數足夠")
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)

## 電腦玩家：累了就休息，狀態好就選最有勝算的比賽，其餘練最弱的能力
func _play(s: Stable) -> void:
	var h := s.horse
	if h.hurt > 0:
		s.train("rest", 0)
		return
	if h.fatigue > 48.0 or h.mood < 40.0:
		s.train("rest", 0)
		return
	if h.fatigue < 30.0 and h.idle >= 1:
		var ok := s.races().filter(func(r): return RaceCalendar.refuse(h, r) == "" and s.money > 200)
		ok = ok.filter(func(r): return h.overall() > RaceCalendar.LEVEL[r.cls] - 6.0 and (r.dist < 2300 or h.now.stamina > 50.0))
		if not ok.is_empty():
			var r: Dictionary = ok[0]
			s.jockey = "小野遙"
			for j in Jockeys.LIST:
				if Jockeys.usable(j, h) and s.money > Jockeys.LIST[j][4] * 12:
					s.jockey = j
			var rec := s.run(r, s.prepare(r))
			_check_report(s, rec)
			return
	var best := "speed"
	var low := 99.0
	for k in Training.KINDS:
		if k == "rest":
			continue
		var a: String = Training.KINDS[k][2].keys()[0]
		var x: float = h.now[a] + {"speed": -6.0, "stamina": -6.0, "power": 2.0, "agility": 4.0, "gate": 6.0, "spirit": 6.0}.get(a, 0.0)
		if x < low:
			low = x
			best = k
	s.train(best, 1)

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
	check(s.rivals.size() == Stable.RIVALS and s.offers.size() == 3, "新遊戲")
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
