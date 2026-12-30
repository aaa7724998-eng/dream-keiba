extends Node3D
## 比賽轉播畫面。只讀錄製資料：導播排鏡頭、播報出字幕與語音、觀眾與聲音跟著賽況變化。

## [名稱, RaceCamera 的 kind]；第一個由導播決定
const CAMS := [["導播", ""], ["側面", "side"], ["前方", "front"], ["空拍", "aerial"], ["騎師", "rider"], ["近拍", "close"], ["看台", "tv"]]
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
var tags: Array[Label3D] = []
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
var l_info: Label
var l_say: Label
var l_card: Label
var l_replay: Label
var l_perf: Label
var strip: HBoxContainer
var more: VBoxContainer
var chips: Array[Button] = []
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
	var top := VBoxContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	top.offset_top = 40
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l_info = _label(top, 26)
	strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 3)
	top.add_child(strip)
	l_replay = _label(top, 34)
	l_replay.add_theme_color_override("font_color", Color("ffd84a"))
	l_card = _label(top, 28)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.05, 0.08, 0.55)
	back.set_corner_radius_all(8)
	back.set_content_margin_all(10)
	l_card.add_theme_stylebox_override("normal", back)
	l_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var bot := VBoxContainer.new()
	root.add_child(bot)
	bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	bot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot.offset_bottom = -24
	bot.add_theme_constant_override("separation", 8)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l_say = _label(bot, 32)
	l_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_say.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	more = VBoxContainer.new()
	more.add_theme_constant_override("separation", 8)
	more.visible = false
	bot.add_child(more)
	if career:
		b_out = Button.new()
		b_out.text = "看賽後報告"
		b_out.custom_minimum_size.y = 76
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
		q.custom_minimum_size.y = 64
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.clip_text = true
		q.focus_mode = Control.FOCUS_NONE
		q.add_theme_font_size_override("font_size", 23)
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

func _leave() -> void:
	Stable.showing = null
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
	course.build(r.course, r.distance, rec.n)
	course.set_weather(r.weather, 1.0, r.wetness, r.rail_wear)
	_turned = false
	course.set_wind(r.wind)
	course.set_time(r.hour)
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
		l.font_size = 64
		l.outline_size = 20
		l.pixel_size = 0.005
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.75
		h.add_child(l)
		tags.append(l)
		var q := Button.new()
		q.custom_minimum_size = Vector2(0, 46)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.focus_mode = Control.FOCUS_NONE
		q.add_theme_font_size_override("font_size", 19)
		if not career:
			q.pressed.connect(func(): pick(-1 if mine == rank[i] else rank[i]))
		strip.add_child(q)
		chips.append(q)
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
	l_say.text = ""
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
		step = dt * rate * p.rate
		t += step
		air = t if t <= director.live_end and not p.replay and seg < director.program.size() - 1 else air + dt * rate
		if t >= p.t1:
			if seg < director.program.size() - 1:
				_enter(seg + 1)
			else:
				t = p.t1
				step = 0.0
	refresh(step, dt)

