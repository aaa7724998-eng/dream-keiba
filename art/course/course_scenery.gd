class_name CourseScenery
extends RefCounted
## 日本各賽場的外觀：看台配色與屋頂、樹種、周邊街區、河海與遠山。CourseVisual.build() 會自動使用，不需另外呼叫。
## 地標依真實方位擺放（富士山往終點直線方向挪近 11 度，直式畫面才入鏡）：head 是終點直線的羅盤方位（由國土地理院空拍圖量出），bearing 是從賽場看過去的方位角。
## 遠山的方位正確，高度約放大 2 倍，手機直式畫面才看得清楚。看板、商標、文字都是自創的。

## seat 座椅兩色、wall 牆、roof 屋頂、trim 屋簷飾條、style 屋頂造型、trees 樹種（見 CourseVisual._tree）、hue 闊葉樹顏色
## town 街區密度 0 到 1、tall 中高樓數量、roofs 民宅屋頂、clear 對面直線外不放房子與樹的帶狀範圍、rise 地平線附近的丘陵高度
const THEME := {
	"東京": {id = "tokyo", head = 267.0, seat = [Color("3f8f6b"), Color("e9ede6")], wall = Color(.78,.79,.78), roof = Color(.50,.52,.53), trim = Color(.04,.26,.16), style = "truss", trees = [0, 0, 5, 1], hue = [Color(.085,.170,.040)], town = .9, tall = 46, roofs = "jp", clear = [[56.0, 86.0]], rise = 30.0},
	"中山": {id = "nakayama", head = 12.0, seat = [Color("4a78b8"), Color("eef1f4")], wall = Color(.82,.83,.83), roof = Color(.76,.78,.79), trim = Color(.05,.16,.40), style = "flat", trees = [0, 5, 1, 0], hue = [Color(.120,.190,.045)], town = .85, tall = 26, roofs = "jp", clear = [[196.0, 222.0]], rise = 26.0},
	"京都": {id = "kyoto", head = 50.0, seat = [Color("7c5a86"), Color("e8dcc4")], wall = Color(.60,.57,.52), roof = Color(.25,.25,.26), trim = Color(.36,.20,.09), style = "eaves", trees = [0, 1, 5, 6], hue = [Color(.095,.180,.045), Color(.130,.190,.050)], town = .55, tall = 12, roofs = "jp", clear = [[44.0, 262.0]], rise = 60.0},
	"阪神": {id = "hanshin", head = 293.0, seat = [Color("d98aa0"), Color("f4ece6")], wall = Color(.80,.79,.76), roof = Color(.84,.85,.85), trim = Color(.62,.24,.34), style = "fan", trees = [0, 1, 6, 6, 0], hue = [Color(.110,.190,.045), Color(.150,.215,.070)], town = 1.0, tall = 60, roofs = "jp", clear = [], rise = 30.0},
	"中京": {id = "chukyo", head = 233.0, seat = [Color("c8553d"), Color("f1ead8")], wall = Color(.80,.80,.79), roof = Color(.80,.82,.83), trim = Color(.56,.07,.05), style = "wing", trees = [0, 1, 0, 5], hue = [Color(.080,.160,.042)], town = .7, tall = 14, roofs = "jp", clear = [], rise = 46.0},
	"新潟": {id = "niigata", head = 243.0, seat = [Color("5a9fc4"), Color("f2f5f6")], wall = Color(.84,.86,.87), roof = Color(.86,.88,.89), trim = Color(.06,.30,.50), style = "arch", trees = [0, 2, 1, 0], hue = [], town = .10, tall = 0, roofs = "jp", clear = [[30.0, 67.0], [196.0, 220.0]], rise = 4.0},
	"福島": {id = "fukushima", head = 22.0, seat = [Color("e58f7a"), Color("f5ebdc")], wall = Color(.80,.77,.72), roof = Color(.60,.62,.62), trim = Color(.55,.20,.12), style = "flat", trees = [0, 1, 1, 5], hue = [Color(.100,.185,.050)], town = .95, tall = 30, roofs = "jp", clear = [[228.0, 330.0]], rise = 60.0},
	"小倉": {id = "kokura", head = 161.0, seat = [Color("4aa39a"), Color("f0ede0")], wall = Color(.81,.82,.80), roof = Color(.85,.86,.85), trim = Color(.05,.34,.34), style = "shell", trees = [0, 1, 5, 4], hue = [Color(.100,.185,.045)], town = .8, tall = 40, roofs = "jp", clear = [[16.0, 208.0]], rise = 50.0},
	"札幌": {id = "sapporo", head = 1.0, seat = [Color("6a8f4e"), Color("eef0ea")], wall = Color(.55,.47,.40), roof = Color(.22,.30,.34), trim = Color(.62,.44,.20), style = "gable", trees = [2, 3, 3, 0], hue = [Color(.150,.230,.060)], town = .85, tall = 34, roofs = "north", clear = [], rise = 14.0},
	"函館": {id = "hakodate", head = 129.0, seat = [Color("3f74a8"), Color("f3f5f5")], wall = Color(.86,.87,.87), roof = Color(.82,.85,.87), trim = Color(.05,.20,.42), style = "wave", trees = [2, 0, 1, 2], hue = [], town = .85, tall = 10, roofs = "north", clear = [[268.0, 4000.0]], rise = 40.0},
	"大井": {id = "ooi", head = 58.0, seat = [Color("5b52a8"), Color("dcb45c")], wall = Color(.40,.42,.47), roof = Color(.20,.21,.25), trim = Color(.62,.42,.10), style = "neon", trees = [0, 1, 0], hue = [], town = .35, tall = 90, roofs = "jp", clear = [[36.0, 176.0]], rise = 6.0},
}
const PLAIN := 9                  ## 遠景素面：夜間照明燈照不到
const GLASS := 2
const TURF_BAND := 26.0           ## 泥地賽時，外側草地跑道佔的寬度
const W := Color(.80,.82,.82)
## 目前的月份（1 到 12，0 為不指定）。比賽開始前設定，影響花季、紅葉與山頂積雪
static var month := 0
static func has_turf(n: String) -> bool: return n != "大井"

var v: Node3D                     ## CourseVisual
var t: Dictionary
var rng := RandomNumberGenerator.new()
var mid := Vector3.ZERO           ## 場地中心
var homes := PackedVector3Array() ## 民宅與馬房的位置，供檢查
var _m := MeshKit.new()
var _d := 1.0
var _ring := PackedVector2Array() ## 外欄的輪廓
var _bo := Vector3.ZERO           ## 對面直線外欄的中點
var _be := Vector3.RIGHT          ## 沿對面直線（x 為正的方向）
var _bn := Vector3.FORWARD        ## 對面直線往場外
var _noise := FastNoiseLite.new()

func _init(visual: Node3D) -> void:
	v = visual; t = THEME.get(v.course.name, THEME["東京"]); _d = v.course.dir; rng.seed = hash(t.id); _noise.frequency = .0026; _noise.fractal_octaves = 3; _noise.seed = 4
	for i in 56: var p: Vector3 = v.point(v.course.lap * i / 56.0, v._sw); _ring.append(Vector2(p.x, p.z)); mid += p / 56.0
	mid.y = 0.0; var m: float = (v.back.x + v.back.y) * .5; _bo = v.point(m, v._sw) * Vector3(1, 0, 1); _be = (v.point(m + 5.0, 0.0) - v.point(m - 5.0, 0.0)) * Vector3(1, 0, 1); _be = _be.normalized() * signf(_be.x); _bn = Vector3(_be.z, 0, -_be.x); if _bn.dot(_bo - mid) < 0.0: _bn = -_bn
	t = t.duplicate(); _season()
## 花季與紅葉：只換顏色
func _season() -> void:
	t.snowline = .62 if month in [6, 10] else (1.3 if month in [7, 8, 9] else .52); var o: Array = t.hue.duplicate(); var mix: Array = t.trees.duplicate()
	if t.id == "hanshin" and month in [3, 4]: o[1] = Color(.62,.36,.42)      # 沿外圈的櫻花
	elif month in [3, 4] and t.id in ["nakayama", "fukushima", "kyoto"]: mix.append(5 + o.size()); o.append(Color(.60,.36,.42))
	elif month in [10, 11, 12] and t.id in ["tokyo", "kyoto", "nakayama", "hanshin", "fukushima", "chukyo"]:
		o = [Color(.42,.27,.035), Color(.36,.115,.030)]; mix = [0, 5, 6, 1, 5] if month == 11 or t.id != "tokyo" else mix
	if o.size() > 2: o = [o[0], o[-1]]; mix = mix.map(func(k: int) -> int: return mini(k, 6))
	t.hue = o; t.trees = mix

# ---------- 位置 ----------
## 對面直線外欄外 f 公尺、沿直線 u 公尺
func far(u: float, f: float, y := 0.0) -> Vector3: return _bo + _be * u + _bn * f + Vector3(0, y, 0)
func beyond(p: Vector3) -> float: return (p - _bo).dot(_bn)
## 羅盤方位 b（度）的世界方向
func compass(b: float) -> Vector3: var a := deg_to_rad(b - t.head); return Vector3(cos(a), 0, sin(a))
func at(b: float, dist: float, y := 0.0) -> Vector3: return mid + compass(b) * dist + Vector3(0, y, 0)
## 離外欄多遠，場內為負值
func out_of(p: Vector3) -> float:
	var q := Vector2(p.x, p.z); var best := INF; var inside := Geometry2D.is_point_in_polygon(q, _ring)
	for i in _ring.size(): best = minf(best, Geometry2D.get_closest_point_to_segment(q, _ring[i], _ring[(i + 1) % _ring.size()]).distance_squared_to(q))
	return sqrt(best) * (-1.0 if inside else 1.0)
## 場外地形的高度。out 為離外欄的公尺
func land(x: float, z: float, out: float) -> float:
	if out <= 380.0 and t.id != "hakodate": return 0.0
	var h: float = smoothstep(420.0, 1000.0, out) * t.rise * (.55 + .75 * _noise.get_noise_2d(x, z))
	if t.id == "hakodate": var f := beyond(Vector3(x, 0, z)); return h * (1.0 - smoothstep(60.0, 260.0, f)) - 9.0 * smoothstep(300.0, 360.0, f)
	return h
