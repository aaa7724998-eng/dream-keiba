class_name StableScene
extends Node3D
## 馬房。馬站在原點、面向 +Z；自帶燈光與 WorldEnvironment，不含相機。
## 建議相機：位置 (6.6, 1.9, 4.2)，看向 (0, -0.55, 0.2)，視角 42 度（直向，下半部留給介面）。馬請設 visual.bare = true。
## 用法：build() 一次；set_hour(h) 可換時段（預設下午），浮塵與光線會自行更新。

const WOOD := Color(.30, .165, .080)
const DARK := Color(.150, .078, .040)
const PAINT := Color(.62, .60, .54)       ## 門與窗框的白漆
const STRAW := Color(.41, .315, .155)
const IRON := Color(.105, .110, .120)
var sun: DirectionalLight3D
var lamp: OmniLight3D
var env: Environment
var hour := 14.0
var _mat: ShaderMaterial
var _shaft: ShaderMaterial
var _clock := 0.0

func build() -> void:
	var dir: String = get_script().resource_path.get_base_dir()
	_mat = ShaderMaterial.new(); _mat.shader = load(dir + "/stable.gdshader"); _shaft = ShaderMaterial.new(); _shaft.shader = load(dir + "/shaft.gdshader")
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(.055, .035, .024); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 1.4
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 16.0; sun.shadow_blur = 1.6; sun.rotation_degrees = Vector3(-56, 14, 0); add_child(sun)
	# 卡通著色的馬只吃一盞主光，才不會過曝；提燈只照場景（第 2 層）；方向光不理會遮罩，所以不另加補光
	lamp = OmniLight3D.new(); lamp.light_cull_mask = 2; lamp.position = Vector3(-.75, 2.35, -1.75); lamp.omni_range = 6.5; lamp.omni_attenuation = 1.1; lamp.light_color = Color(1, .72, .40); add_child(lamp)
	for part: Array in [[_floor, _wall, _stall, _props], [_roof]]:
		var m := MeshKit.new()
		for f: Callable in part: f.call(m)
		var n := MeshInstance3D.new(); n.mesh = m.commit(); n.material_override = _mat; n.layers = 3; add_child(n)
		if part.size() == 1: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # 屋樑的影子會切過馬身
	_light_shafts(); set_hour(hour)

## 0 到 24；夜間由提燈照明，黃昏的光偏橙
func set_hour(h: float) -> void:
	hour = h; var night := smoothstep(17.8, 19.0, h) + 1.0 - smoothstep(4.8, 6.0, h); var dusk := smoothstep(15.5, 17.4, h) * (1.0 - night) + (1.0 - smoothstep(6.4, 8.0, h)) * (1.0 - night)
	var day := Color(1, .94, .84).lerp(Color(1, .66, .36), dusk); sun.light_color = day.lerp(Color(1.0, .80, .62), night); sun.light_energy = lerpf(1.35, .20, night)
	env.ambient_light_color = Color(.86, .76, .68).lerp(Color(.34, .36, .58), night); env.ambient_light_energy = lerpf(1.05, .85, night)
	lamp.light_energy = lerpf(.55, 2.6, night)
	_mat.set_shader_parameter("night", night); _mat.set_shader_parameter("dusk", dusk); _mat.set_shader_parameter("day_color", day.lerp(Color(.62, .72, 1.0), night)); _shaft.set_shader_parameter("color", day.lerp(Color(.45, .58, 1.0), night)); _shaft.set_shader_parameter("power", lerpf(1.0, .30, night))
func _process(dt: float) -> void:
	_clock = fposmod(_clock + dt, 600.0); _mat.set_shader_parameter("clock", _clock); _shaft.set_shader_parameter("clock", _clock)

# ---------- 零件 ----------
## 帶公尺座標的木料。grain 0 木紋沿 y、1 沿最長的水平軸
func _beam(m: MeshKit, at: Vector3, size: Vector3, col: Color, kind := 1) -> void:
	var h := size * .5
	for ax in 3:
		for s: float in [-1.0, 1.0]:
			var a: int = [2, 0, 0][ax]; var b: int = [1, 2, 1][ax]; var u := Vector3.ZERO; var v := Vector3.ZERO; var w := Vector3.ZERO; u[a] = h[a]; v[b] = h[b]; w[ax] = h[ax] * s; var o := at + w; var P := [o - u - v, o + u - v, o + u + v, o - u + v]; var uv := []
			for p: Vector3 in P: uv.append(Vector2(p[a], p[b]) + Vector2(.013, .02))
			if (P[2] - P[0]).cross(P[1] - P[0]).dot(w) < 0.0: P.reverse(); uv.reverse()
			m.quad(P[0], P[1], P[2], P[3], col, kind, uv)
