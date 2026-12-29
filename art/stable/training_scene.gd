class_name TrainingScene
extends Node3D
## 訓練短片，每段 4 秒：坡道、併走、閘門、休息、過彎、長距離。完全由時間 u（秒）決定，可任意跳到任何一刻。
## 用法：setup(kind, horses) 一次（再呼叫可換段）；每個畫面 apply(u, dt)，鏡頭用 camera(u) = [Transform3D, 視角]（世界座標）。
## horses 為已 setup() 的 RaceHorse；併走用兩匹，其他用第一匹。自帶地形、燈光與 WorldEnvironment，不含相機。
## 休息會把馬具收起；離開短片後若要讓同一匹馬上場，請呼叫 finish()。

enum Kind { HILL, PAIR, GATE, REST, BEND, LONG }
const LENGTH := 4.0
const GRADE := 0.115              ## 坡道坡度
const OPEN_AT := 0.9              ## 開閘時刻
const HILL_V := 12.5
const PAIR_V := 15.5
const BEND_V := 14.5
const LONG_V := 11.5
const BEND_R := 52.0              ## 左彎，圓心在 (BEND_R, 0, 0)
const LANE := StartingGate.FIRST + StartingGate.STEP      ## 馬站的閘位（由內數第二格）
var kind := -1
var horses: Array = []
var gate: StartingGate
var _set: Node3D
var _mats := {}
var _u := -1.0
var _clock := 0.0

func setup(kind_: int, horses_: Array) -> void:
	if _set: _set.free()
	kind = kind_; horses = horses_; _u = -1.0; gate = null; _set = Node3D.new(); add_child(_set); _sky(); _ground(); _trees()
	var m := MeshKit.new()
	match kind:
		Kind.HILL: _hill_set(m)
		Kind.PAIR: _pair_set(m)
		Kind.GATE: _gate_set(m)
		Kind.REST: _rest_set(m)
		Kind.BEND: _bend_set(m)
		Kind.LONG: _long_set(m)
	_node(m.commit(), _mats.structure)
	for h in horses: h.visual.bare = kind == Kind.REST
## 還原馬具與姿勢
func finish() -> void:
	for h in horses: var v: HorseVisual = h.visual; v.bare = false; v.graze = 0.0; v.effort = 0.0; v.fatigue = 0.0; v.sweat = 0.0; v.look = 0.0; v.ears = 0.0; v.head_height = 0.0; v.start_distance = -1.0; v.jockey = HorseVisual.Jockey.CRUISE; v.fidget = HorseVisual.Fidget.NONE; v.fidget_time = -1.0; h.jockey.visible = true

