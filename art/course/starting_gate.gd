class_name StartingGate
extends Node3D
## 起跑閘門。原點在起跑線（馬鼻位置）與內欄交會處，+Z 為前進方向。閘位間隔同 race_sim.gd。
const FIRST := 1.0
const STEP := 1.15
const OPEN := 0.14                ## 開門所需秒數
var _doors: MultiMesh
var _rear: MultiMesh
var _rear_open := PackedFloat32Array()
var _n := 0
var _dir := 1.0
var _open := -1.0

func build(n: int, dir: float, mat: Material) -> void:
	_n = n; _dir = dir; var m := MeshKit.new(); var W := Color(.80,.82,.80); var G := Color(.035,.21,.15); var x := func(l: float) -> float: return -l * dir
	var l0 := FIRST - STEP * .5; var l1 := l0 + STEP * n
	for i in n + 1:
		var l := l0 + STEP * i; m.box(Vector3(x.call(l), 1.20, -1.55), Vector3(.10, .95, 2.75), G); m.box(Vector3(x.call(l), 1.78, -1.55), Vector3(.13, .16, 2.85), W)
		for z in [-.10, -3.0]: m.box(Vector3(x.call(l), 1.35, z), Vector3(.09, 2.7, .09), W)
		m.box(Vector3(x.call(l), .30, -1.55), Vector3(.06, .06, 2.8), W)
	var mid: float = x.call((l0 + l1) * .5); var wide := l1 - l0
	m.box(Vector3(mid, 2.95, -.10), Vector3(wide + .3, .56, .22), G); m.box(Vector3(mid, 3.26, -.10), Vector3(wide + .3, .08, .30), W); m.box(Vector3(mid, 2.80, -3.0), Vector3(wide + .3, .20, .18), W)
	for i in int(n / 3.0) + 1: m.box(Vector3(x.call(l0 + wide * i / int(n / 3.0)), 2.9, -1.55), Vector3(.12, .14, 2.9), W)
	for l: float in [l0 - .28, l1 + .28]:
		m.box(Vector3(x.call(l), 1.55, -1.55), Vector3(.30, 3.1, .34), W); m.box(Vector3(x.call(l), .85, -1.55), Vector3(.34, .5, 2.9), G)
		for z in [-.55, -2.55]: m.xf = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(x.call(l), .42, z)); m.disc(Vector3.ZERO, .42, .24, Color(.03,.03,.03)); m.disc(Vector3.ZERO, .20, .28, Color(.6,.6,.6))
		m.xf = Transform3D.IDENTITY
	var b := MeshInstance3D.new(); b.mesh = m.commit(); b.material_override = mat; add_child(b)
	var d := MeshKit.new(); d.box(Vector3(.27, 1.25, 0), Vector3(.50, 1.0, .06), G); d.box(Vector3(.27, 1.25, 0), Vector3(.42, .10, .075), W); d.box(Vector3(.27, .55, 0), Vector3(.50, .06, .05), W)
	_doors = MultiMesh.new(); _doors.transform_format = MultiMesh.TRANSFORM_3D; _doors.mesh = d.commit(); _doors.instance_count = n * 2
	var dn := MultiMeshInstance3D.new(); dn.multimesh = _doors; dn.material_override = mat; dn.custom_aabb = AABB(Vector3(minf(x.call(l0), x.call(l1)) - 1, 0, -4), Vector3(wide + 2, 4, 6)); add_child(dn)
	_rear = MultiMesh.new(); _rear.transform_format = MultiMesh.TRANSFORM_3D; _rear.mesh = _doors.mesh; _rear.instance_count = n * 2; _rear_open.resize(n); _rear_open.fill(-1.0)
	var rn := MultiMeshInstance3D.new(); rn.multimesh = _rear; rn.material_override = mat; rn.custom_aabb = dn.custom_aabb; add_child(rn)
	for i in n: set_rear(i, 0.0)
	# 閘號
	var q := QuadMesh.new(); q.size = Vector2(.62, .46); var nm := MultiMesh.new(); nm.transform_format = MultiMesh.TRANSFORM_3D; nm.use_custom_data = true; nm.mesh = q; nm.instance_count = n * 2
	for i in n:
		for s in 2: nm.set_instance_transform(i * 2 + s, Transform3D(Basis(Vector3.UP, PI * s), Vector3(x.call(FIRST + STEP * i), 2.95, -.10 + (.115 if s == 0 else -.115)))); nm.set_instance_custom_data(i * 2 + s, Color(i, 0, 0))
	var nn := MultiMeshInstance3D.new(); nn.multimesh = nm; var sm := ShaderMaterial.new(); sm.shader = Shader.new()
	sm.shader.code = "shader_type spatial; render_mode specular_disabled; uniform sampler2D t : filter_linear_mipmap; varying flat float n; void vertex(){ n = INSTANCE_CUSTOM.r; } void fragment(){ vec2 q = (vec2(mod(n + 0.5, 6.0) - 0.5, floor((n + 0.5) / 6.0)) + vec2(0.04, 0.12) + UV * vec2(0.92, 0.78)) / vec2(6.0, 3.0); ALBEDO = vec3(0.85) * texture(t, q).r; }"
	sm.set_shader_parameter("t", load(get_script().resource_path.get_base_dir() + "/../horse/numbers.png")); nn.material_override = sm; nn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(nn)
	set_race_time(-1.0)

## 第 i 閘的後門：0 關、1 全開（往後開）
func set_rear(i: int, open: float) -> void:
	if i >= _n or _rear_open[i] == open: return
	_rear_open[i] = open; var a := open * 1.62; var c := -(FIRST + STEP * i) * _dir
	for s in 2: _rear.set_instance_transform(i * 2 + s, Transform3D(Basis(Vector3.UP, a if s == 0 else PI - a), Vector3(c - (1.0 if s == 0 else -1.0) * STEP * .5, 0, -3.12)))
## 比賽時間（秒）；0 為開閘。倒轉重播也可直接給時間。25 秒後收起，避免馬群再次經過時擋路。
func set_race_time(t: float) -> void:
	visible = t < 25.0
	var o := clampf(t / OPEN, 0.0, 1.0); if o == _open: return
	_open = o; var a := o * 1.75
	for i in _n:
		var c := -(FIRST + STEP * i) * _dir
		for s in 2:
			var e := 1.0 if s == 0 else -1.0       # 左右兩扇，鉸鏈在隔板上，往前打開
			_doors.set_instance_transform(i * 2 + s, Transform3D(Basis(Vector3.UP, -a if s == 0 else PI + a), Vector3(c - e * STEP * .5, 0, .06)))
