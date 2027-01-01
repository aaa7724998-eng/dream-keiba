extends Node3D
## 養馬畫面。規則都在 Stable；這裡只負責顯示與按鈕。馬房與訓練短片的畫面由美術端的 StableScene、TrainingScene 提供。

const RACE := "res://game/view3d/race_3d.tscn"
const GOLD := UiKit.GOLD
const SOFT := UiKit.SOFT
const RED := UiKit.BAD
const GREEN := UiKit.GOOD
const HOT_TEXT := UiKit.HOT2
var s: Stable
var rig: RaceHorse
var cam: Camera3D
var stage: StableScene
var clip: TrainingScene
var hall: AuctionScene          ## 拍賣會場，只有競標時在場景樹裡
var clip_t := -1.0              ## 短片播到幾秒，負數代表沒在播
var mate: RaceHorse             ## 並走短片的另一匹馬
var clock := 0.0
var page: Control               ## 目前的整頁
var scroll: ScrollContainer
var body: VBoxContainer         ## 可捲動內容
var foot: VBoxContainer         ## 固定在下方的按鈕
var head_l: Label
var head_r: Label
var ui: Control
var sfx: UiSound
var music: Music
var pick_i := 1
var level := 1                  ## 訓練強度
var race := {}                  ## 準備報名的比賽
var setup: RaceSetup
var close_up := false
var busy := false
var _shown: Horse

func _ready() -> void:
	get_tree().quit_on_go_back = false
	sfx = UiSound.new()
	add_child(sfx)
	music = Music.new()
	add_child(music)
	music.barn()
	add_child(Smooth.new())
	_world()
	_ui()
	s = Stable.current
	if s == null:
		title()
	else:
		route()

func _world() -> void:
	stage = StableScene.new()
	add_child(stage)
	stage.build()
	cam = Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	cam.make_current()

# ---------- 訓練短片 ----------
const CLIP := {"speed": TrainingScene.Kind.PAIR, "pair": TrainingScene.Kind.PAIR, "corner": TrainingScene.Kind.BEND, "stamina": TrainingScene.Kind.LONG,
	"hill": TrainingScene.Kind.HILL, "gate": TrainingScene.Kind.GATE, "rest": TrainingScene.Kind.REST}
## 馬房和訓練場各有自己的天空與燈光，同時只能有一個在場景樹裡
func _play_clip(kind: String) -> void:
	if rig == null:
		return
	if clip == null:
		clip = TrainingScene.new()
	remove_child(stage)
	add_child(clip)
	var all := [rig]
	if CLIP[kind] == TrainingScene.Kind.PAIR:
		if mate == null:
			mate = RaceHorse.new()
			add_child(mate)
			mate.setup(Horse.create(RandomNumberGenerator.new(), 50.0, 20.0).entry(), 2)
		all.append(mate)
	clip.setup(CLIP[kind], all)
	clip_t = 0.0
	sfx.run = CLIP[kind] != TrainingScene.Kind.REST
	_clip_step(0.0)

func _clip_step(dt: float) -> void:
	clip_t += dt
	clip.apply(minf(clip_t, TrainingScene.LENGTH), dt)
	var c := clip.camera(minf(clip_t, TrainingScene.LENGTH))
	cam.global_transform = c[0]
	cam.rotate_object_local(Vector3.RIGHT, -0.10)      # 下方有文字，讓馬往上移
	cam.fov = c[1]

func _end_clip() -> void:
	if clip_t < 0.0:
		return
	clip_t = -1.0
	sfx.run = false
	clip.finish()
	remove_child(clip)
	add_child(stage)
	if mate:
		mate.visible = false
	_place()
	clock = 0.0
	cam.fov = 42.0

func _exit_tree() -> void:      # 不在場景樹裡的那一個要自己釋放
	for n: Node in [stage, clip, hall]:
		if n and not n.is_inside_tree():
			n.queue_free()

func _place() -> void:
	rig.visible = true
	rig.transform = Transform3D(Basis(Vector3.UP, -0.35), Vector3.ZERO)
	rig.visual.bare = true
	rig.stroll(HorseVisual.Gait.STAND, 0.0, 0.0, 0.0, true)

func _show_horse(h: Horse) -> void:
	if stage and s:      # 每週的時段輪流
		stage.set_hour([8.5, 13.0, 17.3, 20.0][s.week % 4])
	if _shown == h:
		return
	_shown = h
	if rig:
		rig.queue_free()
		rig = null
	if h == null:
		return
	rig = RaceHorse.new()
	add_child(rig)
	rig.setup(h.entry(), 1)
	_place()

func _process(dt: float) -> void:
	clock += dt
	_deal_step(dt)
	if hall:
		hall.update(minf(dt, 0.1))
		_hall_view()
		return
	if clip_t >= 0.0:
		_clip_step(minf(dt, 0.1))
		if clip_t > TrainingScene.LENGTH + 0.6:
			_end_clip()
		return
	var want := Vector3(6.6, 1.9, 4.2) if not close_up else Vector3(3.4, 1.9, 3.6)
	cam.position = cam.position.lerp(want, 1.0 if clock < 0.1 else 1.0 - exp(-dt * 4.0))
	cam.look_at(Vector3(0.0, -0.55 if not close_up else 0.55, 0.2 if not close_up else 0.7))
	if rig and _shown:
		var v := rig.visual
		var e := _shown.form()
		v.look = 0.35 * sin(clock * 0.41) + 0.2 * sin(clock * 0.93)
		v.head_height = 0.25 * sin(clock * 0.31) + clampf(e, -1.0, 0.5) * 0.6
		v.ears = clampf(0.4 * sin(clock * 0.7) + e * 0.6, -1.0, 1.0)
		v.fatigue = clampf(_shown.fatigue / 100.0 - 0.2, 0.0, 1.0)
		v.sweat = clampf((_shown.fatigue - 40.0) / 60.0, 0.0, 0.8)
		rig.stroll(HorseVisual.Gait.STAND, 0.0, 0.0, minf(dt, 0.1))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and s:
		s.save()

var _back_to := Callable()
func _back() -> void:
	if _back_to.is_valid():
		_back_to.call()
	else:
		get_tree().quit()

# ---------- 介面元件 ----------
func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = _theme()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func _flat(c: Color, r := 12, pad := 14) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(r)
	b.set_content_margin_all(pad)
	return b

static func _panel() -> StyleBoxFlat:
	var p := UiKit.box(Color(UiKit.INK2, 0.62), 14, 16, Color(UiKit.LINE, 0.7), 2)
	p.border_width_left = 6
	return p

## 金色的主要按鈕與選中的選項
static func _mark(b: Button, c := UiKit.GOLD) -> void:
	var x := UiKit.box(c, 9, 14, c.lightened(0.35), 2)
	x.border_width_bottom = 5
	x.border_color = c.darkened(0.3)
	b.add_theme_stylebox_override("normal", x)
	b.add_theme_stylebox_override("hover", x)
	b.add_theme_stylebox_override("pressed", UiKit.box(c.lightened(0.25), 9, 14, UiKit.IVORY, 2))
	for q in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(q, Color("241a05") if c == UiKit.GOLD else Color.WHITE)

static func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 25
	var b := UiKit.box(UiKit.INK2, 9, 14, UiKit.LINE, 2)
	b.border_width_bottom = 5
	t.set_stylebox("normal", "Button", b)
	t.set_stylebox("hover", "Button", b)
	t.set_stylebox("pressed", "Button", UiKit.box(UiKit.LINE, 9, 14, GOLD, 2))
	t.set_stylebox("disabled", "Button", UiKit.box(Color(UiKit.INK, 0.8), 9, 14, Color(UiKit.LINE, 0.4), 2))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for q in ["font_color", "font_hover_color", "font_pressed_color"]:
		t.set_color(q, "Button", UiKit.IVORY)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_stylebox("panel", "PanelContainer", _panel())
	t.set_stylebox("normal", "LineEdit", _flat(Color("f4f1e6"), 10, 14))
	t.set_color("font_color", "LineEdit", Color("1b2a23"))
	t.set_color("font_placeholder_color", "LineEdit", Color("7d867f"))
	t.set_color("caret_color", "LineEdit", Color("1b2a23"))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	return t

## 上下兩塊底板，靠馬的一側有金線
static func _edge(c: Color, pad: int, top: bool) -> StyleBoxFlat:
	var b := _flat(c, 0, pad)
	b.border_color = GOLD
	b.border_width_top = 4 if top else 0
	b.border_width_bottom = 0 if top else 4
	return b

## 換頁。cover 為內容區上緣佔畫面的比例；馬會露在上方
func _page(cover: float, back := Callable(), in_hall := false) -> void:
	if page:
		page.queue_free()
	_end_clip()
	if not in_hall:
		_leave_hall()
	_back_to = back
	close_up = false
	page = Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _edge(Color(UiKit.INK, 0.90), 14, false))
	page.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var h := HBoxContainer.new()
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_top", 34)      # 避開手機瀏海
	gap.add_child(h)
	bar.add_child(gap)
	head_l = _text(h, "", 27)
	head_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_r = _text(h, "", 27, GOLD)
	head_r.autowrap_mode = TextServer.AUTOWRAP_OFF
	if s:
		head_l.text = "第 %d 年　%s" % [s.year, RaceCalendar.month(s.week)]
		head_r.text = "%s 萬" % _num(s.money)
		if s.money < 0:
			head_r.modulate = RED
	var back_panel := PanelContainer.new()
	back_panel.add_theme_stylebox_override("panel", _edge(Color(UiKit.INK, 0.90), 16, true))
	page.add_child(back_panel)
	back_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back_panel.anchor_top = cover
	if cover < 0.1:
		back_panel.offset_top = 100
	var all := VBoxContainer.new()
	back_panel.add_child(all)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 12
	scroll = sc
	all.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()      # 讓出捲軸的位置
	pad.add_theme_constant_override("margin_right", 14)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(pad)
	pad.add_child(body)
	foot = VBoxContainer.new()
	all.add_child(foot)
	if back.is_valid():
		_button(foot, "返回", back)