func apply(u: float, dt: float) -> void:
	var cut := _u < 0.0 or u < _u or u - _u > .6; _u = u; _clock += maxf(dt, 0.0); _mats.foliage.set_shader_parameter("clock", _clock)
	for i in horses.size():
		var h: Node3D = horses[i]; if i >= (2 if kind == Kind.PAIR else 1): h.visible = false; continue
		var v: HorseVisual = h.visual; h.visible = true; v.lean = 0.0; v.smile = 0.0; v.proud = 0.0; v.sidle = 0.0; v.fidget = HorseVisual.Fidget.NONE; v.fidget_time = -1.0
		match kind:
			Kind.HILL:
				var z := _run(u, i); var t := Transform3D(Basis(Vector3.RIGHT, -atan(GRADE * _slope(z))), Vector3(0, height(0, z), z)); _put(h, t); v.effort = .92; v.fatigue = lerpf(.45, .60, u / LENGTH); v.sweat = .6; v.head_height = -.15; v.look = 0.0; v.ears = -.2; v.jockey = HorseVisual.Jockey.PUSH; h.gallop(z + 60.0, HILL_V, dt, cut)
			Kind.PAIR:
				var z := _run(u, i); _put(h, Transform3D(Basis.IDENTITY, Vector3(1.0 - i * 2.1, 0, z))); v.effort = lerpf(.55, .85, smoothstep(.5, 2.5, u)); v.fatigue = .25; v.sweat = .3; v.head_height = 0.0; v.look = (-.25 if i == 0 else .25) * _bell(u, 1.5, .9); v.ears = .1 if i else -.3 * smoothstep(1.0, 2.2, u)
				v.lead = HorseVisual.Lead.LEFT if i == 0 else HorseVisual.Lead.RIGHT; v.jockey = HorseVisual.Jockey.PUSH if i == 1 and u > 1.2 else HorseVisual.Jockey.CRUISE; h.gallop(z + 60.0 + i * 3.1, PAIR_V + _gain_v(u) * i, dt, cut)
			Kind.GATE:
				var d := gate_distance(u); _put(h, Transform3D(Basis.IDENTITY, Vector3(-LANE, 0, d - RaceHorse.NOSE))); v.effort = .75 * smoothstep(OPEN_AT, OPEN_AT + .5, u); v.fatigue = 0.0; v.sweat = 0.0; v.head_height = 0.0; v.look = 0.0; v.ears = lerpf(.8, 0.0, smoothstep(OPEN_AT, OPEN_AT + .4, u))
				v.jockey = HorseVisual.Jockey.PUSH if u > OPEN_AT + .7 else HorseVisual.Jockey.CRUISE; h.gallop(d, 16.0 * (1.0 - exp(-maxf(0.0, u - OPEN_AT) / 1.1)), dt, cut, true)
			Kind.BEND:
				var s := _run(u, i); _put(h, bend_at(s, 0.0).translated(Vector3(0, .018, 0))); v.effort = .70; v.fatigue = .2; v.sweat = .2; v.head_height = 0.0; v.look = -.22; v.ears = 0.0; v.lean = -.60; v.lead = HorseVisual.Lead.LEFT; v.jockey = HorseVisual.Jockey.CRUISE if u < 2.4 else HorseVisual.Jockey.PUSH; h.gallop(s + 60.0, BEND_V, dt, cut)
			Kind.LONG:
				var z := _run(u, i); _put(h, Transform3D(Basis.IDENTITY, Vector3(0, height(0, z), z))); v.effort = .45; v.fatigue = lerpf(.52, .72, u / LENGTH); v.sweat = .8; v.head_height = -.1; v.look = 0.0; v.ears = -.1; v.jockey = HorseVisual.Jockey.CRUISE; h.gallop(z + 60.0, LONG_V, dt, cut)
			Kind.REST:
				_put(h, Transform3D(Basis(Vector3.UP, .35), Vector3(0, height(0, 0), 0))); v.effort = 0.0; v.fatigue = 0.0; v.sweat = 0.0; v.head_height = 0.0; v.graze = 1.0 - smoothstep(1.7, 2.7, u); v.look = .55 * smoothstep(2.3, 3.2, u); v.ears = lerpf(.1, .9, smoothstep(2.2, 2.8, u)); h.stroll(HorseVisual.Gait.STAND, 0.0, 0.0, dt, cut)
	if gate: gate.set_race_time(u - OPEN_AT)
func _put(h: Node3D, t: Transform3D) -> void: h.global_transform = global_transform * t
static func _bell(x: float, c: float, w: float) -> float: return smoothstep(c - w, c, x) * (1.0 - smoothstep(c, c + w, x))
## 開閘後前進的公尺數
static func gate_distance(u: float) -> float: var t := maxf(0.0, u - OPEN_AT); return 16.0 * (t - 1.1 * (1.0 - exp(-t / 1.1)))
## 併走時外側馬從落後一個身位追到超前半個馬頸
func _gain(u: float) -> float: return lerpf(-1.9, .75, smoothstep(.4, 3.8, u))
func _gain_v(u: float) -> float: return (_gain(u + .02) - _gain(u - .02)) / .04
## 彎道上前進 s 公尺、離中心線 lat 公尺（正值往外）處，朝前進方向
static func bend_at(s: float, lat: float) -> Transform3D:
	var a := s / BEND_R; var r := BEND_R + lat; return Transform3D(Basis(Vector3.UP, a), Vector3(BEND_R - r * cos(a), 0, r * sin(a)))
func _run(u: float, i: int) -> float:
	if kind == Kind.BEND: return -30.0 + BEND_V * u
	if kind == Kind.LONG: return -24.0 + LONG_V * u
	return -20.0 + HILL_V * u if kind == Kind.HILL else -28.0 + PAIR_V * u + _gain(u) * i

