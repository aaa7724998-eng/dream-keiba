extends Node3D
## 賽場預覽：用玩法端的真實比賽資料，配上正式的馬、騎師與賽場。也負責賽場版跑分。
const CAMS := ["自動", "側面", "前方", "空拍", "騎師", "近拍", "看台", "圍場", "觀眾席", "看台高處"]
const CROWDS := [["未勝利賽 10%", .10], ["一般賽 30%", .30], ["重賞 65%", .65], ["G1 滿場", .95]]
const SKIES := [["晴", 0, 0.0], ["陰", 1, 0.1], ["小雨", 2, 0.45], ["大雨", 3, 0.95], ["雪", 6, .5], ["霧", 4, .15], ["強風（順風）", 5, 0.0, 8.0], ["強風（逆風）", 5, 0.0, -8.0]]
const HOURS := [["白天", 13.0], ["黃昏", 17.3], ["夜間", 20.0], ["清晨", 6.6]]
var rec: RaceRecording
var motion: HorseMotion
var course: CourseVisual
var horses: Array[RaceHorse] = []
var extra := 0                    ## 壓力測試用：在馬群後方多複製幾組
var cam: Camera3D
var info: Label
var panel: VBoxContainer
var btn := {}
var t := -2.5                     ## 負值為閘內等待
var rate := 1.0
var playing := true
var mode := 0
var sky := 0
var course_i := 0
var crowd_i := 3
var hour := -1.0                  ## 負值 = 依賽場設定，否則為時刻
var fav := 0                       ## 人氣第一的馬，決定結果是歡呼還是錯愕
var walkers: Array[HorseVisual] = []
var walked := 0.0
var race_no := 1
var cost := 0.0
var dts := PackedFloat32Array()
var bench := -1
var bench_t := 0.0
var results: Array[String] = []
var _smp := HorseMotion.Sample.new()
var _cut := -1
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _frame := 0

func _ready() -> void:
	Engine.max_fps = 0; DisplayServer.screen_set_keep_on(true)
	cam = Camera3D.new(); cam.far = 2600.0; cam.near = .1; add_child(cam); cam.make_current(); _ui(); new_race()

func new_race() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = race_no
	var r := RaceSetup.random(rng, course_i); r.distance = 1600.0 if course_i == 0 else r.distance
	while r.entries.size() < (18 if r.course.width > 20.0 else 16): r.entries.append(RaceEntry.random(rng))
	r.weather = SKIES[sky][1] as RaceSetup.Weather; r.wetness = SKIES[sky][2]; r.wind = SKIES[sky][3] if SKIES[sky].size() > 3 else 0.0
	r.crowd = CROWDS[crowd_i][1]
	for q in [[2, "star", .3], [6, "nervous", -.1], [10, "", -.9]]:      # 示範用：保證場上有這三種馬
		var e: RaceEntry = r.entries[q[0]]; e.condition = q[2]; e.traits.clear(); if q[1] != "": e.traits.append(q[1])
	HorseNames.assign(r, rng); rec = RaceSim.run(r); motion = HorseMotion.new(rec)
	if course: course.queue_free()
	course = CourseVisual.new(); add_child(course); course.build(r.course, r.distance, rec.n); course.set_weather(SKIES[sky][1], 1.0, SKIES[sky][2], r.rail_wear)
	course.set_wind(r.wind); if hour >= 0.0: course.set_time(hour)
	btn.night.text = course.time_name(); btn.course.text = "賽場：" + r.course.name; _field(); _fans(); restart()
