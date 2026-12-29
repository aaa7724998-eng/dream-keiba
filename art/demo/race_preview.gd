extends Node3D
## 賽場預覽：用玩法端的真實比賽資料，配上正式的馬、騎師與賽場。也負責賽場版跑分。
const CAMS := ["自動", "側面", "前方", "空拍", "騎師", "近拍", "看台"]
const SKIES := [["晴", 0, 0.0], ["陰", 1, 0.1], ["小雨", 2, 0.45], ["大雨", 3, 0.95]]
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
	r.weather = [0, 1, 2, 3][sky] as RaceSetup.Weather; r.wetness = SKIES[sky][2]; r.wind = 0.0
	HorseNames.assign(r, rng); rec = RaceSim.run(r); motion = HorseMotion.new(rec)
	if course: course.queue_free()
	course = CourseVisual.new(); add_child(course); course.build(r.course, r.distance, rec.n); course.set_weather(SKIES[sky][1], 1.0, SKIES[sky][2], r.rail_wear)
	_field(); restart()
func _field() -> void:
	for h in horses: h.queue_free()
	horses.clear()
	for k in extra + 1:
		for i in rec.n:
			var h := RaceHorse.new(); add_child(h); h.setup(rec.setup.entries[i], i + 1, rec.n); h.bind(rec, i); h.wetness = course.wetness(); horses.append(h)
func restart() -> void: t = -2.5; _cut = -1
func jump_to(rem: float) -> void:        # 跳到領先馬離終點 rem 公尺時
	t = 0.0
	while t < rec.length() - 1.0 and rec.setup.distance - rec.sample(rec.s, rec.ranking(t)[0], t) > rem: t += .25
	_cut = -1
func set_sky(k: int, secs := 0.0) -> void:
	sky = k; btn.sky.text = "天氣：" + SKIES[sky][0]; course.set_weather(SKIES[sky][1], 1.0, SKIES[sky][2], rec.setup.rail_wear, secs)
	for h in horses: h.wetness = SKIES[sky][2]

func _process(dt: float) -> void:
	dts.append(dt); if dts.size() > 240: dts = dts.slice(60)
	var d := minf(dt, .05) * rate if playing else 0.0
	t += d
	if t > rec.length() - .02:
		if bench >= 0: jump_to(900.0)
		else: t = rec.length() - .02; d = 0.0
	step(d); _hud(dt)

func step(d: float) -> void:
	_frame += 1; var c := rec.setup.course; var D := rec.setup.distance; var a := Time.get_ticks_usec(); var now := maxf(t, 0.0)
	for q in horses.size():
		var i := q % rec.n; var h := horses[q]; var back := (q / rec.n) * 7.0; var s := rec.sample(rec.s, i, now); var la := rec.sample(rec.lat, i, now)
		var ds := maxf(1.0, rec.sample(rec.s, i, now + .15) - rec.sample(rec.s, i, now - .15)); var dl := rec.sample(rec.lat, i, now + .15) - rec.sample(rec.lat, i, now - .15)
		h.transform = course.place(D - s + RaceHorse.NOSE + back, la, -c.dir * atan(dl / ds))
		if cam.global_position.distance_to(h.position) > 90.0 and (_frame + q) % 3 and d > 0.0: continue
		motion.sample(i, now, _smp); h.apply(_smp, maxf(t, 0.0))
		if t < 0.0: h.visual.refresh(d)
	cost = lerpf(cost, (Time.get_ticks_usec() - a) / 1000.0, .05)
	course.gate.set_race_time(t); _camera(d); course.update(d, cam, _focus_rem)
var _focus_rem := 0.0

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
		6: pos = course.point(-3.0, w + 4.0, 4.4); look = course.point(clampf(rem + 3.0, -6.0, 34.0), 3.0, 1.0); fov = 52.0
		7: pos = course.point(D - 15.0 - s * .55, w * .72, 2.6); look = course.point(D - s * .9 + 1.0, w * .36, 1.3); fov = 52.0
	horses[i].jockey.visible = not (m == 4) and not (_smp.jockey == 4 and _smp.jockey_time > 6.0)
	_focus_rem = (D - s) if m != 6 else 8.0
	var k := 1.0 if tag != _cut or dt <= 0.0 or m in [4, 5, 6] else 1.0 - exp(-dt * 8.0)
	_cut = tag; _eye = pos if k == 1.0 else _eye.lerp(pos, k); _aim = look if k == 1.0 else _aim.lerp(look, k); cam.fov = fov; cam.look_at_from_position(_eye, _aim)