## 看台後方的停車場、圍場與廣場
func _plaza(p: Vector3, out: float) -> bool: return p.z * _d > 0.0 and p.x > -v._stand_a() - 60.0 and p.x < -v._stand_b() + 210.0 and out < 190.0
func _open(p: Vector3, m := 0.0) -> bool:
	var f := beyond(p)
	for q in t.clear: if f > q[0] - m and f < q[1] + m: return false
	return not v.in_chute(p, 10.0)
func tree_ok(p: Vector3) -> bool: return _open(p, 3.0)

# ---------- 建立 ----------
func build(mats: Dictionary) -> void:
	var s: ShaderMaterial = mats.structure; s.set_shader_parameter("seat_a", t.seat[0]); s.set_shader_parameter("seat_b", t.seat[1])
	mats.ground.set_shader_parameter("town", 0.0 if t.id == "niigata" else 1.0); mats.ground.set_shader_parameter("fields", float(t.id == "niigata")); mats.ground.set_shader_parameter("town_from", 62.0 if t.id == "niigata" else 52.0); mats.sky.set_shader_parameter("city", {"ooi": 1.0, "tokyo": .8, "hanshin": .7, "kokura": .6, "sapporo": .6, "niigata": .15}.get(t.id, .35))
	_infield(mats); call("_" + t.id, mats); _houses(mats); _midrise(); _roof(_m)
	var n: MeshInstance3D = v._node(_m.commit(), s); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Scenery"

## 民宅：沿外欄一排排往外，每三排留一條路。頂點少，依方向分組讓鏡頭外的不畫
func _houses(mats: Dictionary) -> void:
	if t.town <= 0.0: return
	var kinds := [_house(0), _house(1), _house(2), _house(3)]; var xf := {}; var lap: float = v.course.lap
	for row in 13:
		var out := 66.0 + row * 13.5 + float(row / 2) * 6.0 + maxf(0.0, row - 7.0) * 9.0; var rem := rng.randf() * 12.0
		while rem < lap:
			var r: float = v._radius(rem); rem += rng.randf_range(12.0, 17.0) * (r / (r + v._sw + out) if r > 0.0 else 1.0) * (1.0 + row * .05)
			if rng.randf() > t.town * (1.0 - row * .02) or fposmod(rem, 96.0) < 7.0 or rem >= lap: continue
			var x: Transform3D = v.place(rem, v._sw + out + rng.randf_range(-1.6, 1.6)); var p := x.origin; p.y = 0.0
			if _plaza(p, out) or not _open(p, 9.0) or out_of(p) < 58.0: continue
			homes.append(p); var s := rng.randf_range(.85, 1.2); var key := Vector2i(int(fposmod(atan2(p.z - mid.z, p.x - mid.x), TAU) / TAU * 9.99), rng.randi() % 4); if not xf.has(key): xf[key] = [] as Array[Transform3D]
			xf[key].append(Transform3D(Basis(Vector3.UP, atan2(x.basis.z.x, x.basis.z.z) + PI * .5 * float(rng.randi() % 2)).scaled(Vector3(s, s * rng.randf_range(.9, 1.15), s)), p))
	for k: Vector2i in xf: v._multi(kinds[k.y], xf[k], mats.structure, 0.0).name = "Houses_%d_%d" % [k.x, k.y]
const ROOFS := {"jp": [Color(.105,.110,.125), Color(.175,.125,.095), Color(.085,.115,.155), Color(.215,.205,.190)], "north": [Color(.060,.150,.280), Color(.330,.065,.045), Color(.250,.255,.260), Color(.075,.210,.150)]}
func _house(k: int) -> ArrayMesh:
	var m := MeshKit.new(); var wall: Color = [Color(.37,.34,.29), Color(.42,.42,.40), Color(.30,.27,.23), Color(.34,.36,.38)][k]; var roof: Color = ROOFS[t.roofs][k]; var a := 5.0; var b := 3.9; var h := 5.6; var top := 8.0 if t.roofs == "jp" else 9.4; var e := .7
	m.box(Vector3(0, h * .5, 0), Vector3(a * 2, h, b * 2), wall, PLAIN)
	for s: float in [-1.0, 1.0]:
		m.quad(Vector3(-a - e, h - .3, s * (b + e)), Vector3(a + e, h - .3, s * (b + e)), Vector3((a + e) * (.45 if k % 2 else 1.0), top, 0), Vector3(-(a + e) * (.45 if k % 2 else 1.0), top, 0), roof, PLAIN)
		if k % 2: m.tri(Vector3(s * (a + e), h - .3, -b - e), Vector3(s * (a + e), h - .3, b + e), Vector3(s * (a + e) * .45, top, 0), roof * .9, PLAIN)
		else: m.tri(Vector3(s * a, h - .1, -b), Vector3(s * a, h - .1, b), Vector3(s * a, top - .2, 0), wall, PLAIN)
		for y: float in [1.0, 3.5]:
			for x: float in [-2.6, 1.8]: m.quad(Vector3(x - .9, y, s * (b + .04)), Vector3(x + .9, y, s * (b + .04)), Vector3(x + .9, y + 1.3, s * (b + .04)), Vector3(x - .9, y + 1.3, s * (b + .04)), Color.WHITE, GLASS, [Vector2(k * 9.1 + x + 3.7, y * 3.0 + s), Vector2(k * 9.1 + x + 4.9, y * 3.0 + s), Vector2(k * 9.1 + x + 4.9, y * 3.0 + s + 1.4), Vector2(k * 9.1 + x + 3.7, y * 3.0 + s + 1.4)])
	return m.commit()
func _midrise() -> void:
	var tone := [Color(.48,.46,.42), Color(.53,.53,.52), Color(.40,.36,.32), Color(.42,.45,.48)]; var made := 0; var tries := 0
	while made < t.tall and tries < 900:
		tries += 1; var rem := rng.randf() * float(v.course.lap); var out := rng.randf_range(95.0, 420.0); var x: Transform3D = v.place(rem, v._sw + out); var p := x.origin * Vector3(1, 0, 1)
		if _plaza(p, out) or not _open(p, 16.0): continue
		made += 1; tower(_m, p, Vector3(rng.randf_range(14, 40), rng.randf_range(14, 30) + out * .05, rng.randf_range(11, 14)), atan2(x.basis.z.x, x.basis.z.z) + PI * .5, tone[rng.randi() % 4], rng.randf())

# ---------- 共用零件 ----------
## 高樓：四面帶公尺座標的牆與屋頂。頂點色 alpha 是每棟的亂數
func tower(m: MeshKit, o: Vector3, size: Vector3, yaw: float, col: Color, id: float) -> void:
	var b := Basis(Vector3.UP, yaw); var h := size * .5; var u := id * 900.0; col.a = id; var c := [Vector3(-h.x, 0, -h.z), Vector3(h.x, 0, -h.z), Vector3(h.x, 0, h.z), Vector3(-h.x, 0, h.z)]; var up := Vector3(0, size.y, 0)
	for i in 4:
		var p: Vector3 = o + b * c[i]; var q: Vector3 = o + b * c[(i + 1) % 4]; var l := p.distance_to(q)
		m.quad(p, q, q + up, p + up, col, 6, [Vector2(u, 0), Vector2(u + l, 0), Vector2(u + l, size.y), Vector2(u, size.y)]); u += l
	m.quad(o + b * c[0] + up, o + b * c[1] + up, o + b * c[2] + up, o + b * c[3] + up, col * .7, PLAIN)
## 沿對面直線方向擺的長方體
func _bar(u: float, f: float, y: float, su: float, sy: float, sf: float, col: Color, kind := PLAIN) -> void:
	_m.xf = Transform3D(Basis(_be, Vector3.UP, _be.cross(Vector3.UP)), far(u, f, y)); _m.box(Vector3.ZERO, Vector3(su, sy, sf), col, kind); _m.xf = Transform3D.IDENTITY
func _strip(m: MeshKit, u0: float, u1: float, f0: float, y0: float, f1: float, y1: float, col: Color, kind := PLAIN) -> void:
	var n := maxi(1, int((u1 - u0) / 400.0)); for i in n: var a := lerpf(u0, u1, float(i) / n); var b := lerpf(u0, u1, (i + 1.0) / n); m.quad(far(a, f0, y0), far(b, f0, y0), far(b, f1, y1), far(a, f1, y1), col, kind, [Vector2(a, 0), Vector2(b, 0), Vector2(b, 1), Vector2(a, 1)])
func _water(mats: Dictionary, m: MeshKit, wave: float, deep: Color) -> MeshInstance3D:
	var w: ShaderMaterial = mats.water; w.set_shader_parameter("wave", wave); w.set_shader_parameter("deep", deep); var n: MeshInstance3D = v._node(m.commit(), w); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Water"; return n
## 與對面直線平行的河道或運河：水面略高於地面，兩岸有堤
func _river(mats: Dictionary, f0: float, f1: float, wave: float, deep: Color, bank: Color, h: float) -> void:
	var m := MeshKit.new(); var u := -1500.0
	while u < 1500.0: _strip(m, u, u + 250.0, f0 + 2.0, .35, f1 - 2.0, .35, Color.WHITE); u += 250.0
	_water(mats, m, wave, deep)
	for q in [[f0, 1.0], [f1, -1.0]]: _strip(_m, -1500, 1500, q[0] - q[1] * 5.0, 0.0, q[0], h, bank); _strip(_m, -1500, 1500, q[0], h, q[0] + q[1] * 3.0, h, bank * 1.15); _strip(_m, -1500, 1500, q[0] + q[1] * 3.0, h, q[0] + q[1] * 5.0, .2, bank * .8)
