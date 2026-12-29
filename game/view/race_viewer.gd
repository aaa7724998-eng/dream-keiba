extends Control
## M1 俯視檢視器：只讀 RaceRecording，用來確認跑法、卡位與事故。
## 正式 3D 畫面完成後，這個場景保留為除錯工具。

const STYLE_C := [Color("ff5a4d"), Color("ffb52e"), Color("4fb8ff"), Color("b48bff")]
const TOP := 78.0
const MAP := Rect2(20, 150, 680, 250)
const VIEW := Rect2(0, 420, 720, 300)
const LIST_Y := 812.0
const PX := 14.0       ## 特寫每公尺像素

var rec: RaceRecording
var rng := RandomNumberGenerator.new()
var course_i := 0
var weather := 0
var t := 0.0
var rate := 1.0
var playing := true
var focus := -1        ## 跟拍的馬，-1 為領先集團
var cam := 0.0
var rank: Array = []
var log_lines: Array[String] = []
var next_event := 0
var font: Font
var b_course: Button
var b_weather: Button
var b_rate: Button
var b_play: Button

func _ready() -> void:
	font = get_theme_default_font()
	rng.randomize()
	var row := _row(738.0)
	_button(row, "新比賽", new_race)
	_button(row, "重看", restart)
	b_play = _button(row, "暫停", func(): playing = not playing; b_play.text = "暫停" if playing else "繼續")
	b_rate = _button(row, "1 倍", func(): rate = {1.0: 2.0, 2.0: 4.0, 4.0: 0.25, 0.25: 1.0}[rate]; b_rate.text = "慢動作" if rate < 1.0 else "%d 倍" % rate)
	var top := _row(84.0)
	b_course = _button(top, "", func(): course_i = (course_i + 1) % Course.LIST.size(); new_race())
	b_weather = _button(top, "", func(): weather = (weather + 1) % RaceSetup.WEATHER_NAMES.size(); new_race())
	new_race()

