extends SceneTree
## 用玩法端的真實比賽資料驗證 RaceHorse 與 CourseVisual。需在完整專案內執行。
## 用法：godot --headless --path . -s res://art/tools/test_race.gd -- course | slip | jump | leave | show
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
	if a.is_empty() or "chute" in a: await _chutes()
	if a.is_empty() or "slip" in a: _slip()
	if a.is_empty() or "jump" in a: _jump()
	if a.is_empty() or "leave" in a: _leave()
	if a.is_empty() or "show" in a: _show()
	if a.is_empty() or "pre" in a: _pre()
	if a.is_empty() or "post" in a: _post()
	if a.is_empty() or "manner" in a: _manner()
	if a.is_empty() or "sky" in a: _sky()
	if a.is_empty() or "face" in a: _face()
	if a.is_empty() or "stable" in a: _stable()
	if a.is_empty() or "auction" in a: _auction()
	if a.is_empty() or "training" in a: _training()
	if a.is_empty() or "flow" in a: await _flow()
	if a.is_empty() or "bank" in a: _bank()
	if a.is_empty() or "people" in a: _people()
	if a.is_empty() or "mud" in a: _mud()
	print("失敗：", bad); quit(1 if bad else 0)

func _course() -> void:
	for ci in Course.LIST.size():
		var c := Course.load_index(ci); if c.has_method("start_from"): c.call("start_from", float(c.dists[0]))
		var v := CourseVisual.new(); root.add_child(v); v.build(c, c.dists[0], 16); v._ring = true; var tag := "%s%s" % [c.name, "泥" if c.surface else "草"]
		var gap := 0.0; var grade := 0.0; var face := 1.0
		for i in 2000:
			var rem: float = c.lap * i / 2000.0; gap = maxf(gap, v.point(rem, 3.0).distance_to(v.point(rem + c.lap / 2000.0, 3.0)))
			if c.slope_at(rem) == c.slope_at(rem + .5) and c.slope_at(rem) == c.slope_at(rem - .5) and c.slope_at(rem) != 0.0: grade = maxf(grade, absf((v.height(rem - .5) - v.height(rem + .5)) - c.slope_at(rem)))
			var go := (v.point(rem - .5, 0.0) - v.point(rem + .5, 0.0)).normalized(); face = minf(face, v.place(rem, 0.0).basis.z.dot(go))
		check(gap < c.lap / 2000.0 * 1.12 and absf(v.height(0.0) - v.height(c.lap - .001)) < .01, "%s 一圈連續，最大間距 %.2f m" % [tag, gap])
		check(grade < .0005, "%s 坡度與 Course 一致，誤差 %.5f" % [tag, grade]); check(face > .999, "%s 朝向與前進方向一致 %.4f" % [tag, face])
		# 任何物件都不能長在賽道上：以賽道中心線到樹的距離檢查
		var near := INF; var up := 0; var n := 0
		for p in v.tree_spots:
				for k in 220: var q := v.point(c.lap * k / 220.0, c.width * .5); near = minf(near, Vector2(p.x - q.x, p.z - q.z).length())
		check(near > c.width * .5 + 10.0, "%s 樹離賽道邊緣至少 %.1f m" % [tag, near - c.width * .5])
		var mi: MeshInstance3D = v.find_children("*", "MeshInstance3D", true, false)[0]
		var ga := mi.mesh.surface_get_arrays(0)      # 場外遠山可以有陡壁，但不能翻面
		for k in ga[Mesh.ARRAY_NORMAL].size(): n += 1; up += int(ga[Mesh.ARRAY_NORMAL][k].y > (.5 if ga[Mesh.ARRAY_TEX_UV][k].y < c.width + 170.0 else .2))
		check(up == n, "%s 地面法線朝上" % tag)
		var st := v._stand_a() < c.home and v._stand_b() > -(c.straight - c.home); check(st, "%s 看台在直線範圍內（%.0f 到 %.0f m）" % [tag, v._stand_a(), v._stand_b()])
		# 觀眾不能站到賽道或圍場步道上；人數隨密度遞增
		var gap2 := INF; for g in v.crowd._groups: var b: AABB = g.nodes[0].custom_aabb; gap2 = minf(gap2, minf(absf(b.position.z + 1.0), absf(b.end.z - 1.0)) - v._sw)
		var inv := v.paddock.global_transform.affine_inverse(); var gap3 := INF
		for g in v.paddock.crowd._groups:
			for p in g.spots: var l: Vector3 = inv * p; gap3 = minf(gap3, Vector2(maxf(absf(l.x) - PaddockVisual.HALF, 0.0), l.z).length() - PaddockVisual.R - PaddockVisual.WIDE * .5)
		var heads := []; for d in [0.0, .1, .3, .65, .95]: v.set_crowd(d); heads.append(v.crowd.people() + v.paddock.crowd.people())
		check(gap2 > 7.0 and gap3 > 1.0, "%s 觀眾離賽道 %.1f m、離圍場步道 %.1f m" % [tag, gap2, gap3]); check(heads[0] == 0 and heads[1] < heads[2] and heads[2] < heads[3] and heads[3] < heads[4], "%s 人數 %s" % [tag, heads])
		v.set_banners([{number = 3, name = "測試", count = 5, a = Color.RED, b = Color.WHITE}]); for m in 6: v.set_mood(m)
		# 夜賽依賽場自動開啟；照明塔離賽道夠遠
		check((v._night > 0.0) == c.night and (v._lamps != null) == c.night, "%s 夜間照明 %s" % [tag, "開" if c.night else "關"]); v.set_night(true); var clear := INF; var halo: MultiMeshInstance3D = v._lamps.find_children("*", "MultiMeshInstance3D", true, false)[0]
		for p in v.lamp_spots:
			for k in 220: var q := v.point(c.lap * k / 220.0, c.width * .5); clear = minf(clear, Vector2(p.x - q.x, p.z - q.z).length())
		check(clear > c.width * .5 + 15.0 and halo.multimesh.instance_count >= v.lamp_spots.size(), "%s 照明塔 %d 座，離賽道至少 %.1f m" % [tag, v.lamp_spots.size(), clear - c.width * .5])
		v.set_night(c.night)
		# 遠景不得進入賽道與鏡頭範圍（外欄外 34 m 以內），高度低於看台屋頂的才算
		var sc: MeshInstance3D = v.get_node_or_null("Scenery"); var hit := 0; var sn: CourseScenery = v.scenery
		if sc:
			for p in sc.mesh.get_faces():
				if p.y > 18.0: continue
				var o := sn.out_of(p); if o < 30.0 and o > -30.0 - (c.width + v._sw - c.width) or v.in_chute(p, 4.0): hit += 1
		check(sc != null and hit == 0, "%s 遠景（%s）離開賽道與延伸道，侵入 %d 點" % [tag, sn.t.id, hit])
		var worst := INF; for k in sn.homes.size(): if k % 3 == 0 or c.surface: worst = minf(worst, -1.0 if v.in_chute(sn.homes[k], 6.0) else sn.out_of(sn.homes[k]))
		check(worst > 20.0, "%s 民宅與馬房 %d 棟，離外欄至少 %.0f m" % [tag, sn.homes.size(), worst])
		for w in 7: v.set_weather(w, .5, .5, .5, 1.0); var cam := Camera3D.new(); root.add_child(cam); v.update(.5, cam, 100.0); v.update(.6, cam, 100.0); cam.free()
		v.free(); await process_frame

