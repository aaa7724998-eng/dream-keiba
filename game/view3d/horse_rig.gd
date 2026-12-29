class_name HorseRig
extends Node3D
## 佔位馬匹加騎師。只吃 HorseMotion.Sample，不知道比賽規則。

const U := GaitLibrary.SCALE
const COATS := [["鹿毛", Color(.33, .15, .065), Color(.035, .03, .03)], ["黑鹿毛", Color(.15, .075, .045), Color(.03, .025, .025)],
	["栗毛", Color(.50, .22, .08), Color(.50, .24, .10)], ["青鹿毛", Color(.075, .055, .05), Color(.025, .022, .022)],
	["蘆毛", Color(.60, .60, .60), Color(.40, .40, .42)], ["白毛", Color(.90, .88, .85), Color(.88, .86, .82)]]
const CAPS := [Color.WHITE, Color("222222"), Color("d8232a"), Color("1f56b5"), Color("f6d21c"), Color("1e9148"), Color("f07f1b"), Color("f48fb1")]
const LOOK_BONES := ["Neck1", "Neck2", "Neck3", "Head", "Ear1.L", "Ear1.R", "Tail1", "Tail3"]

static var _rein: BoxMesh
static var lib: GaitLibrary
static var _mesh: ArrayMesh
static var _skin: Skin
static var _axis_x := {}
static var _axis_y := {}

var sk: Skeleton3D
var body: MeshInstance3D
var jockey: MeshInstance3D
var mat: ShaderMaterial
var tables: Array[GaitLibrary.Table] = []   ## 左、右領先腳
var saddle_rest := Transform3D.IDENTITY
var _p := PackedVector3Array()
var _r: Array[Quaternion] = []
var _shape := PackedFloat32Array([0, 0, 0, 0, 0])
var near := true          ## 近景才更新韁繩
var reins: Array[MeshInstance3D] = []
var _off_at := Transform3D.IDENTITY   ## 落馬時騎師的世界位置
var _has_off := false

func setup(e: RaceEntry, num: int, field := 18) -> void:
	var src: Node = load("res://game/placeholder/horse.gltf").instantiate()
	var s0: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	if lib == null:
		lib = GaitLibrary.new(s0, src.find_children("*", "AnimationPlayer", true, false)[0])
		var m: MeshInstance3D = s0.find_children("*", "MeshInstance3D", true, false)[0]
		_skin = m.skin
		_mesh = _merge(m.mesh)
		for b in LOOK_BONES:
			var k: int = lib.idx[b]
			var pb := lib.grest[lib.parent[k]].basis.inverse()
			_axis_x[k] = (pb * Vector3.RIGHT).normalized()
			_axis_y[k] = (pb * Vector3.UP).normalized()
	sk = Skeleton3D.new()
	for b in s0.get_bone_count():
		sk.add_bone(s0.get_bone_name(b))
	for b in s0.get_bone_count():
		sk.set_bone_parent(b, s0.get_bone_parent(b))
		sk.set_bone_rest(b, s0.get_bone_rest(b))
	src.free()
	sk.scale = Vector3.ONE * U
	add_child(sk)
	mat = _material(e, num, field)
	body = MeshInstance3D.new()
	body.mesh = _mesh
	body.skin = _skin
	body.material_override = mat
	sk.add_child(body)
	body.skeleton = NodePath("..")
	jockey = MeshInstance3D.new()
	jockey.mesh = JockeyMesh.get_mesh()
	jockey.material_override = mat
	jockey.top_level = false
	add_child(jockey)
	for _s in 2:
		var q := MeshInstance3D.new()
		if _rein == null:
			_rein = BoxMesh.new()
			_rein.size = Vector3(0.014, 0.022, 1.0)
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color(0.12, 0.08, 0.05)
			_rein.material = rm
		q.mesh = _rein
		add_child(q)
		reins.append(q)
	var nom := HorseMotion.nominal_stride(e)
	tables = [lib.gallop(snappedf(nom, 0.1), snappedf(e.knee, 0.1), 1), lib.gallop(snappedf(nom, 0.1), snappedf(e.knee, 0.1), -1)]
	saddle_rest = lib.grest[lib.idx["Torso"]].affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0, 1.50, 0.16) / U)
	_p.resize(lib.n)
	_r.resize(lib.n)

