extends SceneTree
## godot --headless --path . -s tests/test_race.gd
var bad := 0

func check(ok: bool, what: String) -> void:
	print(("通過  " if ok else "失敗  ") + what)
	if not ok:
		bad += 1

func make(sd: int, course := -1) -> RaceSetup:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	return RaceSetup.random(rng, course)

func _init() -> void:
	_geometry()
	_races()
	_style_spread()
	_tactics()
	_fallen_jockey()
	_two_jumps()
	_runaway()
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)

func _geometry() -> void:
	var worst := 0.0
	for ci in Course.LIST.size():
		var c := Course.load_index(ci)
		var tag := "%s%s" % [c.name, Course.label(ci)]
		var turn := 0.0
		for x in c.segs:
			turn += x[0] / x[1] if x[1] > 0.0 else 0.0
		check(absf(turn - TAU) < 0.01 and c.loop(c.lap - 0.001, 0.0)[0].distance_to(Vector2.ZERO) < 0.6 and c.straight >= c.home, "%s 繞一圈會接回終點" % tag)
		for d in [0] + c.dists:
			c.start_from(float(d))
			var ok := true
			var far := float(d) + 60.0 if d > 0 else c.lap - 1.0
			var prev: Array = c.locate(0.0, 3.0)
			for k in range(1, int(far)):
				var x: Array = c.locate(float(k), 3.0)
				var gap: float = (x[0] as Vector2).distance_to(prev[0])
				# rem 變大是往回走，方向應與前進角相反
				var back: Vector2 = ((x[0] as Vector2) - (prev[0] as Vector2)).normalized()
				if fposmod(k, c.lap) < 1.0:      # 一圈的接縫
					worst = maxf(worst, absf(gap - 1.0))
				elif gap > 1.0 + 3.0 / minf(c.tight, 60.0) + 0.01 or gap < 0.99 or back.dot(Vector2.from_angle(x[1])) > -0.99:
					ok = false
				prev = x
			check(ok, "%s %d 路線連續且方向正確" % [tag, d])
			if d > 0:
				check(c.radius_at(d) == 0.0 and c.radius_at(d - 40.0) == 0.0, "%s %dm 從直線起跑" % [tag, d])
				check(c.join == INF or (d - c.join > 1.0 and d - c.join < 450.0), "%s %dm 延伸道長度合理 %.0f" % [tag, d, d - c.join])
	check(worst < 0.6, "一圈的接縫小於 0.6 公尺（%.2f）" % worst)

func _races() -> void:
	var same := true
	var complete := true
	var sorted := true
	var overlap := 0
	var samples := 0
	var jump := 0.0
	for k in 40:
		var r := make(5000 + k)
		var x := RaceSim.run(r)
		if k < 8:
			var y := RaceSim.run(make(5000 + k))
			same = same and x.s == y.s and x.lat == y.lat and x.order == y.order and str(x.events) == str(y.events)
		var out := 0
		for i in x.n:
			var z := x.state_at(i, x.length())
			if x.times[i] < 0.0:
				out += 1
				complete = complete and z in [RaceSim.State.DOWN, RaceSim.State.LOOSE]
		complete = complete and x.order.size() + out == x.n
		for q in range(1, x.finish_order.size()):
			sorted = sorted and x.times[x.finish_order[q]] >= x.times[x.finish_order[q - 1]]
		for f in range(0, x.frames, 5):
			for a in x.n:
				if f > 0:
					jump = maxf(jump, absf(x.s[f * x.n + a] - x.s[(f - 1) * x.n + a]))
				for b in range(a + 1, x.n):
					if x.state[f * x.n + a] >= 2 or x.state[f * x.n + b] >= 2:
						continue
					samples += 1
					if absf(x.s[f * x.n + a] - x.s[f * x.n + b]) < 1.6 and absf(x.lat[f * x.n + a] - x.lat[f * x.n + b]) < 0.55:
						overlap += 1
	var wide := 0.0
	for k in 20:
		var x := RaceSim.run(make(6000 + k, 0))
		for i in x.n:
			wide += x.sample(x.lat, i, 35.0) / x.n / 20.0
	check(wide < 6.0, "前段直線後馬群向內欄靠攏（平均 %.1f m）" % wide)
	check(same, "相同種子得到完全相同的比賽")
	check(complete, "每匹馬不是完賽就是有原因退賽")
	check(sorted, "衝線順序與時間一致")
	check(jump < 2.6, "沒有瞬間移動（每 0.1 秒最多 %.2f m）" % jump)
	check(overlap < samples * 0.0005, "馬身重疊極少（%d / %d）" % [overlap, samples])

