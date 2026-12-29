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
	"砂丘": {seat = [Color("e08a4a"), Color("f6ead0")], wall = Color(.74,.66,.52), roof = Color(.80,.74,.62), trim = Color(.04,.34,.40), land = "dunes", trees = [1, 5, 5], hue = [Color(.100,.150,.060)], pond = true},
	"北原": {seat = [Color("4e86a8"), Color("eef2f4")], wall = Color(.60,.63,.66), roof = Color(.16,.27,.34), trim = Color(.50,.08,.06), land = "plain", trees = [2, 2, 2, 5], hue = [Color(.185,.245,.060)], pond = true},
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
		"dunes":      # 看台側保留停車與圍場的平地，其他三面從外欄外 55 公尺起就是沙丘；對面是沙灘與海
			var f := -z * _d - _far; var s0 := lerpf(175.0, 55.0, smoothstep(0.0, _r, -z * _d)); var ripple := 1.0 - absf(_noise.get_noise_2d(x * 3.4, z * 3.4)) * 2.2
			return (smoothstep(s0, s0 + 60.0, out) * (2.0 + 9.0 * ripple) * lerpf(1.0, .22, smoothstep(-60.0, 40.0, f)) + smoothstep(s0 + 130.0, s0 + 620.0, out) * (26.0 + 62.0 * _ridge.get_noise_2d(x * 1.3, z * 1.3))) * (1.0 - smoothstep(75.0, 170.0, f)) - 6.0 * smoothstep(130.0, 230.0, f)
		"plain": return smoothstep(420.0, 1000.0, out) * (18.0 + 30.0 * _noise.get_noise_2d(x, z)) + smoothstep(180.0, 420.0, out) * (3.0 + 5.0 * _noise.get_noise_2d(x * 1.5, z * 1.5))
		"city": return smoothstep(560.0, 1000.0, out) * (80.0 + 90.0 * _noise.get_noise_2d(x, z))
	return smoothstep(170.0, 1000.0, out) * (95.0 + 110.0 * _noise.get_noise_2d(x, z)) if out > 170.0 else 0.0
func lats(base: Array[float]) -> Array[float]:
	var w: float = v.course.width
	if t.land == "sea": base.append_array([w + 60.0, w + 100.0, w + 125.0, w + 190.0])
	if t.land == "dunes": base.append_array([w + 60.0, w + 95.0, w + 115.0, w + 132.0, w + 170.0, w + 190.0, w + 210.0, w + 270.0])
	if t.land == "alps": base.append_array([w + 270.0, w + 350.0, w + 430.0, w + 515.0, w + 610.0, w + 720.0, w + 850.0])
	base.sort(); return base
## 該點離外欄多遠
func out_of(p: Vector3) -> float: return Vector2(maxf(absf(p.x - _cx) - v.course.straight * .5, 0.0), p.z * _d + _r).length() - _r - v.course.width
func tree_ok(p: Vector3) -> bool:
	if t.land == "dunes" and p.z * _d < 0.0 and (out_of(p) > 52.0 or beyond(p) > -20.0 and _noise.get_noise_2d(p.x * 6.0, 40.0) < .16): return false      # 對面直線只留幾叢，看得到海
	return t.land != "sea" or beyond(p) < 40.0