func _fans() -> void:
	rec.setup.crowd = CROWDS[crowd_i][1]; course.set_crowd(CROWDS[crowd_i][1]); var o := range(rec.n); o.sort_custom(func(a, b): return rec.setup.entries[a].overall() > rec.setup.entries[b].overall()); fav = o[0]
	var fans := []; var n: int = [0, 1, 5, 9][crowd_i]
	for k in n: var i: int = o[k]; fans.append({number = i + 1, name = rec.setup.entries[i].name, count = [0, 0, 5, 9][crowd_i], a = horses[i].silk_a, b = horses[i].silk_b})
	course.set_banners(fans); course.paddock.set_board("%s　%dm\n%s" % [course.course.name, rec.setup.distance, CROWDS[crowd_i][0].split(" ")[0]])
	for w in walkers: w.queue_free()
	walkers.clear()
func _paddock(d: float) -> void:       # 圍場示範：全部的馬牽著走
	var p := course.paddock
	if walkers.is_empty():
		for i in rec.n: var h := RaceHorse.new(); add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.jockey.visible = false; var v := h.visual; v.reparent(self); h.queue_free(); v.gait = HorseVisual.Gait.WALK; v.speed = 1.45; v.stride_phase = fposmod(i * .37, 1.0); walkers.append(v)
	walked += 1.45 * d; var us := []
	for i in walkers.size(): var u := walked + PaddockVisual.LOOP * i / walkers.size(); us.append(u); walkers[i].global_transform = p.place(u, .35); PaddockManner.apply(walkers[i], rec.setup.entries[i], CROWDS[crowd_i][1], walked / 1.45, i); walkers[i].advance_phase(d); walkers[i]._jockey_root.visible = false; walkers[i].refresh(d)
	p.set_grooms(us, .35, walked); p.crowd.set_mood([0, 1, 1, 1][crowd_i]); p.crowd.update(d, p.global_position)
const PADS := [[-1, "圍場：全景"], [2, "圍場：大舞台巨星"], [6, "圍場：怕吵"], [10, "圍場：狀態差"]]
var pad_i := -1
func _next_pad() -> void:              # 再按一次就換下一匹跟拍
	pad_i = (pad_i + 1) % PADS.size() if mode == 7 and pre_u < 0.0 and post_u < 0.0 else 0; mode = 7; _cut = -1; pre_u = -1.0; _end_post(); btn.cam.text = "鏡頭：圍場"; btn.pad.text = PADS[pad_i][1]
func _next_hour() -> void:
	var k := 0; for i in HOURS.size(): if HOURS[i][0] == course.time_name(): k = i
	k = (k + 1) % HOURS.size(); hour = HOURS[k][1]; course.set_time(hour); btn.night.text = HOURS[k][0]
func _mood() -> void:                  # 玩法端之後會直接給 crowd_mood，這裡先依比賽進度推算
	var rem := rec.setup.distance - rec.sample(rec.s, rec.ranking(maxf(t, 0.0))[0], maxf(t, 0.0)); var M := CrowdVisual.Mood; var m := M.CALM
	if t < 4.0: m = M.EXPECT
	elif rem <= 0.0: m = M.CHEER if rec.finish_order[0] == fav or crowd_i < 2 else M.STUNNED
	elif rem < 420.0: m = M.CHEER if crowd_i > 0 else M.TENSE
	elif rem < 900.0: m = M.TENSE
	for e in rec.events: if e.type in ["fall", "unseated"] and t > e.t and t < e.t + 5.0: m = M.GASP
	course.set_mood(m)
func _field() -> void:
	for h in horses: h.queue_free()
	horses.clear()
	for k in extra + 1:
		for i in rec.n:
			var h := RaceHorse.new(); add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.bind(rec, i); h.wetness = course.wetness(); horses.append(h)
	if not pre: pre = PreRace.new(); add_child(pre)
	pre.setup(course, rec, horses.slice(0, rec.n)); post_u = -1.0
	if not post: post = PostRace.new(); add_child(post)
	post.setup(course, rec, horses.slice(0, rec.n))
func restart() -> void: t = -2.5; _cut = -1; pre_u = -1.0; _end_post()
func _end_post() -> void:
	if post_u >= 0.0: post.finish()
	post_u = -1.0
