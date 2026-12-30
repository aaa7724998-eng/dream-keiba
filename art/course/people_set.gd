class_name PeopleSet
extends Node3D
## 近看的一小群人（牽馬人員、合照）：每人可指定種類、款式與衣服顏色，有描邊。
var _mats: Array[ShaderMaterial] = []
var _slot: Array = []             ## 每個人在哪個 MultiMesh 的第幾個
var _show := []
var _kind := []
const AWAY := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))

## list：[{kind, style, colour, r, g, right, left, size}]；right、left 為合照時左右手舉起的程度。mode 1 牽馬、2 合照
func build(list: Array, mode: float) -> void:
	CrowdVisual.load_meshes(); var by := {}
	for i in list.size():
		var k: int = list[i].kind
		if not by.has(k): by[k] = []
		_slot.append([k, by[k].size(), list[i].get("size", 1.0)]); by[k].append(list[i]); _show.append(AWAY); _kind.append(k)
	var multi := {}
	for k: int in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = CrowdVisual._high[k]; mm.instance_count = by[k].size(); multi[k] = mm
		for i in by[k].size(): var q: Dictionary = by[k][i]; mm.set_instance_transform(i, AWAY); mm.set_instance_color(i, q.colour); mm.set_instance_custom_data(i, Color(q.r, q.g, q.get("right", 0.0) + 2.0 * (k * 2 + q.style), q.get("left", 0.0)))
		var m := ShaderMaterial.new(); m.shader = load("res://art/course/crowd_body.gdshader"); var l := ShaderMaterial.new(); l.shader = load("res://art/course/crowd_line.gdshader"); m.next_pass = l
		for x: ShaderMaterial in [m, l]: x.set_shader_parameter("guided", mode); x.set_shader_parameter("step_len", CrowdVisual.STEP[k]); _mats.append(x)
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 5, 80)); add_child(n)
	for q in _slot: q[0] = multi[q[0]]
func put(i: int, t: Transform3D) -> void:
	_show[i] = t.scaled_local(Vector3.ONE * _slot[i][2]); _slot[i][0].set_instance_transform(_slot[i][1], _show[i])
func set_count(n: int) -> void:
	visible = n > 0
	for i in _slot.size(): if i >= n and _show[i] != AWAY: _show[i] = AWAY; _slot[i][0].set_instance_transform(_slot[i][1], AWAY)
## 牽馬時右手的世界座標
const HAND := [Vector3(-.23, 1.26, .73), Vector3(-.19, 1.16, .67), Vector3(-.24, 1.26, .72), Vector3(-.20, 1.12, .66), Vector3(-.24, 1.21, .71), Vector3(-.21, 1.11, .66), Vector3(-.21, 1.13, .75), Vector3(-.19, 1.03, .71), Vector3(-.16, .82, .47), Vector3(-.15, .76, .44), Vector3(-.24, 1.37, .80), Vector3(-.26, 1.22, .72)]
func hand(i: int) -> Vector3: return global_transform * _show[i] * HAND[_kind[i]]
func clock(t: float) -> void: for m in _mats: m.set_shader_parameter("clock", t)
## walked 為累計步行公尺，用來擺手擺腿
func walk(walked: float) -> void: for m in _mats: m.set_shader_parameter("walk", 1.0); m.set_shader_parameter("clock", fposmod(walked / 1.45 * TAU, TAU * 64.0))