func _material(e: RaceEntry, num: int, field: int) -> ShaderMaterial:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([e.name, e.speed, "look"])
	var ct: Array = COATS[[0, 0, 0, 0, 1, 1, 2, 2, 3, 4][rng.randi() % 10]] if rng.randf() > 0.01 else COATS[5]
	var c: Color = ct[1]
	var h: Color = ct[2]
	var a := Color.from_hsv(rng.randf(), .85, .8)
	var b := Color.from_hsv(rng.randf(), .75 if rng.randf() < .6 else 0.0, .92)
	var cap: Color = CAPS[clampi((num - 1) * 8 / maxi(field, 8), 0, 7)]
	var pal := PackedVector3Array()
	for x: Color in [c, c.darkened(.22), c.lightened(.06), Color(.05, .04, .035), h, c.lerp(Color(.05, .04, .04), .65), Color(.02, .015, .01), Color(.01, .01, .01), Color.BLACK, Color.BLACK,
		a.srgb_to_linear(), a.srgb_to_linear(), cap.srgb_to_linear(), Color(.85, .85, .85), Color(.72, .45, .32), Color(.025, .02, .02), Color.WHITE, Color(.03, .02, .015), Color(.05, .05, .06), Color.BLACK]:
		pal.append(Vector3(x.r, x.g, x.b))
	var m := ShaderMaterial.new()
	m.shader = load("res://game/view3d/horse.gdshader")
	m.set_shader_parameter("pal", pal)
	var b2 := b.srgb_to_linear()
	m.set_shader_parameter("silk2", Vector3(b2.r, b2.g, b2.b))
	m.set_shader_parameter("silkp", rng.randi() % 5)
	m.set_shader_parameter("num", num)
	m.set_shader_parameter("sock", rng.randi() % 16)
	m.set_shader_parameter("face", rng.randi() % 2)
	m.set_shader_parameter("nums", load("res://game/placeholder/numbers.png"))
	return m

## 把 8 個表面併成一個以減少繪製次數，並加上號碼布
static func _merge(src: Mesh) -> ArrayMesh:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var T := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var cloth := []
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base := V.size()
		for q in v.size():
			var p := v[q] * U
			var leg := 0
			if p.y < 0.75 and absf(p.x) > 0.05 and p.z < 1.1:
				leg = (1 if p.x > 0 else 2) + (2 if p.z > 0.1 else 0)
			var blaze := 1.0 if p.z > 1.2 and absf(p.x) < 0.045 and p.y > 1.60 else 0.0
			C.append(Color(s / 255.0, leg / 255.0, clampf(p.y * 0.5, 0, 1), blaze))
			T.append(Vector2.ZERO)
		V.append_array(v)
		N.append_array(a[Mesh.ARRAY_NORMAL])
		B.append_array(a[Mesh.ARRAY_BONES])
		W.append_array(a[Mesh.ARRAY_WEIGHTS])
		var ind: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for q in ind:
			I.append(base + q)
		if s <= 2:
			for q in range(0, ind.size(), 3):
				cloth.append([base + ind[q], base + ind[q + 1], base + ind[q + 2]])
	const Z0 := -0.10
	const Z1 := 0.50
	const Y0 := 1.02
	const Y1 := 1.50
	for tri: Array in cloth:
		var p := [V[tri[0]] * U, V[tri[1]] * U, V[tri[2]] * U]
		var hi := Vector3(-9, -9, -9)
		var lo := Vector3(9, 9, 9)
		for x: Vector3 in p:
			hi = hi.max(x)
			lo = lo.min(x)
		if hi.z <= Z0 or lo.z >= Z1 or hi.y <= Y0 or lo.y < 0.8 or maxf(absf(hi.x), absf(lo.x)) < 0.02:
			continue
		var side: float = signf(p[0].x + p[1].x + p[2].x)
		for k in 3:
			var o: int = tri[k]
			I.append(V.size())
			V.append(V[o] + N[o] * 0.014 / U)
			N.append(N[o])
			var u: float = (p[k].z - Z0) / (Z1 - Z0)
			T.append(Vector2(1.0 - u if side > 0 else u, 1.0 - (p[k].y - Y0) / (Y1 - Y0)))
			C.append(Color(16 / 255.0, 0, clampf(p[k].y * 0.5, 0, 1), 0))
			for w in 4:
				B.append(B[o * 4 + w])
				W.append(W[o * 4 + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_TEX_UV] = T
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-1.5, -.5, -2.6) / U, Vector3(3, 3.5, 5) / U)
	return m

