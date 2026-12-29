class_name CourseScenery
extends RefCounted
## 各賽場自己的外觀：看台配色、樹種、地形與遠景。CourseVisual.build() 會自動使用，不需另外呼叫。
## 新增賽場時在 THEME 加一筆即可；沒有列出的名稱使用翠原的樣子。

## seat 座椅兩色、wall 牆、roof 屋頂、trim 屋簷飾條、land 地形樣式、trees 樹種權重（見 CourseVisual._tree）、hue 闊葉樹顏色、pond 內場水池
const THEME := {
	"翠原": {seat = [Color("5aada3"), Color("e7ebe7")], wall = Color(.70,.71,.69), roof = Color(.62,.64,.64), trim = Color(.05,.30,.24), land = "hills", trees = [], hue = [], pond = true},
	"港灣": {seat = [Color("3f7fc4"), Color("f1f4f6")], wall = Color(.80,.82,.83), roof = Color(.80,.83,.85), trim = Color(.03,.16,.42), land = "sea", trees = [4, 4, 4, 1], hue = [], pond = true},
	"嶺山": {seat = [Color("a5503c"), Color("ead9b8")], wall = Color(.42,.29,.18), roof = Color(.20,.10,.075), trim = Color(.30,.15,.06), land = "alps", trees = [2, 2, 0, 5, 6], hue = [Color(.36,.10,.030), Color(.46,.25,.035)], pond = true},
	"砂丘": {seat = [Color("d98a3d"), Color("f3ead6")], wall = Color(.78,.72,.62), roof = Color(.72,.64,.52), trim = Color(.45,.20,.05), land = "sea", trees = [4, 4, 1], hue = [], pond = false},
	"北原": {seat = [Color("4c78a8"), Color("eef2f5")], wall = Color(.66,.70,.74), roof = Color(.36,.42,.48), trim = Color(.10,.20,.34), land = "hills", trees = [2, 2, 2, 5], hue = [], pond = true},
	"星夜": {seat = [Color("6a4fb0"), Color("d9b45a")], wall = Color(.30,.31,.36), roof = Color(.13,.13,.17), trim = Color(.62,.42,.10), land = "city", trees = [0, 1, 0], hue = [], pond = false},
}
const PLAIN := 9                  ## 遠景素面：夜間照明燈照不到
var v: Node3D                     ## CourseVisual
var t: Dictionary
var _noise := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _d := 1.0
var _r := 0.0
var _far := 0.0                   ## 對面直線外欄到終點線內欄的距離
var _cx := 0.0

func _init(visual: Node3D) -> void:
	v = visual; var c: Object = v.course; t = THEME.get(c.name, THEME["翠原"]); _d = c.dir; _r = c.radius; _far = 2.0 * _r + c.width; _cx = c.straight * .5 - c.home
	_noise.frequency = .0022; _noise.fractal_octaves = 2; _noise.seed = 4
	_ridge.frequency = .0024; _ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED; _ridge.fractal_octaves = 3; _ridge.seed = 9
## 對面直線外 f 公尺、離場地中心 x 公尺處
func far(x: float, f: float, y := 0.0) -> Vector3: return Vector3(_cx + x, y, -_d * (_far + f))
func beyond(p: Vector3) -> float: return -p.z * _d - _far      ## 離對面直線外欄多遠；負值在賽場這側
## 場外地形的高度。out 為離外欄的公尺
func land(x: float, z: float, out: float) -> float:
	if out <= 45.0: return 0.0
	match t.land:
		"sea":
			var f := -z * _d - _far; return smoothstep(170.0, 1000.0, out) * (70.0 + 80.0 * _noise.get_noise_2d(x, z)) * (1.0 - smoothstep(-200.0, 40.0, f)) - 7.0 * smoothstep(46.0, 74.0, f)
		"alps": return smoothstep(165.0, 420.0, out) * 26.0 + smoothstep(230.0, 900.0, out) * (110.0 + 165.0 * _ridge.get_noise_2d(x, z) + 40.0 * _noise.get_noise_2d(x * 3.0, z * 3.0))
		"city": return smoothstep(560.0, 1000.0, out) * (80.0 + 90.0 * _noise.get_noise_2d(x, z))
	return smoothstep(170.0, 1000.0, out) * (95.0 + 110.0 * _noise.get_noise_2d(x, z)) if out > 170.0 else 0.0