## 起跑延伸道：地面沒有被場外地形蓋住、欄杆不橫越跑道、與跑道平順銜接
func _chutes() -> void:
	for ci in Course.LIST.size():
		var c := Course.load_index(ci); if not c.has_method("start_from"): return
		for d: int in c.dists:
			c.call("start_from", float(d)); if c.get("join") >= d: continue
			var v := CourseVisual.new(); root.add_child(v); v.build(c, d, 16); var j: float = c.get("join"); var step := 0.0; var under := INF; var tag := "%s %dm" % [Course.LIST[ci].id, d]
			for k in int(d - j) + 30: step = maxf(step, absf(v.height(j - 8.0 + k + 1) - v.height(j - 8.0 + k)))
			for i in range(3, v._cut.size()): v._ring = true; under = minf(under, v._cut_y[i] + .03 - v._under(i)); v._ring = false
			var cross := 0      # 環形跑道的外欄不可擋在延伸道上
			for k in 400: var p: Vector3 = v.point(j + (d - j) * k / 400.0, c.width * .5); for t in v.tree_spots: cross += int(Vector2(t.x - p.x, t.z - p.z).length() < c.width * .5 + 4.0)
			check(v.has_node("Chute") and step < .09 and under > .0 and cross == 0, "%s 延伸道 %.0f m，每公尺高差最多 %.3f，高出地面至少 %.2f，擋路的樹 %d" % [tag, d - j, step, under, cross]); v.free(); await process_frame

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

## 跌倒太罕見，所以依 race_sim.gd 的規則改寫真實比賽中一匹馬的資料：減速 14 m/s²，9 秒後以 1.2 m/s 往外欄移動
func _leave() -> void:
	for ci in 4:
		var rec := race(ci + 1, ci); var i := 3; var f0 := 250; var v0 := rec.v[f0 * rec.n + i]; var s0 := rec.s[f0 * rec.n + i]; var l0 := rec.lat[f0 * rec.n + i]; var T := f0 * rec.dt; var wide: float = rec.setup.course.width
		for f in range(f0, rec.frames):
			var k := f * rec.n + i; var dt := rec.dt; v0 = maxf(0.0, v0 - 14.0 * dt); s0 += v0 * dt; if (f - f0) * dt >= 9.0: l0 = move_toward(l0, wide + 2.0, 1.2 * dt)
			rec.s[k] = s0; rec.v[k] = v0; rec.lat[k] = l0; rec.state[k] = RaceSim.State.DOWN; rec.flags[k] = 0
		rec.events = rec.events.filter(func(e): return e.a != i or e.t < T - 8.0 and e.type != "stumble"); rec.events.append({t = T, type = "fall", a = i, b = -1, sev = 1.0})
		var mo := HorseMotion.new(rec); var sm := HorseMotion.Sample.new(); var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], 1, rec.n); h.bind(rec, i)
		var v := CourseVisual.new(); v.course = rec.setup.course; v._profile(); var sk := h.visual.horse_skel; var worst := 0.0; var run := {}; var t := T - 1.0; var walked := 0.0; var face := 0.0; var last := HorseVisual.Gait.STAND
		while t < minf(T + 40.0, rec.length() - .2):
			var s1 := rec.sample(rec.s, i, t); var la := rec.sample(rec.lat, i, t); var ds := maxf(1.0, rec.sample(rec.s, i, t + .15) - rec.sample(rec.s, i, t - .15)); var dl := rec.sample(rec.lat, i, t + .15) - rec.sample(rec.lat, i, t - .15); var rem := rec.setup.distance - s1 + 1.5
			h.transform = v.place(rem, la, -rec.setup.course.dir * atan(dl / ds)); mo.sample(i, t, sm); h.apply(sm, t); last = h.visual.gait
			if t > T + 11.0 and la < wide + 1.8:
				walked += float(last == HorseVisual.Gait.WALK) / 60.0; face = maxf(face, rad_to_deg(h.visual.global_basis.z.angle_to((v.point(rem, la + 1.0) - v.point(rem, la)).normalized())))
				for b in FEET:
					var w: Vector3 = h.visual.global_transform * (sk.get_bone_global_pose(sk.find_bone(b)) * SOLE)
					if w.y - h.position.y > .006: run.erase(b)
					elif not run.has(b): run[b] = w
					else: worst = maxf(worst, Vector2(w.x - run[b].x, w.z - run[b].z).length())
			t += 1.0 / 60
		check(walked > 4.0 and worst < .10 and face < 5.0 and last == HorseVisual.Gait.STAND, "%s 起身後步行 %.0f 秒離場：滑動 %.0f mm，偏離外側方向 %.0f 度，走到後站住" % [rec.setup.course.name, walked, worst * 1000, face]); v.free(); h.free()