func camera(u: float) -> Array:
	var p := Vector3.ZERO; var at := Vector3.ZERO; var f := 45.0; var k := smoothstep(0.0, LENGTH, u)
	match kind:
		Kind.HILL: var z := _run(u, 0); var y := height(0, z); p = Vector3(lerpf(3.4, 5.4, k), 0, z + lerpf(6.4, 3.4, k)); p.y = height(p.x, p.z) + lerpf(.62, 1.0, k); at = Vector3(0, y + 1.35, z + .3); f = 46.0
		Kind.PAIR: var z := _run(u, 0) + .4; p = Vector3(lerpf(-6.6, -5.2, k), lerpf(1.5, 1.8, k), z + lerpf(1.2, 6.2, k)); at = Vector3(-.2, 1.35, z + .3); f = 48.0
		Kind.GATE:
			var z := gate_distance(u); var g := smoothstep(0.0, 14.0, z); p = Vector3(-LANE - lerpf(2.2, 4.8, g), lerpf(1.7, 1.5, g), lerpf(6.2, 5.4, g) + z * lerpf(.35, .98, g)); at = Vector3(-LANE, lerpf(1.75, 1.35, g), z - 1.2); f = 46.0
		Kind.BEND: var s := _run(u, 0); p = bend_at(s + lerpf(8.0, 5.2, k), lerpf(-1.8, -4.4, k)).origin + Vector3(0, lerpf(1.0, 1.5, k), 0); at = bend_at(s + .4, .4).origin + Vector3(0, 1.35, 0); f = 47.0
		Kind.LONG: var z := _run(u, 0); p = Vector3(lerpf(5.0, 8.6, k), lerpf(1.3, 2.5, k), z + lerpf(3.4, 1.0, k)); at = Vector3(0, lerpf(1.35, 1.9, k), z + .4); f = 48.0
		Kind.REST: var y := height(0, 0); p = Vector3(lerpf(4.6, 3.7, k), y + lerpf(1.05, 1.35, k), lerpf(4.4, 4.9, k)); at = Vector3(.1, y + lerpf(.95, 1.35, smoothstep(.45, .85, u / LENGTH)), .45); f = 46.0
	return [global_transform * Transform3D(Basis.IDENTITY, p).looking_at(at, Vector3.UP), f]

# ---------- 場景 ----------
func _slope(z: float) -> float: return smoothstep(-34.0, -22.0, z) * (1.0 - smoothstep(58.0, 80.0, z))
func height(x: float, z: float) -> float:
	var far := smoothstep(26.0, 130.0, absf(x)) * (9.0 + 5.0 * sin(x * .021 + z * .013) + 4.0 * sin(z * .031 - x * .009))
	match kind:
		Kind.HILL: return GRADE * _ramp(z) + smoothstep(5.0, 40.0, absf(x)) * (3.0 + 2.0 * sin(z * .05 + x * .04)) + far * 1.6
		Kind.REST: return .5 * sin(x * .06) * sin(z * .05 + 1.0) * smoothstep(2.0, 12.0, Vector2(x, z).length()) + smoothstep(30.0, 160.0, -x - z * .5) * 12.0 + far * .6
	return far * .8
## _slope 的積分
func _ramp(z: float) -> float:
	var a := clampf((z + 34.0) / 12.0, 0.0, 1.0); var b := clampf((z - 58.0) / 22.0, 0.0, 1.0); return 12.0 * (a * a * a - .5 * a * a * a * a) + maxf(0.0, z + 22.0) - 22.0 * (b * b * b - .5 * b * b * b * b) - maxf(0.0, z - 80.0)