## 落馬的騎師躺在地上時，後面的馬要繞開
func _fallen_jockey() -> void:
	var seen := 0
	var near := 0
	var passed := 0
	for sd in [4226, 4807, 5220]:
		for far in [60.0, 45.0]:
			var sim := RaceSim.new()
			sim._prepare(make(sd))
			while sim.t < 20.0:
				sim._step()
			var i := sim.ord[1]
			var at := [sim.s[i] + far, sim.lat[sim.ord[sim.n / 2]], i]
			sim.fallen.append(at)
			seen += 1
			for k in 120:
				var was := sim.s.duplicate()
				sim._step()
				for j in sim.n:
					if j != i and was[j] < at[0] and sim.s[j] >= at[0]:
						passed += 1
						near += int(absf(sim.lat[j] - at[1]) < 0.9)
	print("地上的騎師 %d 次：%d 匹馬經過，%d 匹太近" % [seen, passed, near])
	check(passed > 30 and near <= passed / 20, "後面的馬會繞開騎師")

func _style_spread() -> void:
	var sum := [0.0, 0.0, 0.0, 0.0]
	var cnt := [0, 0, 0, 0]
	for k in 60:
		var r := make(9000 + k)
		var x := RaceSim.run(r)
		var o := x.ranking(x.times[x.finish_order[0]] * 0.5)
		for p in x.n:
			var z: int = r.entries[o[p]].style
			sum[z] += float(p) / (x.n - 1)
			cnt[z] += 1
	var m := []
	for z in 4:
		m.append(sum[z] / cnt[z])
	check(m[0] + 0.1 < m[1] and m[1] + 0.1 < m[2] and m[2] + 0.1 < m[3], "中段位置 逃<先<差<追 %s" % str(m.map(func(q): return snappedf(q, 0.01))))

func _tactics() -> void:
	var lat := [0.0, 0.0]
	var pos := [0.0, 0.0]
	for k in 40:
		for m in 2:
			var r := make(7000 + k)
			var e := r.entries[k % r.entries.size()]
			e.route = RaceEntry.Route.OUTSIDE if m else RaceEntry.Route.RAIL
			var x := RaceSim.run(r)
			lat[m] += x.sample(x.lat, k % x.n, 45.0) / 40.0
			r = make(7000 + k)
			e = r.entries[k % r.entries.size()]
			e.position = RaceEntry.Position.BACK if m else RaceEntry.Position.FRONT
			x = RaceSim.run(r)
			pos[m] += x.ranking(45.0).find(k % x.n) / 40.0
	check(lat[1] > lat[0] + 1.0, "走外戰術比貼內更靠外 %.1f / %.1f m" % [lat[1], lat[0]])
	check(pos[1] > pos[0] + 3.0, "殿後戰術比搶前更靠後 %.1f / %.1f 名" % [pos[1], pos[0]])

## 大逃：中途遠遠甩開，結局有好有壞，而且只有願意領放時才會發生
func _runaway() -> void:
	var far := 0
	var won := 0
	var sunk := 0
	var plain := 0
	var total := 0
	for k in range(1, 41):
		for m in 2:
			var r := make(k)
			if r.distance < RaceSim.AWAY_FROM:
				break
			for q in r.entries:
				q.traits.erase("runaway")
			var e := r.entries[3]
			e.traits.assign(["runaway"])
			e.style = RaceEntry.Style.ESCAPE
			for a in ["speed", "stamina", "accel", "power"]:
				e.set(a, e.get(a) + 7.0)
			if m == 1:      # 戰術要牠待在後面
				e.position = RaceEntry.Position.MID
			var x := RaceSim.run(r)
			var seen := x.events.filter(func(q): return q.type == "runaway").size()
			if m == 1:
				plain += seen
				continue
			total += 1
			far += seen
			var p := x.order.find(3)
			won += int(p == 0)
			sunk += int(p > 5)
	check(far > total * 0.6, "大逃的馬會甩開十個馬身：%d／%d 場" % [far, total])
	check(won > total * 0.15 and won < total * 0.6 and sunk > total * 0.1, "不是一路逃到底，就是垮掉：贏 %d、第六名以後 %d" % [won, sunk])
	check(plain == 0, "改變戰術待在後面時不會大逃")
	var rare := 0
	var runners := 0
	for k in 6000:
		var g := RandomNumberGenerator.new()
		g.seed = k
		var e := RaceEntry.random(g)
		rare += int(e.has("runaway"))
		runners += int(e.style == RaceEntry.Style.ESCAPE)
	check(rare > 15 and rare < 90, "大逃很少見：6000 匹中 %d 匹（逃馬 %d 匹）" % [rare, runners])

## 前方接連兩匹倒地：每一匹都要處理，不能直接穿過第二匹；同一匹只算一次
func _two_jumps() -> void:
	var sim := RaceSim.new()
	sim._prepare(make(4226))
	while sim.t < 20.0:
		sim._step()
	var b: int = sim.ord[sim.n - 1]
	sim.agi[b] = 1.2
	sim.v[b] = 16.0
	var count := func() -> int: return sim.rec.events.filter(func(e): return e.a == b and e.type in ["jump_over", "pileup"]).size()
	sim._hurdle(b, sim.ord[0])
	sim._hurdle(b, sim.ord[0])
	var one: int = count.call()
	sim._hurdle(b, sim.ord[1])
	var early: int = count.call()
	sim.t += 1.0
	sim._hurdle(b, sim.ord[1])
	check(one == 1 and early == 1 and count.call() == 2, "連續兩匹倒地的馬會各跳一次")