func _text(p: Control, t: String, z := 25, c := UiKit.IVORY) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", z)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if p is VBoxContainer else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if c == GOLD and p is VBoxContainer and (z >= 30 or p != body and z in [23, 24]):      # 標題：斜體，左邊一條色帶
		l.add_theme_font_override("font", UiKit.slant())
		var x := StyleBoxFlat.new()
		x.bg_color = Color(UiKit.GOLD, 0.10) if z >= 30 else Color(0, 0, 0, 0)
		x.border_color = UiKit.HOT
		x.border_width_left = 8 if z >= 30 else 5
		x.content_margin_left = 18 if z >= 30 else 13
		x.content_margin_top = 4 if z >= 30 else 0
		x.content_margin_bottom = x.content_margin_top
		x.skew.x = 0.18
		l.add_theme_stylebox_override("normal", x)
	p.add_child(l)
	return l

func _button(p: Control, t: String, f: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size.y = 68
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # 在按鈕上也能拖曳捲動
	if main:
		_mark(b)
	b.pressed.connect(func(): sfx.play("main" if main else ("back" if t == "返回" else "tap")))
	b.pressed.connect(f)
	p.add_child(b)
	return b

func _row(p: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	p.add_child(h)
	return h

func _card(p: Control) -> VBoxContainer:
	var c := PanelContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	c.add_child(v)
	return v

func _bar(p: Control, label: String, x: float, note := "", c := GREEN, mark := -1.0) -> void:
	var h := _row(p)
	var l := _text(h, label, 23, SOFT)
	l.custom_minimum_size.x = 70
	var b := Control.new()
	b.custom_minimum_size = Vector2(0, 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.draw.connect(func():
		b.draw_rect(Rect2(Vector2.ZERO, b.size), Color(1, 1, 1, 0.12))
		b.draw_rect(Rect2(0, 0, b.size.x * clampf(x / 100.0, 0.0, 1.0), b.size.y), c)
		if mark >= 0.0:
			b.draw_rect(Rect2(b.size.x * mark / 100.0 - 2, -3, 4, b.size.y + 6), GOLD))
	h.add_child(b)
	var r := _text(h, note, 23)
	r.custom_minimum_size.x = 96
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

## 一排選項，回傳按鈕；選中的亮起
func _choice(p: Control, names: Array, now: int, f: Callable) -> void:
	var h := _row(p)
	h.add_theme_constant_override("separation", 6)
	for k in names.size():
		var b := _button(h, names[k], f.bind(k))
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 22)
		b.clip_text = true
		if k == now:
			_mark(b)

static func _num(x: int) -> String:
	var t := str(absi(x))
	var o := ""
	while t.length() > 3:
		o = "," + t.right(3) + o
		t = t.left(-3)
	return ("-" if x < 0 else "") + t + o

static func _clock(x: float) -> String:
	return "%d:%04.1f" % [int(x) / 60, fmod(x, 60.0)] if x > 0.0 else "未完賽"

# ---------- 流程 ----------
func title() -> void:
	var h := Horse.create(RandomNumberGenerator.new(), 60.0, 20.0)
	h.look = 7
	_show_horse(h)
	_page(0.58)
	head_l.text = ""
	head_r.text = ""
	page.get_child(0).visible = false
	page.move_child(Widgets.logo(page), 0)
	if Stable.exists():
		_button(body, "繼續", _continue, true)
		_button(body, "重新開始", _confirm.bind("重新開始會刪掉現在的進度，確定嗎？", _new, title))
	else:
		_button(body, "開始經營馬房", _new, true)
	_button(body, "自由觀賽", func(): Stable.showing = null; get_tree().change_scene_to_file(RACE))
	_button(body, "怎麼玩", help.bind(title))
	_button(body, "設定與存檔備份", options.bind(title))
	_text(body, "版本 %s" % ProjectSettings.get_setting("application/config/version"), 19, SOFT)

func options(back: Callable, told := "") -> void:
	_page(0.05, back)
	_text(body, "設定", 32, GOLD)
	var again := func(): options(back)
	for q in [["music", "音樂"], ["sound", "音效"], ["voice", "日語播報"]]:
		_text(body, q[1], 23, SOFT)
		_choice(body, ["開", "關"], int(not Prefs.on(q[0])), func(k): Prefs.put(q[0], k == 0); again.call())
	_text(body, "3D 畫面", 23, SOFT)
	_choice(body, ["自動", "最清楚", "省電"], Prefs.num("quality", 0), func(k):
		Prefs.put_num("quality", k)
		Prefs.put_num("auto_level", 0)
		Smooth.auto = -1
		for n in get_children():
			if n is Smooth:
				n.apply()
		again.call())
	_text(body, "自動：手機跑不動時會降低 3D 畫面的細緻度，文字不受影響。", 20, SOFT)
	_text(body, "流暢度", 23, SOFT)
	_choice(body, ["最順（120 幀）", "一般（60 幀，較省電）"], Prefs.num("fps", 0), func(k):
		Prefs.put_num("fps", k)
		Smooth.slow = false
		for n in get_children():
			if n is Smooth:
				n.apply()
		again.call())
	if s:
		_button(body, "重新顯示新手提示", func(): s.taught = []; s.save(); options(back, "好，接下來會再出現提示。"))
	_text(body, "存檔備份", 32, GOLD)
	_text(body, "移除遊戲或換手機前，先複製備份碼，貼到備忘錄或傳給自己。之後把整段複製起來，再按還原就能接著玩。", 22)
	var r := _row(body)
	var c := _button(r, "複製備份碼", func():
		if s:
			s.save()
		var t := Stable.backup_code()
		DisplayServer.clipboard_set(t)
		options(back, "已複製，共 %s 個字。請馬上貼到備忘錄。" % _num(t.length()) if t != "" else "還沒有存檔可以備份。"))
	c.disabled = not Stable.exists()
	_button(r, "用備份碼還原", func():
		var x := Stable.read_code(DisplayServer.clipboard_get())
		if x == null:
			options(back, "剪貼簿裡沒有完整的備份碼。請把整段複製起來再試一次。")
		else:
			_confirm("備份內容：第 %d 年 %s，資金 %s 萬，%d 匹馬。\n還原後會取代現在的進度，確定嗎？" % [x.year, RaceCalendar.month(x.week), _num(x.money), x.horses.size()], func():
				s = x
				Stable.current = s
				s.save()
				route(), options.bind(back)))
	if told != "":
		_text(body, told, 24, GREEN if told.begins_with("已") or told.begins_with("好") else RED)

## 第一次看到這個畫面時，在最上面放一張說明
func _teach(at: String) -> void:
	var id := Coach.pick(s, at)
	if id == "":
		return
	var v := _card(body)
	body.move_child(v.get_parent(), 0)
	var box := _flat(Color("3a2f14"), 14, 16)
	box.set_border_width_all(3)
	box.border_color = GOLD
	v.get_parent().add_theme_stylebox_override("panel", box)
	_text(v, Coach.TIPS[id][0], 26, GOLD)
	_text(v, Coach.TIPS[id][1], 23)
	_button(v, "知道了", func(): s.taught.append(id); s.save(); v.get_parent().queue_free())

func help(back: Callable) -> void:
	_page(0.05, back)
	_text(body, "怎麼玩", 32, GOLD)
	for q in [["目標", "從一匹沒贏過的馬開始，一路贏到重賞、G1，再用牠的後代挑戰三冠。"],
		["每週", "每匹馬每週做一件事：訓練、休息或出賽。全部安排好就進入下一週。"],
		["訓練", "越接近能力上限，進步越慢。體力低時容易受傷，記得休息。"],
		["距離", "短途（1400 以下）靠速度和加速，跑前面有利；長途靠耐力，後面追上來比較有利。"],
		["拍賣會", "一年四次：4、5 月拍 2 歲馬，買了馬上能練；7、8 月拍 1 歲馬，隔年入廄。別人也會加價，超過行情就該收手。"],
		["出賽", "體力好、心情好才跑得出實力。進前三名、跑贏人氣或盡力跑完，心情都會變好。剛跑完一場，通常要休息一兩週。"],
		["戰術", "看出馬表決定。喜歡領先的馬多，前段會快，後面的馬有利；很少，跑前面有利。"],
		["天氣", "一天有 12 場，雨可能中途開始或停。場地越濕，力量越重要；場次越後面，內側草皮越差。"],
		["騎師", "合作越久越有默契。落馬的騎師可能受傷，要休養幾週。"],
		["報告", "輸了先看騎師的感想和建議，再調整戰術或訓練。"],
		["開銷", "每匹馬每週 %d 萬。資金低於 %d 萬就得賣馬。" % [Stable.UPKEEP, Stable.SOLD_OUT]],
		["助手", "馬多的時候，可以在「馬匹資料」把訓練交給助手。比賽還是由你決定。"],
		["配種", "引退的馬可以留在牧場。現役馬贏過 G1 或 3 場重賞，也能留後代。幼駒隔年 2 歲加入。"],
		["備份", "在「設定」可以複製備份碼。移除遊戲或換手機前一定要先備份，不然進度會不見。"],
		["馬券", "每週最多下注 %d 萬。長期一定會虧，當作看比賽的樂趣就好。" % Betting.WEEK_LIMIT]]:
		var v := _card(body)
		_text(v, q[0], 24, GOLD)
		_text(v, q[1], 23)

func _continue() -> void:
	s = Stable.load_file()
	if s == null:
		_page(0.62, title)
		_text(body, "存檔讀取失敗，沒有可用的備份。", 27, RED)
		return
	Stable.current = s
	route()

func _new() -> void:
	randomize()
	s = Stable.fresh(randi())
	Stable.current = s
	route()

func _confirm(q: String, yes: Callable, no: Callable) -> void:
	_page(0.62, no)
	_text(body, q, 28)
	_button(foot, "確定", yes, true)

## 依目前狀態決定要顯示哪一頁
func route() -> void:
	busy = false
	for k in s.horses.size():      # 先處理需要決定的馬
		if s.horses[k].name == "" or s.horses[k].retired:
			s.cur = k
			break
	if not s.report.is_empty():
		report()
	elif not s.summary.is_empty():
		year_end()
	elif s.over():
		game_over()
	elif s.must_sell():
		sell_off()
	elif s.horse == null:
		offers()
	elif s.horse.name == "":
		naming()
	elif s.horse.retired:
		farewell()
	else:
		home()

func sell_off() -> void:
	_page(0.3)
	_text(body, "資金用完了", 34, RED)
	_text(body, "馬房付不出開銷，必須賣馬，直到資金回到 %d 萬以上。" % Stable.SOLD_OUT)
	for h: Horse in s.horses + s.studs + s.nursery:
		_button(body, "賣出 %s　%s 萬" % [_name(h), _num(h.value())], func(): s.part(h, "因資金不足賣出"); s.save(); route())

func _name(h: Horse) -> String:
	return h.name if h.name != "" else "未命名的%d歲馬" % h.age

func game_over() -> void:
	_show_horse(null)
	_page(0.4)
	_text(body, "馬房結束營業", 36, RED)
	_text(body, "資金剩 %s 萬，買不起新的馬了。" % _num(s.money))
	_legacy(body)
	_button(foot, "重新開始", _new, true)

func offers() -> void:
	pick_i = clampi(pick_i, 0, s.offers.size() - 1)
	var o: Dictionary = s.offers[pick_i]
	var h: Horse = o.horse
	_show_horse(h)
	_page(0.5, office if s.horse else Callable())
	_text(body, "挑一匹馬", 32, GOLD)
	_teach("offers")
	_choice(body, s.offers.map(func(q): return "%s 萬" % _num(q.price)), pick_i, func(k): pick_i = k; offers())
	_text(body, h.describe())
	_text(body, "體重 %d kg，%s" % [h.weight, "步幅大，適合長直線" if h.stride > 0.35 else ("步頻快，過彎靈活" if h.stride < -0.35 else "步伐均衡")], 23, SOFT)
	var top := Horse.ABILITIES.duplicate()
	top.sort_custom(func(a, b): return h.cap[a] > h.cap[b])
	_text(body, "牧場的人說：%s和%s很有潛力。" % [Horse.LABELS[top[0]], Horse.LABELS[top[1]]], 23, SOFT)
	_abilities(body, h)
	_text(body, "每個月會換一批馬。", 20, SOFT)
	var b := _button(foot, "買下這匹（剩 %s 萬）" % _num(s.money - o.price), func(): s.buy(pick_i); route(), true)
	b.disabled = s.money < o.price or s.full()
	if s.full():
		b.text = "馬房滿了"

# ---------- 拍賣會 ----------
var deal: Auction            ## 進行中的競標
var deal_k := 0
var _deal_wait := 0.0
var _deal_ui := {}

func sale_page() -> void:
	deal = null
	_page(0.05, home)
	var sale := Auction.open(s)
	if sale.is_empty():
		_text(body, "拍賣會", 32, GOLD)
		var n := Auction.next(s)
		_text(body, "下一場是 %d 週後的%s。" % n, 25)
		for w in Auction.SALES:
			var v := _card(body)
			_text(v, "%s　%s" % [RaceCalendar.month(w), Auction.SALES[w][0]], 25, GOLD)
			_text(v, Auction.SALES[w][2], 22, SOFT)
		return
	_text(body, sale[0], 32, GOLD)
	_text(body, sale[2], 22, SOFT)
	var now := s.sale_now()
	var lots := Auction.lots(s)
	for k in lots.size():
		var h: Horse = lots[k].horse
		var gone: bool = now.done.has(k)
		var b := _button(body, "%d 號　父 %s\n%s　%s" % [k + 1, h.sire, "牝馬" if h.female else "牡馬", "已經拍完" if gone else "起標 %s 萬" % _num(lots[k].start)], lot_page.bind(k))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 23)
		b.disabled = gone

func lot_page(k: int) -> void:
	deal = null
	var sale := Auction.open(s)
	var lot: Dictionary = Auction.lots(s)[k]
	var h: Horse = lot.horse
	var checked: bool = s.sale_now().checked.has(k)
	_show_horse(_same_look(h))
	_page(0.45, sale_page)
	_text(body, "%d 號　%s" % [k + 1, "牝馬" if h.female else "牡馬"], 32, GOLD)
	_text(body, "父 %s　母 %s" % [h.sire, h.dam], 25)
	_text(body, "跑法　" + h.describe().split("　")[1], 23)
	for x in Auction.comment(lot, checked):
		_text(body, x, 23, SOFT)
	if sale[1] == 2:
		_text(body, "試跑 400 公尺　%.1f 秒（數字越小越快）" % lot.time, 23, GREEN)
	_text(body, "起標 %s 萬　行情約 %s～%s 萬" % [_num(lot.start), _num(Auction._round(lot.worth * 0.75)), _num(Auction._round(lot.worth * 1.3))], 24)
	if s.full() and sale[1] == 2:
		_text(body, "馬房滿了，買下的馬會先在牧場等空位。", 22, RED)
	var r := _row(foot)
	if not checked:
		var c := _button(r, "看檢查資料（%d 萬）" % Auction.CHECK_FEE, func(): s.sale_check(k); s.save(); lot_page(k))
		c.disabled = s.money < Auction.CHECK_FEE
	var b := _button(r, "參加競標", bid_page.bind(k), true)
	b.disabled = s.money < lot.start

var _look_of: Horse
var _look_as: Horse
## 每次重算都是新的物件，同一匹就沿用，畫面上的馬才不會一直重建
func _same_look(h: Horse) -> Horse:
	if _look_of == null or _look_of.look != h.look:
		_look_of = h
		_look_as = h
	return _look_as

## 會場：把馬房換下來，馬由牽馬員牽進場
func _enter_hall(k: int) -> void:
	_leave_hall()
	hall = AuctionScene.new()
	remove_child(stage)
	add_child(hall)
	hall.build(Auction.open(s)[0])
	hall.lot(rig, k + 1, "父 " + deal.lot.horse.sire, "%s 萬" % _num(deal.price), 0.92 if Auction.open(s)[1] == 1 else 1.0)
	_hall_view()

func _hall_view() -> void:
	var v := hall.camera()
	cam.global_transform = v[0]
	cam.fov = v[1]

func _leave_hall() -> void:
	if hall == null:
		return
	hall.finish()
	remove_child(hall)
	hall.queue_free()
	hall = null
	add_child(stage)
	if rig:
		_place()
	clock = 0.0
	cam.fov = 42.0

func bid_page(k: int) -> void:
	deal_k = k
	deal = Auction.new(s, k)
	_deal_wait = 5.6      # 等馬走進場
	_show_horse(_same_look(deal.lot.horse))
	_page(0.5)
	_enter_hall(k)
	_back_to = _quit_deal
	_text(body, "%d 號　父 %s" % [k + 1, deal.lot.horse.sire], 27, SOFT)
	_deal_ui = {"price": _text(body, "", 60, GOLD), "who": _text(body, "", 27), "say": _text(body, "", 26, HOT_TEXT), "log": _text(body, "", 21, SOFT)}
	_deal_ui.price.add_theme_font_override("font", UiKit.slant())
	var r := _row(foot)
	_deal_ui.bid = _button(r, "", func(): _bid(false), true)
	_deal_ui.big = _button(r, "", func(): _bid(true))
	_deal_ui.stop = _button(foot, "不買了，直接看結果", func(): _quit_deal())
	_deal_draw()

func _bid(big: bool) -> void:
	if deal == null or deal.over or deal.who == -1:
		return
	deal.bid(big)
	hall.bid(-1, "%s 萬" % _num(deal.price), "你", big)
	_deal_wait = 1.6
	_deal_draw()

## 放棄後不再等待，直接跑到落槌
func _quit_deal() -> void:
	if deal == null or deal.who == -1:      # 自己是最高價時不能反悔
		return
	while not deal.over:
		deal.tick()
	_deal_end()

func _deal_step(dt: float) -> void:
	if deal == null or deal.over:
		return
	_deal_wait -= dt
	if _deal_wait > 0.0:
		return
	var was := deal.price
	var had := deal.log_.size()
	deal.tick()
	_deal_wait = randf_range(0.8, 1.5) if deal.quiet == 0 else 1.7
	if deal.price != was or deal.log_.size() != had:
		sfx.play("tap")
		hall.bid(deal.who, "%s 萬" % _num(deal.price), Auction.RIVALS[deal.who])
	elif not deal.over:
		hall.ask(deal.quiet)
	if deal.over:
		_deal_end()
	else:
		_deal_draw()

func _deal_draw() -> void:
	var next := deal.ask()
	var jump := next + Auction.step(deal.price) * 4
	_deal_ui.price.text = "%s 萬" % _num(deal.price)
	_deal_ui.who.text = "還沒有人出價" if deal.who == -2 else ("目前最高：你" if deal.who == -1 else "目前最高：" + Auction.RIVALS[deal.who])
	_deal_ui.who.add_theme_color_override("font_color", GREEN if deal.who == -1 else UiKit.IVORY)
	_deal_ui.say.text = "鑑定人　" + deal.call_out()
	_deal_ui.log.text = "\n".join(deal.log_.slice(1, 5).map(func(x): return "%s　%s 萬" % ["你" if x[0] == -1 else Auction.RIVALS[x[0]], _num(x[1])]))
	_deal_ui.bid.text = "出價 %s 萬" % _num(next)
	_deal_ui.big.text = "大加價 %s 萬" % _num(jump)
	_deal_ui.stop.disabled = deal.who == -1
	_deal_ui.bid.disabled = deal.who == -1 or s.money < next
	_deal_ui.big.disabled = deal.who == -1 or s.money < jump

func _deal_end() -> void:
	var a := deal
	var mine := Auction.settle(s, deal_k, a)
	deal = null
	s.save()
	sfx.play("win" if mine else "coin")
	_page(0.5, Callable(), true)
	hall.hammer(a.sold(), a.who, "%s 萬" % _num(a.price))
	_back_to = sale_page
	_text(body, "恭喜得標！" if mine else ("由%s買下" % Auction.RIVALS[a.who] if a.sold() else "主取り（賣方買回）"), 34, GOLD)
	_text(body, "鑑定人　" + a.call_out(), 25)
	if mine:
		_text(body, ("這匹 1 歲馬會先在育成牧場長大，明年 1 月加入。" if Auction.open(s)[1] == 1 else ("牠已經到你的馬房了，幫牠取個名字吧。" if s.horses.has(a.lot.horse) else "馬房滿了，牠先在牧場等空位。")), 24, GREEN)
	elif not a.sold() and a.who == -1:
		_text(body, "你的出價最高，但還不到賣方的底價，不用付錢。", 24, SOFT)
	_button(foot, "看下一匹", sale_page, true)
	_button(foot, "回馬房", route)

func naming() -> void:
	_show_horse(s.horse)
	_page(0.05)
	_text(body, "幫牠取名字", 32, GOLD)
	if s.horse.sire != "":
		_text(body, "父 %s　母 %s" % [s.horse.sire, s.horse.dam], 22, SOFT)
	var edit := LineEdit.new()
	edit.placeholder_text = "自己輸入（最多 9 個字）"
	edit.max_length = 9
	edit.custom_minimum_size.y = 68
	body.add_child(edit)
	var warn := _text(body, "", 22, SOFT)
	var tell := func(t: String) -> void:
		var bad := s.check_name(t)
		if t.strip_edges() == "":
			warn.text = "名單上的名字，播報員會喊出來。"
		elif bad != "":
			warn.text = bad
		else:
			warn.text = "播報員會喊「%s」。" % t.strip_edges() if TalkBook.NAMES.has(t.strip_edges()) else "這個名字沒有錄音，播報員會喊馬號，字幕會顯示名字。"
	edit.text_changed.connect(tell)
	tell.call("")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for n in HorseNames.NAMES:
		if s.check_name(n) != "":
			continue
		var b := _button(grid, n, func(): edit.text = n; tell.call(n); edit.release_focus())
		b.add_theme_font_size_override("font_size", 23)
	_button(foot, "就叫這個名字", func():
		var bad := s.check_name(edit.text)
		if bad != "":
			warn.text = bad
			warn.modulate = RED
			return
		s.set_name(edit.text)
		s.save()
		route(), true)

func home() -> void:
	var h := s.horse
	_show_horse(h)
	_page(0.55)
	_teach("home")
	if s.horses.size() > 1:
		_choice(body, s.horses.map(func(q): return ("✓" if q.done else "") + _name(q)), s.cur, func(k): s.cur = k; route())
	var r := _row(body)
	var nm := _text(r, h.name, 44, UiKit.IVORY)
	nm.add_theme_font_override("font", UiKit.slant())
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(r, "%s　%d 戰 %d 勝" % [h.age_name(), h.record.size(), h.wins()], 23, SOFT)
	if h.hurt > 0:
		_text(body, "%s，還要休養 %d 週" % [h.hurt_name, h.hurt], 27, RED)
	if not Auction.open(s).is_empty():
		_button(body, "%s　本週舉行" % Auction.open(s)[0], sale_page, true)
	var g := _row(body)
	var power := 100.0 - h.fatigue
	Widgets.ring(g, "體力", power, "%d" % roundi(power), GREEN if h.fatigue < 40.0 else (GOLD if h.fatigue < 65.0 else RED), "充足" if h.fatigue < 40.0 else ("普通" if h.fatigue < 65.0 else "疲勞"))
	Widgets.ring(g, "心情", h.mood, "%d" % roundi(h.mood), GREEN if h.mood > 50.0 else (GOLD if h.mood > 30.0 else RED), "愉快" if h.mood > 50.0 else ("普通" if h.mood > 30.0 else "低落"))
	Widgets.ring(g, "狀態", 50.0 + h.form() * 50.0, h.form_name(), GREEN if h.form() > 0.15 else (GOLD if h.form() > -0.3 else RED), h.form_why())
	var note := _tip()
	if note != "":
		var goal := _card(body)
		_text(goal, note, 24, HOT_TEXT if note.begins_with("目標") else GOLD)
	for x in s.log_lines:
		_text(body, ("助手　" if x.contains("：") else "消息　") + x, 20, SOFT if x.contains("：") else GREEN)
	for x in s.news:
		_text(body, "新聞　" + x, 20, SOFT)
	if h.done:
		_text(body, "這匹馬本週已經安排好了。", 23, GREEN)
	elif h.hurt > 0:
		_button(foot, "休養一週", _do_train.bind("rest"), true)
	var a := _row(foot)
	if not h.done and h.hurt == 0:
		_button(a, "訓練", train, true)
	var open := 0 if h.done or h.hurt > 0 else s.races().filter(func(q): return s.refuse(h, q) == "").size()
	_button(a, "出賽（%d 場可報名）" % open if open > 0 else "本週賽事", card, open > 0)
	if s.waiting().is_empty():
		_button(a, "下一週", func(): s.next_week(); s.save(); route(), true)
	var b := _row(foot)
	_button(b, "馬匹資料", detail)
	_button(b, "賽程", plan)
	_button(b, "名鑑", dossier)
	_button(b, "馬房", office)

## 提示目前的目標或需要注意的事
func _tip() -> String:
	var h := s.horse
	if h.hurt > 0:
		return ""
	if h.age < 3 and s.week < RaceCalendar.DEBUT:
		return "2 歲馬 6 月才能出道，還有 %d 週。先把底子打好，出道前一週練輕的。" % (RaceCalendar.DEBUT - s.week)
	if h.fatigue > 60.0:
		return "牠很累，繼續練容易受傷，建議休息。"
	if s.money < 100:
		return "資金快用完了，低於 %d 萬就得賣馬。" % Stable.SOLD_OUT
	if h.idle > 10:
		return "太久沒出賽，比賽的感覺變生疏了。"
	if h.wins() == 0:
		return "目標：贏下第一場未勝利賽。"
	if h.wins(RaceCalendar.Cls.GRADED) == 0:
		return "目標：再贏 %d 場就能參加重賞。" % (2 - h.wins()) if h.wins() < 2 else "目標：拿下一場重賞。"
	return "目標：贏得 G1。" if h.wins(RaceCalendar.Cls.G1) == 0 else "已經是 G1 冠軍，繼續挑戰下一座獎盃。"

const TRAIN_ICON := {"speed": ["速", Color("e2483a")], "stamina": ["耐", Color("2f7fd6")], "hill": ["坡", Color("c9762b")], "corner": ["彎", Color("2fa67a")], "gate": ["閘", Color("8a5bd0")], "pair": ["並", Color("d04a86")], "rest": ["休", Color("4d8f3a")]}
func train() -> void:
	var h := s.horse
	_page(0.3, home)
	_text(body, "這週練什麼", 32, GOLD)
	_teach("train")
	_text(body, "現在　體力 %d　心情 %d　狀態 %s（%s）" % [roundi(100.0 - h.fatigue), roundi(h.mood), h.form_name(), h.form_why()], 23)
	_text(body, "進步速度 %d%%。體力和心情越好，進步越快。" % roundi(Training.zest(h) * 100.0), 21, SOFT)
	_choice(body, ["輕", "中", "強"], level, func(k): level = k; train())
	_text(body, ["輕：邊恢復體力邊維持狀態，適合出賽前一週。", "中：體力幾乎不減，穩定進步。", "強：進步最多、狀態提升最快，但很耗體力和心情。"][level], 21, SOFT)
	for k in Training.KINDS:
		var q: Array = Training.KINDS[k]
		var what := "、".join(q[2].keys().map(func(a): return Horse.LABELS[a]))
		var t: String = "%s　%s" % [q[0], q[1]]
		if k != "rest":
			t = "%s　提升%s\n%s　受傷機會：%s" % [q[0], what, q[1], Training.risk_name(Training.risk(h, k, level, s.safe()))]
		t += "\n" + _change(h, k)
		var b := _button(body, t, _do_train.bind(k))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 23)
		Widgets.badge(b, TRAIN_ICON[k][0], TRAIN_ICON[k][1])
		if k != "rest" and Training.risk(h, k, level, s.safe()) >= 0.04:
			b.add_theme_color_override("font_color", RED if Training.risk(h, k, level, s.safe()) >= 0.1 else GOLD)

