class_name CourseVisual
extends Node3D
## 賽場外觀：地面、欄杆、標竿、看台、樹、天空、光線、雨。
## 路線完全來自玩法端的 Course（lap、home、width、dir、radius_at、slope_at、locate），這裡不改動。

enum Weather { CLEAR, CLOUDY, RAIN, HEAVY_RAIN, FOG, WIND, SNOW }   ## 同 RaceSetup.Weather
const CHUNKS := 16
const POST := 3.0                 ## 欄杆柱距
const KEYS := ["top", "horizon", "lit", "dark", "cover", "glow", "sun", "sun_col", "amb", "amb_e", "fog", "fog_d", "rain", "wind", "lights", "snow"]
const LOOK := {
	Weather.CLEAR: [Color(.13,.35,.72), Color(.64,.79,.91), Color(1,1,1), Color(.70,.77,.86), .42, 1.0, 1.40, Color(1,.95,.85), Color(.62,.74,.95), .72, Color(.68,.80,.90), .00030, 0.0, .30, 0.0, 0.0],
	Weather.CLOUDY: [Color(.56,.62,.69), Color(.76,.80,.83), Color(.88,.90,.92), Color(.60,.65,.70), 1.0, 0.0, .55, Color(.96,.97,1), Color(.80,.86,.94), .92, Color(.74,.78,.81), .0008, 0.0, .40, .3, 0.0],
	Weather.RAIN: [Color(.41,.46,.51), Color(.62,.66,.69), Color(.68,.71,.74), Color(.42,.46,.51), 1.0, 0.0, .42, Color(.92,.95,1), Color(.78,.85,.94), .98, Color(.60,.65,.68), .0024, .45, .55, .8, 0.0],
	Weather.HEAVY_RAIN: [Color(.28,.32,.37), Color(.46,.50,.53), Color(.48,.51,.55), Color(.28,.32,.36), 1.0, 0.0, .30, Color(.9,.94,1), Color(.72,.80,.90), .98, Color(.47,.52,.55), .0040, 1.0, .90, 1.0, 0.0],
	Weather.FOG: [Color(.74,.77,.79), Color(.78,.80,.81), Color(.80,.82,.83), Color(.72,.75,.77), 1.0, 0.0, .35, Color(1,1,1), Color(.85,.88,.92), .95, Color(.78,.80,.81), .016, 0.0, .10, .8, 0.0],
	Weather.WIND: [Color(.20,.42,.74), Color(.70,.81,.90), Color(1,1,1), Color(.62,.69,.78), .66, .8, 1.15, Color(1,.96,.88), Color(.66,.77,.94), .76, Color(.70,.80,.88), .0004, 0.0, 1.30, 0.0, 0.0],
	Weather.SNOW: [Color(.60,.65,.71), Color(.80,.83,.87), Color(.90,.92,.95), Color(.68,.72,.78), 1.0, 0.0, .48, Color(.95,.97,1), Color(.80,.87,.97), .82, Color(.80,.83,.87), .0045, 0.0, .40, .7, 1.0]}

var course: Object
var sun: DirectionalLight3D
var env: Environment
var gate: StartingGate
var crowd: CrowdVisual
var paddock: PaddockVisual
var scenery: CourseScenery         ## 這座賽場的配色、樹種與遠景
var _lats: Array[float] = []
var _banners: Array[Node3D] = []
var _cloth: Array[ShaderMaterial] = []
var lamp_spots := PackedVector3Array()
var tree_spots := PackedVector3Array()
var _look: Array = []
var _from: Array = []
var _to: Array = []
var _wet := Vector3.ZERO          ## 現在、起點、目標
var _k := 1.0
var _secs := 0.0
var _clock := 0.0
var _cam_prev := Vector3.INF
var _cam_v := Vector3.ZERO
var _shift := Vector3.ZERO
var _mats := {}
var _rain: MeshInstance3D
var _splash: MeshInstance3D
var _snow: MeshInstance3D
var _lamps: Node3D                 ## 照明塔與光暈，第一次入夜時才建立
var _halo: ShaderMaterial
var _night := 0.0
var hour := 13.0                    ## 一天中的時刻 0 到 24，用 set_time() 設定
var _dusk := 0.0                    ## 黃昏或清晨的程度
var _wind_mps := 0.0
var wind := Vector2(.05, .03)       ## 目前的風（世界 x、z，單位 10 m/s），樹、旗、草、雨雪共用
var flag_spots := PackedVector3Array()
var _flag: ShaderMaterial
var _mist: MeshInstance3D
var _leaves: MeshInstance3D
var _drift := Vector3.ZERO
var _gust := Vector2.ZERO
var _climb := PackedVector2Array()   ## (離終點, 高度)
var _tex: Texture2D
var _dir := 1.0
var _w := 20.0
var _sw := 20.0                      ## 看台、樹與場外物件的起算線：泥地賽外側還有一圈草地跑道
var _ring := false
var _join := INF                     ## 起跑延伸道接回跑道的位置，沒有時為無限大
var _dist := 0.0
var back := Vector2.ZERO             ## 對面直線的範圍（離終點起、迄）
var _tight := 100.0                  ## 最急的彎道半徑

# ---------- 位置 ----------
## 賽道面的高度。由 slopes 積分；其餘路段平均分攤，使一圈首尾相接。終點為 0。
func height(rem: float) -> float:
	if not _ring and rem > _join and _cut_y.size():      # 起跑延伸道
		var k := clampf((rem - _join) / _cut_step, 0.0, _cut_y.size() - 1.001); return lerpf(_cut_y[int(k)], _cut_y[int(k) + 1], k - int(k))
	var q := fposmod(rem, course.lap)
	for i in range(1, _climb.size()):
		if q <= _climb[i].x:
			return remap(q, _climb[i - 1].x, _climb[i].x, _climb[i - 1].y, _climb[i].y)
	return 0.0
## 離終點 rem、離內欄 lat、離地 y 的世界座標
func point(rem: float, lat: float, y := 0.0) -> Vector3:
	var p: Vector2 = _loc(rem, lat)[0]
	return Vector3(p.x, y + height(rem), -p.y)
## 建立賽場時（_ring）取環形跑道本身，比賽時取含起跑延伸道的路線
func _loc(rem: float, lat: float) -> Array: return course.loop(rem, lat) if _ring and course.has_method("loop") else course.locate(rem, lat)
## 馬匹用：含朝向與坡度。yaw 為額外轉向（弧度，正值往左）
func place(rem: float, lat: float, yaw := 0.0) -> Transform3D:
	var a: float = _loc(rem, 0.0)[1]; var g := (height(rem - 1.0) - height(rem + 1.0)) * 0.5
	return Transform3D(Basis(Vector3.UP, atan2(cos(a), -sin(a)) + yaw) * Basis(Vector3.RIGHT, -atan(g)), point(rem, lat))

func _profile() -> void:
	var cuts := [0.0, course.lap]
	for x in course.slopes: cuts.append(x[0]); cuts.append(x[1])
	cuts.sort(); var total := 0.0; var flat: float = course.lap
	for x in course.slopes: total += (x[0] - x[1]) * x[2]; flat -= x[0] - x[1]
	var fill := -total / flat if flat > 1.0 else 0.0; var y := 0.0; _climb = PackedVector2Array([Vector2.ZERO])
	for i in range(1, cuts.size()):
		var a: float = cuts[i - 1]; var b: float = cuts[i]
		if b - a < 0.01: continue
		var g := 0.0; for x in course.slopes: if x[0] > a + .005 and x[1] < b - .005: g = x[2]      # 不用 slope_at：它在起跑延伸道之後一律回傳 0
		y -= (g if g != 0.0 else fill) * (b - a)    # rem 增加等於往回走
		_climb.append(Vector2(b, y))

