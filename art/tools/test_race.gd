extends SceneTree
## 用玩法端的真實比賽資料驗證 RaceHorse 與 CourseVisual。需在完整專案內執行。
## 用法：godot --headless --path . -s res://art/tools/test_race.gd -- course | slip | jump
const SOLE := Vector3(0, -.075, .03)
const FEET := ["HoofF.L", "HoofF.R", "HoofH.L", "HoofH.R"]
var bad := 0
func check(ok: bool, t: String) -> void: print("  ok  " if ok else " FAIL ", t); bad += int(not ok)
func race(sd: int, ci: int) -> RaceRecording:
	var rng := RandomNumberGenerator.new(); rng.seed = sd; return RaceSim.run(RaceSetup.random(rng, ci))
func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	if a.is_empty() or "course" in a: await _course()
	if a.is_empty() or "slip" in a: _slip()
	if a.is_empty() or "jump" in a: _jump()
	print("失敗：", bad); quit(1 if bad else 0)

func _course() -> void:
	for ci in Course.LIST.size():
		var c := Course.load_index(ci); var v := CourseVisual.new(); root.add_child(v); v.build(c, c.dists[0], 16)
		var gap := 0.0; var grade := 0.0; var face := 1.0
		for i in 2000:
			var rem: float = c.lap * i / 2000.0; gap = maxf(gap, v.point(rem, 3.0).distance_to(v.point(rem + c.lap / 2000.0, 3.0)))
			if c.slope_at(rem) == c.slope_at(rem + .5) and c.slope_at(rem) == c.slope_at(rem - .5) and c.slope_at(rem) != 0.0: grade = maxf(grade, absf((v.height(rem - .5) - v.height(rem + .5)) - c.slope_at(rem)))
			var go := (v.point(rem - .5, 0.0) - v.point(rem + .5, 0.0)).normalized(); face = minf(face, v.place(rem, 0.0).basis.z.dot(go))
		check(gap < c.lap / 2000.0 * 1.12 and absf(v.height(0.0) - v.height(c.lap - .001)) < .01, "%s 一圈連續，最大間距 %.2f m" % [c.name, gap])
		check(grade < .0005, "%s 坡度與 Course 一致，誤差 %.5f" % [c.name, grade]); check(face > .999, "%s 朝向與前進方向一致 %.4f" % [c.name, face])
		# 任何物件都不能長在賽道上：以賽道中心線到樹的距離檢查
		var near := INF; var up := 0; var n := 0
		for p in v.tree_spots:
				for k in 220: var q := v.point(c.lap * k / 220.0, c.width * .5); near = minf(near, Vector2(p.x - q.x, p.z - q.z).length())
		check(near > c.width * .5 + 10.0, "%s 樹離賽道邊緣至少 %.1f m" % [c.name, near - c.width * .5])
		var mi: MeshInstance3D = v.find_children("*", "MeshInstance3D", true, false)[0]
		for q: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]: n += 1; up += int(q.y > .5)
		check(up == n, "%s 地面法線朝上" % c.name)
		var st := v._stand_a() < c.home and v._stand_b() > -(c.straight - c.home); check(st, "%s 看台在直線範圍內（%.0f 到 %.0f m）" % [c.name, v._stand_a(), v._stand_b()])
		for w in 7: v.set_weather(w, .5, .5, .5, 1.0); var cam := Camera3D.new(); root.add_child(cam); v.update(.5, cam, 100.0); v.update(.6, cam, 100.0); cam.free()
		v.free(); await process_frame

func _slip() -> void:
	for q in [[3, 0], [5, 1], [8, 3]]:
		var rec := race(q[0], q[1]); var mo := HorseMotion.new(rec); var sm := HorseMotion.Sample.new(); var worst := 0.0; var wt := 0.0; var over := 0; var steps := 0; var jump := 0.0
		for i in [0, 4, 9]:
			var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.bind(rec, i); var sk := h.visual.horse_skel; var run := {}; var ids := FEET.map(func(b): return sk.find_bone(b)); var t := 0.0; var prev := PackedVector3Array()
			while t < rec.length() - .1:
				if t > 14.0 and t < rec.length() - 30.0 and fmod(t, 20.0) > 5.0: t += 1.0 / 60; mo.sample(i, t, sm); h.apply(sm, t); run.clear(); prev.clear(); continue   # 中段抽樣
				mo.sample(i, t, sm); h.apply(sm, t); var s := rec.sample(rec.s, i, t)
				var pose := PackedVector3Array()
				for b in ids:
					var w: Vector3 = sk.get_bone_global_pose(b) * SOLE; pose.append(w)
					if w.y < .006 and sm.speed > 1.0:
						if not run.has(b): run[b] = [w.z + s, 0.0]
						run[b][1] = maxf(run[b][1], absf(w.z + s - run[b][0]))
						if run[b][1] > worst: worst = run[b][1]; wt = t
					elif run.has(b): steps += 1; over += int(run[b][1] > .08); run.erase(b)
				for k in prev.size(): jump = maxf(jump, pose[k].distance_to(prev[k]))
				prev = pose; t += 1.0 / 60
			h.free()
		check(float(over) / steps < .01 and jump < .75, "%s：%d 次著地，滑動超過 8 cm 的 %d 次，最大 %.0f mm（%.1f 秒），蹄單格位移 %.2f m" % [rec.setup.course.name, steps, over, worst * 1000, wt, jump])

## 真正的跳越極少（數百場才一次），所以拿真實比賽的里程與速度，在兩匹前後相距 1.6 到 2.4 m 的時刻注入事件
func _jump() -> void:
	var seen := 0
	for sd in 4:
		var rec := race(sd + 1, sd); var found := 0; var at := 20.0 + sd * 3.0
		while found < 3 and at < rec.length() - 20.0:
			at += .1; var pick := []
			for a in rec.n:
				for b in rec.n:
					var d := rec.sample(rec.s, b, at) - rec.sample(rec.s, a, at)
					if pick.is_empty() and d > 1.6 and d < 2.4 and rec.state_at(a, at) == 0: pick = [a, b]
			if pick.is_empty(): continue
			rec.events.append({t = at, type = "jump_over", a = pick[0], b = pick[1], sev = 0.0, s = 0.0}); found += 1; seen += 1
			var mo := HorseMotion.new(rec); var sm := HorseMotion.Sample.new(); var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[pick[0]], 1, rec.n); h.bind(rec, pick[0])
			var hs := rec.sample(rec.s, pick[1], at); var t := at - 6.0; var clear := 9.0; var apex := 9.0
			while t < at + 2.0:
				mo.sample(pick[0], t, sm); h.apply(sm, t); var s := rec.sample(rec.s, pick[0], t)
				for b in FEET:
					var w: Vector3 = h.visual.horse_skel.get_bone_global_pose(h.visual.horse_skel.find_bone(b)) * SOLE; if absf(w.z + s - hs) < .8: clear = minf(clear, w.y)
				if h.visual.gait == HorseVisual.Gait.JUMP and absf(h.visual._lock - HorseVisual.JUMP_APEX) < .03: apex = minf(apex, absf(s - hs))
				t += 1.0 / 120
			check(clear > .50, "%s %.1f 秒、%.1f m/s：障礙 ±0.8 m 內蹄底最低 %.2f m，頂點偏差 %.2f m" % [rec.setup.course.name, at, rec.sample(rec.v, pick[0], at), clear, apex]); h.free(); rec.events.pop_back(); at += 6.0
	check(seen >= 8, "共測 %d 次" % seen)
