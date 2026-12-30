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
## 合照模式下改變舉手程度 0 到 1（拍賣會出價）
func pose(i: int, right: float, left := 0.0) -> void:
	var c: Color = _slot[i][0].get_instance_custom_data(_slot[i][1]); var look := floorf(c.b * .5 + .02); _slot[i][0].set_instance_custom_data(_slot[i][1], Color(c.r, c.g, 2.0 * look + clampf(right, 0.0, 1.0), clampf(left, 0.0, 1.0)))
func set_count(n: int) -> void:
	visible = n > 0
	for i in _slot.size(): if i >= n and _show[i] != AWAY: _show[i] = AWAY; _slot[i][0].set_instance_transform(_slot[i][1], AWAY)
## 牽馬時右手的世界座標
const HAND := [Vector3(-.23, 1.26, .73), Vector3(-.19, 1.16, .67), Vector3(-.24, 1.26, .72), Vector3(-.20, 1.12, .66), Vector3(-.24, 1.21, .71), Vector3(-.21, 1.11, .66), Vector3(-.21, 1.13, .75), Vector3(-.19, 1.03, .71), Vector3(-.16, .82, .47), Vector3(-.15, .76, .44), Vector3(-.24, 1.37, .80), Vector3(-.26, 1.22, .72)]
func hand(i: int) -> Vector3: return global_transform * _show[i] * HAND[_kind[i]]
## 合照模式下右手的位置與手臂方向（世界座標），數字與 crowd_parts.gdshaderinc 相同
const ARM := [Vector3(.1827,1.3079,.9208), Vector3(.1447,1.2020,.8438), Vector3(.1856,1.3046,.9197), Vector3(.1476,1.1636,.8143), Vector3(.1894,1.2498,.8760), Vector3(.1590,1.1517,.8046), Vector3(.1647,1.1764,.8204), Vector3(.1447,1.0667,.7396), Vector3(.1163,.8520,.6023), Vector3(.1039,.7855,.5521), Vector3(.1856,1.4232,1.0093), Vector3(.2112,1.2698,.8871)]
var _time := 0.0
func palm(i: int) -> Transform3D:
	var c: Color = _slot[i][0].get_instance_custom_data(_slot[i][1]); var r := c.b - 2.0 * floorf(c.b * .5 + .02); var w := sin(_time * 3.0 + c.r * 30.0); var a: Vector3 = ARM[_kind[i]]
	var up := Basis(Vector3.BACK, lerpf(.08, -.18, r)) * Basis(Vector3.RIGHT, lerpf(.05, -2.70 - .10 * w, r)); var low := up * Basis(Vector3.RIGHT, lerpf(-.25, -.35 + .25 * w, r)); var elbow := Vector3(a.x, a.y, 0) + up * Vector3(0, a.z - a.y, 0)
	return global_transform * _show[i] * Transform3D(low, elbow + low * Vector3(0, (a.z - a.y) * .92, 0))
func clock(t: float) -> void:
	_time = t
	for m in _mats: m.set_shader_parameter("clock", t)
## walked 為累計步行公尺，用來擺手擺腿
func walk(walked: float, swing := 1.0) -> void: for m in _mats: m.set_shader_parameter("walk", swing); m.set_shader_parameter("clock", fposmod(walked / 1.45 * TAU, TAU * 64.0))