## 練完會變成什麼樣子：體力、心情、狀態
func _change(h: Horse, kind: String) -> String:
	var d := Training.change(h, kind, level)
	var after := Horse.new()
	for k in ["fatigue", "mood", "sharp", "fat", "idle"]:
		after.set(k, h.get(k))
	after.fatigue -= d.power
	after.mood += d.mood
	after.sharp += d.sharp
	after.fat = h.fat + 3.5 if kind == "rest" else h.fat * 0.9 + Training.LEVELS[level][4]
	var x := after.form() - h.form()
	return "體力 %+d　心情 %+d　狀態 %s→ %s" % [roundi(d.power), roundi(d.mood), "↑ " if x > 0.04 else ("↓ " if x < -0.04 else ""), after.form_name()]

func _do_train(kind: String) -> void:
	var h := s.horse
	var week := s.week + s.year * 100
	var hurt := h.hurt
	var o := s.train(kind, level)
	s.save()
	_show_horse(h)
	_page(0.66, route)
	if hurt == 0:
		_play_clip(kind)
	_text(body, "%s　%s" % [h.name, o.title], 32, GOLD)
	if o.notes.any(func(n): return n.contains("受傷")):
		sfx.play("bad")
	elif o.gains.values().any(func(g): return g > 0.3):
		sfx.play("up")
	for a in o.gains:
		var g: float = o.gains[a]
		_text(body, "%s　%s" % [Horse.LABELS[a], "大幅提升 ↑↑↑" if g > 2.0 else ("提升 ↑↑" if g > 1.0 else ("小幅提升 ↑" if g > 0.3 else "幾乎沒有變化，已經接近極限"))], 26, GREEN if g > 0.3 else SOFT)
	for n in o.notes:
		_text(body, n, 25, RED if n.contains("受傷") or n.contains("傷勢") else UiKit.IVORY)
	foot.get_child(0).text = "下一週" if s.week + s.year * 100 != week else "下一匹"