## 玩法端的 Crowd 接上 CrowdShow：人數隨等級增加、情緒跟著走、布條馬號正確
func _show() -> void:
	var rec := race(5, 0); var v := CourseVisual.new(); root.add_child(v); v.build(rec.setup.course, rec.setup.distance, rec.n); var last := -1
	check(v.crowd.people() == 0, "未接觀眾時看台為空，不會與 CrowdView 重疊")
	for d in [.08, .3, .65, .95]:
		rec.setup.crowd = d; var c := Crowd.new(rec, Odds.new(rec.setup), 60.0); var w := CrowdShow.new(); root.add_child(w); w.build(c, v, {})
		check(w.count > last, "等級 %d：%d 人" % [c.grade, w.count]); last = w.count
		for t in [-3.0, 1.0, 30.0, 70.0, rec.length()]: w.update(.1, t); check(v.crowd._goal[-1] == CrowdVisual.MOODS[c.mood(t)][-1], "%.0f 秒情緒 %s" % [t, Crowd.MOOD_NAMES[c.mood(t)]])
		w.free()
	v.free()

## 賽前進場：馬身不重疊、入閘時不滑步、結束時就在起跑位置、跳回去結果相同
func _pre() -> void:
	for ci in 4:
		var rec := race(ci + 3, ci); var v := CourseVisual.new(); root.add_child(v); v.build(rec.setup.course, rec.setup.distance, rec.n); var hs := []
		for i in rec.n: var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.bind(rec, i); hs.append(h)
		var pre := PreRace.new(); root.add_child(pre); pre.setup(v, rec, hs); var gap := INF; var at := 0.0; var slip := 0.0; var run := {}; var u := 0.0; var who: int = pre._late.keys()[-1]; var sk: Skeleton3D = hs[who].visual.horse_skel; var mid := Vector3.ZERO; var k := 0; var through := false
		var from: float = PreRace.LENGTH - PreRace.TIMES[3]
		while u < PreRace.LENGTH:
			pre.apply(u, 1.0 / 30)
			if k % 6 == 0:
				for i in rec.n: for j in i:
					var a: Transform3D = hs[i].global_transform; var b: Transform3D = hs[j].global_transform
					if a.origin.distance_squared_to(b.origin) > 16.0: continue
					var c := Geometry3D.get_closest_points_between_segments(a * Vector3(0, 0, -.9), a * Vector3(0, 0, 1.0), b * Vector3(0, 0, -.9), b * Vector3(0, 0, 1.0)); var d := c[0].distance_to(c[1])
					if d < gap: gap = d; at = u
			if u > from + .5 and u < from + pre._late[who].at - .15:      # 停步收腿的半秒在閘內，另外記在 README
				for b in FEET:
					var w: Vector3 = hs[who].global_transform * (sk.get_bone_global_pose(sk.find_bone(b)) * SOLE)
					if w.y - hs[who].position.y > .008: run.erase(b)
					elif not run.has(b): run[b] = w
					else: slip = maxf(slip, Vector2(w.x - run[b].x, w.z - run[b].z).length())
			through = through or (u < from - .05 and v.gate.visible)      # 閘門可能就在看台前，馬群經過時必須收起
			if k == 960: mid = hs[who].global_position
			u += 1.0 / 30; k += 1
		var off := 0.0
		pre.apply(PreRace.LENGTH, .01)
		for i in rec.n: off = maxf(off, hs[i].position.distance_to(v.point(rec.setup.distance + RaceHorse.NOSE, rec.sample(rec.lat, i, 0.0))))
		pre.apply(960.0 / 30, .01); var back: float = hs[who].global_position.distance_to(mid)
		check(gap > .85 and slip < .17 and off < .02 and not through and back < .01, "%s 進場 %d 匹：馬身中線最近 %.2f m（%.1f 秒），轉彎入閘滑動 %.0f mm，終點誤差 %.3f m，倒轉誤差 %.3f m" % [rec.setup.course.name, rec.n, gap, at, slip * 1000, off, back])
		for h in hs: h.free()
		pre.free(); v.free()

## 賽後：只留冠軍、面向看台、揮手高過頭、不滑步、可倒轉、離開後其他馬回來
func _post() -> void:
	for ci in 4:
		var rec := race(ci + 3, ci); var v := CourseVisual.new(); root.add_child(v); v.build(rec.setup.course, rec.setup.distance, rec.n); var hs := []
		for i in rec.n: var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.bind(rec, i); hs.append(h)
		var post := PostRace.new(); root.add_child(post); post.setup(v, rec, hs); var h: RaceHorse = hs[post.win]; var sk := h.visual.horse_skel; var js := h.visual.jockey_skel; var run := {}; var slip := 0.0; var hand := {}; var mid := Vector3.ZERO; var face := 0.0; var u := 0.0; var k := 0; var alone := true; var ped: float = PostRace.TIMES[0]
		while u < PostRace.LENGTH:
			post.apply(u, 1.0 / 60); var st: int = PostRace.stage_at(u)[0]
			for i in rec.n: alone = alone and hs[i].visible == (i == post.win)
			if PostRace.stage_at(u)[1] < .03 or (st == 1 and u > ped + PostRace.STOP - .25 and u < ped + PostRace.STOP + .8): run.clear()      # 停步收腿時鏡頭只拍上半身
			else:
				for b in FEET:
					var w: Vector3 = h.global_transform * (sk.get_bone_global_pose(sk.find_bone(b)) * SOLE)
					if w.y - h.position.y > .006: run.erase(b)
					elif not run.has(b): run[b] = w
					else: slip = maxf(slip, Vector2(w.x - run[b].x, w.z - run[b].z).length())
			hand[st] = maxf(hand.get(st, -INF), js.get_bone_global_pose(js.find_bone("Hand.R")).origin.y - js.get_bone_global_pose(js.find_bone("Head")).origin.y)
			if k == 780: mid = h.global_position; face = rad_to_deg(h.global_basis.z.angle_to((v.point(38, 6.0) - v.point(38, 5.0)) * Vector3(1, 0, 1)))
			u += 1.0 / 60; k += 1
		post.apply(13.0, .01); var back := h.global_position.distance_to(mid); post.finish(); var all := true
		for x in hs: all = all and x.visible
		check(alone and all and slip < .06 and face < 3.0 and back < .01 and hand[0] > .15 and hand[1] > .15 and hand[2] > .15, "%s 賽後：滑動 %.0f mm，面向看台偏差 %.1f 度，揮手高過頭 %.2f / %.2f / %.2f m，倒轉誤差 %.3f m" % [rec.setup.course.name, slip * 1000, face, hand[0], hand[1], hand[2], back])
		for x in hs: x.free()
		post.free(); v.free()