# ---------- 建立 ----------
## distance 決定閘門位置；stalls 為出賽頭數
func build(c: Object, distance := 0.0, stalls := 0) -> void:
	course = c; _dir = c.dir; _w = c.width; _dist = distance; _ring = true; _scan(); _profile(); _sw = _w + (CourseScenery.TURF_BAND if c.surface == 1 and CourseScenery.has_turf(c.name) else 0.0); scenery = CourseScenery.new(self)
	var here: String = get_script().resource_path.get_base_dir(); _tex = load(here + "/turf.png")
	for n in ["ground", "structure", "foliage", "hedge", "sky", "rain", "splash", "snow", "water", "mist", "leaf"]:
		var m := ShaderMaterial.new(); m.shader = load(here + "/%s.gdshader" % ("foliage" if n == "hedge" else n)); m.set_shader_parameter("tex", _tex); _mats[n] = m
	_environment(); _ground(); _chute(); _rails(); _poles(distance); crowd = CrowdVisual.new(); add_child(crowd); _stands(); _apron(); _trees(); scenery.build(_mats); _weather_nodes(); _flags()
	paddock = PaddockVisual.new(); add_child(paddock); paddock.transform = Transform3D(Basis(Vector3.UP, 0.0 if _dir < 0 else PI), Vector3(-_stand_b() - 95.0, 0, (_sw + 112.0) * _dir)); paddock.build(_mats, _place_id()); set_crowd(0.0)
	_ring = false
	if stalls > 0:
		gate = StartingGate.new(); add_child(gate); gate.build(stalls, _dir, _mats.structure); gate.transform = place(distance, 0.0)
	set_weather(Weather.CLEAR); set_time(20.0 if course.get("night") else 13.0)

## 找出對面直線（主直線以外最長的直線）與最急的彎道
func _scan() -> void:
	var a := -1.0; var best := 0.0; _tight = INF; var end: float = course.lap - (course.straight - course.home) - 2.0; var q: float = course.home + 2.0; var j: Variant = course.get("join"); _join = INF if j == null else float(j)
	while q <= end + 3.0:
		var r := _radius(q) if q <= end else 1.0
		if r > 0.0:
			_tight = minf(_tight, r) if q <= end else _tight
			if a >= 0.0 and q - a > best: best = q - a; back = Vector2(a, q - 3.0)
			a = -1.0
		elif a < 0.0: a = q
		q += 3.0
## 環形跑道的彎道半徑（不受起跑延伸道影響）
func _radius(q: float) -> float:
	var e := .5; var d: float = wrapf(_loc(q + e, 0.0)[1] - _loc(q - e, 0.0)[1], -PI, PI); return 0.0 if absf(d) < .0001 else 2.0 * e / absf(d)
## 在起跑延伸道的範圍內（m 為外加的距離）
func in_chute(p: Vector3, m := 0.0) -> bool:
	if _join == INF or _dist <= _join: return false
	for i in _cut.size() - 1:
		var a: Vector2 = _cut[i][0]; var e: Vector2 = (_cut[i + 1][0] as Vector2) - a; var L := e.length(); e /= L; var q := Vector2(p.x, p.z) - a; var u := q.dot(e); var l: float = q.dot(_cut[i][1])
		if u >= (-.01 if i == 0 else -4.0) and u <= L + (m if i == _cut.size() - 2 else 4.0) and l > -m and l < _w + m: return true
	return false
var _cut := []      ## 延伸道內欄的取樣點與朝外的方向
var _cut_y := PackedFloat32Array()      ## 延伸道的高度：從跑道的高度緩緩接到場外地面
var _cut_step := 6.0
## 場外地面在延伸道該處的高度（內欄與外欄兩側取較高者）
func _under(i: int) -> float:
	var y := -INF; var rem: float = _cut[i][2]
	for l: float in [0.0, _w]:
		var q: Vector2 = _cut[i][0] + _cut[i][1] * l; var best := INF; var h := 0.0; var g := _join - 10.0
		while g < rem + 30.0:
			var a: Vector2 = course.loop(g, 0.0)[0]; var b: Vector2 = course.loop(g, 1.0)[0]; var n := Vector2(b.x - a.x, a.y - b.y); var e := q - Vector2(a.x, -a.y); var off := absf(e.cross(n)); var o := e.dot(n)
			if off < best and o > -5.0: best = off; h = height(g) * (1.0 - smoothstep(20.0, 60.0, maxf(0.0, o - _w)))
			g += 8.0
		y = maxf(y, h)
	return y
const TAIL := 46.0      ## 閘門後方的長度
## 起跑延伸道：從接回跑道處往後鋪到閘門後方，兩側有土坡與欄杆，盡頭封閉
func _chute() -> void:
	if _join == INF or _dist <= _join: return
	_ring = false; var end := _dist + TAIL; var n := int(ceil((end - _join) / 6.0)); _cut_step = (end - _join) / n
	for i in n + 1:
		var rem := lerpf(_join + .05, end, float(i) / n); var a: Vector2 = _loc(rem, 0.0)[0]; var b: Vector2 = _loc(rem, 1.0)[0]; _cut.append([Vector2(a.x, -a.y), Vector2(b.x - a.x, a.y - b.y), rem])
	_ring = true; var raw := []; for i in n + 1: raw.append(_under(i))
	for i in n + 1:
		var s := 0.0; var c := 0.0
		for k in range(maxi(0, i - 3), mini(n, i + 3) + 1): s += raw[k]; c += 1.0
		_cut_y.append(height(_join) if i == 0 else maxf(s / c, raw[i]))
	_ring = false; var L := [-5.0, -1.0, 0.0, _w * .33, _w * .67, _w, _w + 1.0, _w + 5.0]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		for l: float in L:
			var p := point(_cut[i][2], l, .03)
			if l < -1.0 or l > _w + 1.0: p.y -= .5
			st.set_uv(Vector2(course.lap - _cut[i][2], l)); st.set_normal(Vector3.UP); st.add_vertex(p)
	for i in n:
		for q in L.size() - 1:
			var a := i * L.size() + q; var b := a + 1; var c := a + L.size(); var d := c + 1
			for k: int in [a, b, c, b, d, c] if _dir > 0 else [a, c, b, b, c, d]: st.add_index(k)
	var m: ShaderMaterial = _mats.ground
	if course.surface == 1 and int(_dist) in (course.get("turf_start") if course.get("turf_start") else []): m = m.duplicate(); _mats.chute = m      # 泥地賽從草地起跑
	var g := _node(st.commit(), m); g.name = "Chute"; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 欄杆：只留在跑道之外的部分
	var post := _post(-1.0); var post2 := _post(1.0); var rail := MeshKit.new()
	for inner: bool in [true, false]:
		var lat := 0.0 if inner else _w; var pts := []; var xf: Array[Transform3D] = []; var rem := _join + .05
		while rem <= end:
			var p := point(rem, lat, 1.12)
			if scenery.out_of(p) > -.2: pts.append(p); var t := place(rem, lat); t.basis = Basis(t.basis.x * -_dir, t.basis.y, t.basis.z); xf.append(t)
			rem += POST
		if pts.size() > 1: rail.tube(pts, .062, 6, Color(.93,.94,.93)); _multi(post if inner else post2, xf, _mats.structure, 300.0)
	rail.tube([point(end, 0.0, 1.12), point(end, _w, 1.12)], .062, 6, Color(.93,.94,.93)); var rn := _node(rail.commit(), _mats.structure); rn.visibility_range_end = 900.0; _ring = true

func _environment() -> void:
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = _mats.sky; env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 1.4
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 48.0; add_child(sun)
	_aim_sun()
## 白天從直線前方外側高處照來，照亮面向看台的馬身；黃昏低垂在直線前方內側
func _aim_sun() -> void:
	var d := Vector3(.50, .82, .48 * _dir).normalized().slerp(Vector3(.93, .27, -.22 * _dir).normalized(), _dusk * (1.0 - _night)).normalized()
	sun.look_at_from_position(d * 10.0, Vector3.ZERO); for n in ["sky", "water"]: _mats[n].set_shader_parameter("sun_dir", d)