func _race_card(p: Control, r: Dictionary) -> VBoxContainer:
	var v := _card(p)
	var c: Dictionary = Course.LIST[r.course]
	var top := _row(v)
	Widgets.grade(top, r.cls, r.grade)
	_text(top, r.name + ("　" + RaceCalendar.limit(r) if RaceCalendar.limit(r) != "" else ""), 27, GOLD if r.cls >= RaceCalendar.Cls.GRADED else UiKit.IVORY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mid := _row(v)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(left)
	_text(left, "%s %s %d m（%s）" % [c.name, Course.label(r.course), r.dist, RaceCalendar.dist_name(r.dist)], 23)
	_text(left, "第一名 %s 萬" % _num(RaceCalendar.PURSE[r.cls]), 23, UiKit.HOT2)
	Widgets.track(mid, r.course, r.dist)
	return v

func card() -> void:
	var h := s.horse
	var can := not h.done and h.hurt == 0
	_page(0.05, home)
	_text(body, "本週的比賽", 32, GOLD)
	_teach("card")
	if can and h.fatigue > 45.0:
		_text(body, "%s還很累，現在出賽跑不出實力，也比較容易受傷。" % h.name, 23, RED)
	var all := s.races()
	all.sort_custom(func(a, b): return int(s.refuse(h, a) == "") > int(s.refuse(h, b) == ""))
	for r in all:
		var no := s.refuse(h, r)
		var v := _race_card(body, r)
		if s.used.has(r.id):
			_text(v, "已經跑完", 21, SOFT)
			v.modulate.a = 0.6
			continue
		_text(v, "第 %d 場　%s%s" % [r.no, _sky(r), "\n報名費 %d 萬　對手%s" % [RaceCalendar.FEE[r.cls], _strength(r)] if can and no == "" else ""], 22)
		var w := _row(v)
		if can and no == "":
			_button(w, "看看對手", _choose_race.bind(r), true)
		elif can:
			_text(v, no, 21, RED)
		var b := _button(w, "觀賽下注", _spectate.bind(r))
		b.custom_minimum_size.y = 56

func _strength(r: Dictionary) -> String:
	var d: float = r.level + s.rival_up(r.cls) - s.horse.overall()
	return "很強" if d > 7.0 else ("較強" if d > 2.5 else ("實力接近" if d > -2.5 else "較弱"))

func plan() -> void:
	_page(0.05, home)
	_text(body, "未來 12 週的重要比賽", 32, GOLD)
	_text(body, "重賞和 G1 每年日期固定；其他等級每週都有。", 22, SOFT)
	_text(body, "拍賣會：%d 週後　%s" % Auction.next(s), 22, SOFT)
	for k in RaceCalendar.SERIES:
		_text(body, "%s：%s，同一年全部拿下獎金 %s 萬" % [k, "、".join(RaceCalendar.SERIES[k][0]), _num(RaceCalendar.SERIES[k][1])], 21, SOFT)
	for k in 12:
		for r in s.races(k):
			if r.cls < RaceCalendar.Cls.GRADED:
				continue
			var v := _race_card(body, r)
			var no := s.refuse(s.horse, r)
			if s.champs.has(r.name):
				_text(v, "上一屆冠軍　%s" % s.champs[r.name][1], 21, GOLD)
			_text(v, "%s（%s）　%s" % ["本週" if k == 0 else "%d 週後" % k, RaceCalendar.month(r.week), "可以報名" if no == "" else no], 21, GREEN if no == "" else SOFT)

func _sky(r: Dictionary) -> String:
	var q := RaceCalendar.sky(s.sd, s.year, r)
	var next := RaceCalendar.may_turn(s.sd, s.year, r)
	var t := ""
	if next >= 0:
		t = "，隨時可能%s" % ({RaceSetup.Weather.RAIN: "下雨" if q.weather == RaceSetup.Weather.CLOUDY else "轉小雨", RaceSetup.Weather.HEAVY_RAIN: "轉大雨", RaceSetup.Weather.SNOW: "下雪"}.get(next, "放晴"))
	return "天氣%s%s　場地%s" % [RaceSetup.WEATHER_NAMES[q.weather], t, RaceCalendar.wet_name(q.wetness)]

func _choose_race(r: Dictionary) -> void:
	race = r
	setup = s.prepare(r)
	s.pick_jockey()
	prep()

func _spectate(r: Dictionary) -> void:
	race = r
	setup = s.prepare(r, false)
	bet_page()

func _runners(v: Control, odds: Odds, me: int) -> void:
	for i in odds.by_rank:
		var e := setup.entries[i]
		var w := _row(v)
		var c := GOLD if i == me else UiKit.IVORY
		Widgets.chip(w, i, setup.entries.size())
		_text(w, e.name + ("（傳說）" if Legends.has(e.name) else ("（宿敵）" if s.is_foe(e.name) else "")), 22, UiKit.HOT2 if Legends.has(e.name) else (RED if s.is_foe(e.name) else c)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var o := _text(w, "%.1f 倍" % odds.odds[i], 22, c)
		o.custom_minimum_size.x = 110
		o.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_tags(v, e, i)
		var note := PackedStringArray()
		var cv := Rivals.line(s, e.name) if i != me else ""
		if cv != "":
			note.append(cv)
		if me >= 0 and i != me and s.faced.has(e.name):
			note.append("跟你同場 %d 次，贏你 %d 次" % [s.faced[e.name][0], s.faced[e.name][1]])
			if Dossier.brief(s, e.name) != "":
				_text(v, "　　　" + Dossier.brief(s, e.name), 18, GREEN)
		if not note.is_empty():
			_text(v, "　　　" + "　".join(note), 18, SOFT)

const FIT_HINT := "綠色特性今天有利，紅色不利。"

## 小標籤
func _tag(p: Control, t: String, c: Color, fill := false) -> void:
	var l := _text(p, t, 20, UiKit.INK if fill else c)
	var x := StyleBoxFlat.new()
	x.bg_color = c if fill else Color(c, 0.14)
	x.set_corner_radius_all(6)
	x.content_margin_left = 9
	x.content_margin_right = 9
	l.add_theme_stylebox_override("normal", x)

## 跑法與特性，依今天的條件上色
func _tags(p: Control, e: RaceEntry, i: int) -> void:
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	p.add_child(f)
	for k in Betting.NAMES.size():      # 已經買了牠的馬券
		if s.bets.any(func(b): return b.race == race.id and b.kind == k and b.picks.any(func(x): return int(x) == i)):
			_tag(f, "已買" + Betting.NAMES[k], GOLD, true)
	_tag(f, RaceEntry.STYLE_NAMES[e.style], FormGuide.STYLE_COLOR[e.style], true)
	for t in Dossier.traits(s, e):
		_tag(f, Traits.label(t), [RED, SOFT, GREEN][FormGuide.fit(setup, e, t)[0] + 1])
	if Dossier.hidden(s, e):
		_tag(f, "還有沒發現的特性", SOFT)

## 預想隊形：依跑法排出誰會在前面
func _formation(me: int) -> void:
	var v := _card(body)
	_text(v, "預想隊形", 24, GOLD)
	var lanes := FormGuide.lanes(setup)
	for k in 4:
		var w := _row(v)
		var l := _text(w, FormGuide.STYLES[k], 21, FormGuide.STYLE_COLOR[k])
		l.custom_minimum_size.x = 132
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var f := HFlowContainer.new()
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.add_child(f)
		for i in lanes[k]:
			Widgets.chip(f, i, setup.entries.size())
		if lanes[k].is_empty():
			_text(f, "沒有", 20, SOFT)
	_text(v, FormGuide.pace(setup), 21, GREEN)

func _bet_row(p: Control, i: int, odds: Odds, me: int) -> void:
	var e := setup.entries[i]
	var on := bet_pick.has(i)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(box)
	var b := _button(box, "", func():
		if on:
			bet_pick.erase(i)
		else:
			if bet_pick.size() >= Betting.PICKS[bet_kind]:
				bet_pick.pop_front()
			bet_pick.append(i)
		_keep_scroll(bet_page))
	if on:
		_mark(b, Color("5a4616"))
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + k, 14)
	for k in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + k, 10)
	box.add_child(pad)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	pad.add_child(v)
	var w := _row(v)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Widgets.chip(w, i, setup.entries.size())
	var legend := Legends.has(e.name)
	var n := _text(w, e.name + ("（傳說）" if legend else ("（宿敵）" if s.is_foe(e.name) else "")), 24, GOLD if i == me else (UiKit.HOT2 if legend else UiKit.IVORY))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	_text(w, "%d 人氣" % odds.rank[i], 20, SOFT)
	var o := _text(w, "%.1f 倍" % odds.odds[i], 25, GOLD)
	o.custom_minimum_size.x = 112
	o.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tags(v, e, i)
	var line := Rivals.line(s, e.name) if i != me else ""
	_text(v, "擅長%s%s" % [Dossier.reach(e), "　" + line if line != "" else ""], 19, SOFT)
	if not on:
		return
	for t in Dossier.traits(s, e):
		var q := FormGuide.fit(setup, e, t)
		_text(v, "%s：%s%s" % [Traits.label(t), Traits.INFO[t][1], "。" + q[1] if q[1] != "" else ""], 20, [RED, UiKit.IVORY, GREEN][q[0] + 1])
	if Dossier.brief(s, e.name) != "" and i != me:
		_text(v, Dossier.brief(s, e.name), 20, GOLD)