## 遠方連綿的山稜：方位 b0 到 b1，高度隨雜訊起伏，兩端漸低
func _ridge(b0: float, b1: float, dist: float, h: float, col: Color, id := 0.0, rough := .55) -> void:
	var n := maxi(8, int((b1 - b0) / 1.15)); var last := []; col *= .60
	for i in n + 1:
		var u := float(i) / n; var b := lerpf(b0, b1, u); var fine := _noise.get_noise_2d(b * 60.0 + id * 41.0, 7.0); var k := (1.0 - rough + rough * (1.0 + _noise.get_noise_2d(b * 14.0 + id * 97.0, id * 31.0) * 1.7) + fine * .16) * pow(sin(PI * clampf(u, .012, .988)), .55); var y := h * k; var z1 := _noise.get_noise_2d(b * 85.0, id * 13.0 + 3.0); var z2 := _noise.get_noise_2d(b * 70.0, id * 13.0 + 90.0)
		var row := [at(b, dist - h * 1.9, -12.0), at(b + z1, dist - h * (1.25 + z1 * .5), y * (.30 + .22 * z1)), at(b + z2, dist - h * (.60 + z2 * .5), y * (.66 + .20 * z2)), at(b, dist, y), at(b, dist + 60.0, -12.0)]
		if last.size(): for j in 3: _m.quad(last[j], row[j], row[j + 1], last[j + 1], col * (.92 + .10 * j + .16 * z2), PLAIN)
		last = row
## 山錐：內凹的山坡，cap 以上（佔高度比例）積雪，雪線參差
func _peak(o: Vector3, r: float, h: float, cap: float, low: Color, high: Color, sharp := 1.55, tip := .06, gully := .13, n := 40, K := 13) -> void:
	var rows := []; var gul := []; var ph := rng.randf() * TAU
	for i in n: gul.append(.55 * sin(i * TAU / n * 7.0 + ph) + .30 * sin(i * TAU / n * 13.0 + ph * 2.0) + rng.randf_range(-.25, .25))
	for k in K:
		var u := k / float(K - 1); var row := []; var q := pow(1.0 - u, sharp) * (1.0 - tip) + tip
		for i in n: var a := TAU * i / n; var w: float = 1.0 + gul[i] * gully * sin(u * PI); row.append(o + Vector3(cos(a) * r * q * w, h * (u - (.012 * gul[i] if k == K - 1 else 0.0)), sin(a) * r * q * w))
		rows.append(row)
	var tint := func(k: int, i: int) -> Color:
		var u := k / float(K - 1); return (low.lerp(high, smoothstep(.12, .60, u)) * .78).lerp(Color(.72,.77,.84), smoothstep(cap - .02, cap + .06, u + gul[i % n] * .15))
	for k in K - 1:      # 每個頂點各自上色，雪線才平順
		for i in n:
			var j := (i + 1) % n; var a: Vector3 = rows[k][i]; var b: Vector3 = rows[k][j]; var c: Vector3 = rows[k + 1][j]; var d: Vector3 = rows[k + 1][i]; var nn := (c - a).cross(b - a); var A: Color = tint.call(k, i); var B: Color = tint.call(k, j); var C: Color = tint.call(k + 1, j); var D: Color = tint.call(k + 1, i)
			for q in [[a, A], [b, B], [c, C], [a, A], [c, C], [d, D]]: _m._put(q[0], nn, q[1], Vector2.ZERO, PLAIN)
const GREEN := Color(.085,.135,.070)
const ROCK := Color(.165,.180,.200)
## 一群樹（針葉或闊葉）撒在圓形範圍
func _wood(mats: Dictionary, spots: Array, id: String, col := Color(.055,.115,.045)) -> void:
	var tm := MeshKit.new(); tm.tube([Vector3(0, -.3, 0), Vector3(0, 4, 0)], .3, 4, Color(.10,.075,.05,0)); tm.blob(Vector3(0, 6.4, 0), Vector3(3.4, 3.6, 3.4), col, rng, 6.0, 11.0, .2); tm.blob(Vector3(.9, 9.4, .3), Vector3(2.3, 2.2, 2.3), col * 1.12, rng, 6.0, 11.0, .2); var xf := {}
	for p: Vector3 in spots:
		if v.in_chute(p, 9.0): continue
		var k := int(fposmod(atan2(p.z - mid.z, p.x - mid.x), TAU) / TAU * 5.99); if not xf.has(k): xf[k] = [] as Array[Transform3D]
		var s := rng.randf_range(.75, 1.3); xf[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(.9, 1.2), s)), p))
	var tree := tm.commit(); for k in xf: v._multi(tree, xf[k], mats.foliage, 0.0, true).name = "%s_%d" % [id, k]
## 高架橋。橋面在 y，橋墩每 gap 公尺一座；cars 為真時橋側有車流
func _viaduct(f: float, y: float, wide: float, gap: float, col: Color, cars: bool, u0 := -1300.0, u1 := 1300.0) -> void:
	_bar((u0 + u1) * .5, f, y - .8, u1 - u0, 1.6, wide, col); var n := int((u1 - u0) / gap)
	for i in n: _bar(u0 + (i + .5) * gap, f, (y - 1.6) * .5, 2.2, y - 1.6, wide * .42, col * .88)
	for s: float in [-1.0, 1.0]: _strip(_m, u0, u1, f + s * wide * .5, y, f + s * wide * .5, y + 1.0, col * 1.15)
	if cars: _strip(_m, u0, u1, f - wide * .5 - .1, y + .15, f - wide * .5 - .1, y + 1.7, Color.WHITE, 8)
## 來回行駛的列車。cars 節，每節 20 公尺；車身 a、色帶 b
func _train(mats: Dictionary, f: float, y: float, cars: int, a: Color, b: Color, sec: float, long := 19.4) -> void:
	var m := MeshKit.new(); var X := Basis(_be, Vector3.UP, _be.cross(Vector3.UP)); m.xf = Transform3D(X, Vector3.ZERO)
	for i in cars:
		var x := (i - (cars - 1) * .5) * (long + .6); m.box(Vector3(x, 1.9, 0), Vector3(long, 3.0, 2.8), a, PLAIN); m.box(Vector3(x, 3.5, 0), Vector3(long * .96, .4, 2.3), a * .8, PLAIN)
		for s: float in [-1.42, 1.42]:
			m.quad(Vector3(x - long * .5, .8, s), Vector3(x + long * .5, .8, s), Vector3(x + long * .5, 1.35, s), Vector3(x - long * .5, 1.35, s), b, PLAIN)
			m.quad(Vector3(x - long * .46, 1.8, s), Vector3(x + long * .46, 1.8, s), Vector3(x + long * .46, 2.8, s), Vector3(x - long * .46, 2.8, s), Color.WHITE, GLASS, [Vector2(x, .3), Vector2(x + long, .3), Vector2(x + long, 1.5), Vector2(x, 1.5)])
	var n: MeshInstance3D = v._node(m.commit(), mats.structure); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Train"; n.position = far(120.0, f, y); n.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 20, 800))
	if n.is_inside_tree(): var tw := n.create_tween().set_loops(); tw.tween_property(n, "position", far(-1300, f, y), sec * .55).from(far(1300, f, y)); tw.tween_interval(9.0); tw.tween_property(n, "position", far(1300, f, y), sec * .55).from(far(-1300, f, y)); tw.tween_interval(14.0)
## 馬房：一排排長屋
func _barns(mats: Dictionary, spots: Array, roofs: Array) -> void:
	for x: Transform3D in spots: homes.append(x.origin)
	for k in roofs.size():
		var m := MeshKit.new(); m.box(Vector3(0, 1.8, 0), Vector3(44, 3.6, 9), Color(.40,.38,.34), PLAIN); var c: Color = roofs[k]
		for s: float in [-1.0, 1.0]: m.quad(Vector3(-22.8, 3.4, s * 5.4), Vector3(22.8, 3.4, s * 5.4), Vector3(22.8, 5.8, 0), Vector3(-22.8, 5.8, 0), c, PLAIN); m.tri(Vector3(s * 22, 3.5, -4.5), Vector3(s * 22, 3.5, 4.5), Vector3(s * 22, 5.7, 0), Color(.36,.34,.31), PLAIN)
		var xf: Array[Transform3D] = []; for i in spots.size(): if i % roofs.size() == k: xf.append(spots[i])
		if xf.size(): v._multi(m.commit(), xf, mats.structure).name = "Barns_%d" % k
func _hull(m: MeshKit, o: Vector3, yaw: float, L: float, wide: float, H: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw); var g := func(x: float, y: float, z: float) -> Vector3: return o + b * Vector3(x * L * .5, y * H, z * wide * .5)
	for s: float in [-1.0, 1.0]: m.quad(g.call(-1, 0, s * .8), g.call(.7, 0, s * .8), g.call(.75, 1, s), g.call(-1, 1, s), col, PLAIN); m.tri(g.call(.7, 0, s * .8), g.call(.93, 0, 0), g.call(1, 1.12, 0), col, PLAIN); m.tri(g.call(.7, 0, s * .8), g.call(1, 1.12, 0), g.call(.75, 1, s), col, PLAIN)
	m.quad(g.call(-1, 0, -.8), g.call(-1, 0, .8), g.call(-1, 1, 1), g.call(-1, 1, -1), col, PLAIN); m.quad(g.call(-1, 1, -1), g.call(-1, 1, 1), g.call(.75, 1, 1), g.call(.75, 1, -1), col * 1.4, PLAIN); m.tri(g.call(.75, 1, -1), g.call(.75, 1, 1), g.call(1, 1.12, 0), col * 1.4, PLAIN)
## 格子鋼塔：lv = [[高, 半徑]…]，紅白相間
func _lattice(o: Vector3, lv: Array, thick: Array, a: Color, b: Color, kind: int) -> void:
	for i in lv.size() - 1:
		for k in 4:
			var P := func(j: int, g: float) -> Vector3: return o + Vector3(cos(g) * lv[j][1], lv[j][0], sin(g) * lv[j][1])
			var u := PI * .25 + PI * .5 * k; var w := u + PI * .5; var col := a if i % 2 == 0 else b
			_m.tube([P.call(i, u), P.call(i + 1, u)], thick[i], 4, col, kind); for e in 4: _m.tube([P.call(i, u).lerp(P.call(i + 1, u), e / 4.0), P.call(i, w).lerp(P.call(i + 1, w), (e + 1) / 4.0)], thick[i] * .4, 3, col, kind)