## 圍場個性：特性與狀態看得出差別、側步平滑、噴氣白霧會出現也會消失、進入比賽後不殘留
func _manner() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var v := HorseVisual.new(); root.add_child(v); var N := {}; var F := HorseVisual.Fidget; v.gait = HorseVisual.Gait.WALK; v.speed = 1.45; v.reset()
	for q in [["平常", "", 0.0, .95], ["巨星", "star", 0.0, .95], ["巨星小賽事", "star", 0.0, .1], ["怕吵", "nervous", 0.0, .95], ["怕吵小賽事", "nervous", 0.0, .1], ["狀態差", "", -1.0, .95], ["狀態好", "", 1.0, .95]]:
		var e := RaceEntry.random(rng); e.traits.clear(); e.condition = q[2]; if q[1] != "": e.traits.append(q[1])
		var r := {proud = 0.0, side = 0.0, toss = 0, snort = 0, jerk = 0.0, sweat = 0.0, head = 0.0, puff = 0}; var last := 0.0; var was := 0
		for k in 60 * 60:
			PaddockManner.apply(v, e, q[3], k / 60.0, 3); r.jerk = maxf(r.jerk, absf(v.sidle - last)) if k else 0.0; last = v.sidle; r.side = maxf(r.side, absf(v.sidle)); r.proud = maxf(r.proud, v.proud); r.sweat = v.sweat; r.head += v.head_height / 3600.0
			if v.fidget != was: r.toss += int(v.fidget == F.TOSS); r.snort += int(v.fidget == F.SNORT)
			was = v.fidget
			if k < 1800 and k % 6 == 0: v.advance_phase(.1); v.refresh(.1); r.puff += int(v._puff != null and v._puff.visible)
		N[q[0]] = r; print("       ", q[0], " ", r)
	check(N["巨星"].proud > .9 and N["巨星小賽事"].proud == 0.0 and N["狀態好"].proud > .5, "巨星在大賽昂首，小賽事提不起勁；狀態好也會昂首")
	check(N["怕吵"].toss >= 4 and N["怕吵"].side > .9 and N["怕吵"].sweat > .7 and N["怕吵小賽事"].toss == 0 and N["怕吵小賽事"].sweat == 0.0, "怕吵在大賽流汗、甩頭、側步，小賽事正常")
	check(N["狀態差"].head < N["平常"].head - .8 and N["平常"].toss == 0 and N["平常"].snort > 0, "狀態差會垂頭；平常的馬只偶爾噴氣")
	check(N["怕吵"].jerk < .03 and N["平常"].puff > 0 and N["平常"].puff < 60, "側步變化平滑，白霧有出現且會消失")
	v.free(); var rec := race(5, 0); rec.setup.entries[2].traits.assign(["nervous"]); rec.setup.crowd = .95; var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[2], 3, rec.n); h.bind(rec, 2); PaddockManner.apply(h.visual, rec.setup.entries[2], .95, 1.0, 6)
	var mo := HorseMotion.new(rec); var sm := HorseMotion.Sample.new(); mo.sample(2, 5.0, sm); h.apply(sm, 5.0); check(h.visual.sidle == 0.0 and h.visual.proud == 0.0 and h.visual.fidget == F.NONE and h.visual.sweat > .7, "開賽後側步與小動作清除，汗水保留"); h.free()