func _bar(m: MeshKit, a: Vector3, b: Vector3, r: float, col: Color, sides := 6) -> void: m.tube([a, b], r, sides, col)

const WX := -2.6                  ## 馬身後的牆
func _floor(m: MeshKit) -> void:
	var g := func(x0: float, x1: float, z0: float, z1: float, y: float, c: Color, k: int) -> void: m.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), c, k, [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])
	g.call(-6.0, 1.9, -8.0, 6.0, 0.0, STRAW, 3); g.call(1.9, 11.0, -8.0, 9.0, -.03, Color(.215, .150, .115), 4)
	_beam(m, Vector3(1.9, .02, -1.0), Vector3(.16, .12, 14.0), DARK, 2)
func _wall(m: MeshKit) -> void:
	# 窗在馬背上方偏後：四面木板圍出開口
	var y0 := 1.28; var y1 := 2.42; var z0 := -.95; var z1 := .95
	for q in [[-1.45, z0, 0.0, 3.6], [z1, 6.0, 0.0, 3.6], [z0, z1, 0.0, y0], [z0, z1, y1, 3.6]]: _beam(m, Vector3(WX - .06, (q[2] + q[3]) * .5, (q[0] + q[1]) * .5), Vector3(.12, q[3] - q[2], q[1] - q[0]), WOOD, 1)
	for q in [[z0, .09], [z1, .09], [0.0, .05]]: _beam(m, Vector3(WX + .02, (y0 + y1) * .5, q[0]), Vector3(.13, y1 - y0 + .1, q[1]), PAINT, 0)
	for q in [[y0, .10], [y1, .10], [(y0 + y1) * .5, .05]]: _beam(m, Vector3(WX + .02, q[0], 0), Vector3(.14, q[1], z1 - z0 + .1), PAINT, 0)
	_beam(m, Vector3(WX + .10, y0 - .07, 0), Vector3(.26, .05, z1 - z0 + .3), PAINT, 0)
	# 窗外：天空、遠山、放牧地與白欄杆
	var X := -9.0; m.quad(Vector3(X, .4, -9), Vector3(X, .4, 6), Vector3(X, 6, 6), Vector3(X, 6, -9), Color(.42, .66, .90), 6, [Vector2(0, 0), Vector2(9, 0), Vector2(9, 1), Vector2(0, 1)])
	for i in 12: var a := -9.0 + i * 1.25; var h0 := 1.55 + .22 * sin(i * 1.3) + .12 * sin(i * 2.9); var h1 := 1.55 + .22 * sin((i + 1) * 1.3) + .12 * sin((i + 1) * 2.9); m.quad(Vector3(X + .1, .4, a), Vector3(X + .1, .4, a + 1.25), Vector3(X + .1, h1, a + 1.25), Vector3(X + .1, h0, a), Color(.20, .36, .30), 8)
	m.quad(Vector3(X + .2, .3, -9), Vector3(X + .2, .3, 6), Vector3(X + .2, 1.42, 6), Vector3(X + .2, 1.42, -9), Color(.30, .47, .13), 8); m.quad(Vector3(X + .3, .3, -9), Vector3(X + .3, .3, 6), Vector3(X + .3, 1.12, 6), Vector3(X + .3, 1.12, -9), Color(.38, .56, .16), 8)
	for y in [1.22, 1.42]: m.box(Vector3(X + .5, y, -1), Vector3(.03, .045, 14), Color(.92, .92, .88), 8)
	for i in 12: m.box(Vector3(X + .5, 1.2, -7.0 + i * 1.1), Vector3(.05, .56, .06), Color(.92, .92, .88), 8)
	# 腰線、踢腳板、柱與樑
	_beam(m, Vector3(WX + .03, 1.02, 2.3), Vector3(.08, .12, 7.5), DARK, 2); _beam(m, Vector3(WX + .03, .10, 2.3), Vector3(.08, .20, 7.5), DARK, 2)
	for z in [-4.75, -1.45, 1.85, 5.0]: _beam(m, Vector3(WX + .06, 1.8, z), Vector3(.24, 3.6, .24), DARK, 1)
	_beam(m, Vector3(WX + .06, 2.78, -.5), Vector3(.22, .26, 14), DARK, 2); _beam(m, Vector3(WX - .05, 3.2, -.5), Vector3(.10, .60, 14), WOOD, 2)