func _ground() -> void:
	var lats: Array[float] = [-70.0, -45.0, -24.0, -16.0, -8.0, -1.0, 0.0, _w * .33, _w * .67, _w, _w + 1.0, _w + 7.0, _w + 20.0, _w + 45.0, _w + 60.0, _w + 80.0, _w + 150.0, _w + 230.0, _w + 310.0, _w + 390.0, _w + 470.0, _w + 560.0, _w + 660.0, _w + 780.0, _w + 1000.0]
	lats = lats.filter(func(l: float) -> bool: return l > -_tight * .9); if _tight * .9 < 70.0 or _tight > 90.0: lats.push_front(-maxf(_tight * .82, 60.0) if _tight > 73.0 else -_tight * .9)
	lats.sort(); _lats = lats
	var rows := int(course.lap / 8.0); var cols := lats.size(); 
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedVector2Array(); var I := PackedInt32Array()
	for r in rows + 1:
		var rem: float = course.lap * r / rows; var h := height(rem); if r == rows: rem -= 0.001
		for l in lats:
			var p: Vector2 = _loc(rem, l)[0]
			var y := h * (1.0 - smoothstep(20.0, 60.0, maxf(-l, l - _w)))
			y += scenery.land(p.x, -p.y, l - _w)
			V.append(Vector3(p.x, y, -p.y)); T.append(Vector2(course.lap - rem, l))
	# 內場中央：以中心點補滿最內圈
	var hub := V.size(); var mid := Vector3.ZERO; for r in rows: mid += V[r * cols]
	mid /= rows; V.append(Vector3(mid.x, 0.0, mid.z)); T.append(Vector2(0.0, -400.0)); 
	N.resize(V.size())
	for r in rows:
		for q in cols - 1:
			var a := r * cols + q; var b := a + 1; var c := a + cols; var d := c + 1
			I.append_array([a, b, c, b, d, c] if _dir > 0 else [a, c, b, b, c, d])
			var n := (V[c] - V[a]).cross(V[b] - V[a]) * _dir
			if n.length_squared() > 0.0001: n = n.normalized(); N[a] += n; N[b] += n; N[c] += n; N[d] += n
		var u := r * cols; var w := u + cols; I.append_array([hub, u, w] if _dir > 0 else [hub, w, u]); N[hub] += Vector3.UP
	for i in N.size(): N[i] = N[i].normalized() if N[i].y > 0.01 else Vector3.UP
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = T; arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var g: ShaderMaterial = _mats.ground; g.set_shader_parameter("width", _w); g.set_shader_parameter("lap", course.lap); g.set_shader_parameter("dirt_track", float(course.surface)); g.set_shader_parameter("stand", _sw); g.set_shader_parameter("dirt_in", float(course.surface == 0 and CourseScenery.has_turf(course.name))); g.set_shader_parameter("apron", Vector2(-_stand_a() - 14.0, -_stand_b() + 14.0))
	_node(m, g)
func _post(o: float) -> ArrayMesh:      ## 欄杆柱：下段斜立在欄外側，上段彎向賽道
	var pb := MeshKit.new(); pb.tube([Vector3(o * .62, -.25, 0), Vector3(o * .55, .55, 0), Vector3(o * .34, .95, 0), Vector3(0, 1.10, 0)], .035, 4, Color(.86,.87,.86)); return pb.commit()

## 場外地面網格在該處的高度（依網格的橫向分段內插）
func surface_y(rem: float, lat: float) -> float:
	for i in range(1, _lats.size()):
		if lat <= _lats[i]:
			var a := point(rem, _lats[i - 1]); var b := point(rem, _lats[i]); return lerpf(scenery.land(a.x, a.z, _lats[i - 1] - _w), scenery.land(b.x, b.z, _lats[i] - _w), inverse_lerp(_lats[i - 1], _lats[i], lat))
	return 0.0
func _stand_b() -> float: return -(course.straight - course.home) + 40.0      ## 看台靠衝線後方那端（離終點）
func _stand_a() -> float: return minf(course.home * 0.62, _stand_b() + 420.0)

func _rails() -> void:
	var rail: ShaderMaterial = _mats.structure
	for q: Array in [[0.0, -1.0], [_w, 1.0]] + ([[_sw - 2.0, 1.0]] if _sw > _w else []):
		var lat: float = q[0]; var post := _post(q[1]); var per := int(ceil(course.lap / CHUNKS / POST))
		for c in CHUNKS:
			var pts := []; var runs := []; var xf: Array[Transform3D] = []
			for i in per + 1:
				var rem: float = course.lap * (c + float(i) / per) / CHUNKS; var p := point(rem - (0.001 if c == CHUNKS - 1 and i == per else 0.0), lat, 1.12)
				if q[1] > 0.0 and in_chute(p, .4): 		# 起跑延伸道穿過的地方留缺口
					if pts.size() > 1: runs.append(pts)
					pts = []; continue
				pts.append(p)
				if i < per: var t := place(rem, lat); t.basis = Basis(t.basis.x * -_dir, t.basis.y, t.basis.z); xf.append(t)
			if pts.size() > 1: runs.append(pts)
			if runs.is_empty(): continue
			var b := MeshKit.new(); for r in runs: b.tube(r, .062, 6, Color(.93,.94,.93))
			var n := _node(b.commit(), rail); n.visibility_range_end = 900.0
			_multi(post, xf, rail, 300.0)

func _poles(distance: float) -> void:
	var b := MeshKit.new(); var F := Color(.80,.81,.80)
	for k in range(1, int(course.lap / 200.0) + 1):
		var rem := k * 200.0; if course.lap - rem < 60.0: continue
		var t := place(rem, -1.15); b.xf = t; b.tube([Vector3(0, 0, 0), Vector3(0, 3.1, 0)], .085, 8, Color.WHITE, 3)
		b.xf = t * Transform3D(Basis(Vector3.UP, .6 * _dir), Vector3.ZERO); b.box(Vector3(0, 3.5, 0), Vector3(.96, .86, .20), Color(.88,.88,.86))
		var turn := Basis(Vector3.UP, .6 * _dir)     # 單片斜板：迎面與場外都讀得到，不會同時露出兩面的數字
		for q: float in [PI, 0.0]:
			var l := Label3D.new(); l.text = str(k * 2); l.font_size = 96; l.pixel_size = .0062; l.modulate = Color(.72,.05,.06); l.outline_size = 0; l.double_sided = false; l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			l.transform = t * Transform3D(turn * Basis(Vector3.UP, q), Vector3(0, 3.5, 0) + turn * Vector3(0, 0, -.11 if q > 0.0 else .11)); l.visibility_range_end = 220.0; add_child(l)
	# 終點標：內側高柱、圓形標誌；外側細柱
	b.xf = place(0.0, -1.6); b.tube([Vector3(0, 0, 0), Vector3(0, 6.6, 0)], .20, 10, Color.WHITE, 3)
	b.xf = place(0.0, -1.6, PI * .5)     # 標誌面向看台
	b.disc(Vector3(0, 7.7, 0), 1.25, .22, Color(.62,.02,.025)); b.disc(Vector3(0, 7.7, 0), .82, .26, Color(.90,.90,.88)); b.disc(Vector3(0, 7.7, 0), .42, .30, Color(.62,.02,.025))
	b.xf = place(0.0, _w + 1.6); b.tube([Vector3(0, 0, 0), Vector3(0, 4.2, 0)], .10, 8, Color.WHITE, 3)
	b.xf = Transform3D.IDENTITY; _node(b.commit(), _mats.structure)
	# 內側矮樹籬：直線段全長，彎道不擋鏡頭
	var hb := MeshKit.new(); var last := []
	for i in int((course.home + 30.0) / 6.0):
		var rem: float = course.home - 10.0 - i * 6.0; if rem < _stand_b() - 20.0: break
		var row := []
		for q in [[-3.6, 0.0], [-3.55, .72], [-4.6, .78], [-4.8, 0.0]]: row.append(point(rem, q[0], q[1]))
		for j in 3 if last.size() else 0: hb.quad(last[j], row[j], row[j + 1], last[j + 1], Color([.050,.085,.050][j], [.135,.205,.135][j], [.035,.050,.035][j], .05))
		last = row
	var hn := _node(hb.commit(), _mats.hedge); hn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 轉播大螢幕，面向看台。放在衝線之後，直線上的側面鏡頭才不會讓大字疊在名次表後面
	var sb := MeshKit.new(); sb.xf = place(-62.0, -42.0); var X := -_dir
	sb.box(Vector3(X * -.9, 10.0, 0), Vector3(1.6, 11.5, 30), Color(.16,.18,.20)); sb.box(Vector3(X * -.05, 10.0, 0), Vector3(.12, 10.3, 28.8), Color(.010,.030,.060), 4)
	for z in [-11.0, 11.0]: sb.box(Vector3(X * -1.2, 2.2, z), Vector3(1.0, 4.6, 1.6), Color(.45,.47,.48))
	_node(sb.commit(), _mats.structure)
	var sl := Label3D.new(); sl.text = "%s競馬場" % course.name if distance <= 0.0 else "%s競馬場\n%dm" % [course.name, int(distance)]; sl.font_size = 128; sl.pixel_size = .028; sl.outline_size = 0; sl.modulate = Color(.95,.93,.80); sl.double_sided = false
	sl.transform = sb.xf * Transform3D(Basis(Vector3.UP, PI * .5 * X), Vector3(X * .05, 10.0, 0)); sl.name = "Screen"; add_child(sl)