# ---------- 內場 ----------
## 內場的水池：inset 為離內欄的距離，u0、u1 是沿長軸佔的範圍（-1 到 1）
func _lake(mats: Dictionary, inset: float, u0: float, u1: float, narrow := 1.0) -> void:
	inset = minf(inset, v._tight * .78); var L := 0.0; var P := []; var n := 64; var c: Object = v.course
	for i in n: var p: Vector3 = v.point(c.lap * i / n, -inset) * Vector3(1, 0, 1) - mid; P.append(p); L = maxf(L, absf(p.dot(_be)))
	var m := MeshKit.new(); var bank := MeshKit.new(); var cen := mid + _be * L * (u0 + u1) * .5; var Q := []; var uv := []; uv.resize(4); uv.fill(Vector2(1000.0, -400.0))
	for i in n:
		var p: Vector3 = P[i]; var x := clampf(p.dot(_be), L * u0, L * u1); var z := p.dot(_bn) * narrow; var k := 1.0 - .03 * sin(i * TAU / n * 5.0) if u1 - u0 > 1.5 else 1.0 + .07 * sin(i * TAU / n * 3.0 + 1.0); Q.append(mid + _be * x + _bn * z * k)
	for i in n: var j := (i + 1) % n; m.tri(cen + Vector3(0, .25, 0), Q[j] + Vector3(0, .25, 0), Q[i] + Vector3(0, .25, 0), Color.WHITE); var a: Vector3 = Q[i] + (Q[i] - cen).normalized() * 4.0; var b: Vector3 = Q[j] + (Q[j] - cen).normalized() * 4.0; bank.quad(Q[i] + Vector3(0, .38, 0), Q[j] + Vector3(0, .38, 0), b + Vector3(0, .02, 0), a + Vector3(0, .02, 0), Color.WHITE, 0, uv)
	_water(mats, m, .5, Color(.12,.26,.22)); v._node(bank.commit(), mats.ground)
## 內場常見的設施：馬場馬術場、低矮的休憩棟、花圃、小徑
func _infield(_mats: Dictionary) -> void:
	if t.id == "kyoto": return
	var put := func(u: float, f: float, y: float, s: Vector3, col: Color, kind := PLAIN) -> void: _m.xf = Transform3D(Basis(_be, Vector3.UP, _be.cross(Vector3.UP)), mid + _be * u + _bn * f + Vector3(0, y, 0)); _m.box(Vector3.ZERO, s, col, kind); _m.xf = Transform3D.IDENTITY
	var S := Color(.44,.36,.25); var G := Color(.36,.35,.32); var side := 1.0 if t.id in ["kokura", "sapporo"] else -1.0
	put.call(side * 95.0, 0.0, .03, Vector3(74, .10, 46), S); for z: float in [-23.0, 23.0]: put.call(side * 95.0, z, .55, Vector3(74, .12, .12), W); 
	for x: float in [-37.0, 37.0]: put.call(side * 95.0 + x, 0.0, .55, Vector3(.12, .12, 46), W)
	put.call(-side * 30.0, 14.0, .02, Vector3(150, .06, 5), G); put.call(-side * 40.0, 0.0, .02, Vector3(5, .06, 70), G)
	put.call(-side * 70.0, -12.0, 2.2, Vector3(38, 4.4, 11), Color(.70,.70,.67)); put.call(-side * 70.0, -12.0, 4.7, Vector3(41, .5, 14), t.trim); put.call(-side * 70.0, -12.0, 2.2, Vector3(34, 2.2, 11.3), Color(.10,.14,.17))
	# 花圃：每座賽場用自己的座椅色
	var K := [t.seat[0], Color(.78,.60,.12), Color(.72,.20,.26), Color(.84,.84,.80)]
	for i in 12: for j in 7: var a: float = j * .9 + i; put.call(-side * (6.0 + i * 6.0), 26.0 + 2.6 * sin(i * .8) + (j - 3) * .9, .28, Vector3(4.6 + sin(a), .5, .8), (K[(i + j / 2) % 4] as Color).srgb_to_linear() * .8 if j % 2 else Color(.07,.13,.04))

# ---------- 東京 ----------
## 對面直線外是高速公路，更遠是多摩川對岸的丘陵；一二角方向望得見富士山；三角內側有大欅樹
func _tokyo(mats: Dictionary) -> void:
	_viaduct(70.0, 11.5, 21.0, 36.0, Color(.50,.51,.51), true); _strip(_m, -1300, 1300, 59.0, 12.5, 58.6, 15.2, Color(.56,.62,.63)); for i in 60: _m.tube([far(-900 + i * 30, 80, 12.0), far(-900 + i * 30, 80, 22.0), far(-900 + i * 30, 76, 22.6)], .16, 3, Color(.55,.57,.58), PLAIN)
	_ridge(150, 232, 1900, 62, GREEN, 1.0); _ridge(205, 300, 2150, 125, Color(.135,.170,.180), 2.0); _ridge(280, 330, 2100, 90, Color(.120,.160,.150), 3.0)
	_peak(at(255, 2320, -25), 1000, 480, t.snowline, Color(.070,.105,.150), Color(.095,.110,.180), 1.75, .055, .05, 84, 26)
	var spot: Vector3 = v.point(v.back.x - 26.0, -44.0) * Vector3(1, 0, 1); _keyaki(mats, spot)
	for i in 22: var b := rng.randf_range(62, 112); var h := rng.randf_range(40, 120); tower(_m, at(b, rng.randf_range(1500, 1900)), Vector3(rng.randf_range(26, 46), h, 30), rng.randf(), Color(.50,.53,.58), rng.randf())      # 東方的副都心
	for q in [[-40.0, 300.0, 34.0], [30.0, 330.0, 30.0], [120.0, 290.0, 26.0]]: _bar(q[0], q[1], 7, 90, 14, q[2], Color(.64,.66,.67)); _bar(q[0], q[1], 14.6, 92, 1.2, q[2] + 2, Color(.30,.42,.50))      # 工廠
## 大欅：幾棵併成一叢的老樹，比其他樹高一倍
func _keyaki(mats: Dictionary, o: Vector3) -> void:
	var m := MeshKit.new(); var col := Color(.075,.155,.038) if not month in [10, 11, 12] else Color(.40,.215,.040); var bark := Color(.13,.10,.075,0)
	for q: Vector3 in [Vector3(0, 0, 0), Vector3(5.5, 0, 2.0), Vector3(-5.0, 0, 1.4)]:
		m.tube([q + Vector3(0, -.4, 0), q + Vector3(0, 5.0, 0)], .75, 7, bark)
		for i in 5: var a := TAU * i / 5 + q.x; m.tube([q + Vector3(0, 4.6, 0), q + Vector3(cos(a) * 3.0, 9.0, sin(a) * 3.0), q + Vector3(cos(a) * 5.2, 13.0, sin(a) * 5.2)], .28, 5, bark)
		for i in 7: var a := TAU * i / 6; var e := Vector3(cos(a), 0, sin(a)) * 5.2 * float(i < 6); m.blob(q + e + Vector3(0, 13.0 + 1.6 * (i % 2) if i < 6 else 18.0, 0), Vector3(4.6, 3.9, 4.6) * rng.randf_range(.9, 1.1), col, rng, 13.0, 22.0, .17)
	var xf: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, .4), o)]; v._multi(m.commit(), xf, mats.foliage, 0.0, true).name = "Keyaki"; v.tree_spots.append(o)

# ---------- 中山 ----------
## 台地上的住宅區與雜木林，對面外側有鐵路高架；看台後方是都心的高樓
func _nakayama(mats: Dictionary) -> void:
	_viaduct(209.0, 9.0, 11.0, 24.0, Color(.55,.55,.53), false); _train(mats, 209.0, 9.0, 8, Color(.66,.68,.69), Color(.72,.22,.02), 58.0); for i in 70: _bar(-1200 + i * 34, 214.5, 12.5, .3, 7, .3, Color(.40,.42,.42)); _bar(-1200 + i * 34, 209.5, 15.6, .2, .2, 10, Color(.40,.42,.42))
	var s := []; for q in [[-330.0, 95.0, 70.0], [-120.0, 78.0, 60.0], [260.0, 110.0, 80.0], [30.0, 280.0, 90.0]]: for i in 46: s.append(far(float(q[0]) + rng.randfn(0, float(q[2]) * .6), maxf(54.0, q[1] + rng.randfn(0, 16)))) 
	_wood(mats, s.filter(func(p: Vector3) -> bool: return _open(p, 4.0)), "Grove"); _ridge(0, 175, 1500, 34, GREEN, 4.0); _peak(at(13, 2300, -20), 420, 118, 1.3, Color(.10,.15,.13), Color(.16,.19,.20)); _ridge(2, 30, 2280, 58, Color(.12,.16,.16), 5.0)
	for i in 30: var h := rng.randf_range(50, 150); tower(_m, at(rng.randf_range(235, 276), rng.randf_range(1700, 2100)), Vector3(rng.randf_range(26, 46), h, 30), rng.randf(), Color(.50,.54,.60), rng.randf())
	_lattice(at(263, 1950), [[0.0, 26.0], [120.0, 15.0], [230.0, 8.0], [300.0, 3.0], [345.0, 1.0]], [3.0, 2.4, 1.6, 1.0], Color(.60,.66,.72), Color(.66,.71,.76), 10); _m.tube([at(263, 1950, 205), at(263, 1950, 218)], 17, 12, Color(.62,.67,.72), 10); _m.tube([at(263, 1950, 262), at(263, 1950, 272)], 11, 12, Color(.62,.67,.72), 10)      # 觀景電波塔
	_lake(mats, 60.0, .12, .52, .55)