## 時刻與風：連續變化、舊的 set_night 相容、風向與錄製相同、旗桿不擋賽道也不撞燈塔與大螢幕
func _sky() -> void:
	var W := CourseVisual.Weather; var cam := Camera3D.new(); root.add_child(cam)
	for ci in 4:
		var c := Course.load_index(ci); var v := CourseVisual.new(); root.add_child(v); v.build(c, c.dists[0], 16); var jump := 0.0; var last := Color.BLACK; var last_e := 0.0; var low := INF
		check(v.time_name() == ("夜間" if c.night else "白天"), "%s 預設時段 %s" % [c.name, v.time_name()])
		for k in 24 * 20 + 1:
			v.set_time(k / 20.0); var h: Color = v._mats.sky.get_shader_parameter("horizon")
			if k: jump = maxf(jump, maxf(absf(h.r - last.r) + absf(h.g - last.g) + absf(h.b - last.b), absf(v.sun.light_energy - last_e)))
			last = h; last_e = v.sun.light_energy; low = minf(low, v.sun.global_basis.z.y)
		check(jump < .20 and low > .15, "%s 一天的光線連續：每 3 分鐘最大變化 %.2f，太陽最低 %.0f 度" % [c.name, jump, rad_to_deg(asin(low))])
		var names := []; for h in [6.6, 13.0, 17.3, 20.0]: v.set_time(h); names.append(v.time_name())
		v.set_night(false); var day: bool = v._night == 0.0 and v._dusk == 0.0; v.set_night(true); check(names == ["清晨", "白天", "黃昏", "夜間"] and day and v._night == 1.0 and v._lamps.visible, "%s 時段名稱正確，set_night 仍可用" % c.name)
		var ok := true
		for w in [W.CLEAR, W.FOG, W.WIND, W.SNOW, W.HEAVY_RAIN]:
			for mps in [0.0, 9.0, -9.0]:
				v.set_weather(w, 1.0, .3); v.set_wind(mps); v.update(.1, cam, 200.0); ok = ok and (mps == 0.0 or signf(v.wind.x) == signf(mps)) and v._mist.visible == (w == W.FOG) and (not v._leaves.visible or w not in [W.SNOW, W.HEAVY_RAIN])
		var hz := HorseVisual.new(); v.add_child(hz); hz.refresh(0.0); var same := true
		for w in [W.FOG, W.SNOW, W.CLEAR]: v.set_weather(w); hz.refresh(0.0); for m in [hz.horse_mat, hz.jockey_mat]: same = same and is_equal_approx(m.get_shader_parameter("fog_d"), v.env.fog_density) and absf((m.get_shader_parameter("fog_col") as Vector3).x - v.env.fog_light_color.srgb_to_linear().r) < .001
		check(same, "%s 馬與騎師的霧和環境一致" % c.name); hz.free()
		v.set_weather(W.CLEAR); v.set_wind(0.0); var calm := v.wind.length(); v.set_weather(W.WIND); var windy := v.wind.length(); check(ok and calm < .12 and windy > calm * 3.0, "%s 風向同錄製，平時 %.1f m/s、強風天 %.1f m/s，霧團與落葉只在該出現時出現" % [c.name, calm * 10.0, windy * 10.0])
		var fl := v.flag_spots; var near := INF; var lat := INF
		for p in fl:
			for q in v.lamp_spots: near = minf(near, Vector2(p.x - q.x, p.z - q.z).length())
			near = minf(near, Vector2(p.x, p.z).distance_to(Vector2(v.point(55.0, -40.0).x, v.point(55.0, -40.0).z)) - 15.0)
			for r in range(0, int(c.lap), 6): var a := v.point(r, 0.0); lat = minf(lat, Vector2(p.x - a.x, p.z - a.z).length())
		check(fl.size() > 10 and near > 5.0 and lat > 3.2, "%s 旗桿 %d 支，離內欄最近 %.1f m，離燈塔與大螢幕最近 %.1f m" % [c.name, fl.size(), lat, near]); v.free()
	cam.free()

## 近看細節：面數、臉部零件齊全、長相隨種子固定且各不相同、護目鏡依場合
## 馬房：卸鞍、吃草、時段
func _stable() -> void:
	var s := StableScene.new(); root.add_child(s); s.build(); var e: float = s.lamp.light_energy; s.set_hour(21.0); check(s.lamp.light_energy > e * 2.0 and s.find_children("*", "WorldEnvironment", true, false).size() == 1 and s.find_children("*", "Camera3D", true, false).is_empty(), "馬房自帶燈光與環境、不含相機，夜間點燈")
	var h := HorseVisual.new(); h.bare = true; root.add_child(h); h.refresh(.02); var off: bool = not h._jockey_root.visible and not h._reins[0].visible and h.horse_mat.get_shader_parameter("bare")
	var muzzle := func() -> float: return (h.horse_skel.get_bone_global_pose(h.horse_skel.find_bone("Head")) * Vector3(0, -.42, .39)).y
	var y0: float = muzzle.call(); h.graze = 1.0; h.refresh(.02); var y1: float = muzzle.call(); h.graze = 0.0; h.refresh(.02); var y2: float = muzzle.call()
	check(y0 > 1.2 and y1 > -.02 and y1 < .30 and absf(y2 - y0) < .02, "低頭吃草時口鼻離地 %.2f m，抬頭後回到 %.2f m" % [y1, y2])
	h.bare = false; h.refresh(.02); check(off and h._jockey_root.visible and h._reins[0].visible, "卸鞍可切換")
	s.queue_free(); h.queue_free()
## 訓練短片：踩地、不滑步、任意跳時間、鏡頭在地面上、結束後還原
func _training() -> void:
	var rec := race(5, 0); var hs := []; var t := TrainingScene.new(); root.add_child(t)
	for i in 2: var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], i + 1); hs.append(h)
	for k in [0, 1, 2, 4, 5, 3]:
		t.setup(k, hs); var low := INF; var slip := 0.0; var cam := INF; var dt := 1.0 / 120; var last := {}; var used := 2 if k == TrainingScene.Kind.PAIR else 1
		for f in int(TrainingScene.LENGTH / dt) + 1:
			var u := f * dt; t.apply(u, dt); var c: Array = t.camera(u); var o: Vector3 = c[0].origin; cam = minf(cam, o.y - t.height(o.x, o.z))
			for i in used:
				var sk: Skeleton3D = hs[i].visual.horse_skel
				for b in FEET:
					var w: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)) * SOLE; var y := w.y - t.height(w.x, w.z); low = minf(low, y); var id := "%d%s" % [i, b]
					if y > .006: last.erase(id)
					elif not last.has(id): last[id] = Vector2(w.x, w.z)
					elif f > 20: slip = maxf(slip, Vector2(w.x, w.z).distance_to(last[id]))
		check(low > -.03 and cam > .5 and slip < .10, "訓練 %d：蹄底最低 %.0f mm、著地期間位移最多 %.0f mm、鏡頭離地至少 %.1f m" % [k, low * 1000, slip * 1000, cam])
		t.apply(2.5, dt); var a: Transform3D = hs[0].global_transform; var ph: float = hs[0].visual.stride_phase; t.apply(.3, dt); t.apply(2.5, dt); check(a.is_equal_approx(hs[0].global_transform) and is_equal_approx(ph, hs[0].visual.stride_phase), "訓練 %d：跳時間結果相同" % k)
	check(hs[0].visual.bare and not hs[1].visible, "休息時卸鞍，只留一匹"); t.finish(); check(not hs[0].visual.bare and hs[0].jockey.visible and hs[0].visual.graze == 0.0, "短片結束後還原")
	t.free(); for h in hs: h.free()
