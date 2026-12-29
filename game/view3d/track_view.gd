class_name TrackView
extends Node3D
## 佔位賽道：地面、內外欄、終點與距離標。形狀完全來自 Course。

var course: Course

static func to_world(c: Course, rem: float, lat: float, y := 0.0) -> Vector3:
	var p: Vector2 = c.locate(rem, lat)[0]
	return Vector3(p.x, y, -p.y)

## 朝前進方向的旋轉（模型 +Z 朝前）
static func facing(c: Course, rem: float) -> Basis:
	var a: float = c.locate(rem, 0.0)[1]
	return Basis(Vector3.UP, atan2(cos(a), -sin(a)))

func build(r: RaceSetup) -> void:
	course = r.course
	var c := course
	var dirt := c.surface == Course.Surface.DIRT
	var a := Color(0.52, 0.42, 0.31) if dirt else Color(0.25, 0.39, 0.17)
	var b := Color(0.49, 0.39, 0.29) if dirt else Color(0.28, 0.43, 0.19)
	a = a.darkened(r.wetness * 0.35)
	b = b.darkened(r.wetness * 0.35)
	if r.weather == RaceSetup.Weather.SNOW:
		a = a.lerp(Color(0.85, 0.88, 0.92), 0.45)
		b = b.lerp(Color(0.85, 0.88, 0.92), 0.45)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	plane.mesh = pm
	plane.position = to_world(c, c.lap * 0.45, 0.0, -0.06)
	plane.material_override = _flat(Color(0.27, 0.37, 0.21).darkened(0.5 if c.night else 0.0))
	add_child(plane)
	_strip(a, b)
	_rail(0.0)
	_rail(c.width)
	_poles(r.distance)
	_box(to_world(c, 60.0, c.width + 22.0, 8.0), Vector3(c.home * 0.55, 16, 16), Color(0.72, 0.74, 0.78))
	_trees()

func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m

func _strip(a: Color, b: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 10.0
	var k := int(round(course.lap / step))
	for i in k:
		st.set_color(a if i % 2 else b)
		st.set_normal(Vector3.UP)
		var r0 := course.lap * i / k
		var r1 := course.lap * (i + 1) / k
		var p := [to_world(course, r0, -0.6), to_world(course, r1 - 0.001, -0.6), to_world(course, r0, course.width + 0.6), to_world(course, r1 - 0.001, course.width + 0.6)]
		var order := [0, 2, 1, 1, 2, 3] if course.dir > 0 else [0, 1, 2, 1, 3, 2]
		for q in order:
			st.add_vertex(p[q])
	var m := _flat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st.commit(), m)

func _mesh(m: Mesh, mat: Material) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	add_child(i)

func _rail(lat: float) -> void:
	var white := _flat(Color(0.95, 0.95, 0.95))
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := int(course.lap / 6.0)
	for i in k:
		var p := to_world(course, course.lap * i / k, lat, 1.0)
		var q := to_world(course, course.lap * (i + 1) / k - 0.001, lat, 1.0)
		var u := Vector3(0, 0.12, 0)
		st.set_normal(Vector3.UP)
		for v in [p, q, p + u, p + u, q, q + u]:
			st.add_vertex(v)
	_mesh(st.commit(), white)
	var post := BoxMesh.new()
	post.size = Vector3(0.07, 1.0, 0.07)
	var tr: Array[Transform3D] = []
	for i in k:
		tr.append(Transform3D(Basis.IDENTITY, to_world(course, course.lap * i / k, lat, 0.5)))
	_multi(post, tr, white)

func _multi(mesh: Mesh, tr: Array[Transform3D], mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = tr.size()
	for i in tr.size():
		mm.set_instance_transform(i, tr[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func _box(at: Vector3, size: Vector3, col: Color) -> void:
	var b := BoxMesh.new()
	b.size = size
	var i := MeshInstance3D.new()
	i.mesh = b
	i.position = at
	i.material_override = _flat(col)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)

func _poles(D: float) -> void:
	# 終點：內外各一根柱，地上白線
	for la in [-0.8, course.width + 0.8]:
		_box(to_world(course, 0.0, la, 2.5), Vector3(0.35, 5.0, 0.35), Color(0.85, 0.12, 0.12))
	_box(to_world(course, 0.0, course.width * 0.5, 0.012), Vector3(0.4, 0.01, course.width), Color.WHITE)
	var rem := 200.0
	while rem < D:
		_box(to_world(course, rem, -1.2, 1.4), Vector3(0.22, 2.8, 0.22), Color(0.95, 0.8, 0.1) if int(rem) % 400 else Color(0.9, 0.2, 0.2))
		var l := Label3D.new()
		l.text = str(int(rem / 100.0))
		l.font_size = 90
		l.pixel_size = 0.008
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = to_world(course, rem, -1.2, 3.3)
		add_child(l)
		rem += 200.0

func _trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cone := CylinderMesh.new()
	cone.top_radius = 0.3
	cone.bottom_radius = 2.6
	cone.height = 8.0
	cone.radial_segments = 7
	cone.rings = 1
	var tr: Array[Transform3D] = []
	for i in 220:
		var rem := rng.randf_range(course.home * 0.75, course.lap - 40.0)
		var s := rng.randf_range(0.7, 1.5)
		tr.append(Transform3D(Basis.from_scale(Vector3.ONE * s), to_world(course, rem, course.width + rng.randf_range(14.0, 60.0), 4.0 * s)))
	_multi(cone, tr, _flat(Color(0.10, 0.24, 0.11).darkened(0.5 if course.night else 0.0)))