func _row(y: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.position = Vector2(20, y)
	h.size = Vector2(680, 56)
	h.add_theme_constant_override("separation", 10)
	add_child(h)
	return h

func _button(row: HBoxContainer, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 56
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(f)
	row.add_child(b)
	return b

func new_race() -> void:
	var r := RaceSetup.random(rng, course_i)
	r.set_weather(weather, rng)
	var p := NAMES.duplicate()
	for i in r.entries.size():
		var k := rng.randi() % p.size()
		r.entries[i].name = p[k]
		p.remove_at(k)
	b_course.text = "賽場：%s" % r.course.name
	b_weather.text = "天氣：%s" % RaceSetup.WEATHER_NAMES[weather]
	show_race(r)

const NAMES := ["櫻花吹雪", "北野帝王", "風之飛箭", "黃金之星", "白銀騎士", "黑鐵猛虎", "青空之翼", "星之微笑", "月之圓舞曲", "大和武士", "武藏疾風",
	"朱雀綻放", "青龍電光", "神威彗星", "曉之歌", "夕陽利刃", "皇家寶石", "幸運火箭", "永恆希望", "雷霆君主", "水晶之心", "大洋流星", "寂靜新月", "紅寶女王"]

func show_race(r: RaceSetup) -> void:
	rec = RaceSim.run(r)
	focus = -1
	restart()

func restart() -> void:
	t = 0.0
	cam = 0.0
	next_event = 0
	rank = rec.ranking(0.0)
	log_lines.clear()
	playing = true
	b_play.text = "暫停"

func _process(dt: float) -> void:
	if playing:
		t = minf(t + dt * rate, rec.length())
	rank = rec.ranking(t)
	while next_event < rec.events.size() and rec.events[next_event].t <= t:
		_say(rec.events[next_event])
		next_event += 1
	# 鏡頭跟著領先集團或指定的馬
	var want := 0.0
	if focus >= 0:
		want = rec.sample(rec.s, focus, t)
	else:
		want = rec.sample(rec.s, rank[0], t) - 17.0
	cam = want if absf(want - cam) > 60.0 else lerpf(cam, want, 1.0 - exp(-dt * 6.0 * maxf(1.0, rate)))
	queue_redraw()

func _nm(i: int) -> String:
	return "%d %s" % [i + 1, rec.setup.entries[i].name]

func _say(e: Dictionary) -> void:
	var a := _nm(e.a)
	var b := _nm(e.b) if e.b >= 0 else ""
	var x := ""
	match e.type:
		"lead": x = "%s 取得領先" % a
		"trait": x = "%s「%s」" % [a, Traits.label(e.trait)]
		"blocked": x = "%s 前面沒有路！" % a
		"contact": if e.sev > 0.15: x = "%s 與 %s 擦撞" % [a, b]
		"cut_off": x = "%s 被 %s 切入，收韁" % [a, b]
		"interference": x = "%s 受到嚴重干擾！" % a
		"stumble": x = "%s 踉蹌！" % a
		"unseated": x = "%s 騎師落馬！" % a
		"fall": x = "%s 跌倒了！" % a
		"pileup": x = "%s 閃避不及，被絆倒！" % a
		"jump_over": x = "%s 驚險跳過！" % a
		"demoted": x = "審議：%s 降至 %s 之後" % [a, b]
	if x != "":
		log_lines.append(x)
		if log_lines.size() > 2:
			log_lines.pop_front()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.position.y > LIST_Y:
		var k := int((ev.position.y - LIST_Y) / _row_h())
		if k < rank.size():
			focus = -1 if focus == rank[k] else rank[k]

func _row_h() -> float:
	return minf(40.0, (size.y - LIST_Y - 10.0) / rec.n)

func _txt(p: Vector2, s: String, sz: int, col := Color.WHITE, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, p, s, al, w, sz, col)

func _draw() -> void:
	var r := rec.setup
	var c := r.course
	draw_rect(Rect2(Vector2.ZERO, size), Color("10201a"))
	_txt(Vector2(20, 40), "%s %s %dm  %d 頭" % [c.name, "泥地" if c.surface else "草地", r.distance, rec.n], 28)
	_txt(Vector2(20, 70), "%s，%s，濕度 %d%%" % [c.note, "左回" if c.dir > 0 else "右回", r.wetness * 100], 20, Color("a9cbb9"))
	var rem := maxf(0.0, r.distance - rec.sample(rec.s, rank[0], t))
	_txt(Vector2(480, 40), "剩 %d m" % rem, 28, Color("ffd84a"), 220, HORIZONTAL_ALIGNMENT_RIGHT)
	_txt(Vector2(480, 70), "%.1f 秒" % t, 20, Color("a9cbb9"), 220, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_map(c)
	_draw_close(c)
	_draw_list()

func _draw_map(c: Course) -> void:
	var ext := Vector2(c.straight + 2.0 * (c.radius + c.width), 2.0 * (c.radius + c.width))
	var k := minf(MAP.size.x / ext.x, MAP.size.y / ext.y)
	var mid := Vector2(c.straight * 0.5 - c.home, c.radius * c.dir)
	var at := func(rem: float, la: float) -> Vector2:
		var p: Vector2 = c.locate(rem, la)[0] - mid
		return MAP.get_center() + Vector2(p.x, -p.y) * k
	var col := Color("6b5138") if c.surface else Color("2f7a4d")
	var line := PackedVector2Array()
	for q in 121:
		line.append(at.call(c.lap * q / 120.0, c.width * 0.5))
	draw_polyline(line, col, c.width * k, true)
	draw_line(at.call(0.0, 0.0), at.call(0.0, c.width), Color.WHITE, 3.0)
	draw_line(at.call(rec.setup.distance, 0.0), at.call(rec.setup.distance, c.width), Color("ffd84a"), 2.0)
	for q in range(rec.n - 1, -1, -1):
		var i: int = rank[q]
		var p: Vector2 = at.call(rec.setup.distance - rec.sample(rec.s, i, t), rec.sample(rec.lat, i, t))
		draw_circle(p, 7.0 if i == focus else 5.0, Color.WHITE if i == focus else STYLE_C[rec.setup.entries[i].style])

## 沿賽道拉直的特寫：右方為前進方向，下方為內欄
func _draw_close(c: Course) -> void:
	draw_rect(VIEW, Color("5a432e") if c.surface else Color("245f3c"))
	var base := VIEW.end.y - 14.0
	var kx := PX
	var ky := minf(14.0, (VIEW.size.y - 24.0) / c.width)
	var x0 := cam - VIEW.size.x * 0.5 / kx
	var D := rec.setup.distance
	for m in range(int(ceil(x0 / 10.0)) * 10, int(x0 + VIEW.size.x / kx) + 1, 10):
		var x := (m - x0) * kx
		if absf(m - D) < 0.1:
			draw_line(Vector2(x, VIEW.position.y), Vector2(x, base), Color.WHITE, 6.0)
		else:
			draw_line(Vector2(x, VIEW.position.y), Vector2(x, base), Color(1, 1, 1, 0.07), 1.0)
	draw_line(Vector2(0, base), Vector2(VIEW.size.x, base), Color.WHITE, 4.0)
	if c.radius_at(D - cam) > 0.0:
		_txt(Vector2(20, VIEW.position.y + 28), "彎道", 20, Color(1, 1, 1, 0.6))
	for q in range(rec.n - 1, -1, -1):
		var i: int = rank[q]
		var p := Vector2((rec.sample(rec.s, i, t) - x0) * kx, base - rec.sample(rec.lat, i, t) * ky)
		if p.x < -40 or p.x > VIEW.size.x + 40:
			continue
		var f := rec.flag_at(i, t)
		var z := rec.state_at(i, t)
		var col: Color = STYLE_C[rec.setup.entries[i].style]
		var body := Rect2(p - Vector2(RaceSim.LEN * kx, 5.5), Vector2(RaceSim.LEN * kx, 11))
		if z == RaceSim.State.DOWN:
			draw_circle(p, 13, Color("ff2020"))
		if i == focus:
			draw_rect(body.grow(3), Color.WHITE)
		draw_rect(body, col.darkened(0.5) if z == RaceSim.State.LOOSE else col)
		if f & 2:
			draw_line(p + Vector2(-RaceSim.LEN * kx - 14, 0), p + Vector2(-RaceSim.LEN * kx - 3, 0), Color(1, 1, 1, 0.8), 3.0)
		if f & 1:
			draw_line(p + Vector2(3, -6), p + Vector2(3, 6), Color("ff2020"), 4.0)
		_txt(p + Vector2(-26, 5), str(i + 1), 14, Color.BLACK)
	for k in log_lines.size():
		_txt(Vector2(100, VIEW.position.y + 30 + k * 28), log_lines[k], 22, Color.WHITE if k == log_lines.size() - 1 else Color(1, 1, 1, 0.6), 600, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_list() -> void:
	var h := _row_h()
	var fs := int(minf(21.0, h * 0.62))
	var win: float = rec.times[rec.finish_order[0]]
	var over := t >= rec.length()
	for k in rank.size():
		var i: int = rec.order[k] if over and k < rec.order.size() else rank[k]
		var e := rec.setup.entries[i]
		var y := LIST_Y + k * h
		var b := y + h * 0.7
		if i == focus:
			draw_rect(Rect2(10, y, 700, h - 2), Color(1, 1, 1, 0.16))
		_txt(Vector2(18, b), str(k + 1), fs, Color("a9cbb9"), 30, HORIZONTAL_ALIGNMENT_RIGHT)
		_txt(Vector2(60, b), RaceEntry.STYLE_NAMES[e.style], fs, STYLE_C[e.style])
		_txt(Vector2(92, b), _nm(i), fs)
		_txt(Vector2(255, b), "、".join(e.traits.map(func(q): return Traits.label(q))), int(fs * 0.8), Color("cfe3d6"), 280)
		var z := rec.state_at(i, t)
		var w := rec.sample(rec.reserve, i, t)
		draw_rect(Rect2(545, y + h * 0.35, 80, h * 0.3), Color(0, 0, 0, 0.4))
		draw_rect(Rect2(545, y + h * 0.35, 80 * w, h * 0.3), Color("5fd38a").lerp(Color("ff5a4d"), 1.0 - w))
		var s := "%.1f" % rec.sample(rec.v, i, t)
		if z == RaceSim.State.DOWN: s = "跌倒"
		elif z == RaceSim.State.LOOSE: s = "落馬"
		elif rec.times[i] >= 0.0 and t >= rec.times[i]: s = "%.1f" % rec.times[i] if rec.times[i] == win else "+%.2f" % (rec.times[i] - win)
		_txt(Vector2(630, b), s, fs, Color.WHITE, 72, HORIZONTAL_ALIGNMENT_RIGHT)