# ---------- 京都 ----------
## 內場幾乎整片是水池，池心小島、噴泉與天鵝；對面外側是河堤與大河，遠處是東山連峰
func _kyoto(mats: Dictionary) -> void:
	_lake(mats, 66.0 if v.course.surface == 0 else 36.0, -.92, .92)
	var o := mid + Vector3(0, .25, 0); var isle := MeshKit.new(); var uv := []; uv.resize(3); uv.fill(Vector2(1000.0, -400.0))
	for i in 20: var a := TAU * i / 20; var b := TAU * (i + 1) / 20; isle.tri(o + Vector3(0, 1.5, 0), o + _be * cos(a) * 15.0 + _bn * sin(a) * 7.5, o + _be * cos(b) * 15.0 + _bn * sin(b) * 7.5, Color.WHITE, 0, uv); isle.tri(o + Vector3(0, 1.5, 0), o + _be * cos(b) * 15.0 + _bn * sin(b) * 7.5, o + _be * cos(a) * 15.0 + _bn * sin(a) * 7.5, Color.WHITE, 0, uv)
	v._node(isle.commit(), mats.ground); var s := []; for i in 9: s.append(o + _be * rng.randf_range(-9, 9) + _bn * rng.randf_range(-3, 3) + Vector3(0, .5, 0))
	_wood(mats, s, "Isle", Color(.065,.130,.045))
	for q: float in [-150.0, -75.0, 75.0, 150.0]:      # 噴泉
		var p := o + _be * q; for i in 10: var a := TAU * i / 10; var e := Vector3(cos(a), 0, sin(a)); _m.tube([p, p + e * 1.6 + Vector3(0, 6.5, 0), p + e * 3.6 + Vector3(0, 7.2, 0), p + e * 5.6 + Vector3(0, 0, 0)], .10, 3, Color(.80,.86,.88), PLAIN)
		_m.tube([p, p + Vector3(0, 10.5, 0)], .22, 4, Color(.84,.89,.91), PLAIN)
	_swans(mats, o)
	# 河堤：草坡、堤頂的樹列、河面與對岸
	var g := Color(.105,.150,.045); _strip(_m, -1500, 1500, 46, 0, 58, 5.0, g); _strip(_m, -1500, 1500, 58, 5.0, 65, 5.0, Color(.30,.29,.24)); _strip(_m, -1500, 1500, 65, 5.0, 80, .4, g * .9)
	s = []; for i in 150: s.append(far(-1100 + i * 15 + rng.randf_range(-5, 5), 88 + rng.randf_range(-5, 24), 0)); s.append(far(-1100 + i * 15 + rng.randf_range(-6, 6), 246 + rng.randf_range(-9, 12), 0))
	_wood(mats, s, "Bank", Color(.080,.140,.045)); _river(mats, 122, 232, .8, Color(.10,.25,.24), Color(.18,.20,.10), 1.0)
	_ridge(20, 62, 2050, 170, Color(.100,.150,.125), 6.0, .35); _ridge(40, 128, 1650, 125, GREEN, 7.0, .45); _peak(at(29, 2250, -20), 700, 265, 1.3, Color(.095,.140,.125), Color(.140,.170,.175), 1.3); _ridge(120, 206, 2100, 70, Color(.105,.150,.120), 8.0); _ridge(208, 300, 1700, 110, GREEN, 9.0, .5); _peak(at(334, 2300, -20), 760, 285, 1.3, Color(.095,.140,.130), Color(.145,.175,.180), 1.3); _ridge(300, 372, 2100, 120, Color(.105,.150,.135), 10.0)
	for i in 5: var y := [0.0, 7.0, 14.0, 20.5, 26.5][i] as float; _m.box(at(338, 620, 12 + y + 2), Vector3(7.5 - i, 4.4, 7.5 - i), Color(.40,.28,.18), PLAIN); _m.box(at(338, 620, 12 + y + 5), Vector3(14 - i * 1.6, .9, 14 - i * 1.6), Color(.13,.13,.14), PLAIN)      # 遠處的五重塔
	_m.tube([at(338, 620, 44), at(338, 620, 56)], .3, 4, Color(.45,.36,.16), PLAIN); _m.box(at(338, 620, 6), Vector3(26, 12, 26), Color(.10,.15,.07), PLAIN)
## 天鵝：三群，沿水面慢慢來回
func _swans(mats: Dictionary, o: Vector3) -> void:
	for g in 3:
		var m := MeshKit.new(); var B := Color(.88,.89,.88)
		for i in 5:
			var p := Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-5, 5)); var a := rng.randf_range(-.5, .5) + PI * float(g % 2); var e := Vector3(cos(a), 0, sin(a)); m.xf = Transform3D(Basis(e, Vector3.UP, e.cross(Vector3.UP)).scaled(Vector3.ONE * 1.7), p)
			m.blob(Vector3(0, .22, 0), Vector3(.62, .28, .32), B, rng, 0.0, .3, .04, PLAIN); m.tri(Vector3(-.45, .30, -.2), Vector3(-.45, .30, .2), Vector3(-1.0, .55, 0), B, PLAIN); m.tube([Vector3(.45, .25, 0), Vector3(.66, .55, 0), Vector3(.56, .90, 0), Vector3(.72, 1.05, 0)], .065, 5, B, PLAIN); m.tube([Vector3(.74, 1.05, 0), Vector3(.98, .98, 0)], .045, 4, Color(.80,.36,.04), PLAIN)
		var n: MeshInstance3D = v._node(m.commit(), mats.structure); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Swans_%d" % g; n.position = o + _be * [-110.0, 38.0, 120.0][g] + _bn * [-34.0, -30.0, 18.0][g]; n.visibility_range_end = 420.0
		if n.is_inside_tree(): var z := n.position; var tw := n.create_tween().set_loops().set_trans(Tween.TRANS_SINE); tw.tween_property(n, "position", z + _be * 26.0, 45.0); tw.tween_property(n, "position", z, 45.0)

# ---------- 阪神 ----------
## 緊鄰整齊的住宅與集合住宅；一二角方向是頭盔形的甲山與六甲山系，春天外圈是整排櫻花
func _hanshin(_mats: Dictionary) -> void:
	_ridge(236, 330, 2150, 235, Color(.105,.150,.125), 11.0, .30); _ridge(318, 400, 1900, 120, GREEN, 12.0, .45); _ridge(95, 130, 2250, 66, Color(.115,.155,.155), 13.0)
	_peak(at(261, 1450, -15), 300, 172, 1.3, Color(.070,.125,.055), Color(.090,.145,.065), .62, .02, .05)
	for i in 5: for j in 2: tower(_m, far(-330 + i * 62.0, 205 + j * 46.0), Vector3(48, 34 + 6 * (i % 2), 11), -atan2(_be.z, _be.x), Color(.68,.66,.62), rng.randf())      # 成排的集合住宅
	for q in [[300.0, 120.0], [345.0, 176.0]]: _bar(q[0], q[1], 5.5, 76, 11, 40, Color(.58,.62,.64)); _bar(q[0], q[1], 11.4, 78, 1.0, 42, Color(.07,.30,.46))

# ---------- 中京 ----------
## 丘陵上的郊區：樹林與住宅交錯，內場展示著紅色電車，東側有高層集合住宅
func _chukyo(mats: Dictionary) -> void:
	var s := []
	for q in [[-420.0, 120.0], [-250.0, 210.0], [-60.0, 250.0], [180.0, 175.0], [360.0, 95.0], [470.0, 230.0]]: for i in 44: var p := far(float(q[0]) + rng.randfn(0, 46), maxf(56.0, q[1] + rng.randfn(0, 26))); s.append(p)
	_wood(mats, s, "Hill"); _ridge(20, 80, 2200, 120, Color(.105,.150,.135), 14.0); _ridge(70, 235, 1350, 46, GREEN, 15.0); _peak(at(47, 2200, -15), 560, 170, 1.3, Color(.095,.145,.120), Color(.13,.165,.16), 1.2)
	for i in 7: tower(_m, at(58 + i * 4.5, 760 + 40 * (i % 3)), Vector3(24, 52 + 9 * (i % 3), 18), i * .5, Color(.68,.67,.64), rng.randf())
	var X := Basis(_be, Vector3.UP, _be.cross(Vector3.UP)); var o := mid - _be * 12.0 - _bn * 8.0      # 紅色電車
	for i in 2:
		_m.xf = Transform3D(X, o + _be * (i - .5) * 19.6); var R := Color(.52,.025,.025); _m.box(Vector3(0, 2.0, 0), Vector3(18.8, 2.7, 2.8), R, PLAIN); _m.box(Vector3(0, 3.5, 0), Vector3(17.6, .4, 2.3), Color(.45,.45,.45), PLAIN); _m.box(Vector3(0, .45, 0), Vector3(17, .6, 2.0), Color(.10,.10,.11), PLAIN)
		_m.box(Vector3(0, 2.45, 0), Vector3(16.2, 1.0, 2.86), Color(.07,.10,.12), PLAIN); for k in 8: _m.box(Vector3(-7.0 + k * 2.0, 2.45, 0), Vector3(.14, 1.05, 2.9), R, PLAIN)
	_m.xf = Transform3D(X, o); for z: float in [-.75, .75]: _m.box(Vector3(0, .1, z), Vector3(46, .16, .1), Color(.35,.33,.32), PLAIN)
	_m.xf = Transform3D.IDENTITY

# ---------- 新潟 ----------
## 開闊的水田與排水渠，外側有整排防風林；對面遠方是戴雪的飯豐與五頭連峰
func _niigata(mats: Dictionary) -> void:
	_river(mats, 37, 63, .5, Color(.09,.22,.20), Color(.10,.15,.05), 1.4)
	var s := []; for i in 190: s.append(far(-1300 + i * 13.6 + rng.randf_range(-4, 4), 73 + rng.randf_range(-2, 5)))
	for i in 170: s.append(far(rng.randf_range(-70, 190), rng.randf_range(80, 170)))
	_wood(mats, s, "Wind", Color(.050,.105,.042)); _viaduct(208.0, 5.0, 16.0, 30.0, Color(.52,.53,.52), true)
	_ridge(60, 178, 2250, 215, Color(.140,.180,.215), 16.0, .38); _ridge(112, 168, 1950, 150, Color(.105,.150,.140), 17.0, .4)
	for q in [[103, 620, 300, .42], [96, 480, 265, .46], [139, 520, 245, .56], [121, 460, 215, .60], [84, 420, 190, .60]]: _peak(at(q[0], 2300, -20), q[1], q[2], q[3] if not month in [7, 8, 9] else 1.3, Color(.125,.165,.185), Color(.200,.220,.265), 1.15)
	_ridge(222, 242, 2300, 92, Color(.130,.170,.190), 18.0, .3)
	for i in 26: var p := far(rng.randf_range(-900, 900), rng.randf_range(250, 520)); _m.box(p + Vector3(0, 3.0, 0), Vector3(16, 6, 9), Color(.60,.60,.56), PLAIN); _m.box(p + Vector3(0, 6.6, 0), Vector3(18, 1.4, 11), [Color(.10,.11,.13), Color(.07,.18,.30), Color(.28,.10,.07)][i % 3], PLAIN)      # 農舍與倉庫
	for i in 9: var p := far(-1000 + i * 250, 330, 0); _lattice(p, [[0.0, 5.0], [18.0, 2.2], [34.0, .9]], [.28, .22], W, W, PLAIN); for y: float in [22.0, 28.0]: _m.box(p + Vector3(0, y, 0), Vector3(.5, .5, 13), W, PLAIN)      # 輸電塔
	for z: float in [-6.0, 6.0]:
		for y: float in [21.5, 27.5]: for i in 8: _m.tube([far(-1000 + i * 250, 330, y) + Vector3(0, 0, z), far(-875 + i * 250, 330, y - 4.5) + Vector3(0, 0, z), far(-750 + i * 250, 330, y) + Vector3(0, 0, z)], .06, 3, Color(.2,.2,.2), PLAIN)