func _node(mesh: Mesh, mat: Material) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = mat; _set.add_child(n); return n
func _sky() -> void:
	var dir: String = get_script().resource_path.get_base_dir(); var tex: Texture2D = load(dir + "/../course/turf.png")
	for n in ["structure", "foliage", "sky"]: var m := ShaderMaterial.new(); m.shader = load(dir + "/../course/%s.gdshader" % n); m.set_shader_parameter("tex", tex); _mats[n] = m
	var g := ShaderMaterial.new(); g.shader = load(dir + "/training_ground.gdshader"); g.set_shader_parameter("tex", tex); _mats.ground = g
	# 坡道是清晨，併走與閘門是白天，休息是傍晚前的暖光
	var L: Array = [
		[Color(.24,.40,.68), Color(.98,.80,.60), Color(1.05,.90,.76), Color(.70,.68,.76), .45, 1.2, 1.12, Color(1,.90,.76), Color(.72,.76,.94), .82, Color(.88,.80,.72), .0042, Vector3(.62,.42,.66)],
		[Color(.13,.35,.72), Color(.64,.79,.91), Color(1,1,1), Color(.70,.77,.86), .40, 1.0, 1.40, Color(1,.95,.85), Color(.62,.74,.95), .72, Color(.68,.80,.90), .0009, Vector3(-.55,.78,.42)],
		[Color(.16,.38,.72), Color(.70,.82,.91), Color(1,1,1), Color(.70,.77,.86), .55, 1.0, 1.35, Color(1,.95,.86), Color(.64,.75,.94), .74, Color(.72,.82,.90), .0009, Vector3(-.50,.72,.60)],
		[Color(.20,.38,.68), Color(1.0,.82,.58), Color(1.08,.92,.74), Color(.74,.68,.74), .38, 1.3, 1.16, Color(1,.90,.74), Color(.72,.77,.92), .84, Color(.92,.82,.68), .0018, Vector3(.66,.46,.56)],
		[Color(.15,.36,.72), Color(.68,.81,.91), Color(1,1,1), Color(.70,.77,.86), .45, 1.0, 1.35, Color(1,.95,.86), Color(.64,.75,.94), .74, Color(.72,.82,.90), .0010, Vector3(.62,.74,.30)],
		[Color(.20,.30,.58), Color(1.05,.66,.38), Color(1.10,.74,.50), Color(.62,.50,.62), .50, 1.5, 1.14, Color(1,.84,.66), Color(.78,.72,.90), .84, Color(.92,.70,.54), .0022, Vector3(.72,.36,.50)]][kind]
	var s: ShaderMaterial = _mats.sky; var d: Vector3 = L[12].normalized(); var i := 0
	for n in ["top", "horizon", "cloud_lit", "cloud_dark", "cover", "sun_glow"]: s.set_shader_parameter(n, L[i]); i += 1
	s.set_shader_parameter("sun_dir", d); s.set_shader_parameter("sun_tint", L[7]); _mats.structure.set_shader_parameter("sky_color", L[1]); _mats.foliage.set_shader_parameter("wind", .5); HorseVisual.air = Vector3(1.0, 0, .4)
	var e := Environment.new(); e.background_mode = Environment.BG_SKY; e.sky = Sky.new(); e.sky.sky_material = s; e.sky.radiance_size = Sky.RADIANCE_SIZE_64; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = L[8]; e.ambient_light_energy = L[9]
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 1.4; e.fog_enabled = true; e.fog_sky_affect = 0.0; e.fog_sun_scatter = 0.0; e.fog_light_color = L[10]; e.fog_density = L[11]
	var w := WorldEnvironment.new(); w.environment = e; _set.add_child(w)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 34.0; sun.light_energy = L[6]; sun.light_color = L[7]; sun.transform = Transform3D.IDENTITY.looking_at(-d, Vector3.UP); _set.add_child(sun)
func _ground() -> void:
	var xs: Array[float] = [-420.0, -300.0, -220.0, -160.0, -120.0, -90.0, -66.0, -48.0, -36.0, -26.0, -18.0, -12.0, -8.0, -5.0, -2.5, 0.0, 2.5, 5.0, 8.0, 12.0, 18.0, 26.0, 36.0, 48.0, 66.0, 90.0, 120.0, 160.0, 220.0, 300.0, 420.0]; var zs: Array[float] = []
	var z := -300.0
	while z < 460.0: zs.append(z); z += 2.0 if z >= -50.0 and z < 100.0 else 10.0
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var w := xs.size()
	for a in zs: for b in xs:
		var n := Vector3(height(b - .5, a) - height(b + .5, a), 1.0, height(b, a - .5) - height(b, a + .5)); st.set_normal(n.normalized()); st.set_uv(Vector2(b, a)); st.add_vertex(Vector3(b, height(b, a), a))
	for r in zs.size() - 1: for q in w - 1: var a := r * w + q; for i in [a, a + 1, a + w, a + 1, a + w + 1, a + w]: st.add_index(i)
	var g: ShaderMaterial = _mats.ground; g.set_shader_parameter("surface", [2, 1, 1, 0, 1, 2][kind]); g.set_shader_parameter("half_w", [2.9, 7.0, 7.5, 0.0, 6.0, 2.6][kind]); g.set_shader_parameter("center", [0.0, 0.0, -3.0, 0.0, 0.0, 0.0][kind]); g.set_shader_parameter("bend", BEND_R if kind == Kind.BEND else 0.0); _node(st.commit(), g)