## 路人：12 種都出現、高矮有別、模型與圖卡人數一致；牽馬人員的手離銜鐵環不遠
## 泥色依場地與濕度，且每匹馬的花樣不同
func _mud() -> void:
	var tone := func(h: RaceHorse) -> Vector3: h.gallop(1.0, 15.0, .02, true); return h.visual.horse_mat.get_shader_parameter("soil")
	var hs := []; var rng := RandomNumberGenerator.new(); rng.seed = 3; var rec := RaceSim.run(RaceSetup.random(rng, 0))
	for i in 2: var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], i + 1, 2); h.bind(rec, i); hs.append(h)
	var turf: Vector3 = tone.call(hs[0]); hs[0].surface = 1; var sand: Vector3 = tone.call(hs[0]); hs[0].wetness = 1.0; var mud: Vector3 = tone.call(hs[0]); tone.call(hs[1])
	check(rec.setup.course.surface == 0 and sand.length() > turf.length() * 1.6 and mud.length() < sand.length() * .6, "泥色：草地 %.2f、沙地 %.2f、濕沙 %.2f" % [turf.length(), sand.length(), mud.length()])
	check(hs[0].visual.jockey_mat.get_shader_parameter("soil") == mud and hs[0]._mat.get_shader_parameter("soil") == mud, "馬、騎師與揚土同色")
	check(hs[0].visual.horse_mat.get_shader_parameter("mess") != hs[1].visual.horse_mat.get_shader_parameter("mess"), "每匹馬的泥漬花樣不同")
	for h in hs: h.free()
func _people() -> void:
	var g := CrowdVisual.new(); root.add_child(g); var spots := []; for i in 3000: spots.append([Vector3(i % 60, 0, i / 60), fposmod(i * .618, 1.0)])
	g.add_group(spots, false, false, 1.0, true, "test_people"); var q: Dictionary = g._groups[0]; var buf: PackedFloat32Array = q.nodes[0].multimesh.buffer; var kinds := {}; var looks := {}; var tall := [9.0, 0.0]; const H := [1.74, 1.61, 1.73, 1.57, 1.68, 1.56, 1.60, 1.47, 1.22, 1.14, 1.86, 1.72]
	for i in 3000: var look := int(buf[i * 20 + 18]) / 2; kinds[look / 2] = kinds.get(look / 2, 0) + 1; looks[look] = 1; var h: float = H[look / 2] * buf[i * 20 + 5]; tall = [minf(tall[0], h), maxf(tall[1], h)]
	check(looks.size() == 24 and kinds.values().min() > 50, "24 種長相都出現，最少的一種 %d 人" % kinds.values().min()); check(tall[0] < 1.1 and tall[1] > 1.9, "身高 %.2f 到 %.2f m" % tall)
	for d: float in [0.0, .3, .77, 1.0]:
		g.set_density(d); var k := 0; for i in range(1, 13): k += q.nodes[i].multimesh.visible_instance_count
		check(k == q.nodes[0].multimesh.visible_instance_count, "密度 %.2f 模型與圖卡都是 %d 人" % [d, k])
	g.free(); var rec := race(3, 0); var v := CourseVisual.new(); root.add_child(v); v.build(rec.setup.course, rec.setup.distance, rec.n); var hs := []
	for i in rec.n: var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.bind(rec, i); hs.append(h)
	var pre := PreRace.new(); root.add_child(pre); pre.setup(v, rec, hs); var far := 0.0; var near := 9.0
	for f in 240:
		pre.apply(1.0 + f / 60.0, 1.0 / 60)
		for i in rec.n: var d: float = v.paddock._grooms.hand(i).distance_to(hs[i].visual.bit_position(1)); far = maxf(far, d); near = minf(near, d)
	check(far < .85 and near > .05, "牽繩長度 %.2f 到 %.2f m" % [near, far]); check(v.paddock._leads.visible_instance_count == rec.n * 2, "每匹馬都有牽繩"); for x in hs: x.free()
	pre.free(); v.free()
## 過彎傾斜：每個賽場跑一圈，任何相鄰畫面都不跳動，直線為零、彎中與玩法端同方向
func _bank() -> void:
	for i in Course.LIST.size():
		var c := Course.load_index(i); var rec := race(i, 0); var m := HorseMotion.new(rec); var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[0], 1, rec.n); h.bind(rec, 0)
		var step := 0.0; var old := 0.0; var before := 0.0; var was := 0.0; var wrong := 0; var top := 0.0; var t := 0.0
		while t < rec.length() - 1.0:
			var o := m.sample(0, t); h.apply(o, t); var l := h.visual.lean
			if t > 0.0: step = maxf(step, absf(l - old)); before = maxf(before, absf(o.lean - was))
			if absf(o.lean) > .3 and absf(l) > .1 and signf(l) == signf(o.lean): wrong += 1
			old = l; was = o.lean; top = maxf(top, absf(l)); t += 1.0 / 60
		check(step < .02 and wrong == 0, "%s 傾斜每畫面最多變 %.2f 度（原本一次跳 %.1f 度），最大 %.1f 度" % [c.name, rad_to_deg(step * HorseVisual.LEAN_MAX), rad_to_deg(before * HorseVisual.LEAN_MAX), rad_to_deg(top * HorseVisual.LEAN_MAX)])
		check(absf(RaceHorse.bank(c, c.home * .3, 17.0)) < .001 or c.home * .7 < RaceHorse.EASE, "%s 終點直線不傾斜" % c.name); h.free()
