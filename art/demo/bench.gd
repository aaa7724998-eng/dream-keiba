extends Node3D
## 美術驗收場景：看跑姿、看滑步、在手機上跑分。
const HV := preload("../horse/horse_visual.gd")
const FRAME := [Color.WHITE, Color(.05,.05,.06), Color(.8,.06,.06), Color(.06,.2,.65), Color(.95,.8,.08), Color(.08,.5,.18), Color(.95,.42,.05), Color(.95,.5,.65)]
const FRAME_OF := [0,1,2,2,3,3,4,4,5,5,6,6,6,7,7,7,1,0]
const COATS := [ # 名稱, 毛色, 末端, 鬃毛, 末端變深
	["鹿毛", Color(.36,.175,.085), Color(.035,.026,.022), Color(.035,.027,.024), 1.],
	["黑鹿毛", Color(.17,.088,.052), Color(.025,.02,.018), Color(.024,.02,.018), 1.],
	["栗毛", Color(.50,.235,.095), Color(.33,.15,.065), Color(.52,.28,.13), 0.],
	["青鹿毛", Color(.075,.052,.043), Color(.02,.017,.016), Color(.02,.017,.016), 1.],
	["芦毛", Color(.60,.60,.60), Color(.20,.20,.21), Color(.42,.42,.43), 1.],
	["栃栗毛", Color(.27,.105,.045), Color(.15,.065,.035), Color(.22,.10,.05), 0.]]
var horses: Array[Node3D] = []
var cam: Camera3D
var sun: DirectionalLight3D
var info: Label
var view := 0
var slow := 1.0
var stride := 0.0        ## 0 = 各馬自己的步幅
var walking := false
var act := 0
var dirty := false
var t := 0.0
var dts: PackedFloat32Array = []
var bench := -1
var bench_t := 0.0
var results: Array[String] = []
var panel: VBoxContainer
var drama := -1          ## 0 踉蹌 1 前跌 2 側跌 3 只有騎師落馬 4 跳過倒地的馬 5 出閘
var prop: Node3D         ## 跳躍示範用的倒地馬，或出閘示範的閘門
var dt0 := 0.0

func _ready() -> void:
	Engine.max_fps = 0; DisplayServer.screen_set_keep_on(true)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new(); sm.sky_top_color = Color(.24,.46,.78); sm.sky_horizon_color = Color(.72,.82,.90); sm.ground_horizon_color = Color(.55,.66,.55); sm.ground_bottom_color = Color(.2,.3,.15)
	sky.sky_material = sm; e.sky = sky; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.70,.80,.95); e.ambient_light_energy = .75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 1.4; we.environment = e; add_child(we)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-46, 52, 0); sun.light_color = Color(1,.95,.86); sun.light_energy = 1.35; sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 45; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 1600); g.mesh = pm; var tm := ShaderMaterial.new(); tm.shader = load("res://art/demo/turf.gdshader"); g.material_override = tm; add_child(g); g.name = "Turf"
	_rail(-14.5); _rail(13.0)
	cam = Camera3D.new(); cam.fov = 38; cam.far = 700; add_child(cam); cam.current = true
	_count(18); _ui()

func _rail(x: float) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(.92,.92,.92)
	var bar := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.08,.08,1600); bar.mesh = bm; bar.material_override = m; bar.position = Vector3(x,1.15,0); add_child(bar)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var pmesh := BoxMesh.new(); pmesh.size = Vector3(.06,1.15,.06); mm.mesh = pmesh; mm.instance_count = 640
	for i in 640: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x,.57,-800 + i * 2.5)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi)

func _count(n: int) -> void:
	drama = -1; _clear_prop()
	for h in horses: h.queue_free()
	horses.clear(); var r := RandomNumberGenerator.new(); r.seed = 7
	for i in n:
		var h: Node3D = HV.new(); add_child(h); horses.append(h)
		var c: Array = COATS[[0,2,1,4,0,3,5,0,1,2,0,4,1,0,3,2,5,0][i % 18]]
		h.set_horse_look(c[1], c[2], c[3], c[4], r.randi() % 16 if r.randf() < .55 else 0, [0,0,1,3,2,1][r.randi() % 6])
		var hue := fposmod(i * .381, 1.)
		h.set_silks(i + 1, Color(.93,.93,.93), Color.from_hsv(hue,.85,.75), Color.WHITE if i % 3 else Color(.95,.82,.1), FRAME[FRAME_OF[i]], i % 7, i % 2 == 0)
		h.position = Vector3((i % 6) * 1.55 - 4.2 + r.randf_range(-.25,.25), 0, -(i / 6) * 3.6 - (i % 6) * .55 + r.randf_range(-.6,.6) - 0.0)
		h.set_meta("stride", r.randf_range(6.3, 7.8)); h.stride_phase = r.randf(); h.lead = r.randi() % 2
		h.head_height = r.randf_range(-.7,.5); h.ears = r.randf_range(-.8,.6)
	if horses.size() == 1: horses[0].position = Vector3.ZERO