func _load(t: GaitLibrary.Table, phase: float) -> void:
	var x := (fposmod(phase, 1.0) * t.keys) if t.loop else clampf(phase, 0.0, 1.0) * (t.keys - 1)
	var a := mini(int(x), t.keys - 1)
	var b := (a + 1) % t.keys if t.loop else mini(a + 1, t.keys - 1)
	var f := x - a
	var n := lib.n
	a *= n
	b *= n
	for k in n:
		_p[k] = t.pos[a + k].lerp(t.pos[b + k], f)
		_r[k] = t.rot[a + k].slerp(t.rot[b + k], f)

func _mix(t: GaitLibrary.Table, phase: float, w: float) -> void:
	if w <= 0.001:
		return
	var p := _p.duplicate()
	var r := _r.duplicate()
	_load(t, phase)
	for k in lib.n:
		_p[k] = p[k].lerp(_p[k], w)
		_r[k] = r[k].slerp(_r[k], w)

func _add(bone: String, pitch: float, yaw := 0.0) -> void:
	var k: int = lib.idx[bone]
	if yaw != 0.0:
		_r[k] = Quaternion(_axis_y[k], yaw) * _r[k]
	_r[k] = Quaternion(_axis_x[k], pitch) * _r[k]

## 套用動作。time 只用於站立與倒地後的時間動作。
func apply(m: HorseMotion.Sample, time: float) -> void:
	var lw := (m.lead + 1.0) * 0.5
	var pitch := 0.0
	var sink := 0.0
	match m.gait:
		HorseMotion.Gait.STAND:
			_load(lib.idle, time / lib.idle.length)
			_mix(lib.walk, m.stride_phase, smoothstep(0.0, 0.25, m.speed))
		HorseMotion.Gait.WALK:
			_load(lib.walk, m.stride_phase)
			_mix(lib.canter_l, m.stride_phase, smoothstep(1.8, 2.6, m.speed))
		HorseMotion.Gait.FALL:
			_load(tables[0], m.stride_phase)
			var gt := m.gait_time
			if gt < 9.0:
				_mix(lib.fall, gt / 1.1, smoothstep(0.0, 0.18, gt))
			elif gt < 10.8:
				_load(lib.fall, 1.0 - (gt - 9.0) / 1.8)
			else:
				_load(lib.walk, time / 1.2)
		_:
			var g := smoothstep(5.0, 13.0, m.speed)
			var main := tables[0] if lw >= 0.5 else tables[1]
			var other := tables[1] if lw >= 0.5 else tables[0]
			_load(main, m.stride_phase)
			_mix(lib.canter_l if lw >= 0.5 else lib.canter_r, m.stride_phase, 1.0 - g)
			_mix(other, m.stride_phase, minf(lw, 1.0 - lw))
			if m.gait == HorseMotion.Gait.JUMP:
				var j := minf(1.0, m.gait_time / 1.25)
				_mix(lib.jump, lerpf(0.15, 0.75, j), smoothstep(0.0, 0.15, j) * smoothstep(1.0, 0.8, j))
				sink = 0.45 * sin(PI * j)
			elif m.gait == HorseMotion.Gait.STUMBLE:
				var j := m.gait_time / 1.3
				pitch = 0.30 * sin(PI * pow(j, 0.6)) * (1.0 - j * 0.5)
				sink = -0.22 * sin(PI * pow(j, 0.6))
	var alive := m.gait != HorseMotion.Gait.FALL
	if alive:
		# 頸：正值抬高
		var h := m.head_height * 0.20
		if m.gait == HorseMotion.Gait.STUMBLE:
			h -= pitch * 0.9
		_add("Neck1", -h, m.head_turn * 0.10)
		_add("Neck2", -h, m.head_turn * 0.12)
		_add("Neck3", -h * 0.6, m.head_turn * 0.12)
		_add("Head", h * 1.5, m.head_turn * 0.15)
		var tail := smoothstep(4.0, 16.0, m.speed)
		_add("Tail1", 0.25 * tail + sin(m.stride_phase * TAU) * 0.08 * tail)
		_add("Tail3", 0.20 * tail)
		var ear := -m.ears * 0.55 + 0.1
		_add("Ear1.L", ear)
		_add("Ear1.R", ear)
	for k in lib.n:
		sk.set_bone_pose_position(k, _p[k])
		sk.set_bone_pose_rotation(k, _r[k])
	# 疲勞時左右晃
	var sway := sin(m.stride_phase * TAU) * 0.035 * smoothstep(0.88, 1.0, m.fatigue) * smoothstep(8.0, 14.0, m.speed)
	sk.transform = Transform3D(Basis(Vector3.BACK, -m.lean * 0.30 + sway) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3.ONE * U), Vector3(0, sink, 0))
	mat.set_shader_parameter("dirt", m.dirt)
	_ride(m)