## 頭髮與衣襬：靜止時回到原位、奔跑時往後飄、低幀率不發散、換位置不甩動
func _flow() -> void:
	var v := HorseVisual.new(); root.add_child(v); v._line = true; HorseVisual.air = Vector3.ZERO
	var run := func(sp: float, fps: float, sec: float) -> float:
		var top := 0.0; v.gait = HorseVisual.Gait.GALLOP if sp > 0.0 else HorseVisual.Gait.STAND
		for k in int(sec * fps): v.position.z += sp / fps; v.speed = sp; v.advance_phase(1.0 / fps); v.refresh(1.0 / fps); for d in v._fl_d: top = maxf(top, d.length())
		return top
	run.call(0.0, 60.0, 3.0); check(v._fl_d[1].length() < .25, "站立時長髮回到原本位置，偏移 %.2f" % v._fl_d[1].length())
	run.call(16.0, 60.0, 2.0); check(v._fl_d[1].z < -.5, "奔跑時長髮往後飄 %.2f" % v._fl_d[1].z); v.position.z += 500.0; v.refresh(1.0 / 60); check(v._fl_vel.length() < 20.0, "瞬間換位置不甩動")
	for fps in [12.0, 30.0, 60.0, 120.0]: var top: float = run.call(16.0, fps, 2.0); check(is_finite(top) and top < 1.5, "%d fps 最大偏移 %.2f" % [fps, top])
	# 逐束分開：急停後慢、中、快三種髮尾與四片下擺的位置要不同；束的編號要落在格子裡，同一束不能被切成兩個編號
	run.call(16.0, 60.0, 2.0); var apart := 0.0; var hem := 0.0
	for k in 30: run.call(2.0, 60.0, 1.0 / 60); apart = maxf(apart, v._fl_d[1].distance_to(v._fl_d[3])); hem = maxf(hem, v._fl_d[5].distance_to(v._fl_d[7]))
	check(apart > .15 and hem > .03, "急停時髮束最多錯開 %.2f、下擺 %.2f" % [apart, hem]); var cut := 0
	for mi: MeshInstance3D in v.jockey_skel.find_children("*", "MeshInstance3D", true, false):
		var a := mi.mesh.surface_get_arrays(0)
		for k in a[Mesh.ARRAY_COLOR].size():
			if int(a[Mesh.ARRAY_COLOR][k].r * 25.5 + .5) in [13, 14, 15, 22] and a[Mesh.ARRAY_COLOR][k].b > .01: var u := fposmod((fposmod(a[Mesh.ARRAY_TEX_UV][k].x + 5.0, 102.0) - 4.15) / 1.7, 1.0); cut += int(u < .15 or u > .85)
	check(cut == 0, "每束頭髮只有一個編號")
	run.call(16.0, 60.0, 1.0); var keep := v._fl_d[1]; for k in 5: v.refresh(0.0)
	check(keep == v._fl_d[1], "暫停時停住"); var t0 := Time.get_ticks_usec(); for k in 2000: v._flow(1.0 / 60)
	print("  每匹近處的馬每畫面 %.0f 微秒（這台電腦）" % ((Time.get_ticks_usec() - t0) / 2000.0)); v.free()
func _tris(sk: Node) -> int:
	var t := 0
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if mi.visible: t += mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	return t
func _face() -> void:
	var v := HorseVisual.new(); root.add_child(v); var n := {}; var parts := {}
	for k in [["馬", v.horse_skel], ["騎師", v.jockey_skel]]:
		n[k[0]] = 0; parts[k[0]] = {}
		for mi: MeshInstance3D in k[1].find_children("*", "MeshInstance3D", true, false):
			var a := mi.mesh.surface_get_arrays(0)
			for c: Color in a[Mesh.ARRAY_COLOR]: parts[k[0]][int(c.r * 25.5 + .5)] = true
	# 每一種髮型組合：畫得出來、面數在預算內、只開一款瀏海與一款側後髮
	n["馬"] = _tris(v.horse_skel); var neat := true
	for b in 4:
		for bt in [[1, 0], [2, 0], [3, 0], [1, 1], [1, 2], [1, 3]]:
			v.set_hair(b, bt[0], bt[1]); n["騎師"] = maxi(n["騎師"], _tris(v.jockey_skel)); var on := v.jockey_skel.find_children("*", "MeshInstance3D", true, false).filter(func(x): return x.visible).size(); neat = neat and on == (4 if bt[1] else 3)
	check(neat, "24 種髮型組合各只開需要的網格")
	check(n["馬"] <= 8500 and n["騎師"] <= 14000, "近看面數：馬 %d、騎師 %d" % [n["馬"], n["騎師"]])
	check(parts["馬"].keys().all(func(x): return x <= 8) and parts["馬"].has(8) and parts["馬"].has(3) and (range(0, 26)).all(func(x): return parts["騎師"].has(x)), "眼、銜鐵、臉、瀏海、頭髮、馬尾、護目鏡、衣飾都在")
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.position = Vector3(0, 1.5, 6); v.refresh(.02); var near_on := v.jockey_mat.next_pass != null and v.horse_mat.next_pass != null; cam.position.z = 80; v.refresh(.02); check(near_on and v.jockey_mat.next_pass == null and v.horse_mat.next_pass == null, "描邊只在近處畫"); cam.free()
	var seen := {}; var same := true; var women := 0
	for i in 200: v.set_face(i); women += int(v.jockey_mat.get_shader_parameter("female")); var c: Color = v.jockey_mat.get_shader_parameter("skin"); seen[c.to_html()] = true; v.set_face(i); same = same and c == v.jockey_mat.get_shader_parameter("skin")
	v.set_face(3, 1); var w1: float = v.jockey_mat.get_shader_parameter("female"); v.set_face(3, 0); var w0: float = v.jockey_mat.get_shader_parameter("female"); check(seen.size() > 60 and same and women > 70 and women < 130 and w1 == 1.0 and w0 == 0.0, "200 個種子：女騎師 %d 位、膚色 %d 種，同種子長相固定，可指定性別" % [women, seen.size()])
	# 臉的影形靠頭骨朝向選圖：動作中要跟上；影形圖左右兩側的明暗順序要合理
	v.gait = HorseVisual.Gait.GALLOP; var eye := Camera3D.new(); root.add_child(eye); eye.position = Vector3(0, 1.5, 4); eye.current = true; var off := 0.0
	for i in 30: v.stride_phase = i / 30.0; v.refresh(.02); off = maxf(off, rad_to_deg((v.jockey_mat.get_shader_parameter("head_rot") as Basis).z.angle_to(v.jockey_skel.get_bone_global_pose(v.jockey_skel.find_bone("Head")).basis.z)))
	var im: Image = load("res://art/horse/face_shade.png").get_image(); if im.is_compressed(): im.decompress()
	var at := func(x: float, y: float) -> float: return im.get_pixel(int((x + 8.5) / 17.0 * 256.0), int((8.0 - y) / 17.0 * 256.0)).r * 180.0
	check(off < 1.0 and at.call(-6.5, -3.0) < at.call(-1.0, -5.0) and at.call(-1.0, -5.0) < at.call(6.5, -1.0) and at.call(-3.4, -2.0) > at.call(-.8, -2.0) + 20.0, "臉的影形：頭骨朝向誤差 %.2f 度，遠側先暗、鼻影早於臉頰的三角" % off); eye.free()
	v.gait = HorseVisual.Gait.STAND
	v.goggles = true; v.refresh(.02); v.goggles = false; v.smile = 1.0; v.refresh(.02); var up: bool = v.jockey_mat.get_shader_parameter("goggles") == false and v.jockey_mat.get_shader_parameter("smile") == 1.0; v.goggles = true; v.refresh(.02); check(up and v.jockey_mat.get_shader_parameter("goggles"), "護目鏡可推高、可戴上"); v.free()
