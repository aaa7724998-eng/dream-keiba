class_name CrowdView
extends Node3D
## 觀眾的佔位外觀：看台、欄邊圍場、應援旗。人數與情緒來自 Crowd。
## 看台剖面沿用 art/course/course_visual.gd 的 _block()；正式外觀由美術端替換。

const CHUNK := 56.0
const TINTS := ["d9d9d6", "3a3f48", "7a2f2f", "2f4a7a", "c9a24b", "4a6b4a", "8c8c92", "b85c3a", "5b4a78", "e6e0cf"]
var crowd: Crowd
var count := 0
var _mat: ShaderMaterial
var _clock := 0.0
var _rng := RandomNumberGenerator.new()

func build(c: Crowd, course: CourseVisual, colors: Dictionary) -> void:
	crowd = c
	_rng.seed = c.rec.setup.race_seed
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://game/broadcast/crowd.gdshader")
	var co: Course = course.course
	var w := co.width
	var dir := float(co.dir)
	var a := course._stand_a()
	var b := course._stand_b()
	var main_end := b + (a - b) * 0.64
	var z0 := w + 34.0
	var seat := _person(false)
	# [離終點起, 迄, 前緣距離, 剖面起點(深, 高), 剖面終點, 填滿比例係數]；下層先坐滿
	var lower := clampf(c.stand * 1.35, 0.0, 1.0)
	var upper := clampf(c.stand * 1.5 - 0.5, 0.0, 1.0)
	for q in [[b, main_end, z0, Vector2(0.9, 1.9), Vector2(20.0, 10.2), lower], [b, main_end, z0, Vector2(15.4, 15.9), Vector2(32.0, 25.6), upper], [main_end + 12.0, a, z0 + 3.0, Vector2(0.9, 1.9), Vector2(20.0, 10.2), lower * 0.8]]:
		var r0: float = q[0]
		while r0 < q[1]:
			var r1 := minf(r0 + CHUNK, q[1])
			var xf: Array[Transform3D] = []
			var rows := int((q[4].x - q[3].x) / 1.05)
			for k in rows:
				var p: Vector2 = q[3].lerp(q[4], float(k) / rows)
				var x := r0
				while x < r1:
					x += _rng.randf_range(0.8, 1.15)
					# 靠近終點、靠前排的位置較搶手
					if _rng.randf() < q[5] * lerpf(1.15, 0.8, float(k) / rows) * lerpf(1.1, 0.75, absf(x) / 400.0):
						xf.append(Transform3D(_face(dir), Vector3(-x, p.y, (q[2] + p.x) * dir)))
			_add(seat, xf, [])
			r0 = r1
	# 圍場：外欄外側 8 公尺起，越靠終點越擠
	var stand_up := _person(true)
	var spots: Array[Vector2] = []
	if c.rows > 0 or c.stand > 0.03:
		var r0 := b + 10.0
		while r0 < a - 10.0:
			var xf: Array[Transform3D] = []
			for k in maxi(c.rows, 1):
				var x := r0
				while x < minf(r0 + CHUNK, a - 10.0):
					x += _rng.randf_range(0.6, 1.0)
					var fill := (0.10 if c.rows == 0 else lerpf(0.95, 0.55, float(k) / c.rows)) * clampf(1.25 - absf(x - 20.0) / 260.0, 0.15, 1.0)
					if _rng.randf() < fill:
						var la := w + 8.0 + k * 0.85 + _rng.randf_range(-0.2, 0.2)
						xf.append(Transform3D(_face(dir).rotated(Vector3.UP, _rng.randf_range(-0.4, 0.4)), course.point(x, la)))
						spots.append(Vector2(x, la))
			_add(stand_up, xf, [])
			r0 += CHUNK
	_flags(course, colors, spots, dir)

func _face(dir: float) -> Basis:
	return Basis(Vector3.UP, PI if dir > 0.0 else 0.0)