func _process(delta: float) -> void:
	dts.append(delta); if dts.size() > 240: dts = dts.slice(60)
	var d := minf(delta, .05) * slow; t += d
	var sp := 1.6 if walking else 16.8
	for i in horses.size():
		if drama == 5: _gate(horses[i], i, d); continue
		if i == 0 and drama >= 0 and bench < 0:
			_drama(horses[0], d); continue
		var h := horses[i]; h.speed = sp; h.gait = HV.Gait.WALK if walking else HV.Gait.GALLOP
		h.stride_length = stride if stride > 0 else h.get_meta("stride")
		h.jockey = act if bench < 0 else i % 3
		h.dirt = .75 if dirty else 0.; h.advance_phase(d); h.position.z += sp * d; h.refresh(d)
	if not horses.is_empty() and horses[0].position.z > 600:
		if drama < 0:
			for h in horses: h.position.z -= 1200
	_camera(); _hud(delta)

## 事故示範。減速與計時同玩法端 race_sim.gd：跌倒 14 m/s²、9 秒後離開；踉蹌掉速 14%。
func _start(k: int) -> void:
	walking = false
	if k == 5: _start_gate(); return
	if horses.size() > 1: _count(1)   # 跑分場景沒有閃避邏輯，單獨示範
	_clear_prop()
	drama = k; dt0 = 0.; view = 5; var h := horses[0]; h.reset(); h.speed = 16.8; h.gait = HV.Gait.GALLOP; h.jockey = HV.Jockey.CRUISE; h.fall_side = -h.fall_side
	if k == 4:
		h.stride_length = 7.1; prop = HV.new(); add_child(prop); prop.position = h.position + Vector3(0, 0, 42); prop.set_horse_look(COATS[4][1], COATS[4][2], COATS[4][3], 1., 0, 0)
		prop.gait = HV.Gait.DOWN; prop.speed = 0.; prop.refresh(.1); prop._jockey_root.visible = false   # 只示範馬
func _clear_prop() -> void:
	if prop: prop.queue_free(); prop = null
func _start_gate() -> void:
	_count(18); _clear_prop(); drama = 5; dt0 = 0.; view = 6; prop = Node3D.new(); add_child(prop)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(.18,.42,.30)   # 臨時閘門，正式造型和賽場一起做
	for i in 19:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.10, 2.0, 3.0); b.mesh = bm; b.material_override = m; b.position = Vector3((i - 9) * 1.45, 1.1, -.1); prop.add_child(b)
	var top := MeshInstance3D.new(); var tb := BoxMesh.new(); tb.size = Vector3(26.4, .35, .5); top.mesh = tb; top.material_override = m; top.position = Vector3(0, 2.95, -1.2); prop.add_child(top)
	for i in 18:
		var h := horses[i]; h.reset(); h.gait = HV.Gait.STAND; h.speed = 0.; h.position = Vector3((i - 8.5) * 1.45, 0, 0); h.set_meta("react", 1.2 + clampf(randfn(.2, .08), .03, .5) + (.7 if i == 12 else 0.)); h.set_meta("acc", randf_range(3.8, 5.2))
func _gate(h: Node3D, i: int, d: float) -> void:
	if i == 0: dt0 += d
	var own: float = h.get_meta("stride"); h.jockey = HV.Jockey.CRUISE; h.dirt = 0.
	if dt0 < h.get_meta("react"): h.refresh(d); return
	if h.gait == HV.Gait.STAND: h.gait = HV.Gait.START
	elif h.gait == HV.Gait.START and h.is_action_done(): h.gait = HV.Gait.GALLOP
	h.speed = minf(16.8, h.speed + h.get_meta("acc") * (1.08 - h.speed / 18.5) * d); h.position.z += h.speed * d
	h.start_distance = h.position.z; h.stride_length = HV.start_stride(h.position.z, own); h.advance_phase(d); h.refresh(d)
	if i == 17 and dt0 > 9.: drama = -1; view = 0; _clear_prop(); for q in horses: q.start_distance = -1.
func _drama(h: Node3D, d: float) -> void:
	dt0 += d; var x := dt0 - .6; var G := HV.Gait
	if x < 0 and drama != 4: h.gait = G.GALLOP
	elif drama == 0:
		if h.gait == G.GALLOP: h.speed *= .86
		h.gait = G.STUMBLE; h.speed = minf(h.speed + d * 1.2, 16.8)
		if x > 1.3: h.gait = G.GALLOP; drama = -1
	elif drama == 4:
		prop.refresh(d)
		if h.gait == G.GALLOP and h.position.z < prop.position.z:
			var q: Dictionary = HV.jump_approach(prop.position.z - h.position.z, h.stride_phase, 7.1); h.stride_length = q.stride_length
			if q.jump: h.gait = G.JUMP
		elif h.gait == G.JUMP and h.is_action_done(): h.gait = G.GALLOP
		if h.position.z > prop.position.z + 25: drama = -1; _clear_prop()
	elif drama == 3:
		h.jockey = HV.Jockey.UNSEATED
		if x > 6: h.reset(); drama = -1
	else:
		h.fall_kind = drama - 1; h.speed = maxf(0, h.speed - 14 * d)
		h.gait = G.FALL if x < 1.8 else (G.DOWN if x < 4.6 else (G.RISE if x < 8.4 else G.STAND))
		if x > 9.6: h.reset(); drama = -1; h.position.z = horses[-1].position.z
	h.advance_phase(d); h.position.z += h.speed * d; h.refresh(d)