func _trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 31 + kind; var src := CourseVisual.new(); var kinds := [src._tree(rng, 0), src._tree(rng, 2), src._tree(rng, 1)]; src.free(); var xf := [[], [], []]
	for i in 420:
		var x := rng.randf_range(-170, 170); var z := rng.randf_range(-90, 230); var k := 0
		match kind:
			Kind.HILL: x = signf(x) * ((11.5 if x > 0.0 else 9.5) + 70.0 * pow(absf(x) / 170.0, 1.7)); k = 1 if rng.randf() < .72 else 0
			Kind.BEND:
				var out := Vector2(x - BEND_R, z).length() - BEND_R
				if out < 24.0 and out > -30.0 or i % 2: continue
			Kind.LONG:
				if absf(x) < 26.0 or i % 3: continue
			Kind.REST:
				if Vector2(x, z).length() < 46.0 or x > -20.0 and z > -10.0 or i % 2: continue
			_:
				if absf(x) < 34.0 or i % 2: continue
				k = 2 if rng.randf() < .3 else 0
		var s := rng.randf_range(.7, 1.25); xf[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(.9, 1.2), s)), Vector3(x, height(x, z) - .1, z)))
	if kind == Kind.REST: xf[0].append(Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(-15.5, height(-15.5, -9.0), -9.0)))      # 馬身後的大樹
	for k in 3:
		if xf[k].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = kinds[k]; mm.instance_count = xf[k].size()
		for i in xf[k].size(): mm.set_instance_transform(i, xf[k][i]); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = _mats.foliage; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == Kind.REST else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _set.add_child(n)
## 沿 z 的欄杆：橫桿高度 hs，柱距 step
func _rail(m: MeshKit, x: float, z0: float, z1: float, hs: Array, step: float, col: Color, r := .05) -> void:
	var z := z0
	while z < z1:
		var e := minf(z + step, z1); m.box(Vector3(x, height(x, z) + hs[0] * .5 - .1, z), Vector3(.11, hs[0] + .3, .11), col)
		for h in hs: m.tube([Vector3(x, height(x, z) + h, z), Vector3(x, height(x, e) + h, e)], r, 5, col)
		z = e
func _barn(m: MeshKit, at: Vector3, yaw: float, wall: Color, roof: Color, L := 16.0) -> void:
	m.xf = Transform3D(Basis(Vector3.UP, yaw), at); var W := Color(.80,.80,.77); m.box(Vector3(0, 1.8, 0), Vector3(L * 2, 4.2, 9), wall)
	for s: float in [-1.0, 1.0]:
		m.quad(Vector3(-L - .8, 3.6, s * 5.4), Vector3(L + .8, 3.6, s * 5.4), Vector3(L + .8, 7.0, 0), Vector3(-L - .8, 7.0, 0), roof); m.tri(Vector3(s * L, 3.8, -4.5), Vector3(s * L, 3.8, 4.5), Vector3(s * L, 6.7, 0), wall)
		for i in 8: var x := -L + (i + .5) * L * .25; m.box(Vector3(x, 1.6, s * 4.52), Vector3(1.7, 2.7, .1), W); m.box(Vector3(x, 1.0, s * 4.58), Vector3(1.4, 1.3, .1), wall * .7); m.box(Vector3(x, 2.35, s * 4.58), Vector3(1.4, 1.0, .1), Color(.03,.03,.035))
	for x in [-L * .5, L * .5]: m.box(Vector3(x, 7.4, 0), Vector3(1.5, 1.6, 1.5), W); m.box(Vector3(x, 8.4, 0), Vector3(2.0, .3, 2.0), roof)
	m.xf = Transform3D.IDENTITY