func honour() -> void: t = rec.length() - .1; pre_u = -1.0; mode = 0; btn.cam.text = "鏡頭：自動"; post_u = 0.0
func parade() -> void: t = -2.5; mode = 0; btn.cam.text = "鏡頭：自動"; _end_post(); pre_u = 0.0
func jump_to(rem: float) -> void:        # 跳到領先馬離終點 rem 公尺時
	t = 0.0; pre_u = -1.0; _end_post()
	while t < rec.length() - 1.0 and rec.setup.distance - rec.sample(rec.s, rec.ranking(t)[0], t) > rem: t += .25
	_cut = -1
func set_sky(k: int, secs := 0.0) -> void:
	sky = k; btn.sky.text = "天氣：" + SKIES[sky][0]; course.set_weather(SKIES[sky][1], 1.0, SKIES[sky][2], rec.setup.rail_wear, secs); course.set_wind(SKIES[sky][3] if SKIES[sky].size() > 3 else 0.0)
	for h in horses: h.wetness = SKIES[sky][2]

func _process(dt: float) -> void:
	dts.append(dt); if dts.size() > 240: dts = dts.slice(60)
	var d := minf(dt, .05) * rate if playing else 0.0
	t += d
	if t > rec.length() - .02:
		if bench >= 0: jump_to(330.0)
		else: t = rec.length() - .02; d = 0.0
	if pre_u >= 0.0:
		t = -2.5; pre_u += d
		if pre_u >= PreRace.LENGTH: restart()
	if post_u >= 0.0:
		t = rec.length() - .1; post_u += d
		if post_u >= PostRace.LENGTH: restart()
	step(d); _hud(dt)

func step(d: float) -> void:
	if pre_u >= 0.0: _step_pre(d); return
	if post_u >= 0.0: _step_post(d); return
	_frame += 1; var c := rec.setup.course; var D := rec.setup.distance; var a := Time.get_ticks_usec(); var now := maxf(t, 0.0)
	for q in horses.size():
		var i := q % rec.n; var h := horses[q]; var back := (q / rec.n) * 7.0; var s := rec.sample(rec.s, i, now); var la := rec.sample(rec.lat, i, now)
		var ds := maxf(1.0, rec.sample(rec.s, i, now + .15) - rec.sample(rec.s, i, now - .15)); var dl := rec.sample(rec.lat, i, now + .15) - rec.sample(rec.lat, i, now - .15)
		h.transform = course.place(D - s + RaceHorse.NOSE + back, la, -c.dir * atan(dl / ds))
		if cam.global_position.distance_to(h.position) > 90.0 and (_frame + q) % 3 and d > 0.0: continue
		motion.sample(i, now, _smp); h.apply(_smp, maxf(t, 0.0))
		if t < 0.0: h.visual.refresh(d)
	cost = lerpf(cost, (Time.get_ticks_usec() - a) / 1000.0, .05)
	if mode == 7: _paddock(d)
	for w in walkers: w.visible = mode == 7
	_mood(); course.gate.set_race_time(t); _camera(d); course.update(d, cam, _focus_rem)
func _step_post(d: float) -> void:
	var a := Time.get_ticks_usec(); post.apply(post_u, d); cost = lerpf(cost, (Time.get_ticks_usec() - a) / 1000.0, .05)
	for w in walkers: w.visible = false
	var q := post.camera(post_u); cam.fov = q[2]; cam.look_at_from_position(q[0], q[1]); _cut = -1
	course.set_mood(CrowdVisual.Mood.CHEER); course.update(d, cam, 45.0)
func _step_pre(d: float) -> void:
	var a := Time.get_ticks_usec(); pre.apply(pre_u, d); cost = lerpf(cost, (Time.get_ticks_usec() - a) / 1000.0, .05)
	for w in walkers: w.visible = false
	var q := pre.camera(pre_u); cam.fov = q[2]; cam.look_at_from_position(q[0], q[1]); _cut = -1; var k: int = PreRace.stage_at(pre_u)[0]
	course.set_mood(CrowdVisual.Mood.EXPECT if k != PreRace.Stage.CANTER else CrowdVisual.Mood.CHEER); course.update(d, cam, rec.setup.distance if k == PreRace.Stage.LOAD else 60.0)