func lats(base: Array[float]) -> Array[float]:
	var w: float = v.course.width
	if t.land == "sea": base.append_array([w + 60.0, w + 100.0, w + 125.0, w + 190.0])
	if t.land == "alps": base.append_array([w + 270.0, w + 350.0, w + 430.0, w + 515.0, w + 610.0, w + 720.0, w + 850.0])
	base.sort(); return base
func tree_ok(p: Vector3) -> bool: return t.land != "sea" or beyond(p) < 40.0

func build(mats: Dictionary) -> void:
	var s: ShaderMaterial = mats.structure; s.set_shader_parameter("seat_a", t.seat[0]); s.set_shader_parameter("seat_b", t.seat[1]); mats.ground.set_shader_parameter("alps", float(t.land == "alps")); mats.sky.set_shader_parameter("city", {"city": 1.0, "sea": .45}.get(t.land, 0.0))
	var m := MeshKit.new(); var rng := RandomNumberGenerator.new(); rng.seed = 21
	if t.pond: _pond(mats)
	match t.land:
		"sea": _harbour(m, rng, mats)
		"alps": _alps(m, rng, mats)
		"city": _city(m, rng)
	_roof(m)
	if t.land != "hills": var n: MeshInstance3D = v._node(m.commit(), s); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Scenery"

func _water(mats: Dictionary, m: MeshKit, wave: float, deep: Color) -> void:
	var w: ShaderMaterial = mats.water; w.set_shader_parameter("wave", wave); w.set_shader_parameter("deep", deep); var n: MeshInstance3D = v._node(m.commit(), w); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Water"
## 內場水池：避開內場樹與練習沙道
func _pond(mats: Dictionary) -> void:
	var m := MeshKit.new(); var bank := MeshKit.new(); var n := 56; var half: float = v.course.straight * .30; var r := _r - (84.0 if t.land != "sea" else 72.0); var P := []; var B := []; var uv := []; uv.resize(4); uv.fill(Vector2(1000.0, -3.0))
	for i in n:
		var a := TAU * i / n; var k := 1.0 + .10 * sin(a * 3.0 + 1.0) + .06 * sin(a * 5.0); var e := Vector3(signf(cos(a)) * pow(absf(cos(a)), .8) * (half + r * .4), 0, sin(a) * r) * k; var c := Vector3(_cx, 0, -_d * _r)
		P.append(c + e + Vector3(0, .25, 0)); B.append(c + e * (1.0 + 5.0 / e.length()) + Vector3(0, .02, 0)); 
	for i in n: var j := (i + 1) % n; m.tri(Vector3(_cx, .25, -_d * _r), P[j], P[i], Color.WHITE); bank.quad(P[i] + Vector3(0, .12, 0), P[j] + Vector3(0, .12, 0), B[j], B[i], Color.WHITE, 0, uv)
	_water(mats, m, .5, Color(.12,.26,.22) if t.land == "hills" else Color(.06,.32,.38)); v._node(bank.commit(), mats.ground)

# ---------- 共用零件 ----------
## 高樓：四面帶公尺座標的牆與屋頂。頂點色 alpha 是每棟的亂數
func tower(m: MeshKit, at: Vector3, size: Vector3, yaw: float, col: Color, seed: float) -> void:
	var b := Basis(Vector3.UP, yaw); var h := size * .5; var u := seed * 900.0; col.a = seed; var c := [Vector3(-h.x, 0, -h.z), Vector3(h.x, 0, -h.z), Vector3(h.x, 0, h.z), Vector3(-h.x, 0, h.z)]; var up := Vector3(0, size.y, 0)
	for i in 4:
		var p: Vector3 = at + b * c[i]; var q: Vector3 = at + b * c[(i + 1) % 4]; var l := p.distance_to(q)
		m.quad(p, q, q + up, p + up, col, 6, [Vector2(u, 0), Vector2(u + l, 0), Vector2(u + l, size.y), Vector2(u, size.y)]); u += l
	m.quad(at + b * c[0] + up, at + b * c[1] + up, at + b * c[2] + up, at + b * c[3] + up, col * .7, PLAIN)