func _roof(m: MeshKit) -> void:
	for z in [-4.75, -1.45, 1.85]:
		_beam(m, Vector3(2.0, 3.05, z), Vector3(9.4, .24, .20), DARK, 0); m.tube([Vector3(WX + .1, 2.15, z), Vector3(WX + .85, 2.95, z)], .075, 4, DARK)
	m.quad(Vector3(WX - .2, 3.45, -9), Vector3(WX - .2, 3.45, 7), Vector3(3.0, 5.4, 7), Vector3(3.0, 5.4, -9), DARK * .8, 1, [Vector2(-9, 0), Vector2(7, 0), Vector2(7, 6), Vector2(-9, 6)])
## 隔壁的馬欄：對開半門、鐵欄、門牌與裡面的暗處
func _stall(m: MeshKit) -> void:
	var a := -4.63; var b := -1.57; var c := (a + b) * .5
	_beam(m, Vector3(-3.6, 1.6, c), Vector3(.1, 3.4, 3.6), WOOD * .8, 1); _beam(m, Vector3(-3.1, 1.6, -4.85), Vector3(1.0, 3.4, .1), WOOD * .6, 1); _beam(m, Vector3(-3.1, 1.6, -1.42), Vector3(1.0, 3.4, .1), WOOD * .6, 1)
	_beam(m, Vector3(WX, .66, c), Vector3(.09, 1.16, b - a), Color(.10, .235, .185), 1)      # 半門
	for q in [[.13, .15], [1.19, .13]]: _beam(m, Vector3(WX + .06, q[0], c), Vector3(.05, q[1], b - a), PAINT, 0)
	for z in [a + .08, c, b - .08]: _beam(m, Vector3(WX + .06, .66, z), Vector3(.05, 1.1, .13), PAINT, 0)
	for q in [[a + .1, c - .06], [b - .1, c + .06]]: var p0 := Vector3(WX + .06, .18, q[0]); var p1 := Vector3(WX + .06, 1.13, q[1]); var s := Vector3(0, .055, .06 * signf(q[0] - q[1])); m.quad(p0 - s, p0 + s, p1 + s, p1 - s, PAINT)
	for i in 14: var z := a + .10 + i * (b - a - .2) / 13.0; _bar(m, Vector3(WX, 1.24, z), Vector3(WX, 2.62, z), .014, IRON, 5)
	for y in [1.62, 2.10]: _bar(m, Vector3(WX, y, a), Vector3(WX, y, b), .016, IRON, 5)
	for z in [a + .22, b - .22]: m.box(Vector3(WX + .10, .95, z), Vector3(.03, .05, .34), IRON)
	m.box(Vector3(WX + .095, .92, c), Vector3(.03, .10, .16), Color(.55, .36, .10))
	_beam(m, Vector3(WX + .20, 2.78, c), Vector3(.05, .20, .80), PAINT, 0); m.box(Vector3(WX + .235, 2.78, c), Vector3(.02, .12, .66), Color(.10, .235, .185))