var _focus_rem := 0.0
var _clockc := 0.0

func _camera(dt: float) -> void:
	var c := rec.setup.course; var D := rec.setup.distance; var now := maxf(t, 0.0); var rank := rec.ranking(now); var i: int = rank[0]; var s := rec.sample(rec.s, i, now); var la := rec.sample(rec.lat, i, now); var rem := D - s; var m := mode; var w := c.width; var tag := mode
	if mode == 0:
		if t < 3.2: m = 7
		elif rem < 30.0 and t < rec.times[rec.finish_order[0]] + 2.5: m = 6
		elif rem <= 0.0: m = 5
		elif rem < 190.0: m = 1
		elif rem < 330.0: m = 8
		elif rem < c.home + 60.0: m = 2
		else: m = [1, 3, 5, 2][int(t / 8.0) % 4]
		tag = 100 + m
	if mode == 6: m = 8
	if mode == 7: m = 9
	if mode == 8: m = 10
	if mode == 9: m = 11
	if m == 5: i = rank[0]; s = rec.sample(rec.s, i, now); la = rec.sample(rec.lat, i, now)
	var P := func(ds: float, l: float, y: float) -> Vector3: return course.point(D - s - ds, l, y)
	var pos: Vector3; var look: Vector3; var fov := 48.0
	match m:
		1: pos = P.call(-2.5, w + 5.0, 3.6); look = P.call(-2.5, 2.5, 1.5); fov = 36.0
		2: pos = P.call(18.0, la + 5.5, 3.0); look = P.call(-6.0, la + 1.5, 1.3); fov = 46.0
		3: pos = P.call(-30.0, 10.0, 25.0); look = P.call(-3.0, 4.0, 0.0)
		4:
			var h := horses[i]; var x := h.global_transform * Transform3D(Basis(Vector3.BACK, h.visual.lean * HorseVisual.LEAN_MAX), Vector3.ZERO); pos = x * Vector3(0, 2.45, -.35); look = x * Vector3(0, 1.5, 9.0); fov = 72.0
		5: pos = P.call(-1.2, la + 7.5, 1.6); look = P.call(-1.4, la, 1.25); fov = 40.0
		8: pos = P.call(11.0, -1.4, 1.9); look = P.call(-3.0, la + 2.6, 2.9); fov = 56.0
		9:
			var q := course.paddock.global_transform; var a := _clockc * .06; pos = q * Vector3(sin(a) * 5.0 - 5.0, 1.9, -1.6); look = q * Vector3(sin(a) * 5.0 + 1.0, 1.75, -10.5); fov = 60.0
			var pk: int = PADS[maxi(pad_i, 0)][0]
			if pk >= 0 and pk < walkers.size(): var x := walkers[pk].global_transform; pos = x * Vector3(-2.25, 1.75, 3.9); look = x * Vector3(0, 1.30, .45); fov = 60.0
		10: pos = course.point(-6.0, w + 2.0, 3.2); look = course.point(46.0, w + 42.0, 9.0); fov = 58.0
		11: pos = course.point(70.0, w + 31.0, 15.0); look = course.point(rem + 2.0, -20.0, 1.0); fov = 50.0
		6: pos = course.point(-3.0, w + 4.0, 4.4); look = course.point(clampf(rem + 3.0, -6.0, 34.0), 3.0, 1.0); fov = 52.0
		7: pos = course.point(D - 15.0 - s * .55, w * .72, 2.6); look = course.point(D - s * .9 + 1.0, w * .36, 1.3); fov = 52.0
	horses[i].jockey.visible = not (m == 4) and not (_smp.jockey == 4 and _smp.jockey_time > 6.0)
	_clockc += dt
	_focus_rem = (D - s) if m != 6 else 8.0
	var k := 1.0 if tag != _cut or dt <= 0.0 or m in [4, 5, 6, 9, 10] else 1.0 - exp(-dt * 8.0)
	_cut = tag; _eye = pos if k == 1.0 else _eye.lerp(pos, k); _aim = look if k == 1.0 else _aim.lerp(look, k); cam.fov = fov; cam.look_at_from_position(_eye, _aim)

