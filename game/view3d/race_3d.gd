extends Node3D
## 比賽轉播畫面。只讀錄製資料：導播排鏡頭、播報出字幕與語音、觀眾與聲音跟著賽況變化。

## [名稱, RaceCamera 的 kind]；第一個由導播決定
const CAMS := [["導播", ""], ["側面", "side"], ["前方", "front"], ["空拍", "aerial"], ["騎師", "rider"], ["近拍", "close"], ["貼地", "low"], ["追逐", "chase"], ["看台", "tv"]]
const HOURS := [["時段：自動", -1.0], ["清晨", 6.5], ["白天", 13.0], ["黃昏", 17.3], ["夜間", 20.0]]
const CROWDS := [0.1, 0.3, 0.65, 0.95]
var rec: RaceRecording
var motion: HorseMotion
var odds: Odds
var director: Director
var talk: Commentary
var crowd: Crowd
var rng := RandomNumberGenerator.new()
var course_i := 0
var weather := 0
var _turned := false
var hour_i := 0               ## 0 為依賽程
var grade := 2
var t := 0.0                  ## 比賽時間；負值為開賽前
var air := 0.0                ## 轉播時間：實況時等於 t，重播期間繼續前進，供播報使用
var seg := 0                  ## 目前播到 director.program 的第幾段
var rate := 1.0
var playing := true
var cam_mode := 0
var career := false            ## 播放馬房安排的比賽；否則是自由觀賽
var mine := -1                ## 自己的馬，也是手動鏡頭跟拍的對象
var rank: Array = []
var world: Node3D
var rigs: Array[RaceHorse] = []
var course: CourseVisual
var stands: CrowdShow
var pre: PreRace              ## 賽前進場（美術端）
var post: PostRace            ## 賽後頒獎（美術端）
var _scene := ""              ## 目前由誰擺放馬匹：pre、post 或空白（比賽資料）
var cam: Camera3D
var eye: RaceCamera
var sound: RaceSound
var voice: Voice
var music: Music
var smooth: Smooth
var _sung := {}
var ms := 0.0                 ## 動作計算耗時，平滑後的毫秒
var _line := -1
var _s := HorseMotion.Sample.new()
var _frame := 0
var _cut := true
var _hidden := -1
var hud: RaceHud               ## 轉播介面（美術端 art/ui）
var l_perf: Label
var more: VBoxContainer
var bar: Control               ## 下方按鈕列，沒操作時變淡
var _idle := 0.0
var b_out: Button
var b := {}

func _ready() -> void:
	DisplayServer.screen_set_keep_on(true)
	rng.randomize()
	sound = RaceSound.new()
	add_child(sound)
	voice = Voice.new()
	add_child(voice)
	voice.on = Prefs.on("voice")
	music = Music.new()
	add_child(music)
	smooth = Smooth.new()
	add_child(smooth)
	sound.on = Prefs.on("sound")
	career = Stable.showing != null
	_ui()
	b.sound.text = "音效：" + ("開" if sound.on else "關")
	if career:
		show_race(Stable.showing.setup, Stable.showing)
	else:
		new_race()

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	hud = RaceHud.new()
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.can_pick = not career
	hud.picked.connect(func(i): pick(-1 if mine == i else i))
	var bot := VBoxContainer.new()
	root.add_child(bot)
	bar = bot
	bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	bot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot.offset_bottom = -18
	bot.add_theme_constant_override("separation", 8)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more = VBoxContainer.new()
	more.add_theme_constant_override("separation", 8)
	more.visible = false
	bot.add_child(more)
	if career:
		b_out = Button.new()
		b_out.text = "看賽後報告"
		b_out.custom_minimum_size.y = 76
		UiKit.dress(b_out, true)
		b_out.add_theme_font_size_override("font_size", 28)
		b_out.focus_mode = Control.FOCUS_NONE
		b_out.pressed.connect(_leave)
		bot.add_child(b_out)
	_row(more, [["course", "", _next_course], ["weather", "", _next_weather], ["hour", "", _next_hour], ["grade", "", _next_grade], ["new", "新比賽", new_race]])
	_row(more, [["voice", "語音：開", _toggle_voice], ["sound", "音效：開", _toggle_sound], ["music", "音樂：開", _toggle_music], ["out", "離開賽場", _leave], ["bench", "跑分", _open.bind("res://art/demo/race_preview.tscn")]])
	if career:      # 賽事已經決定，不能更換
		for k in ["course", "weather", "hour", "grade", "new", "bench"]:
			b[k].visible = false
	_row(bot, [["cam", "鏡頭：導播", _next_cam], ["rate", "1 倍", _next_rate], ["play", "暫停", _toggle], ["again", "跳過", _skip], ["more", "選單", func(): more.visible = not more.visible]])
	l_perf = _label(more, 16)

