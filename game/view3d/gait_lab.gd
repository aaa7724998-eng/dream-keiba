extends Node3D
## 跑姿比較：四匹不同類型的馬在跑步機上分四層，用來檢查步態。

const TYPES := [
	["大跨步・低頭・滑行", {"stride": 1.0, "head": -0.8, "knee": 0.1}],
	["標準", {"stride": 0.0, "head": 0.0, "knee": 0.5}],
	["快步頻・高抬膝", {"stride": -1.0, "head": 0.3, "knee": 1.0}],
	["暴衝・高頭・騎師拉韁", {"stride": 0.2, "head": 1.0, "knee": 0.6, "pull": true}],
]
const ROW := 2.95
var rigs: Array[HorseRig] = []
var entries: Array[RaceEntry] = []
var phase := [0.0, 0.2, 0.4, 0.6]
var speed := 16.5
var rate := 1.0
var time := 0.0
var travel := 0.0
var lead := 1.0
var fatigue := 0.0
var ground: ShaderMaterial
var m := HorseMotion.Sample.new()

func _ready() -> void:
	View3D.sky(self)
	ground = ShaderMaterial.new()
	ground.shader = Shader.new()
	ground.shader.code = "shader_type spatial; render_mode specular_disabled; uniform float o; varying vec3 w; void vertex(){w=VERTEX;} void fragment(){ float s=step(0.5,fract((w.z+o)*0.5)); ALBEDO=mix(vec3(0.05,0.12,0.03),vec3(0.07,0.15,0.04),s); if(fract((w.z+o)*0.2)<0.02) ALBEDO=vec3(0.7); }"
	var pm := BoxMesh.new()
	pm.size = Vector3(1.8, 0.06, 40)
	var layer := CanvasLayer.new()
	add_child(layer)
	for k in 4:
		var y := (1.5 - k) * ROW
		var g := MeshInstance3D.new()
		g.mesh = pm
		g.position.y = y - 0.03
		g.material_override = ground
		add_child(g)
		var e := RaceEntry.new()
		e.name = "樣本%d" % k
		for q in ["stride", "head", "knee"]:
			e.set(q, TYPES[k][1][q])
		entries.append(e)
		var r := HorseRig.new()
		add_child(r)
		r.setup(e, k + 1, 8)
		r.position.y = y
		rigs.append(r)
		var l := Label3D.new()
		l.text = "%s　步幅 %.1f m" % [TYPES[k][0], HorseMotion.nominal_stride(e)]
		l.font_size = 44
		l.outline_size = 14
		l.pixel_size = 0.005
		l.position = Vector3(1.0, y + 2.55, 0)
		l.rotation.y = PI / 2
		add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = ROW * 4.75
	add_child(cam)
	cam.look_at_from_position(Vector3(20, 0.35, 0), Vector3(0, 0.35, 0))
	var h := HBoxContainer.new()
	layer.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	h.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.offset_bottom = -20
	_button(h, "返回", func(_q): get_tree().change_scene_to_file("res://game/view3d/race_3d.tscn"))
	_button(h, "左領先腳", func(q): lead = -lead; q.text = "左領先腳" if lead > 0 else "右領先腳")
	_button(h, "體力充足", func(q): fatigue = 1.0 - fatigue; q.text = "已疲勞" if fatigue > 0 else "體力充足")
	_button(h, "奔跑", func(q): speed = {16.5: 8.0, 8.0: 1.7, 1.7: 16.5}[speed]; q.text = {16.5: "奔跑", 8.0: "慢跑", 1.7: "步行"}[speed])
	_button(h, "1 倍", func(q): rate = {1.0: 0.25, 0.25: 0.1, 0.1: 1.0}[rate]; q.text = "%s 倍" % rate)

func _button(h: Control, text: String, f: Callable) -> void:
	var q := Button.new()
	q.text = text
	q.custom_minimum_size.y = 60
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.add_theme_font_size_override("font_size", 22)
	q.pressed.connect(f.bind(q))
	h.add_child(q)

func _process(dt: float) -> void:
	step(dt * rate)

func step(dt: float) -> void:
	time += dt
	travel += speed * dt
	ground.set_shader_parameter("o", fmod(travel, 100.0))
	for k in 4:
		var e := entries[k]
		var pull: bool = TYPES[k][1].get("pull", false)
		m.speed = speed
		m.gait = HorseMotion.Gait.GALLOP if speed >= 2.6 else HorseMotion.Gait.WALK
		m.stride_length = HorseMotion.stride_at(HorseMotion.nominal_stride(e), speed, fatigue)
		phase[k] = fmod(phase[k] + speed * dt / m.stride_length, 1.0)
		m.stride_phase = phase[k]
		m.lead = lead
		m.knee_action = e.knee
		m.fatigue = fatigue
		m.head_height = e.head * 0.7 + (0.4 if pull else 0.0) + sin(m.stride_phase * TAU) * 0.25 * fatigue
		m.ears = -0.5 if pull else 0.3
		m.jockey = HorseMotion.Jockey.PULL if pull else HorseMotion.Jockey.CRUISE
		rigs[k].apply(m, time)