func _hill_set(m: MeshKit) -> void:
	var W := Color(.80,.81,.79)
	_rail(m, -3.5, -60, 100, [1.15, .65], 3.0, W); _rail(m, 7.6, -60, 100, [1.15, .65], 3.0, W)      # 右側留給鏡頭
	for i in 6: var z := -30.0 + i * 20.0; var y := height(-4.3, z); m.box(Vector3(-4.3, y + .9, z), Vector3(.10, 1.8, .10), W); m.box(Vector3(-4.3, y + 1.75, z), Vector3(.12, .62, .85), Color(.05,.30,.22)); m.box(Vector3(-4.235, y + 1.75, z), Vector3(.02, .40, .10 + .08 * (i % 3)), W)      # 距離牌
	# 坡頂的計時小屋
	var y := height(-9.0, 84.0); m.box(Vector3(-9, y + 1.8, 84), Vector3(4, 4, 4), Color(.62,.60,.54)); m.box(Vector3(-6.98, y + 2.4, 84), Vector3(.1, 1.3, 2.8), Color(.05,.08,.10)); m.box(Vector3(-9, y + 4.0, 84), Vector3(5, .3, 5), Color(.05,.30,.22))
func _pair_set(m: MeshKit) -> void:
	var W := Color(.84,.85,.84)
	for x in [-7.4, 7.4]: _rail(m, x, -90, 130, [1.10], 2.6, W, .06)
	for i in 5: var z := -40.0 + i * 25.0; m.tube([Vector3(8.2, 0, z), Vector3(8.2, 3.6, z)], .09, 6, W); for k in 3: m.tube([Vector3(8.2, .4 + k * 1.1, z), Vector3(8.2, .95 + k * 1.1, z)], .10, 6, Color(.62,.06,.04)); if k == 2: m.tube([Vector3(8.2, 3.5, z), Vector3(8.2, 3.9, z)], .26, 8, Color(.62,.06,.04))
	_barn(m, Vector3(29, 0, 16), PI * .5, Color(.60,.56,.46), Color(.10,.24,.20)); _barn(m, Vector3(33, 0, 58), PI * .5, Color(.60,.56,.46), Color(.10,.24,.20))
	# 教練看台
	m.box(Vector3(12, 1.9, 34), Vector3(3.2, .2, 4.4), Color(.40,.26,.14)); for x in [10.6, 13.4]: for z in [32.0, 36.0]: m.box(Vector3(x, 2.1, z), Vector3(.16, 4.4, .16), Color(.40,.26,.14))
	m.box(Vector3(12, 4.4, 34), Vector3(4, .2, 5.2), Color(.10,.24,.20)); m.box(Vector3(10.5, 2.8, 34), Vector3(.1, .12, 4.4), W)
func _gate_set(m: MeshKit) -> void:
	var W := Color(.84,.85,.84); gate = StartingGate.new(); _set.add_child(gate); gate.build(5, 1.0, _mats.structure)
	_rail(m, .6, -60, 100, [1.10], 2.6, W, .06); _rail(m, -11.0, -60, 100, [1.10], 2.6, W, .06)
	_barn(m, Vector3(26, 0, -12), PI * .5, Color(.60,.56,.46), Color(.10,.24,.20)); _barn(m, Vector3(29, 0, 30), PI * .5, Color(.60,.56,.46), Color(.10,.24,.20))
	for i in 7: var z := 6.0 + i * 9.0; m.tube([Vector3(1.6, 0, z), Vector3(1.6, .06, z)], .22, 8, Color(.9,.28,.04)); m.tube([Vector3(1.6, .06, z), Vector3(1.6, .62, z)], .11, 8, Color(.9,.28,.04)); m.tube([Vector3(1.6, .30, z), Vector3(1.6, .42, z)], .125, 8, W)