var bet_kind := 0
var bet_pick: Array = []
var bet_money := 1
const BET := [5, 10, 30, 50, 100]
func bet_page() -> void:
	var me := s.me(setup)
	var odds := Odds.new(setup)
	_page(0.05, func(): s.bets = s.bets if me >= 0 else _refund(); (prep if me >= 0 else card).call())
	_race_card(body, race)
	_text(body, _sky(race), 23)
	_formation(me)
	_text(body, "馬券　本週還能下注 %d 萬" % (Betting.WEEK_LIMIT - s.staked), 26, GOLD)
	for b in s.bets:
		if b.race == race.id:
			_text(body, "已買　%s %s　%d 萬 × %.1f" % [Betting.NAMES[b.kind], "-".join(b.picks.map(func(i): return str(i + 1))), b.amount, b.price], 22, GREEN)
	_choice(body, Betting.NAMES, bet_kind, func(k): bet_kind = k; bet_pick = []; _keep_scroll(bet_page))
	_text(body, "%s。選 %d 匹，選了會展開說明。" % [Betting.NOTES[bet_kind], Betting.PICKS[bet_kind]], 22, SOFT)
	_text(body, FIT_HINT + "賠率只反映了一部分特性，仔細看有機會撿到便宜。", 20, SOFT)
	bet_pick = bet_pick.filter(func(i): return i < setup.entries.size())
	var g := GridContainer.new()
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	for i in odds.by_rank:
		_bet_row(g, i, odds, me)
	# 選了馬才出現，固定在畫面下方，不用捲到底
	if not bet_pick.is_empty():
		var full: bool = bet_pick.size() == Betting.PICKS[bet_kind]
		var tray := VBoxContainer.new()
		foot.add_child(tray)
		foot.move_child(tray, 0)
		var warn := _text(tray, "%s　%s" % [Betting.NAMES[bet_kind], "、".join(bet_pick.map(func(i): return "%d %s" % [i + 1, setup.entries[i].name]))], 21)
		if full:
			_choice(tray, BET.map(func(x): return "%d 萬" % x), bet_money, func(k): bet_money = k; _keep_scroll(bet_page))
		var pay := Betting.price(odds, bet_kind, bet_pick) if full else 0.0
		var go := _button(tray, "下注 %d 萬（%.1f 倍，中了拿回 %s 萬）" % [BET[bet_money], pay, _num(int(BET[bet_money] * pay))] if full else "再選 %d 匹" % (Betting.PICKS[bet_kind] - bet_pick.size()), func():
			var no := s.bet(race, odds, bet_kind, bet_pick, BET[bet_money])
			if no == "":
				bet_pick = []
				_keep_scroll(bet_page)
			else:
				warn.text = no
				warn.modulate = RED, full)
		go.add_theme_font_size_override("font_size", 23)
		go.disabled = not full
	if me < 0:
		var w := _row(foot)
		_button(w, "只看結果", _go.bind(false))
		_button(w, "看比賽", _go.bind(true), true)