func _stands() -> void:
	var z0 := _sw + 34.0; var a := _stand_a(); var b := _stand_b(); var main_end := b + (a - b) * 0.64
	_block(-main_end, -b, z0, true); _block(-a, -main_end - 12.0, z0 + 3.0, false)
const ROW := .92                 ## 看台每排的斜距
## 沿直線擠出看台剖面。x 為世界座標，z0 為前緣離內欄的距離
func _block(x0: float, x1: float, z0: float, tall: bool) -> void:
	var m := MeshKit.new(); var W: Color = scenery.t.wall; var D := Color(.34,.35,.36); var C := Color(.40,.41,.41); var G := Color(1,1,1)
	var P := func(x: float, z: float, y: float) -> Vector3: return Vector3(x, y, (z0 + z) * _dir)
	var strip := func(p: Vector2, q: Vector2, col: Color, kind := 0, u := 0.0) -> void:    # p、q = (深度, 高度)
		var len := p.distance_to(q)
		m.quad(P.call(x0, p.x, p.y), P.call(x1, p.x, p.y), P.call(x1, q.x, q.y), P.call(x0, q.x, q.y), col, kind, [Vector2(x0, u), Vector2(x1, u), Vector2(x1, u + len), Vector2(x0, u + len)])
	var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	strip.call(V.call(0, 0), V.call(0, 1.5), W); _steps(m, x0, x1, z0, V.call(0, 1.5), V.call(21, 10.6), C)
	var top := 0.0; var back := 0.0
	if tall:
		back = 40.0; top = 33.0
		strip.call(V.call(21, 10.6), V.call(21, 14.0), G * Color(.8,.8,.8), 2); strip.call(V.call(15, 14.0), V.call(21, 14.0), D * .55)
		strip.call(V.call(15, 14.0), V.call(14.6, 15.4), W); _steps(m, x0, x1, z0, V.call(14.6, 15.4), V.call(33, 26.2), C); strip.call(V.call(33, 26.2), V.call(33, 32.4), G, 2)
	else:
		back = 27.0; top = 17.5
		strip.call(V.call(21, 10.6), V.call(21, 17.0), G, 2)
	var tip := 7.0 if tall else 4.0; var lift := 3.4 if tall else 2.0
	strip.call(V.call(back, top), V.call(tip, top + lift), D * .50); strip.call(V.call(tip, top + lift), V.call(tip, top + lift + .9), scenery.t.trim); strip.call(V.call(tip, top + lift + .9), V.call(back + 1, top + 1.2), scenery.t.roof); strip.call(V.call(back, 0), V.call(back, top + 1.2), W * .9, 2)
	_seats(x0, x1, z0, Vector2(0, 1.5), Vector2(21, 10.6), 0); if tall: _seats(x0, x1, z0, Vector2(14.6, 15.4), Vector2(33, 26.2), 1)
	# 側牆
	var side := PackedVector2Array([V.call(0, 0), V.call(0, 1.5), V.call(21, 10.6)]); if tall: side.append_array([V.call(21, 14.0), V.call(15, 14.0), V.call(14.6, 15.4), V.call(33, 26.2)])
	side.append_array([V.call(33 if tall else 21, top), V.call(back, top), V.call(back, 0)])
	var tri := Geometry2D.triangulate_polygon(side)
	for x: float in [x0, x1]:
		for i in range(0, tri.size(), 3): m.tri(P.call(x, side[tri[i]].x, side[tri[i]].y), P.call(x, side[tri[i + 1]].x, side[tri[i + 1]].y), P.call(x, side[tri[i + 2]].x, side[tri[i + 2]].y), W * .92)
	# 柱與屋頂肋
	var n := int((x1 - x0) / 16.0)
	for i in n + 1:
		var x := lerpf(x0 + .5, x1 - .5, float(i) / n); var pz := 26.0 if tall else 19.0; var py := 22.0 if tall else 9.6
		m.tube([P.call(x, pz, py), P.call(x, pz, top + lift * (back - pz) / (back - tip))], .38, 6, Color(.78,.79,.78)); m.tube([P.call(x, back - 1, top + .6), P.call(x, tip + .3, top + lift + .3)], .32, 4, Color(.60,.62,.62))
	# 前緣欄杆
	for y in [1.95, 2.35]: m.tube([P.call(x0, .1, y), P.call(x1, .1, y)], .035, 4, Color(.8,.8,.8))
	var node := _node(m.commit(), _mats.structure); node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _trees() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var kinds := [_tree(rng, 0), _tree(rng, 1), _tree(rng, 2), null, null, null, null]; var a := _stand_a() + 45.0; var b := _stand_b() - 45.0
	var mix: Array = scenery.t.trees; var hues: Array = scenery.t.hue; for i in hues.size(): kinds[5 + i] = _tree(rng, 0, hues[i])
	if 4 in mix: kinds[4] = _palm()
	var lists := {}
	for ring in 3:
		var rem := 0.0
		while rem < course.lap:
			rem += rng.randf_range(4.0, 11.0) * (1.0 + ring * .35); var q := fposmod(rem, course.lap)
			if q < a or q > course.lap + b: continue
			var lat: float = _sw + [24.0, 38.0, 95.0][ring] + rng.randf_range(-5.0, 9.0); var s := rng.randf_range(.75, 1.30) * (1.0 + ring * .12)
			_plant(lists, rng, q, lat, s, (rng.randi() % 3 if rng.randf() < .55 else 0) if mix.is_empty() else mix[rng.randi() % mix.size()])
	for i in 60: _plant(lists, rng, rng.randf_range(course.home * .9, course.lap - 120.0), -rng.randf_range(34.0, minf(70.0, _tight * .7)), rng.randf_range(.45, .8), rng.randi() % 2 if mix.is_empty() else mix[rng.randi() % mix.size()])
	for key: Vector2i in lists:
		var n := _multi(kinds[key.y], lists[key], _mats.foliage, 0.0, true)
		n.name = "Trees_%d_%d" % [key.x, key.y]
func _plant(lists: Dictionary, rng: RandomNumberGenerator, rem: float, lat: float, s: float, k: int) -> void:
	var key := Vector2i(int(rem / course.lap * CHUNKS), k); if not lists.has(key): lists[key] = [] as Array[Transform3D]
	if not scenery.tree_ok(point(rem, lat)) or in_chute(point(rem, lat), 9.0): return
	tree_spots.append(point(rem, lat)); lists[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(.9, 1.15), s)), point(rem, lat) * Vector3(1, 0, 1)))