func build(mats: Dictionary) -> void:
	var s: ShaderMaterial = mats.structure; s.set_shader_parameter("seat_a", t.seat[0]); s.set_shader_parameter("seat_b", t.seat[1]); mats.ground.set_shader_parameter("alps", float(t.land == "alps")); mats.ground.set_shader_parameter("dunes", float(t.land == "dunes")); mats.ground.set_shader_parameter("fields", float(t.land == "plain")); mats.sky.set_shader_parameter("city", {"city": 1.0, "sea": .45}.get(t.land, 0.0))
	var m := MeshKit.new(); var rng := RandomNumberGenerator.new(); rng.seed = 21
	if t.pond: _pond(mats)
	match t.land:
		"sea": _harbour(m, rng, mats)
		"alps": _alps(m, rng, mats)
		"city": _city(m, rng)
		"dunes": _dunes(m, rng, mats)
		"plain": _plain(m, rng, mats)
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
				"dunes":    # 拱形薄殼，像一道道沙丘
					var last := []
					for k in 7:
						var u := k / 6.0; var px := lerpf(x0 + .5, x1 - .5, u); var rise := sin(u * PI); var row := [P.call(px, tip - 2.6 + rise * 1.6, y1 + .2 + rise * 5.6), P.call(px, back, y0 + rise * 3.2)]
						if last.size(): var c := Color(.80,.72,.58) * (.90 + .14 * rise); m.quad(last[0], row[0], row[1], last[1], c); m.quad(last[0] - Vector3(0, .7, 0), row[0] - Vector3(0, .7, 0), row[0], last[0], Color(.05,.36,.42))
						last = row
				"plain":    # 陡斜的金屬屋頂，積雪會滑落；屋脊有一排採光窗
					var ridge := y1 + 7.0; var mid := lerpf(tip, back, .62); m.quad(P.call(x0, tip - 1.4, y1), P.call(x1, tip - 1.4, y1), P.call(x1, mid, ridge), P.call(x0, mid, ridge), Color(.15,.27,.35)); m.quad(P.call(x0, mid, ridge), P.call(x1, mid, ridge), P.call(x1, back, y0), P.call(x0, back, y0), Color(.11,.20,.27))
					for k in 6: var a0: Vector3 = P.call(lerpf(x0, x1, k / 6.0), tip - 1.4, y1 + .12); var a1: Vector3 = P.call(lerpf(x0, x1, k / 6.0), mid, ridge + .12); m.tube([a0, a1], .10, 3, Color(.22,.36,.44))
					m.box(P.call(x, mid, ridge + .8), Vector3((x1 - x0) * .55, 1.7, 2.6), Color(.50,.08,.06)); m.box(P.call(x, tip - 1.5, y1 - .2), Vector3(x1 - x0, .7, .4), Color(.84,.86,.86))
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

# ---------- 砂丘 ----------
## 轉動的部分（風車葉片）：不在場景樹內時保持靜止
func _spin(m: MeshKit, at: Vector3, yaw: float, sec: float, mat: Material, a0: float) -> void:
	var n: MeshInstance3D = v._node(m.commit(), mat); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.position = at; n.rotation = Vector3(0, yaw, a0)
	if n.is_inside_tree(): n.create_tween().set_loops().tween_property(n, "rotation:z", TAU, sec).as_relative()