## 還沒看比賽就離開，退回這場的馬券
func _refund() -> Array:
	for b in s.bets:
		if b.race == race.id:
			s.money += b.amount
			s.staked -= b.amount
			s.year_log.spent -= b.amount
			s.year_log.bet -= b.amount
	return s.bets.filter(func(b): return b.race != race.id)

func prep() -> void:
	var h := s.horse
	var me := s.me(setup)
	_page(0.05, func(): s.bets = _refund(); card())      # 換比賽時退回馬券
	_teach("prep")
	_race_card(body, race)
	_text(body, "第 %d 場　%s\n%s" % [race.no, _sky(race), Course.LIST[race.course].note], 23)
	# 對手
	var odds := Odds.new(setup)
	var v := _card(body)
	_text(v, "出馬表（依人氣）", 24, GOLD)
	_runners(v, odds, me)
	_text(v, FIT_HINT, 18, SOFT)
	_formation(me)
	# 騎師
	v = _card(body)
	_text(v, "騎師", 24, GOLD)
	for j in Jockeys.LIST:
		var q: Array = Jockeys.LIST[j]
		var ok := s.can_ride(j)
		var b := _button(v, "%s　%d 萬%s\n%s" % [j, q[4], "　合作 %d 次" % h.rides[j] if h.rides.has(j) else "", q[6] if ok else "受傷，休養 %d 週" % s.out[j] if s.out.has(j) else "總獎金達 %s 萬才願意騎" % _num(q[5])], func(): s.jockey = j; _keep_scroll(prep))
		b.add_theme_font_size_override("font_size", 21)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not ok
		if j == s.jockey:
			_mark(b)
		Widgets.badge(b, j.left(1), Color.from_hsv(fposmod(hash(j) * 0.001, 1.0), 0.62, 0.62))
	# 戰術
	v = _card(body)
	_text(v, "戰術", 24, GOLD)
	_text(v, "位置（牠習慣「%s」，差太多會不自在）" % RaceEntry.STYLE_NAMES[h.style], 21, SOFT)
	_choice(v, ["照習慣", "搶前", "跟前", "中段", "殿後"], s.tactic.position, _tactic.bind("position"))
	_text(v, "路線", 21, SOFT)
	_choice(v, ["騎師決定", "貼內省距離", "走外側"], s.tactic.route, _tactic.bind("route"))
	_text(v, "何時衝刺", 21, SOFT)
	_choice(v, ["早", "標準", "晚"], s.tactic.timing, _tactic.bind("timing"))
	_text(v, "有人搶著領先時", 21, SOFT)
	_choice(v, ["照原計畫", "退到第二排"], int(s.tactic.avoid_duel), func(k): s.tactic.avoid_duel = k == 1; _keep_scroll(prep))
	var pay := s.cost(race)
	_text(foot, "費用 %d 萬（報名 %d＋騎師 %d）" % [pay, RaceCalendar.FEE[race.cls], pay - RaceCalendar.FEE[race.cls]], 22, SOFT)
	var row := _row(foot)
	_button(row, "只看結果", _go.bind(false))
	var mine := s.bets.filter(func(b): return b.race == race.id).size()
	_button(row, "馬券" + ("（%d）" % mine if mine > 0 else ""), bet_page)
	var b2 := _button(row, "出賽！", _go.bind(true), true)
	if s.money < pay and pay > RaceCalendar.FEE[race.cls]:
		_text(foot, "資金不足，會變成負債。", 21, RED)
	b2.size_flags_stretch_ratio = 1.6

func _tactic(k: int, id: String) -> void:
	s.tactic[id] = k
	_keep_scroll(prep)

func _keep_scroll(f: Callable) -> void:
	var y := scroll.scroll_vertical
	f.call()
	var sc := scroll
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = y

func _go(watch: bool) -> void:
	if busy:
		return
	busy = true
	_page(0.6)
	_text(body, "前往賽場……", 32, GOLD)
	await get_tree().process_frame
	await get_tree().process_frame
	var i := s.me(setup)
	var paid := s.picked(race.id)
	var rec := s.run(race, setup) if i >= 0 else s.watch(race, setup)
	bet_pick = []
	if watch:
		Stable.showing = rec
		Stable.showing_me = i
		Stable.showing_bets = paid
		get_tree().change_scene_to_file(RACE)
	else:
		route()