# ---------- 福島 ----------
## 盆地裡的市街：看台後方是吾妻連峰與信夫山，對面隔著阿武隈川是低山
func _fukushima(mats: Dictionary) -> void:
	_river(mats, 238, 320, .7, Color(.11,.25,.24), Color(.12,.17,.06), 2.2); _ridge(48, 142, 1500, 118, GREEN, 19.0, .5); _ridge(30, 165, 2150, 150, Color(.110,.150,.150), 20.0, .4)
	_peak(at(302, 900, -8), 330, 150, 1.3, Color(.065,.125,.050), Color(.085,.145,.060), .75, .10, .08); _peak(at(308, 980, -8), 300, 118, 1.3, Color(.065,.125,.050), Color(.085,.145,.060), .75, .10, .08)
	_ridge(214, 292, 2200, 250, Color(.130,.170,.195), 21.0, .30); var c: float = .60 if not month in [6, 7, 8, 9, 10] else 1.3
	for q in [[257, 640, 330], [246, 560, 300], [268, 560, 290], [227, 600, 320]]: _peak(at(q[0], 2300, -20), q[1], q[2], c, Color(.120,.160,.175), Color(.215,.215,.240), 1.25)
	_m.tube([at(250, 2060, 178), at(250, 2060, 214)], 74, 14, Color(.29,.24,.21), PLAIN)      # 火口的赤褐色山頭
	for q in [[-310.0, 96.0], [120.0, 118.0]]: _bar(q[0], q[1], 7.5, 60, 15, 15, Color(.72,.70,.66)); _bar(q[0], q[1] + 34, .06, 90, .1, 44, Color(.42,.36,.27))      # 學校與操場

# ---------- 小倉 ----------
## 對面緊接整片馬房與紫川；左右都看得到山，看台後方有單軌電車
func _kokura(mats: Dictionary) -> void:
	var b: Array = []; var yaw := atan2(_be.x, _be.z)
	for i in 13: for j in 2: b.append(Transform3D(Basis(Vector3.UP, yaw), far(-270 + i * 42.0, 46 + j * 50.0)))
	b = b.filter(func(x: Transform3D) -> bool: return not v.in_chute(x.origin, 30.0)); _barns(mats, b, [Color(.16,.17,.19), Color(.22,.19,.16)]); var s := []; for i in 90: s.append(far(-520 + i * 12, 24 + rng.randf_range(-2, 2))); s.append(far(-520 + i * 12, 126 + rng.randf_range(-3, 3)))
	_wood(mats, s, "Yard"); _river(mats, 146, 202, .7, Color(.10,.25,.24), Color(.17,.19,.10), 1.8)
	_ridge(215, 330, 1750, 150, GREEN, 22.0, .45); _ridge(250, 345, 1250, 88, Color(.070,.125,.055), 23.0, .5); _peak(at(272, 2000, -15), 640, 265, 1.3, Color(.085,.140,.080), Color(.115,.155,.110), 1.05)
	_peak(at(63, 1500, -12), 560, 275, 1.3, Color(.080,.140,.065), Color(.115,.160,.090), .95); _ridge(30, 110, 1800, 175, Color(.090,.140,.095), 24.0, .4); _ridge(120, 200, 2100, 200, Color(.105,.150,.125), 25.0, .4); _peak(at(156, 2200, -15), 640, 270, 1.3, Color(.105,.150,.110), Color(.165,.185,.150), 1.1)
	_mono(mats, _stand_side(150.0), 58.0, Color(.80,.82,.83), Color(.05,.30,.55)); _lake(mats, 58.0, .14, .62, .75)
## 看台後方 z 公尺處、與終點直線平行的基準：{中心, 沿線方向}
func _stand_side(z: float) -> Array: return [Vector3(0, 0, (v._sw + z) * _d), Vector3.RIGHT]
## 單軌：一根軌道樑與緩緩行駛的列車
func _mono(mats: Dictionary, line: Array, sec: float, a: Color, b: Color, reach := 1100.0) -> void:
	var o: Vector3 = line[0]; var e: Vector3 = line[1]; var X := Basis(e, Vector3.UP, e.cross(Vector3.UP)); _m.xf = Transform3D(X, o); var C := Color(.62,.62,.60); _m.box(Vector3(0, 13.0, 0), Vector3(reach * 2, 1.5, .9), C, PLAIN)
	for i in int(reach / 14.0): _m.box(Vector3(-reach + i * 28.0 + 14.0, 6.0, 0), Vector3(1.5, 12.4, 1.5), C * .9, PLAIN)
	_m.xf = Transform3D.IDENTITY; var m := MeshKit.new(); m.xf = Transform3D(X, Vector3.ZERO)
	for i in 4:
		var x := (i - 1.5) * 15.2; m.box(Vector3(x, 15.2, 0), Vector3(14.6, 3.2, 3.0), a, PLAIN); m.box(Vector3(x, 13.2, 0), Vector3(14.2, 1.2, 2.7), Color(.22,.24,.26), PLAIN)
		for s: float in [-1.52, 1.52]: m.quad(Vector3(x - 7.3, 13.9, s), Vector3(x + 7.3, 13.9, s), Vector3(x + 7.3, 14.4, s), Vector3(x - 7.3, 14.4, s), b, PLAIN); m.quad(Vector3(x - 6.6, 15.0, s), Vector3(x + 6.6, 15.0, s), Vector3(x + 6.6, 16.2, s), Vector3(x - 6.6, 16.2, s), Color.WHITE, GLASS, [Vector2(x, .3), Vector2(x + 14, .3), Vector2(x + 14, 1.6), Vector2(x, 1.6)])
	var n: MeshInstance3D = v._node(m.commit(), mats.structure); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.name = "Monorail"; n.position = o + e * 60.0
	if n.is_inside_tree(): var tw := n.create_tween().set_loops(); tw.tween_property(n, "position", o - e * reach, sec).from(o + e * reach); tw.tween_interval(10.0); tw.tween_property(n, "position", o + e * reach, sec).from(o - e * reach); tw.tween_interval(16.0)

# ---------- 札幌 ----------
## 白楊樹列、紅藍屋頂的馬房與大片農場；看台後方是手稻山，南方是藻岩山與市中心
func _sapporo(mats: Dictionary) -> void:
	var b: Array = []; for i in 8: for j in 3: var p := Vector3(_right() + 96.0 + j * 50.0, 0, mid.z + (i - 3.5) * 19.0); b.append(Transform3D(Basis(Vector3.UP, 0.0), p))
	b = b.filter(func(x: Transform3D) -> bool: return out_of(x.origin) > 60.0 and not v.in_chute(x.origin, 30.0)); _barns(mats, b, [Color(.36,.075,.05), Color(.06,.20,.36)])
	_poplars(mats, 30); var s := []; for q in [[-260.0, 250.0], [120.0, 300.0]]: for i in 60: s.append(far(q[0] + rng.randfn(0, 60), maxf(150.0, q[1] + rng.randfn(0, 36))))
	_wood(mats, s, "Campus"); _strip(_m, -900, 900, 330, .3, 620, .3, Color(.125,.185,.050))      # 農場
	_ridge(196, 292, 2150, 215, Color(.105,.145,.135), 26.0, .35); _peak(at(269, 2250, -15), 760, 335, .72 if month in [0, 6, 7, 8, 9, 10] else .35, Color(.095,.140,.110), Color(.160,.180,.175), 1.15); _peak(at(183, 1750, -12), 520, 225, 1.3, Color(.080,.135,.070), Color(.110,.155,.090), .95); _ridge(160, 205, 1950, 120, Color(.090,.140,.100), 27.0)
	for i in 28: var h := rng.randf_range(34, 100); tower(_m, at(rng.randf_range(138, 172), rng.randf_range(1050, 1500)), Vector3(rng.randf_range(22, 36), h, 24), rng.randf(), Color(.56,.57,.58), rng.randf())
	tower(_m, at(156, 1300), Vector3(40, 172, 34), .2, Color(.62,.60,.56), .37); _lattice(at(163, 1480), [[0.0, 15.0], [50.0, 7.0], [95.0, 3.0], [140.0, .8]], [1.5, 1.1, .8], Color(.62,.12,.06), Color(.72,.72,.70), 10)
## 跑道最右端（跑過終點後的彎道外側）的 x
func _right() -> float:
	var x := -INF; for p in _ring: x = maxf(x, p.x)
	return x
## 白楊：細長的樹冠排成一列
func _poplars(mats: Dictionary, f: float) -> void:
	var m := MeshKit.new(); m.tube([Vector3(0, -.3, 0), Vector3(0, 5, 0)], .3, 5, Color(.16,.14,.11,0)); for i in 5: m.blob(Vector3(sin(i * 2.0) * .3, 5.0 + i * 4.2, cos(i * 2.0) * .3), Vector3(2.0 - absf(i - 1.4) * .33, 3.4, 2.0 - absf(i - 1.4) * .33), Color(.085,.165,.048), rng, 10.0, 25.0, .15)
	var xf: Array[Transform3D] = []; for i in 74: var p := far(-560 + i * 15.4, f + 26.0); if not v.in_chute(p, 9.0) and out_of(p) > 20.0: var s := rng.randf_range(.85, 1.15); xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
	v._multi(m.commit(), xf, mats.foliage, 0.0, true).name = "Poplars"