## 椰子樹：彎曲的樹幹與兩面可見的羽狀葉
func _palm() -> ArrayMesh:
	var m := MeshKit.new(); var H := 10.0; m.tube([Vector3(0, -.3, 0), Vector3(.25, H * .4, 0), Vector3(.8, H * .75, 0), Vector3(1.2, H, 0)], .22, 5, Color(.22,.17,.11,0)); var o := Vector3(1.2, H, 0)
	for i in 11:
		var a := TAU * i / 11.0; var e := Vector3(cos(a), 0, sin(a)); var s := Vector3(-sin(a), 0, cos(a)); var lift := .9 if i % 2 else .2; var last := []
		for k in 5:
			var u := k / 4.0; var p := o + e * 4.2 * u * (1.0 - .18 * u) + Vector3(0, lift * 2.4 * u - (2.6 + lift * 1.6) * u * u, 0); var w: float = [.12, .62, .66, .42, .03][k]; var row := [p - s * w - Vector3(0, w * .45, 0), p, p + s * w - Vector3(0, w * .45, 0)]; var c := Color(.085,.19,.045).lerp(Color(.17,.26,.07), u); c.a = .35 + .6 * u
			for j in 2 if last.size() else 0: m.quad(last[j], row[j], row[j + 1], last[j + 1], c); m.quad(last[j + 1], row[j + 1], row[j], last[j], c * Color(.6,.6,.6,1))
			last = row
	return m.commit()
## 0 闊葉 1 矮圓 2 針葉（4 椰子樹 5、6 賽場指定顏色的闊葉）
func _tree(rng: RandomNumberGenerator, kind: int, tint := Color.BLACK) -> ArrayMesh:
	var m := MeshKit.new(); var hue := [Color(.105,.205,.045), Color(.140,.235,.050), Color(.052,.135,.058)][kind] as Color; if tint != Color.BLACK: hue = tint
	var H: float = [10.5, 6.5, 12.5][kind]
	m.tube([Vector3(0, -.3, 0), Vector3(0, H * .4, 0)], .24, 5, Color(.10,.075,.05,0))
	if kind == 2:
		for i in 4: var y := H * (.16 + .20 * i); m.blob(Vector3(0, y + H * .13, 0), Vector3(2.5 - i * .52, H * .17, 2.5 - i * .52), hue, rng, H * .55, H, .18)
	else:
		var n := 6 if kind == 0 else 4
		for i in n:
			var ang := TAU * i / (n - 1); var c := Vector3(cos(ang), 0, sin(ang)) * H * .17 * float(i < n - 1); c.y = H * ((.47 + .13 * (i % 2)) if i < n - 1 else .78)
			m.blob(c, Vector3.ONE * H * .235 * rng.randf_range(.92, 1.15), hue, rng, H * .62, H, .16)
	return m.commit()

func _weather_nodes() -> void:
	for q in [["rain", 2200], ["splash", 900], ["snow", 2600], ["mist", 16], ["leaf", 220]]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 2
		for i in int(q[1]):
			var p := Vector3(rng.randf(), rng.randf(), rng.randf()); var r := Vector2(rng.randf(), rng.randf())
			for u in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: st.set_uv(u); st.set_uv2(r); st.add_vertex(p)
		var n := _node(st.commit(), _mats[q[0]]); n.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false
		if q[0] == "rain": _rain = n
		elif q[0] == "snow": _snow = n
		elif q[0] == "mist": _mist = n
		elif q[0] == "leaf": _leaves = n
		else: _splash = n

# ---------- 觀眾 ----------
## 看台的階梯與整排座椅，每 11 m 留一條走道。p、q = 剖面的下端與上端 (深度, 高度)
func _steps(m: MeshKit, x0: float, x1: float, z0: float, p: Vector2, q: Vector2, col: Color) -> void:
	var rows := int(p.distance_to(q) / ROW); var d := (q - p) / rows; var bays := []; var b := floorf(x0 / 11.0) * 11.0
	while b < x1:
		var l := maxf(b + 1.43, x0); var h := minf(b + 11.0, x1); if h - l > .5: bays.append([l, h])
		b += 11.0
	var strip := func(l: float, h: float, a: Vector2, c: Vector2, tint: Color, kind: int, v0: float, v1: float) -> void:
		m.quad(Vector3(l, a.y, (z0 + a.x) * _dir), Vector3(h, a.y, (z0 + a.x) * _dir), Vector3(h, c.y, (z0 + c.x) * _dir), Vector3(l, c.y, (z0 + c.x) * _dir), tint, kind, [Vector2(l, v0), Vector2(h, v0), Vector2(h, v1), Vector2(l, v1)])
	for j in rows:
		var o := p + d * j; var e := Vector2(o.x + d.x, o.y); strip.call(x0, x1, o, e, col, 0, 0.0, 0.0); strip.call(x0, x1, e, o + d, col * .72, 0, 0.0, 0.0)
		for s: Array in bays:      # 椅面與椅背
			var f := o + Vector2(d.x * .50, .44); var g := o + Vector2(d.x * .93, .42); strip.call(s[0], s[1], f, g, Color.WHITE, 1, j + .0, j + .45); strip.call(s[0], s[1], g, g + Vector2(.06, .40), Color.WHITE, 1, j + .5, j + .99)
func _seats(x0: float, x1: float, z0: float, p: Vector2, q: Vector2, tier: int) -> void:
	var rows := int(p.distance_to(q) / ROW); var step := (q - p) / rows; var n := maxi(1, int(round((x1 - x0) / 22.0))); var r := RandomNumberGenerator.new(); r.seed = int(x0) + tier * 91
	for k in n:
		var a := lerpf(x0, x1, float(k) / n); var b := lerpf(x0, x1, float(k + 1) / n); var spots := []; var key := "%s_%d_%d_%d" % [_place_id(), x0, tier, k]; var heat := _heat((a + b) * .5) * (1.0 if tier == 0 else .82)
		if crowd.reuse(key, heat): continue
		for i in int((b - a) / .55):
			var x := a + (i + .5) * .55; if fposmod(x / 11.0, 1.0) < .13: continue
			for j in rows: spots.append([Vector3(x, p.y + step.y * j, (z0 + p.x + step.x * (j + .42)) * _dir), clampf(r.randf() * .86 + .14 * absf(float(j) / rows - .35) + .10 * sin(x * .9 + j * .5), 0.0, 1.0)])
		crowd.add_group(spots, true, true, heat, false, key)
## 觀眾快取的鍵：同一座賽場的內外圈、草地與泥地，看台位置都不同
func _place_id() -> String: return "%s_%d_%d_%d" % [course.name, int(course.lap), int(_sw), int(course.home)]
## 越靠近終點越熱門
func _heat(x: float) -> float: return 1.25 - .60 * smoothstep(20.0, 260.0, absf(x + 20.0))
func _apron() -> void:
	var x0 := -_stand_a() - 6.0; var x1 := -_stand_b() + 6.0; var n := int((x1 - x0) / 24.0); var r := RandomNumberGenerator.new(); r.seed = 21; var m := MeshKit.new(); var z := (_sw + 7.4) * _dir
	for y in [.45, 1.05]: m.tube([Vector3(x0, y, z), Vector3(x1, y, z)], .04, 5, Color(.86,.87,.86))
	for i in int((x1 - x0) / 2.0) + 1: m.box(Vector3(x0 + i * 2.0, .52, z), Vector3(.06, 1.05, .06), Color(.86,.87,.86))
	_node(m.commit(), _mats.structure).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in n:
		var a := lerpf(x0, x1, float(k) / n); var b := lerpf(x0, x1, float(k + 1) / n); var spots := []; var key := "%s_apron_%d" % [_place_id(), k]
		if crowd.reuse(key, _heat((a + b) * .5)): continue
		for row in 9:      # 欄邊的人牆
			var x := a
			while x < b: x += r.randf_range(.52, .80); spots.append([Vector3(x, 0, (_sw + 7.95 + row * .72 + r.randf_range(-.18, .18)) * _dir), clampf((row + r.randf() * 3.2) / 12.0 + .06 * sin(x * .7 + row), 0.0, 1.0)])
		for i in 40: spots.append([Vector3(r.randf_range(a, b), 0, (_sw + r.randf_range(15.5, 32.0)) * _dir), r.randf()])
		crowd.add_group(spots, false, false, _heat((a + b) * .5), true, key)