func report() -> void:
	var r := s.report
	_page(0.05)
	head_l.text = "賽後報告"
	if s.report.has("place"):
		_teach("report")
	sfx.play("win" if r.get("place", 0) == 1 else ("coin" if r.bets.any(func(b): return b.win) else ("bad" if r.get("place", 1) == 0 else "tap")))
	var v: VBoxContainer
	if r.has("place"):
		var place: int = r.place
		Widgets.place(body, place, r.horse, r.race.name, r.n)
		_text(body, "%s %d m　第 %d 人氣（%.1f 倍）" % [r.course, r.dist, r.pop, r.odds], 22, SOFT)
		if r.time > 0.0:
			_text(body, "時間 %s　最後 600 公尺 %.1f 秒（全場最快 %.1f）" % [_clock(r.time), r.last3f, r.best3f], 22)
		_text(body, "獎金 %s 萬，馬房分到 %s 萬，費用 %s 萬" % [_num(r.prize), _num(r.take), _num(r.pay)], 22, GREEN if r.take > r.pay else SOFT)
		if r.has("mood"):
			_text(body, "心情 %+d（現在 %d）　%s" % [r.mood[0], r.mood[1], r.mood[2]], 22, GREEN if r.mood[0] >= 0 else RED)
		if r.has("legend"):
			v = _card(body)
			_text(v, "與傳說同場", 25, UiKit.HOT2)
			_text(v, "%s%s" % [Legends.title(Legends.find(r.legend.name)), "被你打敗了！" if r.legend.won else ("跑出第 %d 名。" % r.legend.place if r.legend.place > 0 else "沒有完賽。")], 25)
			for n in r.legend.lines:
				_text(v, n, 24, GREEN)
			_text(v, "名鑑解鎖了牠的資料。", 21, SOFT)
		v = _card(body)
		_text(v, "騎師的感想", 23, GOLD)
		_text(v, "「%s」" % r.comment, 25)
		_text(v, "下次建議", 23, GOLD)
		_text(v, r.advice, 25)
		for n in r.notes:
			_text(v, n, 24, RED if n.contains("受傷") or n.contains("傷勢") else GREEN)
		v = _card(body)
		_text(v, "路線與關鍵時刻", 23, GOLD)
		var map := RouteMap.new()
		map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(map)
		map.show_report(r)
		for k in r.moments.size():
			_text(v, "%d　%s" % [k + 1, r.moments[k].text], 22)
	else:
		head_l.text = "比賽結果"
		_text(body, r.race.name, 34, GOLD)
	if not r.bets.is_empty():
		v = _card(body)
		_text(v, "馬券", 23, GOLD)
		for b in r.bets:
			_text(v, b.text, 23, GREEN if b.win else SOFT)
	v = _card(body)
	_text(v, "前五名", 23, GOLD)
	for k in r.top.size():
		var q: Dictionary = r.top[k]
		var w := _row(v)
		var no := _text(w, str(k + 1), 28, [GOLD, Color("d8dde6"), Color("d99a5b")][k] if k < 3 else SOFT)
		no.add_theme_font_override("font", UiKit.slant())
		no.custom_minimum_size.x = 30
		Widgets.chip(w, q.num - 1, r.get("n", 18))
		_text(w, q.name, 23, GOLD if q.me else UiKit.IVORY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if r.bets.any(func(b): return b.get("picks", []).any(func(x): return int(x) == q.num - 1)):
			_tag(w, "有買", GREEN, true)
		_text(w, "%s　%d 人氣" % [_clock(q.time), q.pop], 21, SOFT)
	_button(foot, "回馬房", func(): s.report = {}; s.save(); route(), true)

func year_end() -> void:
	var y := s.summary
	_page(0.45)
	_text(body, "第 %d 年結束" % y.year, 36, GOLD)
	for x in s.log_lines.filter(func(q): return q.contains("的孩子") or q.contains("安享晚年")):
		_text(body, x, 23, GREEN)
	_text(body, "出賽 %d 場，贏 %d 場" % [y.starts, y.wins], 27)
	_text(body, "收入 %s 萬，支出 %s 萬" % [_num(y.earned), _num(y.spent)], 27)
	if y.get("bet", 0) > 0:
		_text(body, "馬券　下注 %s 萬，拿回 %s 萬" % [_num(y.bet), _num(y.back)], 24, SOFT)
	for t in y.trophies:
		_text(body, "%s　%s（%s）" % [CUP[t.cls], t.name, t.horse], 26, GOLD)
	if y.get("foals", 0) > 0:
		_text(body, "有 %d 匹幼駒滿 2 歲，加入馬房。%s" % [y.foals, "馬房滿了，先留在牧場等待。" if not s.nursery.is_empty() else ""], 25, GREEN)
	if y.trophies.is_empty():
		_text(body, "今年沒有拿到重賞，明年再挑戰。", 24, SOFT)
	for h in s.horses:
		if h.age >= 6:
			_text(body, "%s %d 歲了，體能開始下滑。" % [h.name, h.age], 24, SOFT)
	_button(foot, "迎接新的一年", func(): s.summary = {}; s.save(); route(), true)

const CUP := {4: "重賞", 5: "G1", 6: "榮譽"}
func farewell() -> void:
	var h := s.horse
	_show_horse(h)
	_page(0.5)
	_text(body, "%s引退" % h.name, 36, GOLD)
	_text(body, h.why_retired, 25)
	_text(body, "%d 戰 %d 勝，總獎金 %s 萬。" % [h.record.size(), h.wins(), _num(h.earned)], 27)
	_text(body, "留在自己的牧場可以配種，每週開銷 %d 萬；也可以用 %s 萬讓給別的牧場。" % [Stable.STUD_UPKEEP, _num(s.worth(h))], 24, SOFT)
	if not h.female and StudBook.fee(s, h) > 0:
		_text(body, "當種馬一次可收 %s 萬，每年大約有 %d 匹牝馬來配種。" % [_num(StudBook.fee(s, h)), roundi(StudBook.demand(s, h))], 24, GREEN)
	var b := _button(foot, "留在牧場", func(): s.keep_as_stud(h); s.save(); route(), true)
	if s.studs.size() >= Stable.STUD_MAX:
		b.disabled = true
		b.text = "牧場滿了（最多 %d 匹）" % Stable.STUD_MAX
	_button(foot, "讓給別的牧場", func(): s.part(h, h.why_retired); s.save(); route())

func _abilities(p: Control, h: Horse) -> void:
	for a in Horse.ABILITIES:
		Widgets.stat(p, Horse.LABELS[a], h.now[a], Horse.letter(h.now[a]))

func detail() -> void:
	var h := s.horse
	_page(0.36, home)
	close_up = true
	_text(body, h.name, 34, GOLD)
	_text(body, h.describe(), 24)
	if h.sire != "":
		_text(body, "父 %s　母 %s" % [h.sire, h.dam], 22, SOFT)
	_text(body, "每週訓練", 22, SOFT)
	_choice(body, ["自己安排", "交給助手"], int(h.auto), func(k): h.auto = k == 1; detail())
	_text(body, "總獎金 %s 萬　現在的賣價 %s 萬" % [_num(h.earned), _num(h.value())], 23, SOFT)
	var v := _card(body)
	_text(v, "能力", 24, GOLD)
	Widgets.radar(v, Horse.ABILITIES.map(func(a): return Horse.LABELS[a]), Horse.ABILITIES.map(func(a): return h.now[a]), Horse.ABILITIES.map(func(a): return Horse.letter(h.now[a])))
	_abilities(v, h)
	v = _card(body)
	_text(v, "特性", 24, GOLD)
	for t in h.known:
		_text(v, "%s：%s" % [Traits.label(t), Traits.INFO[t][1]], 23)
	var left := h.traits.size() - h.known.size()
	if left > 0:
		_text(v, "還有特性沒被發現。多訓練、多比賽就會看出來。", 22, SOFT)
	v = _card(body)
	_text(v, "戰績", 24, GOLD)
	if h.record.is_empty():
		_text(v, "還沒出賽過。", 22, SOFT)
	for k in range(h.record.size() - 1, maxi(-1, h.record.size() - 31), -1):
		var r: Dictionary = h.record[k]
		_text(v, "%d 年 %s　%s\n%s %dm　%s　%s　%s" % [r.year, RaceCalendar.month(r.week), r.name, Course.LIST[r.course].name, r.dist, "%d/%d 名" % [r.place, r.n] if r.place > 0 else "未完賽", _clock(r.time), r.jockey], 21, GOLD if r.place == 1 else UiKit.IVORY)
	_button(foot, "讓牠引退", _confirm.bind("%s引退後不能再比賽，可以留在牧場配種。確定嗎？" % h.name, func(): Training.retire(h, "主人決定讓牠引退"); s.save(); route(), detail))

func _legacy(p: Control) -> void:
	var v := _card(p)
	_text(v, "獎盃", 24, GOLD)
	if s.trophies.is_empty():
		_text(v, "還沒有重賞獎盃。", 22, SOFT)
	for t in s.trophies:
		_text(v, "第 %d 年　%s　%s（%s）" % [t.year, CUP[t.cls], t.name, t.horse], 22)
	if not s.past.is_empty():
		v = _card(p)
		_text(v, "過去的馬", 24, GOLD)
		for q in s.past:
			_text(v, "%s　%d 戰 %d 勝　重賞 %d 勝　%s 萬" % [q.name, q.starts, q.wins, q.big, _num(q.earned)], 22)

func office() -> void:
	_page(0.05, home)
	_text(body, "馬房", 32, GOLD)
	_teach("office")
	_text(body, "今年　出賽 %d 場　贏 %d 場　收入 %s 萬　支出 %s 萬" % [s.year_log.starts, s.year_log.wins, _num(s.year_log.earned), _num(s.year_log.spent)], 22)
	_text(body, "現役 %d／%d 匹　每週開銷 %d 萬　自動存檔" % [s.horses.size(), s.stalls(), s.upkeep()], 22, SOFT)
	var a := _row(body)
	_button(a, "買馬", offers)
	_button(a, "拍賣會", sale_page)
	_button(a, "牧場與配種", farm)
	_button(a, "名馬榜", ranking)
	_button(a, "名鑑", dossier)
	var v := _card(body)
	_text(v, "設施", 24, GOLD)
	for id in Stable.FACILITY:
		var q: Array = Stable.FACILITY[id]
		var x := s.upgrade_price(id)
		var b := _button(v, "%s　%d 級　%s\n%s" % [q[0], s.level_of[id], "升級 %s 萬" % _num(x) if x > 0 else "已滿級", q[1]], func(): s.upgrade(id); s.save(); _keep_scroll(office))
		b.add_theme_font_size_override("font_size", 21)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = x < 0 or s.money < x
		Widgets.badge(b, {"track": "練", "vet": "醫", "barn": "房", "farm": "牧"}.get(id, "＋"), {"track": Color("e2483a"), "vet": Color("2fa67a"), "barn": Color("c9762b"), "farm": Color("4d8f3a")}.get(id, UiKit.LINE))
	_legacy(body)
	var c := _row(foot)
	_button(c, "怎麼玩", help.bind(office))
	_button(c, "設定", options.bind(office))
	_button(c, "回標題畫面", func(): s.save(); Stable.current = null; s = null; title())

var dad_i := 0
var mum_i := 0
var roll := 0
## 現役馬名鑑
func dossier() -> void:
	_page(0.05, home)
	_text(body, "現役馬名鑑", 32, GOLD)
	_choice(body, ["現役對手", "自己的馬", "傳說名馬"], roll, func(k): roll = k; dossier())
	match roll:
		0:
			_text(body, "跑法、距離和特性一開始就看得到；每跟牠同場一次，多解鎖一項能力資料。每年會有新馬登場、老馬引退。", 21, SOFT)
			for q in Dossier.rivals(s):
				var c: Dictionary = q.get("cv", Rivals._blank())
				var k := Dossier.open(s, q.name)
				var note := "公開賽以上 %d 戰 %d 勝" % [c.starts, c.wins] if c.starts > 0 else "公開賽以上還沒出賽"
				_entry(q.name + ("（宿敵）" if s.is_foe(q.name) else ""), "%s　資料 %d/%d" % [note, k, Dossier.STEPS.size()], RED if s.is_foe(q.name) else (UiKit.IVORY if k > 0 else SOFT), profile.bind(q.name))
		1:
			for i in s.horses.size():
				var h := s.horses[i]
				_entry(h.name, "%s　%d 戰 %d 勝　實力 %s" % [h.age_name(), h.record.size(), h.wins(), Horse.letter(h.overall())], GOLD, func(): s.cur = i; detail())
		2:
			_text(body, "日本歷史上的名馬，很偶爾會出現在牠們成名的比賽。同場之後，能力會成長，還可能學會牠的特性。", 21, SOFT)
			_text(body, "已經遇過 %d／%d 匹" % [s.legends.size(), Legends.LIST.size()], 24, GOLD)
			for x in Legends.LIST:
				if s.legends.has(x[0]):
					var q: Array = s.legends[x[0]]
					_entry(Legends.title(Legends.find(x[0])), "同場 %d 次　贏過 %d 次" % [q[0], q[1]], UiKit.HOT2, profile.bind(x[0]))
			var left := Legends.LIST.size() - s.legends.size()
			if left > 0:
				_text(body, "還有 %d 匹沒遇過：？？？" % left, 23, SOFT)

func _entry(title_: String, note: String, c: Color, f: Callable) -> void:
	var b := _button(body, title_ + "\n" + note, f)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", c)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT

func profile(n: String) -> void:
	var i := Legends.find(n)
	var k := Dossier.open(s, n)
	var e := Dossier.entry(s, n)
	var h := Horse.new()      # 只用來顯示外觀
	for q in ["name", "look", "stride", "head", "knee", "style"]:
		h.set(q, e.get(q))
	h.coat = e.coat
	for a in Horse.ABILITIES:
		h.now[a] = e.get(a)
	_show_horse(h if k > 0 else null)
	_page(0.36 if k > 0 else 0.05, dossier)
	_text(body, Legends.title(i) if i >= 0 else n, 34, UiKit.HOT2 if i >= 0 else GOLD)
	if i >= 0:
		_text(body, Legends.LIST[i][12], 24)
		_text(body, "可能出現　" + "、".join(Legends.LIST[i][11]), 21, SOFT)
		_text(body, "可以學到　%s　（%s）" % [Traits.label(Legends.LIST[i][10][0]), "、".join(Legends.LIST[i][9].map(func(a): return Horse.LABELS[a]))], 23, GREEN)
	else:
		var line := Rivals.line(s, n)
		_text(body, line if line != "" else "公開賽以上還沒有成績。", 23, SOFT)
	if s.faced.has(n):
		_text(body, "跟你同場 %d 次，贏你 %d 次" % [s.faced[n][0], s.faced[n][1]], 23)
	var v := _card(body)
	_text(v, "%s　擅長%s" % [["逃（喜歡領先）", "先（跟在前面）", "差（中段等待）", "追（最後才追）"][e.style], Dossier.reach(e)], 25)
	for t in e.traits:
		_text(v, "%s：%s" % [Traits.label(t), Traits.INFO[t][1]], 23)
	if k >= 1:
		_text(v, "實力 %s　強項 %s　弱點 %s" % [Horse.letter(e.overall()), Horse.LABELS[Dossier.strong(e)], Horse.LABELS[Dossier.strong(e, false)]], 25)
	if k >= 2:
		var vals := Horse.ABILITIES.map(func(a): return e.get(a) if k >= 3 else {"S": 90.0, "A": 80.0, "B": 70.0, "C": 60.0, "D": 50.0, "E": 40.0}.get(Horse.letter(e.get(a)), 30.0))
		Widgets.radar(v, Horse.ABILITIES.map(func(a): return Horse.LABELS[a]), vals, Horse.ABILITIES.map(func(a): return Horse.letter(e.get(a))))
	if k >= 3:
		for a in Horse.ABILITIES:
			Widgets.stat(v, Horse.LABELS[a], e.get(a), Horse.letter(e.get(a)))
	if k < Dossier.STEPS.size():
		_text(v, "再同場一次可以知道：" + Dossier.STEPS[k], 22, SOFT)

func ranking() -> void:
	_page(0.05, office)
	_text(body, "名馬榜", 32, GOLD)
	_text(body, "現役馬在公開賽、重賞和 G1 的成績。", 21, SOFT)
	var k := 0
	for q in Rivals.ranking(s):
		k += 1
		var v := _card(body)
		_text(v, "%d　%s%s" % [k, q.name, "（自己的馬）" if q.mine else ("（宿敵）" if s.is_foe(q.name) else "")], 24, GOLD if q.mine else UiKit.IVORY)
		_text(v, "%d 戰 %d 勝　G1 %d 勝　重賞 %d 勝　獎金 %s 萬%s" % [q.starts, q.wins, q.g1, q.big, _num(q.earned), "\n代表作　" + q.best if q.best != "" else ""], 21, SOFT)
	if k == 0:
		_text(body, "還沒有馬在公開賽以上得名，過幾週再來看。", 23)

func farm() -> void:
	_page(0.05, office)
	_text(body, "牧場", 32, GOLD)
	_text(body, "引退的馬都能配種。現役馬贏過 G1，或贏過 3 場重賞，也能留後代。", 21, SOFT)
	if not s.studs.is_empty() or not s.sires().filter(func(h): return not s.public_studs.has(h)).is_empty():
		_button(body, "種馬事業　接別的牧場的牝馬、看孩子的成績", stud_page, true)
	for o in s.foals:
		_text(body, "第 %d 年加入：%s × %s 的幼駒" % [o.year, o.horse.sire, o.horse.dam], 22, GREEN)
	for h: Horse in s.nursery:
		var v := _card(body)
		_text(v, "%s（父 %s　母 %s）等待空馬房" % [_name(h), h.sire, h.dam], 22)
		_button(v, "賣出 %s 萬" % _num(h.value()), func(): s.part(h, "幼駒賣出"); s.save(); farm())
	var ds := s.sires()
	var ms := s.dams()
	dad_i = mini(dad_i, ds.size() - 1)
	mum_i = mini(mum_i, ms.size() - 1)
	for side in [["種馬（父）", ds, dad_i, func(k): dad_i = k; _keep_scroll(farm)], ["繁殖牝馬（母）", ms, mum_i, func(k): mum_i = k; _keep_scroll(farm)]]:
		var v := _card(body)
		_text(v, side[0], 24, GOLD)
		for k in side[1].size():
			var h: Horse = side[1][k]
			var top := Horse.ABILITIES.duplicate()
			top.sort_custom(func(a, b): return h.cap[a] > h.cap[b])
			var fee := s.stud_fee(h)
			var b := _button(v, "%s　%s\n擅長%s、%s、%s　素質 %s" % [h.name, ("現役　代理孕母 %s 萬" if s.horses.has(h) else "費用 %s 萬") % _num(fee) if fee > 0 else "%s%d 勝　重賞 %d 勝" % ["現役　" if s.horses.has(h) else "", h.wins(), h.wins(RaceCalendar.Cls.GRADED)], Horse.LABELS[top[0]], Horse.LABELS[top[1]], Horse.LABELS[top[2]], Horse.letter(_blood(h))], side[3].bind(k))
			b.add_theme_font_size_override("font_size", 21)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if k == side[2]:
				_mark(b)
			Widgets.badge(b, Horse.letter(_blood(h)), Widgets.letter_color(Horse.letter(_blood(h))).darkened(0.35))
	var dad: Horse = ds[dad_i]
	var mum: Horse = ms[mum_i]
	var no := s.refuse_breed(dad, mum)
	_text(foot, no if no != "" else "\n".join(StudBook.preview(s, dad, mum)), 21, RED if no != "" else GREEN)
	if no == "" and (s.horses.has(dad) or s.horses.has(mum)):
		_text(foot, "現役馬配種會累一點、狀態稍微下降。", 20, SOFT)
	var go := _button(foot, "配種（%s 萬）" % _num(s.stud_fee(dad) + s.stud_fee(mum) + 100), func(): s.breed(dad, mum); s.save(); _keep_scroll(farm), true)
	go.disabled = no != ""
	if not s.studs.is_empty():
		_button(foot, "整理牧場的馬", studs)

static func _blood(h: Horse) -> float:
	var x := 0.0
	for k in Horse.ABILITIES:
		x += h.cap[k] / 8.0
	return x

## 種馬事業：每匹自家種馬的身價、本年收入、孩子的成績
func stud_page() -> void:
	_page(0.05, farm)
	_text(body, "種馬事業", 32, GOLD)
	_text(body, "每年 2 到 5 月，別的牧場會付錢帶牝馬來配種。孩子隔年出道，跑得越好，種馬的身價越高。", 21, SOFT)
	for h: Horse in StudBook.mine(s, false) + StudBook.mine(s, true):
		var v := _card(body)
		var b: Dictionary = s.book.get(h.name, {})
		var now := s.horses.has(h)
		_text(v, "%s　%s%s" % [h.name, "現役　" if now else "", h.age_name()], 26, GOLD)
		if not h.female:
			var fee := StudBook.fee(s, h)
			var no := StudBook.refuse(s, h)
			if fee <= 0:
				_text(v, "還沒有重賞勝利，別的牧場沒興趣。自家的牝馬仍然可以配。", 21, SOFT)
			else:
				_text(v, "一次 %s 萬　預估一年 %d 匹　累計 %d 匹 %s 萬" % [_num(fee), roundi(StudBook.demand(s, h)), b.get("mares", 0), _num(b.get("income", 0))], 22)
				if no != "":
					_text(v, no, 21, RED)
				_choice(v, ["不接外面的牝馬", "開放配種"], int(h.at_stud), func(k): h.at_stud = k == 1; s.save(); _keep_scroll(stud_page))
				if now:
					_text(v, "現役馬每接一匹會累一點、狀態下降，比賽期間可以先關掉。", 20, SOFT)
		if not b.is_empty():
			_text(v, "孩子　贏 %d 場　重賞 %d 勝　G1 %d 勝" % [b.wins, b.big, b.g1], 22)
			if b.best != "":
				_text(v, "代表作　" + b.best, 22, GREEN)
			var kids := s.rivals.filter(func(q): return q.get("sire", "") == h.name).map(func(q): return q.name)
			kids += (s.horses + s.studs).filter(func(q): return h.name in [q.sire, q.dam] and q.name != "").map(func(q): return q.name + "（自己的）")
			if not kids.is_empty():
				_text(v, "現在的孩子　" + "、".join(kids), 21, SOFT)

func studs() -> void:
	_page(0.05, farm)
	_text(body, "牧場的馬", 32, GOLD)
	for h: Horse in s.studs:
		var v := _card(body)
		_text(v, "%s　%s　%d 戰 %d 勝" % [h.name, h.age_name(), h.record.size(), h.wins()], 23)
		_button(v, "讓給別的牧場（%s 萬）" % _num(s.worth(h)), func(): s.part(h, h.why_retired); s.save(); studs())