# ---------- 函館 ----------
## 對面越過市街就是津輕海峽，海上有烏賊釣船；右側是臥牛形的函館山，後方是五稜郭的塔
func _hakodate(mats: Dictionary) -> void:
	var sea := MeshKit.new(); for i in 13: for q in [[306.0, 520.0], [520.0, 1000.0], [1000.0, 2500.0]]: _strip(sea, -2600 + i * 400, -2200 + i * 400, q[0], -1.4, q[1], -1.4, Color.WHITE)
	_water(mats, sea, 1.0, Color(.05,.28,.40)); _strip(_m, -1600, 1600, 276, .2, 312, -1.8, Color(.44,.40,.32)); _strip(_m, -1600, 1600, 270, .9, 276, .9, Color(.46,.46,.44)); _strip(_m, -1600, 1600, 276, .9, 276.2, .1, Color(.40,.40,.38))
	# 函館山：三個山頭連成一座島，山頂有展望台
	for q in [[0.0, 0.0, 420.0, 215.0], [-250.0, 60.0, 360.0, 168.0], [230.0, -40.0, 330.0, 142.0], [420.0, -20.0, 240.0, 84.0]]: var s := compass(247 + 90); _peak(at(247, 1750, -10) + s * q[0] + compass(247) * q[1], q[2], q[3], 1.3, Color(.070,.125,.060), Color(.095,.145,.075), 1.0, .08)
	_m.box(at(247, 1745, 208), Vector3(34, 9, 22), Color(.72,.72,.70), PLAIN); _m.tube([at(247, 1745, 210), at(247, 1745, 246)], 1.4, 4, Color(.7,.2,.1), PLAIN); _m.box(at(247, 1745, 247), Vector3(3, 3, 3), Color(1,.12,.06), 7)
	_ridge(196, 232, 2380, 70, Color(.165,.205,.240), 28.0, .4)      # 海峽對岸的青森
	for i in 10:      # 烏賊釣船：甲板上一排集魚燈，入夜發亮
		var p := far(rng.randf_range(-900, 700), rng.randf_range(420, 1050), -1.4); var a := rng.randf_range(-.4, .4) + PI * float(i % 2); var B := Basis(Vector3.UP, a) * Basis(_be, Vector3.UP, _be.cross(Vector3.UP)); _hull(_m, p, a, 30, 7, 3.6, W); _m.box(p + B * Vector3(-6, 6, 0), Vector3(6, 5, 4.5), W, PLAIN); _m.tube([p + B * Vector3(-13, 7.5, 0), p + B * Vector3(12, 7.5, 0)], .12, 3, Color(.3,.3,.3), PLAIN)
		for k in 9: _m.box(p + B * Vector3(-12 + k * 3, 6.6, 0), Vector3(1.0, 1.2, 1.0), Color(.85,1.0,.95), 7)
	for i in 6:      # 港邊的紅磚倉庫
		_m.xf = Transform3D(Basis(_be, Vector3.UP, _be.cross(Vector3.UP)), far(-560 + i * 21.0, 250)); _m.box(Vector3(0, 4.5, 0), Vector3(19, 9, 26), Color(.36,.13,.08), PLAIN); _m.quad(Vector3(-10.2, 8.6, 13.6), Vector3(0, 13.6, 13.6), Vector3(0, 13.6, -13.6), Vector3(-10.2, 8.6, -13.6), Color(.15,.16,.18), PLAIN); _m.quad(Vector3(10.2, 8.6, 13.6), Vector3(0, 13.6, 13.6), Vector3(0, 13.6, -13.6), Vector3(10.2, 8.6, -13.6), Color(.12,.13,.15), PLAIN)
		for z: float in [-13.05, 13.05]: _m.tri(Vector3(-9.5, 8.9, z), Vector3(9.5, 8.9, z), Vector3(0, 13.4, z), Color(.36,.13,.08), PLAIN); _m.box(Vector3(0, 3, z), Vector3(5, 6, .3), Color(.12,.10,.09), PLAIN)
		_m.xf = Transform3D.IDENTITY
	var o := at(311, 720); _m.tube([o, o + Vector3(0, 60, 0)], 5.0, 5, Color(.74,.75,.74), PLAIN); _m.tube([o + Vector3(0, 60, 0), o + Vector3(0, 66, 0), o + Vector3(0, 76, 0), o + Vector3(0, 80, 0)], 14, 5, Color(.80,.81,.81), PLAIN); _m.tube([o + Vector3(0, 67, 0), o + Vector3(0, 73, 0)], 14.6, 5, Color(.10,.20,.26), PLAIN); _m.tube([o + Vector3(0, 80, 0), o + Vector3(0, 98, 0)], .8, 4, W, PLAIN)      # 五角形展望塔
	_ridge(318, 420, 2150, 150, Color(.105,.150,.140), 29.0, .4); _peak(at(359, 2250, -15), 700, 215, .85 if month in [0, 6, 7, 8, 9, 10] else .4, Color(.100,.145,.115), Color(.155,.180,.175), 1.2)

# ---------- 大井 ----------
## 夜賽：對面直線外就是運河，對岸是倉庫與貨櫃起重機；單軌列車、首都高、都心高樓與紅色電波塔
func _ooi(mats: Dictionary) -> void:
	_river(mats, 42, 170, .8, Color(.05,.16,.22), Color(.40,.41,.41), 1.6)
	var K := [Color(.55,.10,.06), Color(.06,.20,.42), Color(.60,.36,.05), Color(.10,.34,.20), Color(.52,.53,.54)]
	for i in 8: var u := -520.0 + i * 118.0; _bar(u, 222, 9, 100, 18, 62, Color(.62,.64,.65)); _bar(u, 222, 18.5, 102, 1, 64, Color(.36,.40,.43)); for k in 9: _bar(u - 44 + k * 11, 190.6, 2.4, 6, 4.4, .4, Color(1.0,.80,.45), 7 if k % 3 == 0 else PLAIN)      # 倉庫
	for i in 40: for k in rng.randi_range(1, 4): _bar(-330 + i * 13.5, 180, 1.2 + k * 2.6 - 1.2, 12.2, 2.6, 6.5, K[rng.randi() % 5], 10)
	for u: float in [430.0, 505.0, 585.0, 670.0]:      # 貨櫃起重機
		var c := Color(.62,.12,.05) if u < 540 else Color(.10,.30,.55); var P := func(a: float, h: float, f: float) -> Vector3: return far(u + a, 196 + f, h)
		for a: float in [-9.0, 9.0]: for f: float in [-9.0, 11.0]: _m.tube([P.call(a, 0, f), P.call(a, 36, f)], .8, 4, c, 10)
		for a: float in [-3.0, 3.0]: _m.tube([P.call(a, 36, 26), P.call(a, 36, -52)], .8, 4, c, 10)
		for h: float in [12.0, 36.0]: _m.tube([P.call(-9, h, -9), P.call(9, h, -9)], .6, 4, c, 10); _m.tube([P.call(-9, h, 11), P.call(9, h, 11)], .6, 4, c, 10)
		_m.tube([P.call(0, 36, -11), P.call(0, 58, -9), P.call(0, 37, -50)], .45, 4, c, 10); _m.tube([P.call(0, 58, -9), P.call(0, 37, 25)], .35, 4, c, 10); _m.box(P.call(0, 59, -9), Vector3(1.6, 1.6, 1.6), Color(1,.12,.06), 7)
	# 都心：北到東北最密最高
	var tone := [Color(.42,.45,.50), Color(.52,.48,.43), Color(.30,.35,.42), Color(.58,.57,.55), Color(.25,.27,.31)]
	for i in 210:
		var b := fposmod(rng.randfn(8.0, 62.0), 360.0); var dist := rng.randf_range(620, 1500); var p := at(b, dist); if beyond(p) > 0.0 and beyond(p) < 300.0 or _plaza(p, 0.0): continue
		var core := exp(-pow(wrapf(b - 8.0, -180.0, 180.0) / 40.0, 2.0)); var h := rng.randf_range(20, 54) + core * rng.randf_range(20, 130); var id := rng.randf(); var k: Color = tone[rng.randi() % 5]; var s := Vector3(rng.randf_range(20, 36), h, rng.randf_range(18, 30)); tower(_m, p, s, rng.randf() * .4, k, id)
		if h > 95.0: _m.box(p + Vector3(0, h + 2, 0), Vector3(2.0, 2.0, 2.0), Color(1,.10,.05), 7)
	_lattice(at(1, 1350), [[0.0, 44.0], [70.0, 24.0], [145.0, 13.0], [235.0, 5.0], [320.0, 1.2]], [2.6, 2.0, 1.5, 1.0], Color(.80,.20,.05), Color(.84,.80,.74), 10); _m.box(at(1, 1350, 148), Vector3(34, 11, 34), Color(.82,.80,.76), 10); _m.box(at(1, 1350, 240), Vector3(15, 7, 15), Color(.82,.80,.76), 10)
	var ex := _right() + 78.0; _mono(mats, [Vector3(ex, 0, mid.z), Vector3(0, 0, 1)], 46.0, Color(.80,.82,.84), Color(.08,.36,.62), 900.0)      # 一二角外側的單軌
	var L := -INF; for p in _ring: L = maxf(L, -p.x)
	_m.box(Vector3(-L - 78.0, 12, mid.z), Vector3(14, 1.6, 1900), Color(.40,.41,.43), PLAIN); for i in 48: _m.box(Vector3(-L - 78.0, 5.5, mid.z - 930 + i * 40), Vector3(5, 11, 2.4), Color(.36,.37,.39), PLAIN)
	_m.quad(Vector3(-L - 70.9, 12.6, mid.z - 950), Vector3(-L - 70.9, 12.6, mid.z + 950), Vector3(-L - 70.9, 14.3, mid.z + 950), Vector3(-L - 70.9, 14.3, mid.z - 950), Color.WHITE, 8, [Vector2(0, 0), Vector2(1900, 0), Vector2(1900, 1), Vector2(0, 1)])      # 三四角外側的高速公路
	_illumination()