func _row(box: Control, items: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	box.add_child(h)
	for x in items:
		var q := Button.new()
		q.text = x[1]
		q.custom_minimum_size.y = 54
		UiKit.dress(q)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.clip_text = true
		q.focus_mode = Control.FOCUS_NONE
		q.add_theme_font_size_override("font_size", 21)
		q.pressed.connect(x[2])
		h.add_child(q)
		b[x[0]] = q

func _label(p: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		_idle = 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		hud.tap(hud.get_local_mouse_position())

func _leave() -> void:
	Stable.showing = null
	Stable.showing_bets = []
	_open("res://game/stable/stable.tscn")

func _open(path: String) -> void:
	voice.hush()
	get_tree().change_scene_to_file(path)
func _next_cam() -> void:
	cam_mode = (cam_mode + 1) % CAMS.size()
	_cut = true
	b.cam.text = "鏡頭：" + CAMS[cam_mode][0]
func _next_rate() -> void:
	rate = {1.0: 0.5, 0.5: 0.25, 0.25: 2.0, 2.0: 4.0, 4.0: 1.0}[rate]
	b.rate.text = "%s 倍" % (str(int(rate)) if rate >= 1.0 else str(rate))
	if rate != 1.0:
		voice.hush()
func _toggle() -> void:
	playing = not playing
	b.play.text = "暫停" if playing else "繼續"
	if not playing:
		voice.hush()
func _toggle_voice() -> void:
	voice.on = not voice.on
	Prefs.put("voice", voice.on)
	voice.hush()
func _toggle_sound() -> void:
	sound.on = not sound.on
	Prefs.put("sound", sound.on)
	b.sound.text = "音效：" + ("開" if sound.on else "關")
func _toggle_music() -> void:
	Prefs.put("music", not Prefs.on("music"))
func _next_course() -> void:
	course_i = (course_i + 1) % Course.LIST.size()
	new_race()
func _next_weather() -> void:
	weather = (weather + 1) % RaceSetup.WEATHER_NAMES.size()
	new_race()
func _next_hour() -> void:
	hour_i = (hour_i + 1) % HOURS.size()
	new_race()
func _next_grade() -> void:
	grade = (grade + 1) % 4
	new_race()

## 開賽前跳到開閘，重播中跳下一段，其他時候從頭看
func _skip() -> void:
	if t < -2.5 and seg < director.program.size() - 1:
		t = -2.5
		_seek()
	elif director.program[seg].replay:
		_enter(seg + 1)
	else:
		restart()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		more.visible = not more.visible
	elif what == NOTIFICATION_APPLICATION_PAUSED and playing and voice:
		_toggle()

func new_race() -> void:
	var r := RaceSetup.random(rng, course_i)
	r.set_weather(weather, rng)
	r.crowd = CROWDS[grade]
	if hour_i > 0:
		r.hour = HOURS[hour_i][1]
	HorseNames.assign(r, rng)
	show_race(r)

func show_race(r: RaceSetup, done: RaceRecording = null) -> void:
	rec = done if done else RaceSim.run(r)
	motion = HorseMotion.new(rec)
	odds = Odds.new(r)
	mine = Stable.showing_me if career else -1
	hud.bets = Stable.showing_bets if career else []
	b.course.text = r.course.name + Course.label(Course.find(r.course.id))
	b.hour.text = HOURS[hour_i][0]
	b.weather.text = RaceSetup.WEATHER_NAMES[r.weather]
	b.grade.text = Odds.GRADES[Odds.grade(r)]
	if world:
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	course = CourseVisual.new()
	world.add_child(course)
	CourseScenery.month = _month(r)
	course.build(r.course, r.distance, rec.n)
	course.set_weather(r.weather, 1.0, r.wetness, r.rail_wear)
	_turned = false
	course.set_wind(r.wind)
	course.set_time(r.hour)
	CutIn.light(course.sun)
	cam = Camera3D.new()
	cam.far = 2600.0
	cam.near = 0.1
	world.add_child(cam)
	cam.make_current()
	rigs.clear()
	_hidden = -1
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
	eye = RaceCamera.new(rec, course, rigs)
	_plan()
	stands = CrowdShow.new()
	world.add_child(stands)
	var colors := {}
	var second := {}
	for f in crowd.fans:
		colors[f.horse] = rigs[f.horse].silk_a
		second[f.horse] = rigs[f.horse].silk_b
	stands.build(crowd, course, colors, second)
	pre = PreRace.new()
	world.add_child(pre)
	pre.setup(course, rec, rigs)
	post = PostRace.new()
	world.add_child(post)
	post.setup(course, rec, rigs)
	_scene = ""
	restart()

func _plan() -> void:
	director = Director.new(rec, odds, mine)
	talk = Commentary.new(rec, odds, director)
	crowd = Crowd.new(rec, odds, director.time_at(rec.setup.course.home), mine)
	hud.sky = RaceSetup.WEATHER_NAMES[rec.setup.weather]
	hud.hours = course.time_name() if course else ""
	hud.setup(rec, odds, director.time_at(rec.setup.course.home), mine, _title(), rigs)

## 這場比賽的月份，決定櫻花、紅葉與山頂積雪。自由觀賽由種子決定，下雪時一定是冬天
func _month(r: RaceSetup) -> int:
	if career and Stable.current and Stable.current.report.has("race"):
		return (int(Stable.current.report.race.week) - 1) / 4 + 1
	return 1 if r.weather == RaceSetup.Weather.SNOW else absi(hash([r.race_seed, "month"])) % 12 + 1

func _title() -> String:
	if career and Stable.current and Stable.current.report.has("race"):
		return Stable.current.report.race.name
	return "%s%s" % [rec.setup.course.name, [" 未勝利戰", " 條件戰", " 重賞觀賽", " G1 觀賽"][Odds.grade(rec.setup)]]

## 指定自己的馬：導播和播報會多照顧牠，從目前時間接著播
func pick(i: int) -> void:
	mine = i
	var replay: bool = director.program[seg].replay
	_plan()
	_line = talk.lines.size() - 1 if replay else _line_at(air)
	if not replay:
		_seek()

func restart() -> void:
	_sung = {}
	music.stop()
	smooth.pause()
	t = -Director.INTRO
	air = t
	_line = -1
	_enter(0)
	voice.hush()
	if not playing:
		_toggle()

func _line_at(x: float) -> int:
	var k := -1
	while k + 1 < talk.lines.size() and talk.lines[k + 1].t <= x:
		k += 1
	return k

## 依目前的 t 找到實況中的段落
func _seek() -> void:
	air = t
	_line = _line_at(air)
	for k in director.program.size():
		var p := director.program[k]
		if not p.replay and t < p.t1:
			_enter(k)
			return
	_enter(director.program.size() - 1)

func _enter(k: int) -> void:
	var last := director.program.size() - 1
	seg = mini(k, last)
	# 手動鏡頭不插播重播
	while cam_mode != 0 and director.program[seg].replay and seg < last:
		seg += 1
	_cut = true
	if absf(t - director.program[seg].t0) > 0.2 and (director.program[seg].replay or t > director.program[seg].t1):
		t = director.program[seg].t0
	elif seg == last:
		t = maxf(t, 0.0) if t > director.program[seg].t0 else director.program[seg].t0

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var step := 0.0
	if playing:
		var p := director.program[seg]
		step = dt * rate * p.rate * _ramp(p)
		t += step
		air = t if t <= director.live_end and not p.replay and seg < director.program.size() - 1 else air + dt * rate
		if t >= p.t1:
			if seg < director.program.size() - 1:
				_enter(seg + 1)
			else:
				t = p.t1
				step = 0.0
	refresh(step, dt)

## 衝線瞬間放慢；差距越小放得越慢
func _ramp(p: Dictionary) -> float:
	if p.replay or p.kind != "finish" or rate != 1.0:
		return 1.0
	var o := rec.finish_order
	var w := rec.times[o[0]]
	var close := o.size() > 1 and rec.times[o[1]] - w < 0.12
	return lerpf(1.0, 0.28 if close else 0.45, smoothstep(w - 0.75, w - 0.45, t) * smoothstep(w + 0.35, w + 0.1, t))

## step：比賽時間前進量；dt：實際經過時間
func refresh(step: float, dt: float) -> void:
	_frame += 1
	var now := maxf(t, 0.0)
	rank = rec.ranking(now)
	var c := rec.setup.course
	var D := rec.setup.distance
	var p := director.program[seg]
	var kind: String = p.kind if cam_mode == 0 or p.kind in ["pre", "post"] else CAMS[cam_mode][1]
	var who: int = p.focus if cam_mode == 0 else (hud.bets[0] if mine < 0 and not hud.bets.is_empty() else mine)      # 沒有自己的馬時，手動鏡頭跟拍買的馬
	var target: int = who if who >= 0 else rank[0]
	var t0 := Time.get_ticks_usec()
	var scene: String = kind if kind in ["pre", "post"] else ""
	if scene != _scene:
		_leave_scene()
		_scene = scene
	if scene != "":
		_stage(pre if scene == "pre" else post, p.u + t - p.t0, step)
	for i in (0 if scene != "" else rec.n):
		var s := rec.sample(rec.s, i, now)
		var la := rec.sample(rec.lat, i, now)
		var h := rigs[i]
		var dl := rec.sample(rec.lat, i, now + 0.15) - rec.sample(rec.lat, i, now - 0.15)
		var ds := maxf(1.0, rec.sample(rec.s, i, now + 0.15) - rec.sample(rec.s, i, now - 0.15))
		h.transform = course.place(D - s + RaceHorse.NOSE, la, -c.dir * atan(dl / ds))
		var far := cam.global_position.distance_to(h.position)
		# 遠處的馬隔格更新，節省手機運算；鏡頭拉近時不能省
		if far > 90.0 and cam.fov > 25.0 and (_frame + i) % 3 != 0 and step > 0.0 and not _cut:
			continue
		motion.sample(i, now, _s)
		h.apply(_s, now)
		h.set_form(hud.glow(i), step)
		if t < 0.0:
			h.visual.refresh(step)
	var hide := target if kind == "rider" else -1      # 騎師視角時藏起自己
	if _hidden != hide:
		if _hidden >= 0:
			rigs[_hidden].jockey.visible = true
		_hidden = hide
	if hide >= 0:
		rigs[hide].jockey.visible = false
	ms = lerpf(ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	_turn_sky(now, dt)
	if scene == "":
		course.gate.set_race_time(t)
		eye.apply(cam, kind, who, t, step if p.rate < 1.0 else dt, _cut, clampf((t - p.t0) / maxf(p.t1 - p.t0, 0.1), 0.0, 1.0))
	_cut = false
	course.update(step, cam, clampf(D - rec.sample(rec.s, target, now), -200.0, D))
	stands.update(step, t)
	var pack := rigs[rank[0]].position
	sound.duck = voice.talking()
	sound.update(dt, t, crowd, cam.global_position.distance_to(pack), rec.sample(rec.v, rank[0], now) if t > 0.0 else 0.0, course.rain_amount(), rate * p.rate if playing else 0.0, not p.replay)
	_sing()
	_talk()
	_hud(dt, kind)

## 比賽中變天。順著播就慢慢變，重播或重看時直接換
func _turn_sky(now: float, dt: float) -> void:
	var r := rec.setup
	if r.turn_at < 0.0:
		return
	var on := now >= r.turn_at
	if on != _turned:
		_turned = on
		var live := on and now - r.turn_at < maxf(0.5, dt * 4.0)
		course.set_weather(r.turn_to if on else r.weather, 1.0, r.turn_wet if on else r.wetness, r.rail_wear, 14.0 if live else 0.0)
	for h in rigs:
		h.wetness = r.wet_at(now)

## 重賞以上開場有號角；頒獎時放音樂
func _sing() -> void:
	music.quiet = voice.talking()
	if not playing or rate != 1.0:
		return
	if _scene == "pre" and t < -Director.INTRO + 2.0 and Odds.grade(rec.setup) >= 2 and not _sung.has("fanfare"):
		_sung.fanfare = true
		music.once("fanfare", -9.0)
	if _scene == "post" and not _sung.has("ceremony"):
		_sung.ceremony = true
		music.once("ceremony", -8.0)

func _talk() -> void:
	var k := _line_at(air)
	if k != _line and k >= 0:
		_line = k
		if rate == 1.0 and playing:
			voice.say(talk.lines[k])
	_say = {}
	if k >= 0 and air < talk.lines[k].t + talk.lines[k].dur + 1.2:
		_say = talk.lines[k]
var _say := {}

func _hud(dt: float, kind: String) -> void:
	var p := director.program[seg]
	var last := seg == director.program.size() - 1
	_idle = 0.0 if more.visible or last or not playing else _idle + dt
	bar.modulate.a = lerpf(bar.modulate.a, 1.0 if _idle < 4.0 else 0.35, 1.0 - exp(-dt * 6.0))
	b.again.text = "跳過" if t < -2.5 or p.replay else "重看"
	if career:
		b_out.visible = last
	hud.update(dt, t, rank, p, kind, cam, last, String(_say.get("text", "")).trim_suffix("。"), int(_say.get("who", 0)), cam_mode == 0 or p.kind in ["pre", "post"])
	if more.visible:
		b.voice.text = "語音：" + ("開" if voice.on else "關")
		b.music.text = "音樂：" + ("開" if Prefs.on("music") else "關")
		l_perf.text = "%d fps　動作 %.1f ms　觀眾 %d 人　%s" % [Engine.get_frames_per_second(), ms, stands.count, Crowd.MOOD_NAMES[crowd.mood(t)]]

## 賽前、賽後的演出由美術端擺放馬匹並建議鏡頭
func _stage(x: Node3D, u: float, dt: float) -> void:
	x.apply(u, dt)
	var c: Array = x.camera(u)
	cam.fov = c[2]
	cam.look_at_from_position(c[0], c[1])

func _leave_scene() -> void:
	if _scene == "post":
		post.finish()
	elif _scene == "pre":
		course.paddock.set_grooms([])
	course.gate.visible = true
	for i in rec.n:
		rigs[i].visual.reset()