func _ride(m: HorseMotion.Sample) -> void:
	var g := Transform3D.IDENTITY
	for b: int in [0, 1, 2]:
		g = g * Transform3D(Basis(_r[b]), _p[b])
	var x := sk.transform * g * saddle_rest
	x.basis = x.basis.orthonormalized()
	var target := PackedFloat32Array([0, 0, 0, 0, 0])
	var beat := 0.5 + 0.5 * sin((m.stride_phase - 0.1) * TAU)
	match m.jockey:
		HorseMotion.Jockey.PUSH: target[0] = 0.35 + 0.65 * beat
		HorseMotion.Jockey.WHIP:
			target[0] = 0.5 * beat
			target[3] = 1.0 - beat
		HorseMotion.Jockey.PULL: target[1] = 0.8
		HorseMotion.Jockey.CELEBRATE: target[2] = 1.0
		HorseMotion.Jockey.OFF: target[4] = 1.0
	for k in 5:
		_shape[k] = lerpf(_shape[k], target[k], 0.25)
		jockey.set_blend_shape_value(k, _shape[k])
	if m.jockey == HorseMotion.Jockey.OFF:
		for q in reins:
			q.visible = false
		if not _has_off:
			_has_off = true
			_off_at = global_transform * x
		# 往前外側拋出，落地後滾動停下
		var t := m.jockey_time
		var fly := minf(t, 0.75)
		var roll := minf(t, 2.0)
		var fwd := _off_at.basis.z * (fly * 9.0 + (1.0 - exp(-(maxf(0.0, roll - 0.75)) * 2.5)) * 2.2)
		var pos := _off_at.origin + fwd + _off_at.basis.x * roll * 0.8
		pos.y = maxf(0.16, _off_at.origin.y + 1.6 * fly - 4.9 * fly * fly)
		jockey.global_transform = Transform3D(_off_at.basis * Basis(Vector3.RIGHT, roll * roll * 1.9), pos)
		return
	_has_off = false
	# 騎師用腿吸收起伏，只跟隨一部分俯仰
	x.basis = Basis(Quaternion(sk.transform.basis.orthonormalized()).slerp(Quaternion(x.basis), 0.35))
	jockey.transform = x
	# 韁繩：手到嘴角，只在近景更新
	for q in reins:
		q.visible = near
	if near:
		var hb: int = lib.idx["Head"]
		var head := sk.transform * sk.get_bone_global_pose(hb) * lib.grest[hb].affine_inverse()
		var cr: Array = JockeyMesh.POSES["cruise"]
		for s in 2:
			var hand: Vector3 = cr[3 + s]
			for k in 4:
				hand += ((JockeyMesh.POSES[JockeyMesh.SHAPES[k]][3 + s] as Vector3) - (cr[3 + s] as Vector3)) * _shape[k]
			var a := x * hand
			var b := head * (Vector3(0.075 if s == 0 else -0.075, 1.76, 1.50) / U)
			var d := b - a
			reins[s].transform = Transform3D(Basis.looking_at(d, Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length())), (a + b) * 0.5)