# ---------- 跑分 ----------
const PLAN := [["對照（開始）", 0, 0, 1.0, 6, .95, 0, 0], ["圍場近照", 0, 0, 1.0, 7, .95, 0, 2, 2.0], ["鏡頭跟拍", 0, 0, 1.0, 5, .95, 2, 0], ["大雨直線", 3, 0, 1.0, 6, .95, 0, 1], ["扶帽致意", 0, 0, 1.0, 7, .95, 2, 0, 8.0, 1], ["對照（結束）", 0, 0, 1.0, 6, .95, 0, 0]]      # 頭尾是同一個場景，用來看手機本身有沒有降速。第 7 項 0 白天、1 夜間、2 黃昏；第 8 項為賽場；第 9 項為起始秒數；第 10 項 1 為賽後、0 為進場
var _home := 0
var pre: PreRace                  ## 賽前進場；pre_u < 0 為不播放
var pre_u := -1.0
var post: PostRace                ## 賽後；post_u < 0 為不播放
var post_u := -1.0
var refs: Array[float] = []
## 固定不變的計算量（毫秒）。同一支手機每次都該差不多；變大就是處理器被降速，與畫面無關
func _reference() -> float:
	var a := Time.get_ticks_usec(); var x := 0.5
	for i in 4000: x = fposmod(x * 1.7 + .31, 1.0)
	return (Time.get_ticks_usec() - a) / 1000.0
func _render_ms() -> String:
	var vp := get_viewport().get_viewport_rid(); var g := RenderingServer.viewport_get_measured_render_time_gpu(vp); return "　繪%.1f%s" % [RenderingServer.viewport_get_measured_render_time_cpu(vp), "　GPU%.1f" % g if g > 0.0 else ""]
## 螢幕更新率、省電模式、發熱等級（Android 才讀得到後兩項）
func device_state() -> String:
	var save := "未知"; var heat := "未知"
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var c: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext(); var pm: Variant = c.getSystemService("power") if c else null
		if pm:
			var on: Variant = pm.isPowerSaveMode(); if on != null: save = "開" if on else "關"
			var h: Variant = pm.getCurrentThermalStatus(); if h is int: heat = ["正常", "微熱", "中度", "嚴重", "危急", "緊急", "關機"][clampi(h, 0, 6)]
	return "螢幕 %.0f Hz　省電 %s　發熱 %s" % [DisplayServer.screen_get_refresh_rate(), save, heat]