## step：比賽時間前進量；dt：實際經過時間
func refresh(step: float, dt: float) -> void:
	_frame += 1
	var now := maxf(t, 0.0)
	rank = rec.ranking(now)
	var c := rec.setup.course
	var D := rec.setup.distance
	var p := director.program[seg]
	var kind: String = p.kind if cam_mode == 0 or p.kind in ["pre", "post"] else CAMS[cam_mode][1]
	var who: int = p.focus if cam_mode == 0 else mine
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
		tags[i].visible = (i == mine or kind in ["aerial", "tv", "front", "side"]) and kind != "gate_face" and not (kind == "rider" and i == target) and far < 160.0
		tags[i].modulate = Color("ffd84a") if i == mine else Color.WHITE
		# 遠處的馬隔格更新，節省手機運算；鏡頭拉近時不能省
		if far > 90.0 and cam.fov > 25.0 and (_frame + i) % 3 != 0 and step > 0.0 and not _cut:
			continue
		motion.sample(i, now, _s)
		h.apply(_s, now)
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
		eye.apply(cam, kind, who, t, step if p.rate < 1.0 else dt, _cut)
	_cut = false
	course.update(step, cam, clampf(D - rec.sample(rec.s, target, now), -200.0, D))
	stands.update(step, t)
	var pack := rigs[rank[0]].position
	sound.duck = voice.talking()
	sound.update(dt, t, crowd, cam.global_position.distance_to(pack), rec.sample(rec.v, rank[0], now) if t > 0.0 else 0.0, course.rain_amount(), rate * p.rate if playing else 0.0, not p.replay)
	_sing()
	_talk()
	_hud()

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
	if k >= 0 and air < talk.lines[k].t + talk.lines[k].dur + 1.2:
		var x: Dictionary = talk.lines[k]
		l_say.text = ("解說：" if x.who else "") + String(x.text).trim_suffix("。")
		l_say.modulate = Color("cfe3ff") if x.who else Color.WHITE
	else:
		l_say.text = ""

func _hud() -> void:
	var r := rec.setup
	var p := director.program[seg]
	var rem := maxf(0.0, r.distance - rec.sample(rec.s, rank[0], maxf(t, 0.0)))
	l_info.text = "%s %s%dm　%s" % [r.course.name, "泥地" if r.course.surface else "草地", r.distance, "剩 %d m" % rem if t > 0.0 else Odds.GRADES[Odds.grade(r)]]
	strip.visible = t > -2.5
	for k in rec.n:
		chips[k].text = str(rank[k] + 1)
		chips[k].modulate = Color("ffd84a") if rank[k] == mine else Color.WHITE
	l_replay.visible = p.replay
	l_replay.text = "重播"
	b.again.text = "跳過" if t < -2.5 or p.replay else "重看"
	var last := seg == director.program.size() - 1
	if career:
		b_out.visible = last
	var photo: bool = last and t - p.t0 > 18.0 and t < p.t1      # 頒獎合照有自己的看板
	l_card.visible = (t > -16.5 and t < -2.5) or (last and not photo)       # 看台與圍場時不擋畫面
	if t < -2.5:
		l_card.text = "%s　%s\n%d 匹出賽\n\n人氣\n%s" % [("第 %d 場　" % r.no if r.no > 0 else "") + RaceSetup.WEATHER_NAMES[r.weather], course.time_name(), rec.n, "\n".join(range(mini(5, rec.n)).map(func(k): return "%d　%d號 %s　%.1f 倍" % [k + 1, odds.by_rank[k] + 1, r.entries[odds.by_rank[k]].name, odds.odds[odds.by_rank[k]]]))]
	elif last:
		var w := rec.times[rec.order[0]]
		var rows := []
		for k in mini(5, rec.order.size()):
			var i: int = rec.order[k]
			rows.append("%d　%d號 %s（%d人氣）%s" % [k + 1, i + 1, r.entries[i].name, odds.rank[i], "　%d:%04.1f" % [int(w) / 60, fmod(w, 60.0)] if k == 0 else ""])
		if mine >= 0 and rec.order.find(mine) >= 5:
			rows.append("%d　%d號 %s" % [rec.order.find(mine) + 1, mine + 1, r.entries[mine].name])
		l_card.text = "比賽結果\n" + "\n".join(rows)
	if more.visible:
		b.voice.text = "語音：" + ("開" if voice.on else "關")
		b.music.text = "音樂：" + ("開" if Prefs.on("music") else "關")
		l_perf.text = "%d fps　動作 %.1f ms　觀眾 %d 人　%s" % [Engine.get_frames_per_second(), ms, stands.count, Crowd.MOOD_NAMES[crowd.mood(t)]]

## 賽前、賽後的演出由美術端擺放馬匹並建議鏡頭
func _stage(x: Node3D, u: float, dt: float) -> void:
	x.apply(u, dt)
	for l in tags:
		l.visible = false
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