func hull(m: MeshKit, at: Vector3, yaw: float, L: float, W: float, H: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw); var g := func(x: float, y: float, z: float) -> Vector3: return at + b * Vector3(x * L * .5, y * H, z * W * .5)
	for s: float in [-1.0, 1.0]:
		m.quad(g.call(-1, 0, s * .8), g.call(.7, 0, s * .8), g.call(.75, 1, s), g.call(-1, 1, s), col, PLAIN); m.tri(g.call(.7, 0, s * .8), g.call(.93, 0, 0), g.call(1, 1.12, 0), col, PLAIN); m.tri(g.call(.7, 0, s * .8), g.call(1, 1.12, 0), g.call(.75, 1, s), col, PLAIN)
	m.quad(g.call(-1, 0, -.8), g.call(-1, 0, .8), g.call(-1, 1, 1), g.call(-1, 1, -1), col, PLAIN); m.quad(g.call(-1, 1, -1), g.call(-1, 1, 1), g.call(.75, 1, 1), g.call(.75, 1, -1), col * 1.4, PLAIN); m.tri(g.call(.75, 1, -1), g.call(.75, 1, 1), g.call(1, 1.12, 0), col * 1.4, PLAIN)

# ---------- 看台屋頂 ----------
func _roof(m: MeshKit) -> void:
	var a: float = v._stand_a(); var b: float = v._stand_b(); var me := b + (a - b) * .64; var w: float = v.course.width
	for q in [[-me, -b, w + 34.0, 33.0, 40.0, 7.0, 3.4], [-a, -me - 12.0, w + 37.0, 17.5, 27.0, 4.0, 2.0]]:      # 同 CourseVisual._block()
		var P := func(x: float, z: float, y: float) -> Vector3: return Vector3(x, y, (q[2] + z) * _d)
		var n := maxi(1, int((q[1] - q[0]) / 24.0)); var tip: float = q[5]; var y1: float = q[3] + q[6] + .9; var back: float = q[4]; var y0: float = q[3] + 1.2
		for i in n:
			var x0 := lerpf(q[0], q[1], float(i) / n); var x1 := lerpf(q[0], q[1], (i + 1.0) / n); var x := (x0 + x1) * .5
			match t.land:
				"sea":      # 白色帆布屋頂：每格一頂帳篷，加桅杆
					var peak: Vector3 = P.call(x, tip + 9.0, y1 + 8.0); var c := [P.call(x0, tip - 1.5, y1 + .3), P.call(x1, tip - 1.5, y1 + .3), P.call(x1, back, y0 + .3), P.call(x0, back, y0 + .3)]
					for k in 4:      # 每面在中段內凹成弧形
						var u: Vector3 = c[k]; var z: Vector3 = c[(k + 1) % 4]; var um := u.lerp(peak, .5) - Vector3(0, 1.5, 0); var zm := z.lerp(peak, .5) - Vector3(0, 1.5, 0); m.quad(u, z, zm, um, Color(.84,.86,.87)); m.tri(um, zm, peak, Color(.84,.86,.87))
					m.tube([peak - Vector3(0, 6, 0), peak + Vector3(0, 3.2, 0)], .16, 5, Color(.75,.77,.78))
				"alps":     # 木造山形屋頂
					var ridge := y1 + 6.5; var f0: Vector3 = P.call(x0, tip - 1.0, y1 - .2); var f1: Vector3 = P.call(x1, tip - 1.0, y1 - .2); var ft: Vector3 = P.call(x, tip - 1.0, ridge); var g0: Vector3 = P.call(x0, back, y0); var g1: Vector3 = P.call(x1, back, y0); var gt: Vector3 = P.call(x, back, ridge - 2.0)
					m.tri(f0, f1, ft, Color(.40,.25,.13)); m.quad(f0, ft, gt, g0, Color(.24,.105,.075)); m.quad(ft, f1, g1, gt, Color(.20,.09,.065))
					for e in [[f0, ft], [f1, ft]]: m.tube([e[0], e[1]], .28, 4, Color(.62,.50,.34))
					for k in [.25, .5, .75]: m.tube([f0.lerp(f1, k), f0.lerp(f1, k) + Vector3(0, (1.0 - absf(k - .5) * 2.0) * (ridge - y1), 0)], .14, 4, Color(.56,.44,.29))
				"city":     # 霓虹飾條與屋頂燈箱
					for h in [[.12, Color(.95,.20,.75)], [-1.25, Color(.15,.65,1.0)]]: m.quad(P.call(x0, tip - .12, y1 + h[0]), P.call(x1, tip - .12, y1 + h[0]), P.call(x1, tip - .12, y1 + h[0] + .30), P.call(x0, tip - .12, y1 + h[0] + .30), h[1], 7, [Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 1), Vector2(x0, 1)])
					if i % 2 == 0: m.box(P.call(x, tip + 8.0, y1 + 3.0), Vector3(1.2, 7.0, 1.2), Color(.95,.75,.30), 7)