func _camera() -> void:
	var f := Vector3(0, 1.15, 0)
	for h in horses: f.z += h.position.z / horses.size()
	var one := horses[0].position
	match view:
		0: cam.fov = 42; cam.look_at_from_position(f + Vector3(16.5, 4.2, 9.0), f + Vector3(0, -.9, .6))
		1: cam.fov = 34; cam.look_at_from_position(one + Vector3(7.2, 1.7, .6), one + Vector3(0, 1.15, .35))
		2: cam.fov = 40; cam.look_at_from_position(f + Vector3(2.5, 2.3, 15), f + Vector3(0, .8, 0))
		3: cam.fov = 45; cam.look_at_from_position(f + Vector3(5, 13, -12), f)
		5:
			var tgt := one
			if drama == 3 and horses[0].is_unseated(): tgt = horses[0].jockey_position()
			cam.fov = 40; cam.look_at_from_position(tgt + Vector3(-7.5, 3.0, 4.5), tgt + Vector3(0, .7, 0))
		6:
			var lead_z := 0.
			for h in horses: lead_z = maxf(lead_z, h.position.z)
			cam.fov = 46; cam.look_at_from_position(Vector3(-13.5, 3.4, lead_z + 11.5), Vector3(-1.5, .6, lead_z - 2.))
		4: cam.fov = 34; var a := t * .5; cam.look_at_from_position(one + Vector3(cos(a) * 6.5, 2.0, sin(a) * 6.5), one + Vector3(0, 1.2, .2))

func _hud(delta: float) -> void:
	var s := 0.; var worst := PackedFloat32Array(dts); worst.sort()
	for x in dts: s += x
	var fps := dts.size() / s; var low := 1. / worst[int(worst.size() * .95)]
	if bench >= 0:
		bench_t += delta
		if bench_t > 1.5 and bench_t - delta <= 1.5: dts.clear()
		if bench_t > 7.0:
			results.append("%2d 匹 %s：平均 %3.0f　較差 5%% %3.0f" % [horses.size(), "有影" if sun.shadow_enabled else "無影", fps, low]); _bench_step()
	info.text = "FPS %.0f（較差 5%% %.0f）　三角面 %dk　繪製 %d\n動畫+腳本 %.1f ms\n%s" % [fps, low, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, "\n".join(results)]

func _bench_step() -> void:
	bench += 1
	var plan := [[1, true], [6, true], [12, true], [18, true], [18, false]]
	if bench >= plan.size():
		bench = -1; panel.visible = true; sun.shadow_enabled = true; results.append("%s　%s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()]); return
	view = 0; bench_t = 0; _count(plan[bench][0]); sun.shadow_enabled = plan[bench][1]

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	info = Label.new(); info.position = Vector2(20, 60); info.add_theme_font_size_override("font_size", 24); info.add_theme_color_override("font_outline_color", Color.BLACK); info.add_theme_constant_override("outline_size", 8); cl.add_child(info)
	panel = VBoxContainer.new(); panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16); panel.grow_vertical = Control.GROW_DIRECTION_BEGIN; cl.add_child(panel)
	_row([["跑分（約 35 秒）", func(): results.clear(); panel.visible = false; slow = 1; walking = false; bench = -1; drama = -1; _bench_step()]])
	_row([["踉蹌", _start.bind(0)], ["前跌", _start.bind(1)], ["側跌", _start.bind(2)], ["落馬", _start.bind(3)], ["跳躍", _start.bind(4)], ["出閘", _start.bind(5)]])
	_row([["集團", func(): view = 0], ["側面", func(): view = 1], ["正面", func(): view = 2], ["空拍", func(): view = 3], ["環繞", func(): view = 4]])
	_row([["1 匹", _count.bind(1)], ["6 匹", _count.bind(6)], ["18 匹", _count.bind(18)], ["慢動作", func(): slow = 1. if slow < 1 else .15], ["左／右腳", func(): for h in horses: h.lead = 1 - h.lead]])
	_row([["各自步幅", func(): stride = 0], ["快步頻", func(): stride = 6.0], ["標準", func(): stride = 7.1], ["大跨步", func(): stride = 8.0], ["走／跑", func(): walking = not walking]])
	_row([["巡航", func(): act = 0], ["推騎", func(): act = 1], ["揮鞭", func(): act = 2], ["拉韁", func(): act = 3], ["泥土", func(): dirty = not dirty]])
	if ResourceLoader.exists("res://game/race/race_sim.gd"): _row([["回到賽場", func(): get_tree().change_scene_to_file("res://art/demo/race_preview.tscn")]])
func _row(a: Array) -> void:
	var r := HBoxContainer.new(); panel.add_child(r)
	for q in a:
		var b := Button.new(); b.text = q[0]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 76; b.add_theme_font_size_override("font_size", 25); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(q[1]); r.add_child(b)