func start_bench() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	results.clear(); _home = course_i; panel.visible = false; mode = 0; rate = 1.0; playing = true; bench = -1; _bench_step()
func _bench_step() -> void:
	bench += 1
	if bench >= PLAN.size():
		bench = -1; panel.visible = true; extra = 0; mode = 0; get_viewport().scaling_3d_scale = 1.0; course_i = _home; new_race(); set_sky(0); course.set_time(hour if hour >= 0.0 else (20.0 if course.course.night else 13.0)); _field(); _fans(); restart()
		results.append("%s　%s\n%s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), device_state()]); return
	var p: Array = PLAN[bench]; bench_t = 0.0; refs.clear(); extra = p[2]; if p[7] != course_i or bench == 0: course_i = p[7]; new_race()
	set_sky(p[1]); course.set_time([13.0, 20.0, 17.3][p[6]]); _field(); get_viewport().scaling_3d_scale = p[3]; mode = p[4]; pad_i = 2 if bench == 1 else 0; _fans(); course.set_crowd(p[5])
	if p.size() > 9 and p[9] == 1: honour(); post_u = p[8]
	elif p.size() > 8: parade(); pre_u = p[8]
	else: jump_to(330.0)
func _hud(dt: float) -> void:
	if dts.is_empty(): return
	var sum := 0.0; for x in dts: sum += x
	var w := PackedFloat32Array(dts); w.sort(); var fps := dts.size() / sum; var low := 1.0 / w[int(w.size() * .95)]
	if bench >= 0:
		bench_t += dt; if _frame % 20 == 0 and bench_t > 2.0: refs.append(_reference())
		if bench_t > 2.0 and bench_t - dt <= 2.0: dts.clear()
		elif bench_t > 9.0: refs.sort(); results.append("%s %.0f/%.0f　動%.1f　準%.2f%s" % [PLAN[bench][0], fps, low, cost, refs[refs.size() / 2] if refs.size() else 0.0, _render_ms()]); _bench_step()
	var R := RenderingServer
	info.text = "%s %dm　剩 %d m　%.1f 秒\nFPS %.0f（較差 5%% %.0f）　動作 %.1f ms\n三角面 %dk　繪製 %d　觀眾 %d\n%s" % [rec.setup.course.name, rec.setup.distance, maxf(0.0, rec.setup.distance - rec.sample(rec.s, rec.ranking(maxf(t, 0.0))[0], maxf(t, 0.0))), t, fps, low, cost,
		R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), course.crowd.people() + course.paddock.crowd.people(), "\n".join(results)]

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl); info = Label.new(); info.position = Vector2(20, 60); info.add_theme_font_size_override("font_size", 24); info.add_theme_color_override("font_outline_color", Color.BLACK); info.add_theme_constant_override("outline_size", 8); cl.add_child(info)
	panel = VBoxContainer.new(); panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16); panel.grow_vertical = Control.GROW_DIRECTION_BEGIN; cl.add_child(panel)
	_row([["bench", "跑分（約 1 分鐘）", start_bench]])
	_row([["cam", "鏡頭：自動", func(): mode = (mode + 1) % CAMS.size(); _cut = -1; btn.cam.text = "鏡頭：" + CAMS[mode]], ["sky", "天氣：晴", func(): set_sky((sky + 1) % SKIES.size(), 4.0)], ["rate", "1 倍", func(): rate = {1.0: .25, .25: 2.0, 2.0: 1.0}[rate]; btn.rate.text = "%s 倍" % (str(rate) if rate < 1 else str(int(rate)))], ["play", "暫停", func(): playing = not playing; btn.play.text = "暫停" if playing else "繼續"]])
	_row([["crowd", "觀眾：G1 滿場", func(): crowd_i = (crowd_i + 1) % 4; btn.crowd.text = "觀眾：" + CROWDS[crowd_i][0]; _fans()], ["pad", "圍場", _next_pad], ["seat", "觀眾席", func(): mode = 8; _cut = -1; btn.cam.text = "鏡頭：觀眾席"; jump_to(300.0)]])
	_row([["course", "賽場", func(): course_i = (course_i + 1) % Course.LIST.size(); hour = -1.0; new_race()], ["night", "白天", _next_hour]])
	_row([["p", "進場", parade], ["a", "出閘", restart], ["b", "對面", func(): jump_to(1100.0)], ["c", "直線", func(): jump_to(420.0)], ["w", "賽後", honour], ["d", "換場", func(): race_no += 1; new_race()], ["f", "跑姿", func(): get_tree().change_scene_to_file("res://art/demo/gaits.tscn")], ["e", "單馬", func(): get_tree().change_scene_to_file("res://art/demo/bench.tscn")]])
func _row(a: Array) -> void:
	var r := HBoxContainer.new(); panel.add_child(r)
	for q in a:
		var b := Button.new(); b.text = q[1]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 76; b.add_theme_font_size_override("font_size", 25); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(q[2]); r.add_child(b); btn[q[0]] = b