func _flags(course: CourseVisual, colors: Dictionary, spots: Array[Vector2], dir: float) -> void:
	var total: int = [0, 4, 26, 70][crowd.grade]
	if spots.is_empty() or total == 0:
		return
	var xf: Array[Transform3D] = []
	var tint: Array[Color] = []
	for f in crowd.fans:
		for _i in int(ceil(total * f.share)):
			var p := spots[_rng.randi() % spots.size()]
			xf.append(Transform3D(_face(dir).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.2)), course.point(p.x, p.y, 1.0)))
			tint.append(colors.get(f.horse, Color.WHITE))
	_add(_flag(), xf, tint)

func _add(mesh: Mesh, xf: Array[Transform3D], tint: Array) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		var s := _rng.randf_range(0.92, 1.08)
		mm.set_instance_transform(i, xf[i].scaled_local(Vector3(s, s, s)))
		var c: Color = tint[i] if tint.size() else Color(TINTS[_rng.randi() % TINTS.size()]).darkened(_rng.randf() * 0.3)
		mm.set_instance_color(i, c.srgb_to_linear())
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf_range(0.2, 0.95), _rng.randf(), 0.0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	count += xf.size()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, kind: float, u := [0.0, 0.0, 0.0, 0.0]) -> void:
	var p := [a, b, c, d]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(kind, u[i]))
		st.add_vertex(p[i])

## standing：欄邊站著的人，有厚度和手臂；看台上的只露出上半身
func _person(standing: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0 := 0.0
	var y1 := 1.42 if standing else 0.85
	var h := 0.22
	var d := 0.13 if standing else 0.0
	_quad(st, Vector3(-h, y0, d), Vector3(h, y0, d), Vector3(h, y1, d), Vector3(-h, y1, d), 0.0)
	if standing:
		_quad(st, Vector3(-h, y0, -d), Vector3(h, y0, -d), Vector3(h, y1, -d), Vector3(-h, y1, -d), 0.0)
		_quad(st, Vector3(-h, y0, -d), Vector3(-h, y0, d), Vector3(-h, y1, d), Vector3(-h, y1, -d), 0.0)
		_quad(st, Vector3(h, y0, -d), Vector3(h, y0, d), Vector3(h, y1, d), Vector3(h, y1, -d), 0.0)
	var q := 0.11
	_quad(st, Vector3(-q, y1 + 0.02, d), Vector3(q, y1 + 0.02, d), Vector3(q, y1 + 0.27, d), Vector3(-q, y1 + 0.27, d), 1.0)
	if standing:
		_quad(st, Vector3(0, y1 + 0.02, -q), Vector3(0, y1 + 0.02, q), Vector3(0, y1 + 0.27, q), Vector3(0, y1 + 0.27, -q), 1.0)
	for x in [-1.0, 1.0]:
		_quad(st, Vector3(x * h, y1 - 0.1, d), Vector3(x * (h + 0.08), y1 - 0.1, d), Vector3(x * (h + 0.10), y1 - 0.05, d), Vector3(x * (h + 0.02), y1 - 0.05, d), 2.0, [0.0, 0.0, 1.0, 1.0])
	return st.commit()

func _flag() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, Vector3(-0.02, 0, 0), Vector3(0.02, 0, 0), Vector3(0.02, 2.6, 0), Vector3(-0.02, 2.6, 0), 4.0)
	for i in 4:
		var u := i / 4.0
		var v := (i + 1) / 4.0
		_quad(st, Vector3(u * 1.3, 1.7, 0), Vector3(v * 1.3, 1.7, 0), Vector3(v * 1.3, 2.6, 0), Vector3(u * 1.3, 2.6, 0), 3.0, [u, v, v, u])
	return st.commit()

func update(dt: float, t: float) -> void:
	_clock = fposmod(_clock + dt, 1000.0)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("energy", crowd.excitement(t))