func _dunes(m: MeshKit, rng: RandomNumberGenerator, mats: Dictionary) -> void:
	var sea := MeshKit.new(); var W := Color(.80,.82,.82); var y := -1.6; var xs := [-3200.0, -1400.0, -500.0, 0.0, 500.0, 1400.0, 3200.0]; var fs := [128.0, 260.0, 560.0, 1200.0, 2800.0]
	for i in xs.size() - 1: for j in fs.size() - 1: sea.quad(far(xs[i], fs[j], y), far(xs[i + 1], fs[j], y), far(xs[i + 1], fs[j + 1], y), far(xs[i], fs[j + 1], y), Color.WHITE)
	_water(mats, sea, 1.0, Color(.05,.36,.42))
	for q in [[166.0, 3.2, 0.0], [181.0, 1.8, 2.0], [204.0, 1.3, 4.1]]:      # 岸邊的浪花
		var last := []
		for i in 121:
			var x := -900.0 + i * 15.0; var f: float = q[0] + 5.0 * sin(x * .017 + q[2]) + 3.0 * sin(x * .045 + q[2] * 2.0); var w: float = q[1] * maxf(0.0, .55 + .6 * sin(x * .031 + q[2] * 3.0)); var row := [far(x, f, y + .16), far(x, f + w, y + .16)]
			if last.size() and w > .1: m.quad(last[0], row[0], row[1], last[1], Color(.78,.82,.82), PLAIN)
			last = row
	# 沙灘小屋與陽傘
	var K := [Color(.62,.14,.08), Color(.06,.34,.46), Color(.72,.46,.08), Color(.12,.40,.26), Color(.66,.30,.36)]
	for i in 11:
		var x := -250.0 + i * 12.0; var p := far(x, 128, 0); p.y = land(p.x, p.z, 128.0) - .3; var c: Color = K[i % 5]; m.box(p + Vector3(0, 2.6, 0), Vector3(6, 4.6, 6), c, PLAIN); m.box(p + Vector3(0, 2.2, _d * 3.05), Vector3(1.8, 3.4, .1), W, PLAIN)
		for s: float in [-1.0, 1.0]: m.quad(p + Vector3(s * 3.6, 4.6, -3.6), p + Vector3(s * 3.6, 4.6, 3.6), p + Vector3(0, 7.4, 3.6), p + Vector3(0, 7.4, -3.6), W, PLAIN); m.tri(p + Vector3(-3, 4.9, s * 3.02), p + Vector3(3, 4.9, s * 3.02), p + Vector3(0, 7.2, s * 3.02), c, PLAIN)
	for i in 34:
		var f := rng.randf_range(118, 150); var p := far(rng.randf_range(-90, 330), f, 0); p.y = land(p.x, p.z, f); var c: Color = K[rng.randi() % 5]; m.tube([p, p + Vector3(0, 3.0, 0)], .07, 3, W, PLAIN)
		for k in 8: var a := TAU * k / 8; var b := TAU * (k + 1) / 8; m.tri(p + Vector3(0, 3.5, 0), p + Vector3(cos(b) * 2.3, 2.7, sin(b) * 2.3), p + Vector3(cos(a) * 2.3, 2.7, sin(a) * 2.3), c if k % 2 else W, PLAIN)
	# 沙丘上的芒草叢與防沙柵欄
	var g := MeshKit.new()
	for i in 16: var a := rng.randf() * TAU; var e := Vector3(cos(a), 0, sin(a)); var s := Vector3(-e.z, 0, e.x) * .07; var h := rng.randf_range(.8, 1.5); g.tri(e * .18 - s, e * .18 + s, e * rng.randf_range(.5, 1.0) + Vector3(0, h, 0), Color(.23,.26,.085, .5).lerp(Color(.40,.36,.15, .5), rng.randf()))
	var tuft := g.commit(); var xf := {}; var c: Object = v.course
	for i in 1500:
		var rem := rng.randf() * float(c.lap); var o := 20.0 + 110.0 * pow(rng.randf(), 1.6); var p: Vector3 = v.point(rem, c.width + o)
		if p.z * _d > -30.0 or beyond(p) > 110.0 or _noise.get_noise_2d(p.x * 5.0, p.z * 5.0) < -.05: continue
		p.y = v.surface_y(rem, c.width + o) - .1; var k := int(rem / c.lap * 8.0); if not xf.has(k): xf[k] = [] as Array[Transform3D]
		var s := rng.randf_range(.8, 1.7); xf[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	for k in xf: v._multi(tuft, xf[k], mats.foliage, 260.0, true).name = "Tuft_%d" % k
	for q in [[-330.0, 74.0], [-60.0, 88.0], [190.0, 70.0]]:
		for i in 26: var f: float = q[1] + 5.0 * sin(i * .3); var p := far(q[0] + i * 4.0, f, 0); p.y = land(p.x, p.z, f); m.box(p + Vector3(0, .6, 0), Vector3(.35, 1.9, .16), Color(.33,.23,.13), PLAIN); m.box(p + Vector3(0, .5, 0), Vector3(3.9, .9, .07), Color(.42,.31,.18), PLAIN)
	# 近海風車
	for i in 7:
		var p := far(-520 + i * 175, 430 + 60 * sin(i * 2.0), y); var H := 92.0; m.tube([p, p + Vector3(0, H * .5, 0), p + Vector3(0, H, 0)], 2.2, 7, W, PLAIN); m.box(p + Vector3(0, H, 0), Vector3(4, 4, 9), W, PLAIN); m.tube([p, p + Vector3(0, 7, 0)], 3.6, 8, Color(.75,.50,.05), PLAIN); var b := MeshKit.new()
		for k in 3: var a := TAU * k / 3; var e := Vector3(cos(a), sin(a), 0); var s := Vector3(-e.y, e.x, 0); b.quad(e * 1.5 - s * 1.2, e * 9.0 - s * 2.6, e * 9.0 + s * .8, e * 1.5 + s * .8, W, PLAIN); b.tri(e * 9.0 - s * 2.6, e * 46.0, e * 9.0 + s * .8, W, PLAIN); b.quad(e * 1.5 + s * .8, e * 9.0 + s * .8, e * 9.0 - s * 2.6, e * 1.5 - s * 1.2, W, PLAIN); b.tri(e * 9.0 + s * .8, e * 46.0, e * 9.0 - s * 2.6, W, PLAIN)
		b.tube([Vector3(0, 0, -1.6), Vector3(0, 0, 1.6)], 1.7, 7, W, PLAIN); _spin(b, p + Vector3(0, H, _d * 6.2), 0.0, 7.5, mats.structure, i * .7)
	for i in 9: _sail(m, rng, far(rng.randf_range(-420, 520), rng.randf_range(230, 420), y), K[rng.randi() % 5])
	# 岬角、燈塔與遠方海岸
	_hill(m, far(560, 380, y), 190, 40, Color(.33,.27,.17), rng); m.tube([far(520, 372, 28), far(520, 372, 58)], 3.6, 10, W, PLAIN); m.tube([far(520, 372, 40), far(520, 372, 47)], 3.75, 10, Color(.62,.08,.05), PLAIN); m.tube([far(520, 372, 58), far(520, 372, 62)], 2.4, 8, Color(1,.85,.45), 7); m.tube([far(520, 372, 62), far(520, 372, 66)], 1.4, 8, Color(.62,.08,.05), PLAIN)
	for q in [[-1500, 1900, 620, 110], [-700, 2200, 520, 80], [1500, 1700, 640, 140]]: _hill(m, far(q[0], q[1], y), q[2], q[3], Color(.18,.25,.20), rng)
	# 高空的風箏
	for i in 5:
		var p := far(-180 + i * 95, 150, 46 + 13 * sin(i * 2.3)); var c0: Color = K[i]; var s := 4.0; for z: float in [0.0, .1]: m.tri(p + Vector3(-s, 0, z), p + Vector3(s, 0, z), p + Vector3(0, s, z), c0, PLAIN); m.tri(p + Vector3(s, 0, z), p + Vector3(-s, 0, z), p + Vector3(0, -s * 1.7, z), W, PLAIN)
		for k in 5: m.box(p + Vector3(sin(k * 1.1) * 1.2, -s * 1.7 - 1.6 * k, 0), Vector3(1.1, .6, .1), c0, PLAIN)
func _sail(m: MeshKit, rng: RandomNumberGenerator, p: Vector3, col: Color) -> void:
	var h := rng.randf_range(12, 18); var a := rng.randf_range(-.5, .5) + PI * float(rng.randi() % 2); var b := Basis(Vector3.UP, a); var W := Color(.80,.82,.82); hull(m, p, a, h * .8, h * .22, 1.3, W)
	m.tube([p, p + Vector3(0, h, 0)], .10, 4, W, PLAIN); m.tri(p + b * Vector3(-.1, 1.8, 0), p + b * Vector3(-h * .36, 1.9, .6), p + Vector3(0, h * .97, 0), col, PLAIN); m.tri(p + b * Vector3(.2, 1.6, 0), p + b * Vector3(h * .36, 1.6, .4), p + Vector3(0, h * .85, 0), W, PLAIN)

# ---------- 北原 ----------
func _plain(m: MeshKit, rng: RandomNumberGenerator, mats: Dictionary) -> void:
	var c: Object = v.course; var W := Color(.80,.81,.80); var RED := Color(.42,.070,.045)
	# 防風林：一排排針葉樹，把平原切成田塊
	var xf := {}; var tm := MeshKit.new()
	for q in [[1.2, 6.0, 2.9], [4.6, 10.0, 2.2], [8.2, 14.5, 1.4]]: for i in 6: var a := TAU * i / 6; var b := TAU * (i + 1) / 6; tm.tri(Vector3(cos(b) * q[2], q[0], sin(b) * q[2]), Vector3(cos(a) * q[2], q[0], sin(a) * q[2]), Vector3(0, q[1], 0), Color(.042,.100,.052, q[0] / 14.5).lightened(.02 * i))
	var tree := tm.commit(); var put := func(p: Vector3, s: float) -> void:
		var o := out_of(p); if o < 125.0 or o < 215.0 and p.z * _d > 0.0: return
		p.y = land(p.x, p.z, o) - .5; var k := int(fposmod(atan2(p.z, p.x - _cx), TAU) / TAU * 8.0); if not xf.has(k): xf[k] = [] as Array[Transform3D]
		xf[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(.9, 1.25), s)), p))
	for q in [[0, 150], [1, -560], [1, 620], [0, 330], [1, -180], [1, 260], [0, 560], [0, -430], [0, -620], [0, 820]]:
		for i in 150:
			if rng.randf() < .10: continue
			var u := -900.0 + i * 12.0; put.call(far(u, q[1]) if q[0] == 0 else far(q[1], u), rng.randf_range(.8, 1.35))
	for i in 5:      # 小樹林
		var o := far(rng.randf_range(-800, 800), rng.randf_range(230, 800)); for k in 46: put.call(o + Vector3(rng.randfn(0, 34), 0, rng.randfn(0, 22)), rng.randf_range(.8, 1.5))
	for k in xf: v._multi(tree, xf[k], mats.foliage, 0.0, true).name = "Forest_%d" % k
	# 牧場：紅色穀倉、筒倉、草捲與白柵欄
	for q in [[-250.0, 96.0, .25, 1.0], [-120.0, 235.0, -.3, 1.2], [215.0, 104.0, -.2, 1.0], [400.0, 260.0, .4, 1.3]]:
		m.xf = Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * q[3]), far(q[0], q[1])); var L := 13.0; var D := 8.0
		m.box(Vector3(0, 4, 0), Vector3(L * 2, 8, D * 2), RED, PLAIN)
		for s: float in [-1.0, 1.0]:      # 折線形的穀倉屋頂
			m.quad(Vector3(-L - .8, 7.4, s * (D + .9)), Vector3(L + .8, 7.4, s * (D + .9)), Vector3(L + .8, 12.6, s * D * .56), Vector3(-L - .8, 12.6, s * D * .56), Color(.20,.22,.25), PLAIN); m.quad(Vector3(-L - .8, 12.6, s * D * .56), Vector3(L + .8, 12.6, s * D * .56), Vector3(L + .8, 15.2, 0), Vector3(-L - .8, 15.2, 0), Color(.25,.27,.30), PLAIN)
			var X := s * L * 1.001; m.quad(Vector3(X, 8, -D), Vector3(X, 8, D), Vector3(X, 12.6, D * .56), Vector3(X, 12.6, -D * .56), RED, PLAIN); m.tri(Vector3(X, 12.6, -D * .56), Vector3(X, 12.6, D * .56), Vector3(X, 15.2, 0), RED, PLAIN)
			m.box(Vector3(X, 3, 0), Vector3(.3, 6, 6.4), W, PLAIN); m.box(Vector3(X, 3, 0), Vector3(.5, 5.2, 5.6), RED * .8, PLAIN); m.box(Vector3(X, 11, 0), Vector3(.4, 2.2, 2.2), W, PLAIN); m.box(Vector3(X, 7.7, 0), Vector3(.35, .5, D * 2), W, PLAIN)
			for e: float in [-9.0, -4.5, 0.0, 4.5, 9.0]: m.box(Vector3(e, 4.6, s * D), Vector3(1.9, 2.0, .3), W, PLAIN); m.box(Vector3(e, 4.6, s * D), Vector3(1.4, 1.5, .42), Color(.07,.09,.11), PLAIN)
		for e: float in [18.5, 25.0]: m.tube([Vector3(e, 0, -2), Vector3(e, 17, -2)], 3.0, 12, Color(.60,.62,.63), PLAIN); m.tube([Vector3(e, 17, -2), Vector3(e, 18.6, -2), Vector3(e, 19.6, -2)], 2.4, 10, Color(.10,.24,.40), PLAIN); for h in [4, 8, 12, 16]: m.tube([Vector3(e, h, -2), Vector3(e, h + .4, -2)], 3.08, 12, Color(.45,.47,.48), PLAIN)
		m.xf = Transform3D.IDENTITY
	for i in 70: var p := far(rng.randf_range(-420, 420), rng.randf_range(52, 90)); m.xf = Transform3D(Basis(Vector3.UP, rng.randf_range(-.5, .5)), p + Vector3(0, .8, 0)); m.disc(Vector3.ZERO, .85, 1.5, [Color(.46,.36,.15), Color(.70,.72,.70)][int(i % 4 == 0)]); m.xf = Transform3D.IDENTITY
	for f in [48.0, 92.0]:
		for h in [.55, 1.15]: m.box(far(0, f, h), Vector3(860, .14, .07), W, PLAIN)
		for i in 108: m.box(far(-430 + i * 8, f, .7), Vector3(.16, 1.5, .16), W, PLAIN)
	# 帶雪的火山與遠方山脈
	_peak(m, far(-300, 2300, -20), 1050, 520, rng, .46); _peak(m, far(420, 2700, -20), 760, 330, rng, .60)
	for q in [[-1500, 2300, 800, 240], [1250, 2400, 760, 250], [1900, 2000, 700, 200], [-2100, 1800, 700, 190]]: _peak(m, far(q[0], q[1], -20), q[2], q[3], rng, .72)
	# 熱氣球
	for q in [[-150.0, 330.0, 105.0, Color(.72,.16,.08)], [110.0, 460.0, 150.0, Color(.08,.34,.58)], [330.0, 390.0, 88.0, Color(.80,.52,.08)]]:
		var o := far(q[0], q[1], q[2]); var last := []; var prof := [[-13.0, 1.6], [-8.0, 5.6], [-2.0, 9.6], [4.0, 10.6], [9.0, 8.2], [12.0, 4.0], [12.8, .1]]
		for r: Array in prof:
			var row := []; for k in 13: var a := TAU * k / 12; row.append(o + Vector3(cos(a) * r[1], r[0], sin(a) * r[1]))
			if last.size(): for k in 12: m.quad(last[k], last[k + 1], row[k + 1], row[k], q[3] if k % 2 else W, PLAIN)
			last = row
		m.box(o - Vector3(0, 18, 0), Vector3(2.4, 2.0, 2.4), Color(.30,.19,.09), PLAIN); for e in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]: m.tube([o + e * 1.1 - Vector3(0, 17, 0), o + e * 1.1 - Vector3(0, 13, 0)], .08, 3, Color(.2,.2,.2), PLAIN)