## density 同 RaceSetup.crowd（0 到 1）；paddock_density 不給時與看台相同
func set_crowd(density: float, paddock_density := -1.0) -> void:
	crowd.set_density(density); paddock.crowd.set_density(density if paddock_density < 0.0 else paddock_density)
## CrowdVisual.Mood：平靜、期待、緊張、歡呼、錯愕、驚呼
func set_mood(mood: int, instant := false) -> void: crowd.set_mood(mood, instant)
## fans：[{number, name, count（面旗）, a（主色）, b（副色）}]。每匹掛兩幅布條（跑道欄邊、圍場），count 為手搖旗數
func set_banners(fans: Array) -> void:
	for n in _banners: n.queue_free()
	_banners.clear(); _cloth.clear()
	if fans.is_empty(): return
	var hang := _cloth_mat(1.0, .3); var flag := _cloth_mat(0.0, .35); var hm := _cloth_mesh(true); var fm := _cloth_mesh(false); var H := []; var F := []; var r := RandomNumberGenerator.new(); r.seed = 5
	var face := Basis(Vector3.UP, PI if _dir > 0 else 0.0)     # 面向跑道
	for i in fans.size():
		var q: Dictionary = fans[i]; var x := (i - (fans.size() - 1) * .5) * 5.6 - 30.0
		var u := PaddockVisual.LOOP * (i + .5) / fans.size(); var pt: Transform3D = paddock.transform * paddock.local(u, PaddockVisual.WIDE * .5 + .02); pt.basis = pt.basis * Basis(Vector3.UP, PI * .5)
		pt.origin.y = 1.02
		for xf: Transform3D in [Transform3D(face, Vector3(x, 1.02, (_sw + 7.34) * _dir)), pt]:
			H.append([xf, q]); var l := Label3D.new(); l.text = q.name; l.font_size = 72; l.pixel_size = minf(.0085, 3.2 / (72.0 * maxf(1.0, q.name.length()))); l.outline_size = 10; l.modulate = Color.WHITE if q.a.get_luminance() < .55 else Color(.05,.05,.08); l.outline_modulate = Color(0, 0, 0, .55) if q.a.get_luminance() < .55 else Color(1, 1, 1, .5); l.double_sided = false; l.transform = xf * Transform3D(Basis.IDENTITY, Vector3(.52, -.42, .075)); l.visibility_range_end = 70.0; add_child(l); _banners.append(l)
		for k in int(q.count): F.append([Transform3D(face, Vector3(clampf(r.randfn(-20.0, 55.0), -_stand_a(), -_stand_b()), 1.95 + r.randf() * .2, (_sw + 8.3 + r.randf() * 4.0) * _dir)), q])
	for s in [[H, hm, hang], [F, fm, flag]]:
		if s[0].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = s[1]; mm.instance_count = s[0].size()
		for i in s[0].size():
			var q: Dictionary = s[0][i][1]; var a: Color = q.a.srgb_to_linear(); var b: Color = q.b.srgb_to_linear(); mm.set_instance_transform(i, s[0][i][0]); mm.set_instance_color(i, a); mm.set_instance_custom_data(i, Color(b.r, b.g, b.b, q.number))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = s[2]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); _banners.append(n)
func _cloth_mat(hang: float, wave: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://art/course/cloth.gdshader"); m.set_shader_parameter("hang", hang); m.set_shader_parameter("wave", wave); m.set_shader_parameter("wet", _wet.x); m.set_shader_parameter("number_tex", load("res://art/horse/numbers.png")); _cloth_wind(m); _cloth.append(m); return m
func _cloth_mesh(hang: bool) -> ArrayMesh:
	var b := MeshKit.new(); var w := 4.6 if hang else .78; var h := .92 if hang else .56; var x0 := -w * .5 if hang else .02; var y1 := 0.0 if hang else .95; var n := 10 if hang else 4
	for i in n: var u := float(i) / n; var v := float(i + 1) / n; b.quad(Vector3(x0 + w * u, y1, 0), Vector3(x0 + w * v, y1, 0), Vector3(x0 + w * v, y1 - h, 0), Vector3(x0 + w * u, y1 - h, 0), Color.WHITE, 0, [Vector2(u, 0), Vector2(v, 0), Vector2(v, 1), Vector2(u, 1)])
	if not hang: b.quad(Vector3(-.012, 1.0, 0), Vector3(.012, 1.0, 0), Vector3(.012, 0, 0), Vector3(-.012, 0, 0), Color.WHITE, 0, [Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, 1), Vector2(-1, 1)])
	return b.commit()

# ---------- 天氣 ----------
## kind 同 RaceSetup.weather；intensity 0 到 1；wetness 為場地濕度；wear 為內側損耗；seconds 為漸變時間
func set_weather(kind: int, intensity := 1.0, wetness := 0.0, wear := 0.0, seconds := 0.0) -> void:
	var a: Array = LOOK[Weather.CLOUDY]; var b: Array = LOOK[kind]
	_to = _mix(a, b, lerpf(.4, 1.0, intensity)) if kind in [Weather.RAIN, Weather.HEAVY_RAIN, Weather.FOG, Weather.SNOW] else b.duplicate()
	_from = _look.duplicate() if _look.size() else _to.duplicate(); _wet.y = _wet.x; _wet.z = wetness; _secs = seconds; _k = 0.0 if seconds > 0.0 else 1.0
	_mats.ground.set_shader_parameter("wear", wear)
	_apply(_k)
func _mix(a: Array, b: Array, k: float) -> Array:
	var o := []; for i in a.size(): o.append(lerp(a[i], b[i], k))
	return o
func _apply(k: float) -> void:
	_look = _mix(_from, _to, k); _wet.x = lerpf(_wet.y, _wet.z, k); var L := {}
	for i in KEYS.size(): L[KEYS[i]] = _look[i]
	if _dusk > 0.0: _to_dusk(L)
	if _night > 0.0: var day := L.duplicate(); _to_night(L); for q in L: L[q] = lerp(day[q], L[q], _night)
	_blow(L)
	for n in ["ground", "structure", "foliage", "hedge"]: _mats[n].set_shader_parameter("snow", L.snow)
	for n in ["ground", "structure", "foliage", "sky", "water"]: _mats[n].set_shader_parameter("night", _night)
	RaceHorse.snow = L.snow; _mats.snow.set_shader_parameter("amount", L.snow); _mats.snow.set_shader_parameter("tint", (L.lit as Color).lerp(Color.WHITE, .7) if _night < .5 else Color(.80,.83,.90)); _snow.visible = L.snow > .01
	for q in [["top", "top"], ["horizon", "horizon"], ["cloud_lit", "lit"], ["cloud_dark", "dark"], ["cover", "cover"], ["sun_glow", "glow"]]: _mats.sky.set_shader_parameter(q[0], L[q[1]]); _mats.water.set_shader_parameter(q[0], L[q[1]])
	sun.light_energy = L.sun; sun.light_color = L.sun_col; env.ambient_light_color = L.amb; env.ambient_light_energy = L.amb_e; env.fog_light_color = L.fog; env.fog_density = L.fog_d
	for n in ["ground", "structure"]: _mats[n].set_shader_parameter("sky_color", (L.horizon as Color).lerp(L.lit, .4)); _mats[n].set_shader_parameter("wet", _wet.x)
	for n in ["foliage", "hedge"]: _mats[n].set_shader_parameter("wet", _wet.x); _mats[n].set_shader_parameter("wind", minf(L.wind + wind.length() * .5, 1.8)); _mats[n].set_shader_parameter("wind_v", wind)
	_mats.structure.set_shader_parameter("lights", L.lights)
	if _mats.has("chute"):
		for q in ["snow", "night", "sky_color", "wet", "wear", "gust", "wind_v", "gust_at"]: _mats.chute.set_shader_parameter(q, _mats.ground.get_shader_parameter(q))
		_mats.chute.set_shader_parameter("dirt_track", 0.0)
	for n in ["rain", "splash"]: _mats[n].set_shader_parameter("amount", L.rain); _mats[n].set_shader_parameter("tint", (L.lit as Color).lerp(Color.WHITE, .35))
	for n in ["sky", "water"]: _mats[n].set_shader_parameter("sun_tint", (L.sun_col as Color).lerp(Color(1,.92,.75), 1.0 - _dusk)); _mats[n].set_shader_parameter("dusk", _dusk * (1.0 - _night) * (1.0 - smoothstep(.003, .012, L.fog_d)))
	for g in [crowd, paddock.crowd]: g.set_rain(maxf(L.rain, L.snow * .22)); g.set_night(_night)
	for m in _cloth: m.set_shader_parameter("wet", _wet.x)
	_rain.visible = L.rain > .01; _splash.visible = L.rain > .01