func _props(m: MeshKit) -> void:
	# 提燈
	var L := lamp.position; _bar(m, L + Vector3(0, .16, 0), Vector3(L.x, 2.95, L.z), .010, IRON, 4); m.tube([L + Vector3(0, .10, 0), L + Vector3(0, .17, 0)], .10, 8, IRON); m.tube([L + Vector3(0, -.10, 0), L + Vector3(0, .10, 0)], .062, 8, Color(1, .74, .36), 5); m.tube([L + Vector3(0, -.14, 0), L + Vector3(0, -.10, 0)], .085, 8, IRON)
	for i in 4: var a := TAU * i / 4; var e := Vector3(cos(a), 0, sin(a)) * .08; _bar(m, L + e + Vector3(0, -.12, 0), L + e + Vector3(0, .12, 0), .007, IRON, 4)
	# 牆上的馬具：鞍架上的鞍、籠頭與繩圈
	var s := Vector3(WX + .32, 1.52, 1.50); _beam(m, s + Vector3(-.10, -.10, 0), Vector3(.42, .07, .07), DARK, 0)
	var LE := Color(.21, .085, .040); var row := []
	for i in 7:
		var u := i / 6.0; var line := []
		for k in 9: var a := (k / 8.0 - .5) * 3.5; var r := .125 + .035 * absf(u - .45) * 2.0; line.append(s + Vector3((u - .5) * .44, .02 + cos(a) * r * (.72 if absf(a) < 1.2 else 1.35) + .05 * pow(absf(u - .45) * 2.0, 2.0), sin(a) * r * 1.15))
		row.append(line)
	for i in 6: for k in 8: m.quad(row[i][k], row[i + 1][k], row[i + 1][k + 1], row[i][k + 1], LE if k in [3, 4] else LE * .8)
	for z in [-.17, .17]: _bar(m, s + Vector3(0, -.06, z), s + Vector3(0, -.42, z * 1.1), .009, LE, 4); m.tube([s + Vector3(-.045, -.52, z * 1.1), s + Vector3(-.035, -.43, z * 1.1), s + Vector3(.035, -.43, z * 1.1), s + Vector3(.045, -.52, z * 1.1), s + Vector3(-.045, -.52, z * 1.1)], .008, 4, Color(.62, .63, .65))
	for q in [[2.35, .17, Color(.60, .10, .08)], [2.62, .13, Color(.75, .70, .58)]]:
		for j in 3: var pts := []; for i in 13: var a := TAU * i / 12; pts.append(Vector3(WX + .09 + j * .018, 1.62 + cos(a) * q[1] * 1.35, q[0] + sin(a) * (q[1] + j * .008))); m.tube(pts, .010, 4, q[2])
	# 水桶、乾草捆、草叉與掃把
	for q in [[Vector3(-1.95, 0, 1.35), Color(.07, .20, .42)], [Vector3(-1.72, 0, .98), Color(.50, .52, .54)]]:
		var o: Vector3 = q[0]
		for i in 12:
			var a := TAU * i / 12; var b := TAU * (i + 1) / 12; var A := Vector3(cos(a), 0, sin(a)); var B := Vector3(cos(b), 0, sin(b)); m.quad(o + A * .125, o + B * .125, o + B * .165 + Vector3(0, .30, 0), o + A * .165 + Vector3(0, .30, 0), q[1] * (.8 + .3 * absf(sin(a)))); m.tri(o + Vector3(0, .25, 0), o + B * .158 + Vector3(0, .25, 0), o + A * .158 + Vector3(0, .25, 0), Color(.10, .16, .18))
		var h := []; for i in 9: var a := PI * i / 8; h.append(o + Vector3(0, .30 + sin(a) * .15, cos(a) * .165)); m.tube(h, .006, 4, IRON)
	for q in [[Vector3(-2.18, .22, -1.95), .10], [Vector3(-2.15, .22, -2.98), -.06], [Vector3(-2.20, .64, -2.45), .04]]:
		m.xf = Transform3D(Basis(Vector3.UP, q[1]), q[0]); _beam(m, Vector3.ZERO, Vector3(.48, .42, .98), STRAW * Color(1.0, .98, .80), 7)
		for z in [-.27, .27]: m.box(Vector3(0, 0, z), Vector3(.487, .427, .014), Color(.50, .10, .06))
		m.xf = Transform3D.IDENTITY
	_bar(m, Vector3(-1.95, 0, -1.30), Vector3(-2.42, 1.62, -1.22), .016, WOOD * 1.5); var ft := Vector3(-1.95, 0, -1.30)
	for i in 4: _bar(m, ft + Vector3(.02, .22, (i - 1.5) * .05), ft + Vector3(.10, -.02, (i - 1.5) * .055), .006, IRON, 4)
	m.box(ft + Vector3(.02, .22, 0), Vector3(.02, .02, .18), IRON)
	# 牆角堆的散稻草
	var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 460:
		var wall := i % 3 != 0; var p := Vector3(-2.45 + absf(r.randfn(0.0, .28)), .01, r.randf_range(-4.5, 3.2)) if wall else Vector3(r.randf_range(-2.2, 1.85), .01, r.randf_range(-3.4, 3.2)); var a := r.randf() * TAU; var e := Vector3(cos(a), r.randf_range(.02, .55 if wall else .20), sin(a)) * r.randf_range(.12, .30); var side := Vector3(-sin(a), 0, cos(a)) * .007
		m.quad(p - side, p + side, p + e + side * .6, p + e - side * .6, STRAW * r.randf_range(.85, 1.5))
func _light_shafts() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 3
	var put := func(p: Vector3, uv: Vector2, k: float, n: Vector3) -> void: st.set_uv(uv); st.set_uv2(Vector2(k, 0)); st.set_normal(n); st.add_vertex(p)
	var d := Vector3(3.1, -2.05, .55)
	for i in 5:
		var y := 1.40 + i * .22; var c := [Vector3(WX + .1, y, -.88), Vector3(WX + .1, y, .88), Vector3(WX + .1, y, .88) + d + Vector3(0, 0, .12), Vector3(WX + .1, y, -.88) + d - Vector3(0, 0, .12)]; var u := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 1, 2, 0, 2, 3]: put.call(c[k], u[k], 0.0, Vector3.UP)
	for i in 90:
		var p := Vector3(r.randf(), r.randf(), r.randf())
		for u: Vector2 in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: put.call(p, u, 1.0, Vector3(u.x * 2 - 1, u.y * 2 - 1, 0))
	var n := MeshInstance3D.new(); n.mesh = st.commit(); n.material_override = _shaft; n.custom_aabb = AABB(Vector3(-4, 0, -4), Vector3(8, 4, 8)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