## 火山錐：內凹的山坡，cap 以上（佔高度比例）積雪，雪線參差
func _peak(m: MeshKit, at: Vector3, r: float, h: float, rng: RandomNumberGenerator, cap: float) -> void:
	var n := 64; var rows := []; var gul := []; var K := 17; var ph := rng.randf() * TAU
	for i in n: gul.append(.55 * sin(i * TAU / n * 9.0 + ph) + .30 * sin(i * TAU / n * 17.0 + ph * 2.0) + rng.randf_range(-.25, .25))
	for k in K:
		var u := k / float(K - 1); var row := []; var q := pow(1.0 - u, 1.55) * .94 + .06
		for i in n: var a := TAU * i / n; var w: float = 1.0 + gul[i] * .13 * sin(u * PI) ; row.append(at + Vector3(cos(a) * r * q * w, h * (u - (.03 * gul[(i * 3) % n] if k == K - 1 else 0.0)), sin(a) * r * q * w * .6))
		rows.append(row)
	for k in K - 1:
		for i in n:
			var j := (i + 1) % n; var u := (k + .5) / (K - 1); var col := Color(.115,.165,.110).lerp(Color(.20,.215,.255), smoothstep(.12, .45, u)); col = col.lerp(Color(.66,.71,.79), smoothstep(cap - .02, cap + .05, u + gul[i] * .16)) * (1.0 + .05 * gul[(i + 1) % n])
			m.quad(rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i], col, PLAIN)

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