## 內場的燈飾：一道道拱門、光樹與一條燈河
func _illumination() -> void:
	for i in 14:
		var o := mid + _be * (-210.0 + i * 30.0) + _bn * -30.0; var pts := []; for k in 17: var a := PI * k / 16.0; pts.append(o + _be * cos(a) * 11.0 + Vector3(0, sin(a) * 11.0, 0))
		for k in 16: _m.tube([pts[k], pts[k + 1]], .24, 3, Color.from_hsv(fposmod(.52 + i * .045 + k * .012, 1.0), .75, 1.0), 7)
	for i in 34:
		var o := mid + _be * rng.randf_range(-210, 210) + _bn * rng.randf_range(16, 38); var h := rng.randf_range(4, 8); var c := Color.from_hsv([.12, .55, .88, .33][i % 4], .55, 1.0)
		for k in 6: var a := TAU * k / 6; _m.tube([o + Vector3(0, h, 0), o + Vector3(cos(a) * h * .36, 0, sin(a) * h * .36)], .09, 3, c, 7)
	for i in 60: var u := -200.0 + i * 6.6; _m.box(mid + _be * u + _bn * (4.0 + 5.0 * sin(u * .05)) + Vector3(0, .5, 0), Vector3(3.2, .35, 1.2), Color(.20,.45,1.0), 7)

# ---------- 看台屋頂 ----------
func _roof(m: MeshKit) -> void:
	var a: float = v._stand_a(); var b: float = v._stand_b(); var me := b + (a - b) * .64; var w: float = v._sw
	for q in [[-me, -b, w + 34.0, 33.0, 40.0, 7.0, 3.4], [-a, -me - 12.0, w + 37.0, 17.5, 27.0, 4.0, 2.0]]:      # 同 CourseVisual._block()
		var P := func(x: float, z: float, y: float) -> Vector3: return Vector3(x, y, (q[2] + z) * _d)
		var n := maxi(1, int((q[1] - q[0]) / 24.0)); var tip: float = q[5]; var y1: float = q[3] + q[6] + .9; var back: float = q[4]; var y0: float = q[3] + 1.2; var tall: bool = q[4] > 30.0; var S := Color(.74,.76,.77); var L: float = q[1] - q[0]
		for i in n:
			var x0 := lerpf(q[0], q[1], float(i) / n); var x1 := lerpf(q[0], q[1], (i + 1.0) / n); var x := (x0 + x1) * .5
			match t.style:
				"truss":      # 屋頂上露出的鋼桁架與整排貴賓室
					var A: Vector3 = P.call(x0, tip, y1 + .4); var B: Vector3 = P.call(x0, back, y0 + 5.0); m.tube([A, B], .42, 4, S)
					for k in 5: var u := k / 5.0; var g: Vector3 = P.call(x0, lerpf(tip, back, u), lerpf(y1, y0, u)); m.tube([g, A.lerp(B, u + .1)], .20, 3, S); m.tube([A.lerp(B, u + .1), P.call(x0, lerpf(tip, back, u + .2), lerpf(y1, y0, u + .2))], .20, 3, S)
					m.box(P.call(x, back - 5.0, y0 + 3.6), Vector3(x1 - x0, 6.4, 9), Color(.66,.68,.69)); m.quad(P.call(x0, back - 9.6, y0 + 1.6), P.call(x1, back - 9.6, y0 + 1.6), P.call(x1, back - 9.6, y0 + 5.8), P.call(x0, back - 9.6, y0 + 5.8), Color.WHITE, GLASS, [Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 4), Vector2(x0, 4)])
				"flat":      # 平直的雙層屋簷
					m.box(P.call(x, lerpf(tip, back, .55), y1 + 4.4), Vector3(x1 - x0, .7, (back - tip) * .80), t.roof); m.box(P.call(x, tip + (back - tip) * .15, y1 + 4.4), Vector3(x1 - x0, 1.1, .5), t.trim); for z: float in [.30, .80]: m.tube([P.call(x, lerpf(tip, back, z), y1 - 1.0), P.call(x, lerpf(tip, back, z), y1 + 4.2)], .26, 5, S)
				"eaves":     # 和風的木格深簷
					m.quad(P.call(x0, tip - 2.6, y1 + .2), P.call(x1, tip - 2.6, y1 + .2), P.call(x1, back, y0 + 4.4), P.call(x0, back, y0 + 4.4), t.roof); m.box(P.call(x, tip - 2.6, y1 - .1), Vector3(x1 - x0, .8, .4), Color(.46,.30,.15))
					for k in 10: var xx := lerpf(x0, x1, k / 10.0); m.box(P.call(xx, tip - 1.0, y1 - .9), Vector3(.30, .9, 3.2), Color(.40,.25,.12))
				"fan":       # 一片片摺起的白色屋面，從後方往前展開
					for k in 2: var u0 := lerpf(x0, x1, k * .5); var u1 := lerpf(x0, x1, k * .5 + .5); var um := (u0 + u1) * .5; m.quad(P.call(u0, tip - 1.0, y1 + .2), P.call(um, tip - 3.0, y1 + 3.6), P.call(um, back, y0 + 8.0), P.call(u0, back, y0 + 3.0), t.roof); m.quad(P.call(um, tip - 3.0, y1 + 3.6), P.call(u1, tip - 1.0, y1 + .2), P.call(u1, back, y0 + 3.0), P.call(um, back, y0 + 8.0), t.roof * .92); m.tri(P.call(u0, tip - 1.0, y1 + .2), P.call(u1, tip - 1.0, y1 + .2), P.call(um, tip - 3.0, y1 + 3.6), t.trim)
				"wing":      # 前緣上揚的薄翼與紅色收邊
					m.quad(P.call(x0, tip - 5.0, y1 + 4.0), P.call(x1, tip - 5.0, y1 + 4.0), P.call(x1, lerpf(tip, back, .5), y1 + 1.6), P.call(x0, lerpf(tip, back, .5), y1 + 1.6), t.roof); m.quad(P.call(x0, lerpf(tip, back, .5), y1 + 1.6), P.call(x1, lerpf(tip, back, .5), y1 + 1.6), P.call(x1, back, y0 + 4.0), P.call(x0, back, y0 + 4.0), t.roof * .94); m.box(P.call(x, tip - 5.0, y1 + 3.8), Vector3(x1 - x0, .7, .3), t.trim)
					for z: float in [.12, .5, .9]: m.tube([P.call(x, lerpf(tip, back, z), y1 - .6), P.call(x, lerpf(tip, back, z), y1 + [3.0, 1.5, 2.6][int(z * 2.3)])], .2, 4, S)
				"arch", "shell", "wave":
					var last := []; var N := 3
					for k in N + 1:
						var px := lerpf(x0, x1, float(k) / N); var u: float = (px - q[0]) / L; var h := sin(u * PI) * (15.0 if tall else 7.0) if t.style == "arch" else (sqrt(maxf(sin(u * PI), 0.0)) * (17.0 if tall else 8.0) if t.style == "shell" else 3.0 + 2.6 * sin(u * L * .105)); var row := []
						for z: float in [-3.4, 6.0, 18.0, back - tip + 1.0]: var c := z / (back - tip); row.append(P.call(px, tip + z, lerpf(y1, y0, clampf(c, 0.0, 1.0)) + .4 + h * ((.55 + .45 * sin(clampf(c + .12, 0.0, 1.0) * PI)) if t.style != "shell" else maxf(.10, sin(clampf(c * .92 + .06, 0.0, 1.0) * PI)))))
						if last.size():
							for j in 3: m.quad(last[j], row[j], row[j + 1], last[j + 1], t.roof * (1.0 - .05 * ((k + i) % 2)))
							m.quad(last[0] - Vector3(0, .8, 0), row[0] - Vector3(0, .8, 0), row[0], last[0], t.trim)
						if k < N or i == n - 1: m.tube(row, .24, 3, S * (1.0 if t.style != "shell" else .86))
						last = row
				"gable":     # 陡斜的北國屋頂與採光窗
					var ridge := y1 + 7.0; var md := lerpf(tip, back, .62); m.quad(P.call(x0, tip - 1.4, y1), P.call(x1, tip - 1.4, y1), P.call(x1, md, ridge), P.call(x0, md, ridge), t.roof); m.quad(P.call(x0, md, ridge), P.call(x1, md, ridge), P.call(x1, back, y0), P.call(x0, back, y0), t.roof * .8)
					for k in 6: m.tube([P.call(lerpf(x0, x1, k / 6.0), tip - 1.4, y1 + .12), P.call(lerpf(x0, x1, k / 6.0), md, ridge + .12)], .10, 3, t.roof * 1.4)
					m.box(P.call(x, md, ridge + .8), Vector3((x1 - x0) * .55, 1.7, 2.6), t.trim); m.box(P.call(x, tip - 1.5, y1 - .2), Vector3(x1 - x0, .7, .4), W)
				"neon":      # 白鋼架、霓虹飾條與屋頂燈箱
					for h in [[.12, Color(.95,.20,.75)], [-1.25, Color(.15,.65,1.0)]]: m.quad(P.call(x0, tip - .12, y1 + h[0]), P.call(x1, tip - .12, y1 + h[0]), P.call(x1, tip - .12, y1 + h[0] + .30), P.call(x0, tip - .12, y1 + h[0] + .30), h[1], 7, [Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 1), Vector2(x0, 1)])
					m.tube([P.call(x0, tip, y1), P.call(x, tip + 8.0, y1 + 8.0), P.call(x1, tip, y1)], .34, 4, S); m.tube([P.call(x, tip + 8.0, y1 + 8.0), P.call(x, back, y0 + .5)], .30, 4, S)
					if i % 2 == 0: m.box(P.call(x, tip + 8.0, y1 + 3.0), Vector3(1.2, 7.0, 1.2), Color(.95,.75,.30), 7)