func _bend_set(m: MeshKit) -> void:
	var W := Color(.84,.85,.84); var n := 44
	for lat: float in [-6.4, 6.4]:
		for i in n:
			var a := bend_at(-70.0 + i * 3.4, lat).origin; var b := bend_at(-70.0 + (i + 1) * 3.4, lat).origin; m.tube([a + Vector3(0, 1.1, 0), b + Vector3(0, 1.1, 0)], .06, 5, W); m.tube([a, a + Vector3(0, 1.1, 0)], .05, 5, W)
	for i in 7: var t := bend_at(-48.0 + i * 15.0, 8.2); m.xf = t; m.box(Vector3(0, .9, 0), Vector3(.1, 1.8, .1), W); m.box(Vector3(0, 1.75, 0), Vector3(.12, .62, .85), Color(.05,.30,.22)); m.xf = Transform3D.IDENTITY
	_barn(m, Vector3(-34, 0, -6), PI * .5, Color(.60,.56,.46), Color(.10,.24,.20)); _barn(m, Vector3(-30, 0, 44), PI * .5 + .3, Color(.60,.56,.46), Color(.10,.24,.20))
func _long_set(m: MeshKit) -> void:
	var W := Color(.80,.80,.77); _rail(m, -3.4, -90, 140, [1.05], 3.0, W, .05)
	for i in 9: var z := -50.0 + i * 16.0; m.box(Vector3(-4.2, 1.0, z), Vector3(.12, 2.0, .12), W); m.box(Vector3(-4.2, 1.95, z), Vector3(.14, .55, .55), Color(.62,.10,.05) if i % 2 else W)
	_barn(m, Vector3(-46, height(-46, 40) - .4, 40), PI * .5 - .2, Color(.30,.075,.050), Color(.16,.17,.19))
func _rest_set(m: MeshKit) -> void:
	var W := Color(.82,.81,.76); _rail(m, -13.0, -70, 60, [1.35, .90, .45], 2.8, W, .055)
	var z := -13.0; for i in 22: var x := -13.0 + i * 2.8; var y := height(x, z); m.box(Vector3(x, y + .6, z), Vector3(.12, 1.6, .12), W); for h in [.45, .90, 1.35]: m.tube([Vector3(x, y + h, z), Vector3(x + 2.8, height(x + 2.8, z) + h, z)], .055, 5, W)
	_barn(m, Vector3(-34, height(-34, -40) - .3, -40), .6, Color(.30,.075,.050), Color(.16,.17,.19), 13.0)
	# 飲水槽與乾草捲
	var y := height(-3.6, -2.6); m.box(Vector3(-3.6, y + .35, -2.6), Vector3(1.9, .55, .75), Color(.36,.37,.38)); m.box(Vector3(-3.6, y + .60, -2.6), Vector3(1.7, .06, .55), Color(.20,.36,.44))
	for q in [[-9.0, -3.5, .4], [-10.4, -5.8, -.3], [-21.0, -26.0, .2]]: m.xf = Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], height(q[0], q[1]) + .75, q[1])); m.disc(Vector3.ZERO, .85, 1.4, Color(.33,.265,.125)); m.xf = Transform3D.IDENTITY
	# 近處的草叢與小花
	var r := RandomNumberGenerator.new(); r.seed = 8; var F := [Color(.80,.78,.70), Color(.78,.55,.06), Color(.55,.30,.62)]; var gm := MeshKit.new()
	for i in 520:
		var p := Vector3(r.randf_range(-9, 6), 0, r.randf_range(-9, 6)); p.y = height(p.x, p.z)
		for k in 5: var a := r.randf() * TAU; var e := Vector3(cos(a), 0, sin(a)); var s := Vector3(-e.z, 0, e.x) * .012; var h := r.randf_range(.10, .24); gm.tri(p + e * .02 - s, p + e * .02 + s, p + e * .09 + Vector3(0, h, 0), Color(.12,.20,.045, .1) * r.randf_range(.8, 1.3))
		if i % 3 == 0 and Vector2(p.x - 3.7, p.z - 4.6).length() > 3.2: gm.box(p + Vector3(0, .20, 0), Vector3(.045, .03, .045), F[r.randi() % 3]); gm.box(p + Vector3(0, .1, 0), Vector3(.008, .2, .008), Color(.12,.20,.045))
	_node(gm.commit(), _mats.structure)
