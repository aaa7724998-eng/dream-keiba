extends SceneTree
## 比賽資料接到美術的馬之後是否正確：跳過倒地的馬、跌倒、騎師落馬、出閘。
## godot --headless --path . -s res://tests/test_art_link.gd
const SOLE := Vector3(0, -0.075, 0.03)
const HOOVES := ["HoofF.L", "HoofF.R", "HoofH.L", "HoofH.R"]
var bad := 0

func check(ok: bool, text: String) -> void:
	print("通過  " if ok else "失敗  ", text)
	bad += int(not ok)

func _init() -> void:
	_run()

func _run() -> void:
	await process_frame
	for k in [4622, 5370, 6060, 6079, 6091]:   # 有馬跌倒、後方的馬跳過
		await _race(k, "jump_over")
	for k in [4226, 4234, 6056]:         # 騎師落馬
		await _race(k, "unseated")
	print("全部通過" if bad == 0 else "失敗：%d" % bad)
	quit(int(bad > 0))

func _race(k: int, kind: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = k
	var setup := RaceSetup.random(rng)
	var rec := RaceSim.run(setup)
	var m := HorseMotion.new(rec)
	var found := false
	for e in rec.events:
		if e.type != kind:
			continue
		found = true
		var h := RaceHorse.new()
		root.add_child(h)
		h.setup(setup.entries[e.a], 1)
		h.bind(rec, e.a)
		await process_frame
		if kind == "jump_over":
			_jump(k, rec, m, h, e)
		else:
			_unseat(k, m, h, e)
		if e == rec.events.filter(func(x): return x.type == kind)[0]:
			_start(k, m, h, e.a)
		h.queue_free()
	check(found, "%d 有 %s" % [k, kind])

func _jump(k: int, rec: RaceRecording, m: HorseMotion, h: RaceHorse, e: Dictionary) -> void:
	var s := HorseMotion.Sample.new()
	var sk: Skeleton3D = h.visual.horse_skel
	var low := 9.0
	var t: float = e.t - 6.0
	while t < e.t + 1.2:
		m.sample(e.a, t, s)
		h.apply(s, t)
		var gap := rec.sample(rec.s, e.a, t) - rec.sample(rec.s, e.b, t)
		for n in HOOVES:
			var p: Vector3 = sk.get_bone_global_pose(sk.find_bone(n)) * SOLE
			if absf(gap + p.z) < 0.6 and absf(gap) < 1.9 and t >= e.t:      # 倒地後、馬身越過的期間
				low = minf(low, p.y)
		t += 1.0 / 60.0
	check(low > 0.5 and low < 9.0, "%d %d 號跳過 %d 號，蹄底最低 %.2f m" % [k, e.a + 1, e.b + 1, low])
	m.sample(e.b, e.t, s)
	check(s.gait == HorseMotion.Gait.FALL, "%d %d 號已倒地" % [k, e.b + 1])

func _unseat(k: int, m: HorseMotion, h: RaceHorse, e: Dictionary) -> void:
	var s := HorseMotion.Sample.new()
	var t: float = e.t - 4.0
	var before := false
	while t < e.t + 3.0:
		m.sample(e.a, t, s)
		h.apply(s, t)
		before = before or (t < e.t - 0.05 and h.visual.is_unseated())
		t += 1.0 / 60.0
	check(not before and h.visual.is_unseated() and h.visual.gait == HorseVisual.Gait.GALLOP, "%d %d 號騎師落馬後，馬繼續跑" % [k, e.a + 1])

func _start(k: int, m: HorseMotion, h: RaceHorse, i: int) -> void:
	var s := HorseMotion.Sample.new()
	var t := 0.0
	var seen := false
	while t < 8.0:
		m.sample(i, t, s)
		h.apply(s, t)
		seen = seen or h.visual.gait == HorseVisual.Gait.START
		t += 1.0 / 60.0
	check(seen and h.visual.gait == HorseVisual.Gait.GALLOP and not h.visual.is_unseated(), "%d 出閘後接上奔跑，騎師在馬背上" % k)