# ---------- 港灣 ----------
func _harbour(m: MeshKit, rng: RandomNumberGenerator, mats: Dictionary) -> void:
	var sea := MeshKit.new(); var W := Color(.80,.82,.82); var Q := Color(.36,.36,.35); var y := -1.6; var xs := [-3200.0, -1400.0, -500.0, 0.0, 500.0, 1400.0, 3200.0]; var fs := [56.0, 200.0, 500.0, 1100.0, 2600.0]
	for i in xs.size() - 1: for j in fs.size() - 1: sea.quad(far(xs[i], fs[j], y), far(xs[i + 1], fs[j], y), far(xs[i + 1], fs[j + 1], y), far(xs[i], fs[j + 1], y), Color.WHITE)
	_water(mats, sea, 1.0, Color(.06,.30,.42))
	var box := func(x: float, f: float, h: float, sx: float, sy: float, sz: float, c: Color, kind := PLAIN) -> void: m.box(far(x, f, h), Vector3(sx, sy, sz), c, kind)
	box.call(0, 55, -2.6, 2400, 5.7, 24, Q); box.call(-255, 100, -2.6, 330, 5.7, 70, Q * .92)      # 岸壁與貨櫃碼頭
	for i in 60: m.tube([far(-590 + i * 20, 65.5, .2), far(-590 + i * 20, 65.5, 1.3)], .09, 4, W, PLAIN)
	m.tube([far(-600, 65.5, 1.3), far(600, 65.5, 1.3)], .07, 4, W, PLAIN)
	var K := [Color(.55,.10,.06), Color(.06,.20,.42), Color(.60,.36,.05), Color(.10,.34,.20), Color(.52,.53,.54)]
	for i in 30: for k in rng.randi_range(1, 4): box.call(-408 + i * 13, 84 + rng.randi_range(0, 1) * 9, 1.5 + k * 2.6 - 1.2, 12.2, 2.6, 7.4, K[rng.randi() % 5], 10)
	for x: float in [-375.0, -290.0, -200.0, -120.0]:      # 貨櫃起重機
		var c := Color(.62,.12,.05) if x < -250 else Color(.10,.30,.55); var at := func(a: float, h: float, f: float) -> Vector3: return far(x + a, 118 + f, h)
		for a: float in [-9.0, 9.0]:
			for f: float in [-9.0, 11.0]: m.tube([at.call(a, 0, f), at.call(a, 36, f)], .75, 4, c, 10)
			m.tube([at.call(a, 12, -9), at.call(a, 12, 11)], .6, 4, c, 10); m.tube([at.call(a, 12, -9), at.call(a, 34, 11)], .4, 4, c, 10)
		for a: float in [-3.0, 3.0]: m.tube([at.call(a, 36, -26), at.call(a, 36, 52)], .8, 4, c, 10)
		for h in [12, 36]: m.tube([at.call(-9, h, -9), at.call(9, h, -9)], .6, 4, c, 10); m.tube([at.call(-9, h, 11), at.call(9, h, 11)], .6, 4, c, 10)
		m.tube([at.call(0, 36, 11), at.call(0, 56, 9), at.call(0, 37, 50)], .45, 4, c, 10); m.tube([at.call(0, 56, 9), at.call(0, 37, -25)], .35, 4, c, 10); m.box(at.call(0, 34, -14), Vector3(7, 4, 9), W, PLAIN); m.box(at.call(0, 57, 9), Vector3(1.4, 1.4, 1.4), Color(1,.12,.06), 7)
	# 貨櫃船、渡輪、帆船
	hull(m, far(-240, 172, y), PI, 215, 30, 13, Color(.08,.13,.22))
	for i in 11: for z in 3: for k in rng.randi_range(2, 4): box.call(-318 + i * 14.5, 163 + z * 9, 13 + k * 2.8, 13, 2.8, 8.6, K[rng.randi() % 5], 10)
	tower(m, far(-152, 172, 11), Vector3(12, 24, 26), 0, Color(.74,.75,.74), .3)
	hull(m, far(150, 260, y), 0, 96, 18, 7, Color(.80,.82,.83)); tower(m, far(140, 260, 5.4), Vector3(66, 6, 14), 0, Color(.80,.81,.80), .6); tower(m, far(146, 260, 11.4), Vector3(40, 4, 11), 0, Color(.80,.81,.80), .7); m.tube([far(120, 260, 14), far(118, 260, 22)], 2.2, 7, Color(.10,.25,.50), PLAIN)
	for i in 13:
		var p := far(rng.randf_range(-60, 520), rng.randf_range(100, 330), y); var h := rng.randf_range(11, 16); var a := rng.randf_range(-.5, .5) + PI * float(rng.randi() % 2); var b := Basis(Vector3.UP, a); hull(m, p, a, h * .8, h * .22, 1.3, W); var c: Color = [W, W, Color(.70,.20,.12), Color(.12,.32,.55)][rng.randi() % 4]
		m.tube([p, p + Vector3(0, h, 0)], .10, 4, W, PLAIN); m.tri(p + b * Vector3(-.1, 1.8, 0), p + b * Vector3(-h * .36, 1.9, .6), p + Vector3(0, h * .97, 0), c, PLAIN); m.tri(p + b * Vector3(.2, 1.6, 0), p + b * Vector3(h * .36, 1.6, .4), p + Vector3(0, h * .85, 0), W, PLAIN)
	# 防波堤與燈塔
	box.call(330, 118, -2.2, 14, 4.8, 130, Q); m.tube([far(330, 174, 0), far(330, 174, 9)], 3.0, 10, Color(.82,.83,.82), PLAIN); m.tube([far(330, 174, 9), far(330, 174, 18)], 2.6, 10, Color(.60,.05,.04), PLAIN); m.tube([far(330, 174, 18), far(330, 174, 25)], 2.2, 10, Color(.82,.83,.82), PLAIN); m.tube([far(330, 174, 25), far(330, 174, 25.6)], 3.2, 10, Color(.25,.26,.27), PLAIN); m.box(far(330, 174, 27), Vector3(2.6, 2.8, 2.6), Color(1,.85,.45), 7); m.tube([far(330, 174, 28.2), far(330, 174, 29.2)], 2.3, 10, Color(.60,.05,.04), PLAIN)
	# 跨海大橋
	var B := Color(.74,.76,.77); box.call(0, 720, 44, 2200, 3.2, 16, B * .9)
	for q in [-780, -260, 260, 780]:
		for z in [-7.0, 7.0]: m.tube([far(q, 720 + z, -2), far(q, 720 + z, 122)], 2.6, 4, B, PLAIN)
		for h in [70, 118]: box.call(q, 720, h, 3.5, 4, 14, B)
		box.call(q, 720, 124, 3, 3, 3, Color(1,.12,.06), 7)
	for q in [-520, 0, 520]:
		var pts := []; for i in 21: var k := i / 10.0 - 1.0; var p := far(q + k * 260, 713, 52 + 68 * k * k); pts.append(p); if i % 20: m.tube([p, Vector3(p.x, 45, p.z)], .35, 3, B, PLAIN)
		m.tube(pts, .9, 4, B, PLAIN)
		for i in 20: m.box(pts[i], Vector3(2.0, 2.0, 2.0), Color(.45,.80,1.0), 7)
	m.quad(far(-1100, 711.5, 45.6), far(1100, 711.5, 45.6), far(1100, 711.5, 47.4), far(-1100, 711.5, 47.4), Color.WHITE, 8, [Vector2(0, 0), Vector2(2200, 0), Vector2(2200, 1), Vector2(0, 1)])
	for q in [[-900, 1500, 420, 95], [-250, 1750, 520, 130], [620, 1600, 360, 80], [1250, 1450, 460, 120]]: _hill(m, far(q[0], q[1], y), q[2], q[3], Color(.15,.23,.14), rng)
	for i in 90: var h := rng.randf_range(14, 60) * (.6 + .4 * sin(i * .35)); tower(m, far(-1050 + i * 24 + rng.randf_range(-6, 6), 800 + rng.randf_range(0, 120), y), Vector3(rng.randf_range(14, 26), h, 18), 0, Color(.52,.55,.58).lerp(Color(.68,.64,.58), rng.randf()), rng.randf())