## 夜賽。course.night 為真時 build() 會自動開啟；也可以對任何賽場使用
func set_night(on: bool) -> void: set_time(20.0 if on else 13.0)
## 時刻 0 到 24。16 點起漸入黃昏，18 點半前後最暗的暮色，19 點起為夜賽；清晨 5 到 8 點同樣是低斜的暖光
func set_time(h: float) -> void:
	hour = fposmod(h, 24.0); _dusk = smoothstep(15.6, 17.2, hour) if hour > 12.0 else 1.0 - smoothstep(6.6, 8.2, hour); _night = smoothstep(17.8, 19.0, hour) if hour > 12.0 else 1.0 - smoothstep(4.8, 6.0, hour)
	if _night > 0.0 and not _lamps: _towers()
	if _lamps: _lamps.visible = _night > 0.0; _halo.set_shader_parameter("power", _night)
	_aim_sun(); _apply(_k)
func time_name() -> String: return "夜間" if _night > .5 else (("黃昏" if hour > 12.0 else "清晨") if _dusk > .4 else "白天")
## 最後直線的順風（正）或逆風（負），m/s，同 RaceSetup.wind。0 為依天氣吹微風
func set_wind(mps: float) -> void: _wind_mps = mps; _apply(_k)
func _blow(L: Dictionary) -> void:
	wind = Vector2(_wind_mps, absf(_wind_mps) * .22 * _dir) * .1 if absf(_wind_mps) > .1 else Vector2(.8, .6 * _dir) * L.wind * .24
	HorseVisual.air = Vector3(wind.x, 0, wind.y) * 10.0
	if _flag: _flag.set_shader_parameter("wind_v", wind)
	_mats.ground.set_shader_parameter("gust", smoothstep(.18, .8, wind.length()) * (1.0 - L.snow)); _mats.ground.set_shader_parameter("wind_v", wind)
	for m in _cloth: _cloth_wind(m)
	var fog := smoothstep(.006, .015, L.fog_d); _mist.visible = fog > .01; _mats.mist.set_shader_parameter("amount", fog); _mats.mist.set_shader_parameter("tint", (L.fog as Color).lerp(Color.WHITE, .18 * (1.0 - _night)))
	var lf: float = smoothstep(.42, .8, wind.length()) * (1.0 - L.snow) * (1.0 - minf(L.rain * 3.0, 1.0)); _leaves.visible = lf > .01; _mats.leaf.set_shader_parameter("amount", lf); _mats.leaf.set_shader_parameter("light", (L.lit as Color).lerp(Color.WHITE, .3) * lerpf(1.0, .75, _night)); _mats.leaf.set_shader_parameter("sand", float(course.surface))
func _cloth_wind(m: ShaderMaterial) -> void: m.set_shader_parameter("blow", smoothstep(.12, .9, wind.length()))
## 黃昏：太陽一側的地平線金橙、對側藍紫；雲越多顏色越灰
func _to_dusk(L: Dictionary) -> void:
	var grey: float = smoothstep(.45, 1.0, L.cover) * .78; var k := _dusk; var full := smoothstep(.002, .012, L.fog_d)
	for q in [["top", Color(.15,.21,.44)], ["horizon", Color(1.18,.62,.22)], ["lit", Color(1.20,.66,.38)], ["dark", Color(.56,.36,.44)], ["fog", Color(.90,.58,.40)]]:
		var c: Color = L[q[0]]; var g := Color(c.r * .72, c.g * .58, c.b * .60); L[q[0]] = c.lerp((q[1] as Color).lerp(g, maxf(grey, full * .7)), k)
	L.glow = lerpf(L.glow, L.glow * 1.5, k); L.sun = lerpf(L.sun, L.sun * 1.15, k); L.sun_col = (L.sun_col as Color).lerp(Color(1,.60,.31).lerp(Color(.95,.76,.66), grey), k)
	L.amb = (L.amb as Color).lerp(Color(.92,.78,.80), k); L.amb_e = lerpf(L.amb_e, 1.06, k); L.fog_d = L.fog_d + .0004 * k; L.lights = maxf(L.lights, k)
## 旗桿：內場沿最後直線與對面直線，旗面由著色器依風向與風力擺動
func _flags() -> void:
	var xf: Array[Transform3D] = []; var rem := 14.0
	while rem < course.home + 40.0: xf.append(Transform3D(Basis.IDENTITY, point(rem, -5.3))); rem += 26.0
	rem = back.x + 40.0
	while rem < back.y - 40.0: xf.append(Transform3D(Basis.IDENTITY, point(rem, -5.3))); rem += 65.0
	for x in xf: flag_spots.append(x.origin)
	var p := MeshKit.new(); p.tube([Vector3(0, -.3, 0), Vector3(0, 7.6, 0)], .05, 5, Color(.80,.81,.82)); p.tube([Vector3(0, 7.6, 0), Vector3(0, 7.72, 0)], .09, 5, Color(.70,.52,.14)); _multi(p.commit(), xf, _mats.structure, 420.0)
	var b := MeshKit.new(); var n := 12
	for i in n: var u := float(i) / n; var w := float(i + 1) / n; b.quad(Vector3(u, 0, 0), Vector3(w, 0, 0), Vector3(w, 1, 0), Vector3(u, 1, 0), Color.WHITE, 0, [Vector2(u, 0), Vector2(w, 0), Vector2(w, 1), Vector2(u, 1)])
	_flag = ShaderMaterial.new(); _flag.shader = load("res://art/course/flag.gdshader"); _flag.set_shader_parameter("a", (scenery.t.seat[0] as Color).srgb_to_linear()); _flag.set_shader_parameter("b", (scenery.t.seat[1] as Color).srgb_to_linear())
	var f := _multi(b.commit(), xf, _flag, 420.0, true); f.custom_aabb = AABB(Vector3(-1500, -20, -1500), Vector3(3000, 80, 3000)); f.name = "Flags"
## 把白天的天氣參數換成夜間版本：天空變暗、主光改為照明燈，霧雨雪被燈光照亮
func _to_night(L: Dictionary) -> void:
	var haze := clampf(L.fog_d / .004, 0.0, 1.0) * .8 + clampf(L.fog_d / .016, 0.0, 1.0) * .4; var grey: float = clampf(L.cover, 0.0, 1.0)
	L.top = Color(.035,.060,.140).lerp(Color(.075,.085,.120), grey); L.horizon = Color(.120,.150,.250).lerp(Color(.200,.215,.255), clampf(haze, 0.0, 1.0)); L.lit = Color(.200,.215,.270); L.dark = Color(.085,.095,.135)
	L.glow = 0.0; L.sun = 1.45 - .35 * clampf(haze, 0.0, 1.0); L.sun_col = Color(1,.97,.90); L.amb = Color(.62,.72,.95); L.amb_e = .64; L.fog = Color(.105,.125,.185).lerp(Color(.235,.250,.290), clampf(haze, 0.0, 1.0)); L.lights = 1.0
	if _halo: _halo.set_shader_parameter("haze", clampf(haze, 0.0, 1.2))