# ---------- 跑分 ----------
const PLAN := [["晴 18 匹", 0, 0, 1.0], ["大雨 18 匹", 3, 0, 1.0], ["大雨 36 匹", 3, 1, 1.0], ["大雨 54 匹", 3, 2, 1.0], ["大雨 18 匹、2 倍像素", 3, 0, 1.414]]
func start_bench() -> void:
	results.clear(); panel.visible = false; mode = 0; rate = 1.0; playing = true; bench = -1; _bench_step()
func _bench_step() -> void:
	bench += 1
	if bench >= PLAN.size():
		bench = -1; panel.visible = true; extra = 0; get_viewport().scaling_3d_scale = 1.0; set_sky(0); _field(); restart()
		results.append("%s　%s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()]); return
	var p: Array = PLAN[bench]; bench_t = 0.0; extra = p[2]; set_sky(p[1]); _field(); get_viewport().scaling_3d_scale = p[3]; mode = 2; jump_to(700.0)
func _hud(dt: float) -> void:
	if dts.is_empty(): return
	var sum := 0.0; for x in dts: sum += x
	var w := PackedFloat32Array(dts); w.sort(); var fps := dts.size() / sum; var low := 1.0 / w[int(w.size() * .95)]
	if bench >= 0:
		bench_t += dt
		if bench_t > 2.0 and bench_t - dt <= 2.0: dts.clear()
		elif bench_t > 9.0: results.append("%s：平均 %.0f　較差 5%% %.0f　動作 %.1f ms" % [PLAN[bench][0], fps, low, cost]); _bench_step()
	var R := RenderingServer
	info.text = "%s %dm　剩 %d m　%.1f 秒\nFPS %.0f（較差 5%% %.0f）　動作 %.1f ms\n三角面 %dk　繪製 %d\n%s" % [rec.setup.course.name, rec.setup.distance, maxf(0.0, rec.setup.distance - rec.sample(rec.s, rec.ranking(maxf(t, 0.0))[0], maxf(t, 0.0))), t, fps, low, cost,
		R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "\n".join(results)]

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl); info = Label.new(); info.position = Vector2(20, 60); info.add_theme_font_size_override("font_size", 24); info.add_theme_color_override("font_outline_color", Color.BLACK); info.add_theme_constant_override("outline_size", 8); cl.add_child(info)
	panel = VBoxContainer.new(); panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16); panel.grow_vertical = Control.GROW_DIRECTION_BEGIN; cl.add_child(panel)
	_row([["bench", "跑分（約 50 秒）", start_bench]])
	_row([["cam", "鏡頭：自動", func(): mode = (mode + 1) % 7; _cut = -1; btn.cam.text = "鏡頭：" + CAMS[mode]], ["sky", "天氣：晴", func(): set_sky((sky + 1) % 4, 4.0)], ["rate", "1 倍", func(): rate = {1.0: .25, .25: 2.0, 2.0: 1.0}[rate]; btn.rate.text = "%s 倍" % (str(rate) if rate < 1 else str(int(rate)))], ["play", "暫停", func(): playing = not playing; btn.play.text = "暫停" if playing else "繼續"]])
	_row([["a", "出閘", restart], ["b", "對面直線", func(): jump_to(1100.0)], ["c", "最後直線", func(): jump_to(420.0)], ["d", "換一場", func(): race_no += 1; new_race()], ["e", "單馬動作", func(): get_tree().change_scene_to_file("res://art/demo/bench.tscn")]])
func _row(a: Array) -> void:
	var r := HBoxContainer.new(); panel.add_child(r)
	for q in a:
		var b := Button.new(); b.text = q[1]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 76; b.add_theme_font_size_override("font_size", 25); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(q[2]); r.add_child(b); btn[q[0]] = b