func _hill(m: MeshKit, at: Vector3, r: float, h: float, col: Color, rng: RandomNumberGenerator) -> void:
	var rings := []; var n := 14
	for k in 4:
		var row := []
		for i in n: var a := TAU * i / n; var q: float = [1.0, .66, .33, .05][k] * rng.randf_range(.85, 1.1); row.append(at + Vector3(cos(a) * r * q, h * [0.0, .45, .82, 1.0][k] * rng.randf_range(.88, 1.08), sin(a) * r * q * .5))
		rings.append(row)
	for k in 3: for i in n: var j := (i + 1) % n; m.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], col, PLAIN)

# ---------- 嶺山 ----------
func _alps(m: MeshKit, rng: RandomNumberGenerator, mats: Dictionary) -> void:
	# 山坡針葉林：精簡的樹，高度取自地面網格
	var xf := {}; var c: Object = v.course
	for i in 2200:
		var rem: float = rng.randf() * c.lap; var lat: float = c.width + 120.0 + 480.0 * pow(rng.randf(), 1.4); if rng.randf() > .35 + .9 * _noise.get_noise_1d(rem * 2.0 + lat): if i % 3: continue
		if (rem < v._stand_a() + 60.0 or rem > c.lap + v._stand_b() - 170.0) and lat < c.width + 200.0: continue
		var p: Vector3 = v.point(rem, lat); p.y = v.surface_y(rem, lat) - .4; var s := rng.randf_range(.8, 1.5); var k := int(rem / c.lap * 8.0); if not xf.has(k): xf[k] = [] as Array[Transform3D]
		xf[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(.9, 1.3), s)), p))
	var tm := MeshKit.new()
	for q in [[1.5, 6.5, 2.7], [5.0, 10.0, 2.0], [8.4, 14.0, 1.25]]: for i in 6: var a := TAU * i / 6; var b := TAU * (i + 1) / 6; tm.tri(Vector3(cos(b) * q[2], q[0], sin(b) * q[2]), Vector3(cos(a) * q[2], q[0], sin(a) * q[2]), Vector3(0, q[1], 0), Color(.045,.105,.050, q[0] / 14.0).lightened(.02 * i))
	var tree := tm.commit(); for k in xf: v._multi(tree, xf[k], mats.foliage, 0.0, true).name = "Forest_%d" % k
	# 山腳木屋
	for q in [[-210, 62, .3], [-165, 80, -.2], [-60, 72, .15], [40, 66, -.35], [95, 84, .1], [190, 70, .4]]:
		m.xf = Transform3D(Basis(Vector3.UP, q[2]), far(q[0], q[1])); var L := 7.5; var D := 5.5; m.box(Vector3(0, 1, 0), Vector3(15.4, 2, 11.4), Color(.34,.33,.31), PLAIN); tower(m, Vector3(0, 2, 0), Vector3(15, 5, 11), 0, Color(.36,.21,.11), rng.randf())
		for s: float in [-1.0, 1.0]: m.quad(Vector3(-L - 1.4, 6.2, s * (D + 1.8)), Vector3(L + 1.4, 6.2, s * (D + 1.8)), Vector3(L + 1.4, 12.2, 0), Vector3(-L - 1.4, 12.2, 0), Color(.23,.085,.060), PLAIN); m.tri(Vector3(s * L, 7, -D), Vector3(s * L, 7, D), Vector3(s * L, 12, 0), Color(.40,.24,.13), PLAIN)
	m.xf = Transform3D.IDENTITY
	# 上山的纜車
	var top := []
	for i in 6: var lat: float = c.width + 60.0 + i * 100.0; var rem: float = c.home + c.bend + c.straight * .30; var p: Vector3 = v.point(rem, lat); p.y = maxf(v.surface_y(rem, lat), 0.0); m.tube([p - Vector3(0, 2, 0), p + Vector3(0, 19, 0)], .7, 5, Color(.62,.64,.64), PLAIN); m.box(p + Vector3(0, 19, 0), Vector3(7, .8, 1), Color(.62,.64,.64), PLAIN); top.append(p + Vector3(0, 19.3, 0))
	for x in [-3.0, 3.0]:
		var pts := []; for p in top: pts.append(p + Vector3(x, 0, 0))
		m.tube(pts, .10, 3, Color(.12,.12,.13), PLAIN)
		for i in 5: var p: Vector3 = pts[i].lerp(pts[i + 1], .5 + x * .06); m.tube([p, p - Vector3(0, 2.4, 0)], .10, 3, Color(.2,.2,.2), PLAIN); m.box(p - Vector3(0, 3.8, 0), Vector3(2.4, 2.8, 3.4), Color(.70,.10,.06) if x < 0 else Color(.75,.55,.08), PLAIN)

