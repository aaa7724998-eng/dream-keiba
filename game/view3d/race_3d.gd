extends Node3D
## 立體比賽檢視。馬匹與賽場由美術端提供（art/）；鏡頭是基本版，正式導播在 M3。

const WAIT := 2.5              ## 開閘前的秒數
const CAMS := ["自動", "側面", "前方", "空拍", "騎師", "近拍"]
var rec: RaceRecording
var motion: HorseMotion
var rng := RandomNumberGenerator.new()
var course_i := 0
var weather := 0
var t := 0.0                  ## 負值為閘內等待
var rate := 1.0
var playing := true
var cam_mode := 0
var focus := -1
var rank: Array = []
var world: Node3D
var rigs: Array[RaceHorse] = []
var course: CourseVisual
var tags: Array[Label3D] = []
var cam: Camera3D
var next_event := 0
var ms := 0.0                 ## 動作計算耗時，平滑後的毫秒
var _s := HorseMotion.Sample.new()
var _frame := 0
var _cut := -1
var _hidden := -1
var l_info: Label
var l_say: Label
var l_focus: Label
var l_perf: Label
var strip: HBoxContainer
var chips: Array[Button] = []
var b := {}

func _ready() -> void:
	rng.randomize()
	_ui()
	new_race()

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var top := VBoxContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	top.offset_top = 40
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l_info = _label(top, 26)
	strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 3)
	top.add_child(strip)
	l_focus = _label(top, 22)
	var bot := VBoxContainer.new()
	root.add_child(bot)
	bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	bot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot.offset_bottom = -24
	bot.add_theme_constant_override("separation", 8)
	l_say = _label(bot, 28)
	l_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for row in [[["cam", "", _next_cam], ["rate", "1 倍", _next_rate], ["play", "暫停", _toggle], ["again", "重看", restart]],
			[["course", "", _next_course], ["weather", "", _next_weather], ["new", "新比賽", new_race], ["lab", "跑姿比較", func(): get_tree().change_scene_to_file("res://game/view3d/gait_lab.tscn")], ["bench", "跑分", func(): get_tree().change_scene_to_file("res://art/demo/race_preview.tscn")]]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		bot.add_child(h)
		for x in row:
			var q := Button.new()
			q.text = x[1]
			q.custom_minimum_size.y = 60
			q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			q.clip_text = true
			q.add_theme_font_size_override("font_size", 23)
			q.pressed.connect(x[2])
			h.add_child(q)
			b[x[0]] = q
	l_perf = _label(bot, 16)
	b.cam.text = "鏡頭：" + CAMS[cam_mode]

func _label(p: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func _next_cam() -> void:
	cam_mode = (cam_mode + 1) % CAMS.size()
	_cut = -1
	b.cam.text = "鏡頭：" + CAMS[cam_mode]
func _next_rate() -> void:
	rate = {1.0: 0.5, 0.5: 0.25, 0.25: 2.0, 2.0: 4.0, 4.0: 1.0}[rate]
	b.rate.text = "%s 倍" % (str(int(rate)) if rate >= 1.0 else str(rate))
func _toggle() -> void:
	playing = not playing
	b.play.text = "暫停" if playing else "繼續"
func _next_course() -> void:
	course_i = (course_i + 1) % Course.LIST.size()
	new_race()
func _next_weather() -> void:
	weather = (weather + 1) % RaceSetup.WEATHER_NAMES.size()
	new_race()

func new_race() -> void:
	var r := RaceSetup.random(rng, course_i)
	r.set_weather(weather, rng)
	HorseNames.assign(r, rng)
	b.course.text = r.course.name
	b.weather.text = RaceSetup.WEATHER_NAMES[weather]
	show_race(r)

func show_race(r: RaceSetup) -> void:
	rec = RaceSim.run(r)
	motion = HorseMotion.new(rec)
	focus = -1
	if world:
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	course = CourseVisual.new()
	world.add_child(course)
	course.build(r.course, r.distance, rec.n)
	course.set_weather(r.weather, 1.0, r.wetness, r.rail_wear)
	cam = Camera3D.new()
	cam.far = 2600.0
	cam.near = 0.1
	world.add_child(cam)
	cam.make_current()
	rigs.clear()
	_hidden = -1
	tags.clear()
	chips.clear()
	for c in strip.get_children():
		c.queue_free()
	for i in rec.n:
		var h := RaceHorse.new()
		world.add_child(h)
		h.setup(r.entries[i], i + 1, rec.n)
		h.bind(rec, i)
		h.wetness = r.wetness
		var side := motion.fall_side(i)
		h.visual.fall_kind = HorseVisual.Fall.SIDE if side else HorseVisual.Fall.FORWARD
		if side:
			h.visual.fall_side = side
		rigs.append(h)
		var l := Label3D.new()
		l.text = str(i + 1)
		l.font_size = 80
		l.outline_size = 24
		l.pixel_size = 0.005
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.75
		h.add_child(l)
		tags.append(l)
		var q := Button.new()
		q.custom_minimum_size = Vector2(0, 46)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.add_theme_font_size_override("font_size", 19)
		q.pressed.connect(func(): focus = -1 if focus == rank[i] else rank[i]; _cut = -1)
		strip.add_child(q)
		chips.append(q)
	restart()

func restart() -> void:
	t = -WAIT
	next_event = 0
	_cut = -1
	l_say.text = ""
	rank = rec.ranking(0.0)
	if not playing:
		_toggle()

func _process(dt: float) -> void:
	if playing:
		t = minf(t + dt * rate, rec.length() - 0.01)
	refresh(dt)

func refresh(dt: float) -> void:
	_frame += 1
	var now := maxf(t, 0.0)
	var step := dt * rate if playing else 0.0
	rank = rec.ranking(now)
	var c := rec.setup.course
	var D := rec.setup.distance
	var t0 := Time.get_ticks_usec()
	for i in rec.n:
		var s := rec.sample(rec.s, i, now)
		var la := rec.sample(rec.lat, i, now)
		var h := rigs[i]
		var dl := rec.sample(rec.lat, i, now + 0.15) - rec.sample(rec.lat, i, now - 0.15)
		var ds := maxf(1.0, rec.sample(rec.s, i, now + 0.15) - rec.sample(rec.s, i, now - 0.15))
		h.transform = course.place(D - s + RaceHorse.NOSE, la, -c.dir * atan(dl / ds))
		var far := cam.global_position.distance_to(h.position)
		tags[i].visible = cam_mode != 5 and not (cam_mode == 4 and i == _target())
		tags[i].modulate = Color("ffd84a") if i == focus else Color.WHITE
		# 遠處的馬隔格更新，節省手機運算
		if far > 90.0 and (_frame + i) % 3 != 0 and dt > 0.0:
			continue
		motion.sample(i, now, _s)
		h.apply(_s, now)
		if t < 0.0:
			h.visual.refresh(step)
	var hide := _target() if cam_mode == 4 else -1      # 騎師視角時藏起自己
	if _hidden != hide:
		if _hidden >= 0:
			rigs[_hidden].jockey.visible = true
		_hidden = hide
	if hide >= 0:
		rigs[hide].jockey.visible = false
	ms = lerpf(ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	while next_event < rec.events.size() and rec.events[next_event].t <= t:
		var x := RaceText.line(rec, rec.events[next_event])
		if x != "":
			l_say.text = x
		next_event += 1
	course.gate.set_race_time(t)
	_camera(dt)
	course.update(step, cam, D - rec.sample(rec.s, _target(), now))
	_hud()

func _target() -> int:
	return focus if focus >= 0 else rank[0]

func _hud() -> void:
	var r := rec.setup
	var rem := maxf(0.0, r.distance - rec.sample(rec.s, rank[0], maxf(t, 0.0)))
	l_info.text = "%s %s%dm　剩 %d m　%.1f 秒" % [r.course.name, "泥地" if r.course.surface else "草地", r.distance, rem, t]
	for k in rec.n:
		chips[k].text = str(rank[k] + 1)
		chips[k].modulate = Color("ffd84a") if rank[k] == focus else Color.WHITE
	var i := _target()
	var e := r.entries[i]
	motion.sample(i, maxf(t, 0.0), _s)
	l_focus.text = "%d %s（%s）%s\n步幅 %.1f m　步頻 %.2f 次/秒　%s領先腳　體力 %d%%" % [i + 1, e.name, RaceEntry.STYLE_NAMES[e.style], "、".join(e.traits.map(func(q): return Traits.label(q))),
		_s.stride_length, _s.speed / _s.stride_length, "左" if _s.lead > 0 else "右", (1.0 - _s.fatigue) * 100]
	l_perf.text = "%d fps　動作 %.1f ms" % [Engine.get_frames_per_second(), ms]

func _camera(dt: float) -> void:
	var c := rec.setup.course
	var D := rec.setup.distance
	var i := _target()
	var s := rec.sample(rec.s, i, maxf(t, 0.0))
	var la := rec.sample(rec.lat, i, maxf(t, 0.0))
	var mode := cam_mode
	var cut := cam_mode * 10
	if mode == 0:
		var rem := D - rec.sample(rec.s, rank[0], maxf(t, 0.0))
		if t < 5.0: mode = 2
		elif rem < 35.0 and t < rec.times[rec.finish_order[0]] + 2.5: mode = 6
		elif rem <= 0.0:
			mode = 5
			i = rec.finish_order[0]
			s = rec.sample(rec.s, i, maxf(t, 0.0))
			la = rec.sample(rec.lat, i, maxf(t, 0.0))
		elif rem < 260.0: mode = 1
		elif rem < c.home + 90.0: mode = 2
		else: mode = [1, 3, 5, 2][int(t / 9.0) % 4]
		cut = 100 + mode
	var pos := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	var pack := s - (0.0 if focus >= 0 else 5.0)
	match mode:
		1:
			pos = course.point(D - pack, c.width + 5.0, 3.6)
			look = course.point(D - pack, 2.5, 0.9)
			fov = 48.0
		2:
			pos = course.point(D - s - 17.0, la + 5.0, 3.0)
			look = course.point(D - s + 5.0, la, 1.0)
			fov = 46.0
		3:
			pos = course.point(D - pack + 24.0, 10.0, 26.0)
			look = course.point(D - pack, 3.0, 0.0)
			fov = 48.0
		4:
			var h := rigs[i]
			pos = h.global_transform * Vector3(0.0, 2.45, -0.35)
			look = h.global_transform * Vector3(0.0, 1.5, 9.0)
			fov = 72.0
		5:
			pos = course.point(D - s - 1.5, la + 7.5, 1.5)
			look = course.point(D - s + 1.6, la, 1.15)
			fov = 42.0
		6:
			pos = course.point(-2.0, c.width + 3.0, 4.2)
			look = course.point(clampf(D - s + 3.0, -6.0, 30.0), 3.0, 0.8)
			fov = 50.0
	var k := 1.0 if cut != _cut or dt <= 0.0 or mode in [4, 5] else 1.0 - exp(-dt * 8.0 * maxf(1.0, rate))
	_cut = cut
	_eye = pos if k == 1.0 else _eye.lerp(pos, k)
	_aim = look if k == 1.0 else _aim.lerp(look, k)
	cam.fov = fov
	cam.look_at_from_position(_eye, _aim)
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