## 照明塔：看台範圍外沿外側與內場各一排；看台段裝在屋簷前緣
func _towers() -> void:
	var was := _ring; _ring = true; _lamps = Node3D.new(); add_child(_lamps); _halo = ShaderMaterial.new(); _halo.shader = load("res://art/course/halo.gdshader"); var m := MeshKit.new(); var hx: Array[Transform3D] = []; var P := Color(.50,.52,.54); var uv := [Vector2(0,0), Vector2(6,0), Vector2(6,3), Vector2(0,3)]
	var a := _stand_a() + 40.0; var b := _stand_b() - 40.0; var n := int(course.lap / 80.0)
	for i in n:
		var rem: float = course.lap * (i + .5) / n
		for q in [[_sw + 21.0, 1.0, 27.0], [-32.0, -1.0, 23.0]]:
			if q[1] > 0.0 and (rem < a or rem > course.lap + b): continue
			if q[1] < 0.0 and (i % 2 or (rem < 140.0 or rem > course.lap - 60.0)): continue      # 大螢幕與終點附近留空
			var t := place(rem, q[0]); t.origin.y = height(rem) * float(q[1] < 0.0); var x: float = q[1] * -_dir      # 本地 X 朝場外為正
			if in_chute(t.origin, 9.0): continue
			lamp_spots.append(t.origin); t.basis = Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)); m.xf = t; var H: float = q[2]; var inn := Vector3(-x * _dir * _dir, 0, 0)
			m.tube([Vector3(0, -.5, 0), Vector3(0, H, 0)], .30, 6, P)
			var c := Vector3(0, H + 1.2, 0) + inn * .5; var up := Vector3(0, 1.35, 0) + inn * -.75; var side := Vector3(0, 0, 3.0)      # 燈板下傾
			m.quad(c - side + up, c + side + up, c + side - up, c - side - up, Color.WHITE, 5, uv); var bk := inn * -.18; m.quad(c - side + up + bk, c + side + up + bk, c + side - up + bk, c - side - up + bk, Color(.12,.13,.14))
			var o := t * c; var f := t.basis * (inn * .85 + Vector3(0, -.5, 0)); hx.append(Transform3D(Basis.looking_at(-f.normalized(), Vector3.UP).scaled(Vector3.ONE * 7.0), o))
	m.xf = Transform3D.IDENTITY; var sa := _stand_a(); var sb := _stand_b(); var me := sb + (sa - sb) * .64
	for q in [[-me, -sb, 34.0 + 7.0, 36.4], [-sa, -me - 12.0, 37.0 + 4.0, 19.5]]:      # 屋簷：[x0, x1, 深度, 高度]，同 _block()
		var k := int((q[1] - q[0]) / 12.0)
		for i in k:
			var x := lerpf(q[0], q[1], (i + .5) / k); var c := Vector3(x, q[3] - .55, (_sw + q[2] - .35) * _dir); var side := Vector3(2.2, 0, 0); var up := Vector3(0, .55, -.30 * _dir)
			m.quad(c - side + up, c + side + up, c + side - up, c - side - up, Color.WHITE, 5, [Vector2(0,0), Vector2(5,0), Vector2(5,1), Vector2(0,1)]); hx.append(Transform3D(Basis.looking_at(Vector3(0, .45, _dir).normalized(), Vector3.UP).scaled(Vector3.ONE * 4.5), c))
	var node := _node(m.commit(), _mats.structure); node.reparent(_lamps); node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new(); quad.size = Vector2.ONE; var h := _multi(quad, hx, _halo); h.reparent(_lamps); h.custom_aabb = AABB(Vector3(-1500, -10, -1500), Vector3(3000, 80, 3000)); _ring = was
func snow_amount() -> float: return _look[KEYS.find("snow")]
func rain_amount() -> float: return _look[KEYS.find("rain")]
func wetness() -> float: return _wet.x

## 每個畫面呼叫一次。dt 用比賽時間（慢動作時雨也變慢，暫停時停住）；rem 為鏡頭拍攝處離終點的距離
func update(dt: float, cam: Camera3D, rem := 0.0) -> void:
	if _k < 1.0: _k = minf(1.0, _k + dt / _secs); _apply(_k)
	var f0 := point(rem, _w * .3, 1.0); crowd.update(dt, f0); for m in _cloth: m.set_shader_parameter("clock", _clock)
	_clock = fposmod(_clock + dt, 3600.0); for n in ["foliage", "structure", "water"]: _mats[n].set_shader_parameter("clock", _clock)
	_flag.set_shader_parameter("clock", _clock); _gust = (_gust + wind * 11.0 * dt).posmod(4000.0); _mats.ground.set_shader_parameter("gust_at", _gust); var here := cam.global_position
	_drift = (_drift + Vector3(wind.x, 0, wind.y) * 10.0 * dt).posmod(2000.0)      # 風吹過的距離，霧團與落葉共用
	if _mist.visible: _mats.mist.set_shader_parameter("center", Vector3(here.x, point(rem, 0.0).y, here.z) - Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z) * 24.0); _mats.mist.set_shader_parameter("drift", _drift * .35)
	if _leaves.visible: _mats.leaf.set_shader_parameter("center", Vector3(here.x, point(rem, 0.0).y + 2.6, here.z) - Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z) * 13.0); _mats.leaf.set_shader_parameter("drift", _drift); _mats.leaf.set_shader_parameter("clock", _clock)
	if not _rain.visible and not _snow.visible: _cam_prev = cam.global_position; return
	var pos := cam.global_position
	if dt > 0.0 and _cam_prev != Vector3.INF:
		var v := (pos - _cam_prev) / dt
		if v.length() < 45.0: _cam_v = _cam_v.lerp(v, .3)      # 切鏡時沿用原本的速度
	_cam_prev = pos
	var fall := Vector3(wind.x * 10.0, -9.0, wind.y * 10.0); var box := Vector3(26, 15, 26); var c := pos - cam.global_basis.z * 11.0
	if _snow.visible and not _rain.visible: fall = Vector3(wind.x * 10.0, -1.5, wind.y * 10.0)
	_shift = (_shift + fall * dt / box).posmod(1.0)
	_mats.rain.set_shader_parameter("center", c); _mats.rain.set_shader_parameter("shift", (_shift - c / box).posmod(1.0)); _mats.rain.set_shader_parameter("rel", fall - _cam_v)
	if _snow.visible:
		for q in [["center", c], ["shift", (_shift - c / box).posmod(1.0)], ["rel", fall - _cam_v], ["clock", _clock]]: _mats.snow.set_shader_parameter(q[0], q[1])
	if not _splash.visible: return
	# 水花：鏡頭看到的地面附近，賽道面以平面近似
	var o := point(rem, _w * .3); var f := place(rem, 0.0).basis.z; var g := f.y / maxf(Vector2(f.x, f.z).length_squared(), .01)
	_mats.splash.set_shader_parameter("center", o); _mats.splash.set_shader_parameter("clock", _clock)
	_mats.splash.set_shader_parameter("ground", Vector4(o.y - g * (f.x * o.x + f.z * o.z) + .01, g * f.x, g * f.z, 0))

func _node(m: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = m; n.material_override = mat; add_child(n); return n
func _multi(mesh: Mesh, xf: Array[Transform3D], mat: Material, far := 0.0, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.use_colors = custom; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i]); if custom: mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, Color(fposmod(i * .618, 1.0), 0, 0))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0: n.visibility_range_end = far
	add_child(n); return n