# ---------- 星夜 ----------
func _city(m: MeshKit, rng: RandomNumberGenerator) -> void:
	var c: Object = v.course; var w: float = c.width; var tone := [Color(.42,.45,.50), Color(.52,.48,.43), Color(.30,.35,.42), Color(.58,.57,.55), Color(.25,.27,.31)]
	for ring in 6:
		var lat: float = w + 185.0 + ring * 62.0; var rem := 0.0
		while rem < c.lap:
			var near: bool = v.course.radius_at(rem) > 0.0; rem += rng.randf_range(22.0, 38.0) * (_r / (_r + lat) if near else 1.0)
			var p: Vector3 = v.point(rem, lat + rng.randf_range(-14, 14)) * Vector3(1, 0, 1); var core := exp(-pow((p.x - _cx - 60.0) / 330.0, 2.0)) * float(beyond(p) > 0.0)
			var h := rng.randf_range(14, 34) + ring * rng.randf_range(3, 13) + core * rng.randf_range(10, 34) * ring; var s := Vector3(rng.randf_range(16, 27), h, rng.randf_range(15, 25)); var yaw := -atan2(p.z + _d * _r, p.x - _cx) if near else 0.0; var k: Color = tone[rng.randi() % 5]; var id := rng.randf(); tower(m, p, s, yaw, k, id)
			if h > 70.0: tower(m, p + Vector3(0, h, 0), Vector3(s.x * .6, h * .16, s.z * .6), yaw, k, id); m.tube([p + Vector3(0, h * 1.16, 0), p + Vector3(0, h * 1.16 + 9, 0)], .4, 3, k, PLAIN); m.box(p + Vector3(0, h * 1.16 + 9, 0), Vector3(1.6, 1.6, 1.6), Color(1,.10,.05), 7)
			elif rng.randf() < .30 and ring < 3: m.box(p + Vector3(0, h + 3, _d * s.z * .3) , Vector3(s.x * .7, 5, .8), [Color(1,.20,.35), Color(.15,.75,1), Color(1,.65,.12), Color(.35,1,.55), Color(.80,.30,1)][rng.randi() % 5], 7)
	# 摩天輪，正面朝賽場
	var o := far(95, 105, 46); var R := 39.0
	for s: float in [-1.0, 1.0]:
		for x: float in [-17.0, 17.0]: m.tube([o + Vector3(0, 0, s * 4), o + Vector3(x, -46, s * 7)], 1.0, 5, Color(.70,.72,.75), PLAIN)
		for q in [1.0, .90]: var pts := []; for i in 49: var a := TAU * i / 48; pts.append(o + Vector3(cos(a) * R * q, sin(a) * R * q, s * 2)); m.tube(pts, .32, 4, Color(.70,.72,.75), PLAIN)
	for i in 48: var a := TAU * i / 48; var e := Vector3(cos(a), sin(a), 0); m.box(o + e * R + Vector3(0, 0, _d * 2.4), Vector3(1.5, 1.5, .5), Color.from_hsv(fposmod(i / 24.0, 1.0), .75, 1.0), 7)
	for i in 24:
		var a := TAU * i / 24; var e := Vector3(cos(a), sin(a), 0); var side := Vector3(-e.y, e.x, 0) * .28; var z := Vector3(0, 0, _d * 2.2); m.tube([o + e * 2, o + e * R], .16, 3, Color(.70,.72,.75), PLAIN); m.quad(o + z + e * 3 - side, o + z + e * 3 + side, o + z + e * R * .9 + side, o + z + e * R * .9 - side, Color.from_hsv(fposmod(i / 24.0 + .5, 1.0), .7, 1.0), 7, [Vector2(0, 0), Vector2(0, 0), Vector2(36, 0), Vector2(36, 0)])
		m.box(o + e * (R + 2.6), Vector3(2.8, 3.0, 2.8), Color.from_hsv(i / 24.0, .55, .75), PLAIN)
	m.tube([o - Vector3(0, 0, 5), o + Vector3(0, 0, 5)], 2.4, 10, Color(.8,.8,.82), PLAIN)
	# 電波塔
	var t0 := far(-150, 215); var lv := [[0.0, 24.0], [40.0, 13.0], [85.0, 7.0], [150.0, 2.6], [205.0, .8]]
	for i in 4:
		for k in 4:
			var a := PI * .25 + PI * .5 * k; var b := a + PI * .5; var P := func(j: int, g: float) -> Vector3: return t0 + Vector3(cos(g) * lv[j][1], lv[j][0], sin(g) * lv[j][1])
			var col := Color(.75,.20,.06) if i % 2 == 0 else Color(.80,.80,.78)
			m.tube([P.call(i, a), P.call(i + 1, a)], [1.3, 1.0, .8, .6][i], 4, col, 10)
			for e in 4: var k0 := e / 4.0; var k1 := (e + 1) / 4.0; m.tube([P.call(i, a).lerp(P.call(i + 1, a), k0), P.call(i, b).lerp(P.call(i + 1, b), k1)], .35, 3, col, 10)
	m.box(t0 + Vector3(0, 87, 0), Vector3(20, 7, 20), Color(.80,.80,.78), 10); m.box(t0 + Vector3(0, 150, 0), Vector3(9, 5, 9), Color(.80,.80,.78), 10); m.box(t0 + Vector3(0, 206, 0), Vector3(2.4, 2.4, 2.4), Color(1,.10,.05), 7)
	# 高架道路與車流
	for f in [82.0]:
		m.box(far(0, f, 11.0), Vector3(1500, 1.6, 13), Color(.40,.41,.43), PLAIN); for i in 38: m.box(far(-740 + i * 40, f, 5), Vector3(2.4, 10.5, 5), Color(.36,.37,.39), PLAIN)
		m.quad(far(-750, f - 6.6, 11.8), far(750, f - 6.6, 11.8), far(750, f - 6.6, 13.4), far(-750, f - 6.6, 13.4), Color.WHITE, 8, [Vector2(0, 0), Vector2(1500, 0), Vector2(1500, 1), Vector2(0, 1)])