## 拍賣會場：馬走進場不滑步、牽繩不拉長、出價的人舉牌、鏡頭平穩，離開後還原
func _auction() -> void:
	var rec := race(5, 0); var h := RaceHorse.new(); root.add_child(h); h.setup(rec.setup.entries[0], 1); var s := AuctionScene.new(); root.add_child(s); s.build("セレクトセール"); check(AuctionScene.BUYERS.size() == Auction.RIVALS.size() + 1, "每位買家都有座位")
	for size: float in [1.0, .92]:
		s.lot(h, 1, "父", "500 萬", size); var dt := 1.0 / 60; var low := INF; var slip := 0.0; var rope := 0.0; var last := {}; var jerk := 0.0; var eye := Vector3.ZERO; var was := -1; var ground := INF
		for f in 60 * 24:
			match f:
				400: s.bid(3, "550 萬", "買家")
				560: s.bid(-1, "600 萬", "你", true)
				760: s.ask(1)
				900: s.ask(2)
				1040: s.hammer(true, -1, "600 萬")
			s.update(dt); var c: Array = s.camera(); var o: Vector3 = c[0].origin; ground = minf(ground, o.y - (AuctionScene.RISE * (floorf((o.z - AuctionScene.FIRST) / AuctionScene.ROW) + 1.0) if o.z > AuctionScene.FIRST else 0.0))
			if s.shot == was: jerk = maxf(jerk, o.distance_to(eye))
			else: last.clear()      # 切鏡頭的瞬間才會換姿勢
			was = s.shot; eye = o; rope = maxf(rope, s._groom.hand(0).distance_to(h.visual.bit_position(1)))
			if f == 440: check(s._raise[3] > .9 and s._raise[8] < .1 and s.shot == AuctionScene.Shot.BUYER, "對手出價時舉牌並切到他")
			if f == 600: check(s._raise[8] > .9 and s._raise[3] < .1 and s._price.text == "600 萬", "自己出價時舉牌，看板更新")
			var sk: Skeleton3D = h.visual.horse_skel
			for b in FEET:
				var w: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)) * SOLE; var y := w.y - AuctionScene.FLOOR; low = minf(low, y)
				if y > .006: last.erase(b)
				elif not last.has(b): last[b] = Vector2(w.x, w.z)
				elif f > 20: slip = maxf(slip, Vector2(w.x, w.z).distance_to(last[b]))
		check(low > -.03 and slip < .10, "體型 %.2f：蹄底最低 %.0f mm、著地位移最多 %.0f mm" % [size, low * 1000, slip * 1000]); check(rope < 1.0 and jerk < .06 and ground > .4, "牽繩最長 %.2f m、鏡頭每畫面最多動 %.1f cm、離地至少 %.2f m" % [rope, jerk * 100, ground]); check(s.shot == AuctionScene.Shot.RESULT and s._confetti.visible, "落槌後看得標的馬，自己得標有彩帶")
	s.finish(); check(h.visual.look == 0.0 and h.visual.ears == 0.0, "離場後還原"); s.free(); h.free()
	# 接在馬房介面上：進場時換掉馬房，離開時換回來
	var ui: Node = load("res://game/stable/stable.tscn").instantiate(); var st := Stable.fresh(77); st.taught = Coach.TIPS.keys(); st.buy(0); st.money = 50000; st.week = 26; Stable.current = st; root.add_child(ui); ui.s = st
	for k in 2:
		ui.lot_page(k); ui.bid_page(k); var one: bool = ui.hall.is_inside_tree() and not ui.stage.is_inside_tree(); ui._bid(false); for f in 90: ui._process(1.0 / 30)
		while ui.deal: ui._process(1.0 / 30)
		var hit: bool = ui.hall != null and ui.hall._over >= 0.0; ui.sale_page(); check(one and hit and ui.hall == null and ui.stage.is_inside_tree() and ui.rig.scale.is_equal_approx(Vector3.ONE), "%d 號：競標時只有會場，離開後回到馬房" % (k + 1))
	Stable.current = null; ui.free()
