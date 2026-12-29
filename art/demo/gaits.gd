extends Node3D
## 跑姿比較：同一速度、同一步幅、同一相位，只改抬膝、出力、疲勞。
const STYLES := [["貼地步法", 0.0, .3, .2, .1], ["高抬膝", 1.0, .3, .2, -.1], ["巡航", .5, .3, .1, 0.0], ["全力衝刺", .5, .95, .3, -.4], ["力竭", .3, .75, 1.0, -.1]]
const PACES := [["步行", 1, 1.6], ["快步", 2, 4.2], ["慢跑", 3, 7.6], ["奔跑", 4, 16.5]]      ## 名稱、步態、速度
const MOODS := [["平常", 1, 1.6, 0.0, 0.0, 0], ["昂首", 1, 1.6, 1.0, 0.0, 0], ["側步、流汗", 1, 1.6, 0.0, 1.0, 0], ["甩頭", 1, 1.6, 0.0, 0.0, 1], ["噴氣", 0, 0.0, 0.0, 0.0, 2]]      ## 再加昂首、側步、小動作
static var moods := false
static var paces := false
var clock := 0.0
var ROWS: Array = MOODS if moods else (PACES if paces else STYLES)
var moved: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
const GAP := 2.75
var horses: Array[HorseVisual] = []
var mats: Array[ShaderMaterial] = []
var cam: Camera3D
var phase := 0.0
var travel := 0.0
var rate := 1.0
var angle := 0

func _ready() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.56, .68, .80); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.72, .80, .95); e.ambient_light_energy = .8; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 1.4; we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 62, 0); sun.light_energy = 1.35; add_child(sun)
	for i in ROWS.size():
		var y := (ROWS.size() - 1 - i) * GAP; var h := HorseVisual.new(); add_child(h); h.position.y = y; horses.append(h); h.set_horse_look(Color(.42,.20,.09), Color(.035,.026,.022), Color(.035,.027,.024), 1.0, 5, 1); h.set_silks(i + 1, Color(.93,.93,.93), Color.from_hsv(i * .19, .8, .75), Color.WHITE, Color.from_hsv(i * .19, .8, .8), i)
		if paces or moods:
			h.gait = ROWS[i][1]; h.speed = ROWS[i][2]; h.effort = .3
			if moods: h.proud = ROWS[i][3]; h.sidle = ROWS[i][4]; h.sweat = ROWS[i][4] * .85; h.head_height = .3 * ROWS[i][4]; h.ears = .6 * ROWS[i][3]
			h.reset(); h.refresh(.5)
		else: h.gait = HorseVisual.Gait.GALLOP; h.speed = 16.5; h.knee_action = ROWS[i][1]; h.effort = ROWS[i][2]; h.fatigue = ROWS[i][3]; h.head_height = ROWS[i][4]; h.jockey = HorseVisual.Jockey.PUSH if i >= 3 else HorseVisual.Jockey.CRUISE; h.reset(); h.refresh(.5)
		var g := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(2.4, .06, 9.0); g.mesh = b; g.position.y = y - .03; add_child(g)
		var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial; uniform float o; varying float z; void vertex(){ z = VERTEX.z; } void fragment(){ ALBEDO = mix(vec3(.10,.20,.05), vec3(.16,.28,.07), step(.5, fract((z + o) * .5))); ROUGHNESS = 1.0; }"; g.material_override = m; mats.append(m)
		var l := Label3D.new(); l.text = ROWS[i][0]; l.font_size = 48; l.outline_size = 14; l.pixel_size = .0055; l.position = Vector3(1.3, y + 2.22, -1.25); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; add_child(l)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_HEIGHT; add_child(cam); _view()
	var cl := CanvasLayer.new(); add_child(cl); var r := HBoxContainer.new(); cl.add_child(r); r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16); r.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for q in [["1 倍", func(b): rate = {1.0: .25, .25: .08, .08: 1.0}[rate]; b.text = "%s 倍" % rate], ["側面", func(b): angle = (angle + 1) % 3; b.text = ["側面", "斜前", "正面"][angle]; _view()], ["左領先腳", func(b): for h in horses: h.lead = 1 - h.lead as HorseVisual.Lead; b.text = ["左領先腳", "右領先腳"][horses[0].lead]], ["看步態" if not paces and not moods else ("看神態" if paces else "看跑姿"), func(_b): var was := [paces, moods]; paces = not was[0] and not was[1]; moods = was[0]; get_tree().reload_current_scene()], ["回到賽場", func(_b): get_tree().change_scene_to_file("res://art/demo/race_preview.tscn")]]:
		var b := Button.new(); b.text = q[0]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 84; b.add_theme_font_size_override("font_size", 26); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(q[1].bind(b)); r.add_child(b)
func _view() -> void:
	var c := Vector3(0, (ROWS.size() - 1) * GAP * .5 + .6, .1); cam.size = ROWS.size() * GAP + 2.0
	cam.look_at_from_position(c + [Vector3(20, 1.5, 0), Vector3(14, 3, 14), Vector3(2, 3, 20)][angle], c)
func _process(dt: float) -> void: step(minf(dt, .05) * rate)
func step(d: float) -> void:
	clock += d
	if paces or moods:
		if moods:
			for i in horses.size(): var x := fposmod(clock, 2.6); horses[i].fidget = ROWS[i][5]; horses[i].fidget_time = x
		for i in horses.size(): var h := horses[i]; moved[i] += h.speed * d; h.stride_length = 7.1; h.stride_phase = fposmod(moved[i] / HorseVisual.stride_of(h.gait, 7.1), 1.0); h.refresh(d); mats[i].set_shader_parameter("o", fposmod(moved[i], 100.0))
		return
	travel += 16.5 * d; phase = fposmod(phase + 16.5 * d / 7.1, 1.0)
	for i in horses.size(): horses[i].stride_length = 7.1; horses[i].stride_phase = phase; horses[i].refresh(d); mats[i].set_shader_parameter("o", fposmod(travel, 100.0))
