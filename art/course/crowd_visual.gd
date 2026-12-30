class_name CrowdVisual
extends Node3D
## 一群觀眾。動作全在著色器裡，每個畫面只更新幾個參數，人數不影響處理器。

enum Mood { CALM, EXPECT, TENSE, CHEER, STUNNED, GASP }   ## 平靜 期待 緊張 歡呼 錯愕 驚呼
const KEYS := ["stand", "raise", "phone", "shock", "bounce", "react", "tempo"]
const MOODS := [[.04,.00,.02,.00,.0,.10,2.0], [.25,.04,.12,.00,.15,.20,3.0], [.50,.10,.08,.00,.25,.80,5.0], [.96,.62,.10,.00,1.0,1.0,8.5], [.80,.00,.02,.55,.0,.00,1.5], [.90,.06,.03,.40,.10,.00,4.0]]
const NEAR := 55.0                ## 這個距離內用立體模型，之外用卡片

var _card: ShaderMaterial
var _body: ShaderMaterial
var _groups: Array = []           ## [{nodes, count, weight}]
var _now: Array = []
var _goal: Array = []
var _clock := 0.0
var _density := -1.0
static var _quad: QuadMesh
static var _low: Array = []       ## 12 種人的群眾用模型
static var _high: Array = []      ## 近看用
static var _cache := {}
## 種類：0 青年男 1 青年女 2 上班族 3 學生女 4 中年男 5 中年女 6 老先生 7 老太太 8 男童 9 女童 10 高個 11 壯碩男。每種兩款髮型與配件，長相 = 種類 × 2 + 款式
const SHARE := [.15, .12, .09, .10, .14, .09, .08, .05, .035, .035, .055, .055]
const STEP := [.44, .40, .44, .40, .42, .38, .34, .30, .30, .30, .46, .42]

static func load_meshes() -> void:
	if not _low.is_empty(): return
	_quad = QuadMesh.new(); _quad.size = Vector2.ONE; _low.resize(12); _high.resize(12); var s: Node = load("res://art/course/crowd.glb").instantiate()
	for n: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false): (_low if n.name.begins_with("L") else _high)[int(str(n.name).substr(1))] = n.mesh
	s.free()
func _init() -> void:
	var here := "res://art/course"; load_meshes(); _card = ShaderMaterial.new(); _card.shader = load(here + "/crowd_card.gdshader"); _body = ShaderMaterial.new(); _body.shader = load(here + "/crowd_body.gdshader")
	for k: String in ["a", "b"]: _card.set_shader_parameter("sheet_" + k, load(here + "/crowd_%s.png" % k))
	_now = MOODS[0].duplicate(); _goal = _now
	_card.set_shader_parameter("tempo", 2.0)

static func pick_kind(r: RandomNumberGenerator) -> int:
	var x := r.randf(); for i in SHARE.size(): x -= SHARE[i]; if x < 0.0: return i
	return 0
## spots：[Vector3 位置, 0 到 1 的入座順序]；seated 坐著、roof 屋簷下。weight 為這一區相對的熱門程度。
## models 為真時，NEAR 公尺內換成立體模型。key 不為空時快取，同一場地重建時不必重算；先用 reuse() 檢查，已快取就不必再產生 spots
func add_group(spots: Array, seated: bool, roof: bool, weight: float, models: bool, key: String) -> void:
	if spots.is_empty(): return
	spots.sort_custom(func(a, b): return a[1] < b[1]); var buf := PackedFloat32Array(); buf.resize(spots.size() * 20); var r := RandomNumberGenerator.new(); r.seed = spots.size() * 7 + int(spots[0][0].x); var of := []; for k in 12: of.append(PackedInt32Array())
	for i in spots.size():
		var p: Vector3 = spots[i][0]; var kind := pick_kind(r); var s := r.randf_range(.94, 1.06); var fat := s * (r.randf_range(.94, 1.12) if kind < 8 or kind > 9 else r.randf_range(.92, 1.04)); if kind == 8 or kind == 9: s *= r.randf_range(.82, 1.14); fat = lerpf(fat, s, .6)
		var c := cloth_colour(r, kind); var o := i * 20; of[kind].append(i)
		for q in [[0, fat], [3, p.x], [5, s], [7, p.y], [10, fat], [11, p.z], [12, c.r], [13, c.g], [14, c.b], [15, 1.0], [16, r.randf()], [17, r.randf()], [18, float(seated) + 2.0 * (kind * 2 + r.randi() % 2)], [19, float(roof)]]: buf[o + q[0]] = q[1]
	var sets := [_multi(_quad, buf)]
	if models:
		for k in 12:
			if of[k].is_empty(): sets.append(null); continue
			var part := PackedFloat32Array(); for i: int in of[k]: part.append_array(buf.slice(i * 20, i * 20 + 20))
			sets.append(_multi(_low[k], part))
	var box := AABB(spots[0][0], Vector3.ZERO); for q in spots: box = box.expand(q[0])
	_cache[key] = {sets = sets, box = box, of = of, spots = PackedVector3Array(spots.map(func(q): return q[0]))}; reuse(key, weight)
static func _multi(mesh: Mesh, buf: PackedFloat32Array) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = buf.size() / 20; mm.buffer = buf; return mm
func reuse(key: String, weight: float) -> bool:
	if not _cache.has(key): return false
	var c: Dictionary = _cache[key]; var sets: Array = c.sets; var box: AABB = c.box; var nodes := []
	for k in sets.size():
		if sets[k] == null: nodes.append(null); continue
		var n := MultiMeshInstance3D.new(); n.multimesh = sets[k]; n.material_override = _card if k == 0 else _body; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(box.position - Vector3(1, .2, 1), box.size + Vector3(2, 2.8, 2))
		if sets.size() == 1: n.visibility_range_end = 900.0
		elif k == 0: n.visibility_range_begin = NEAR
		else: n.visibility_range_end = NEAR
		add_child(n); nodes.append(n)
	_groups.append({nodes = nodes, count = c.spots.size(), weight = weight, spots = c.spots, of = c.of}); return true

static func cloth_colour(r: RandomNumberGenerator, kind := 0) -> Color:
	var k := r.randf()
	if kind == 2: return [Color(.018,.022,.040), Color(.030,.030,.034), Color(.075,.080,.090), Color(.020,.035,.080), Color(.10,.085,.065)][int(k * 4.99)] * r.randf_range(.8, 1.4)
	if kind == 6 or kind == 7: return Color.from_hsv([.08, .10, .60, .95, .30, .75][r.randi() % 6], r.randf_range(.10, .42), r.randf_range(.32, .70)).srgb_to_linear()
	if kind == 8 or kind == 9: return Color.from_hsv(r.randf(), r.randf_range(.35, .62), r.randf_range(.62, .88)).srgb_to_linear()
	if k < .30: var g := r.randf_range(.45, .75); return Color(g, g, g * r.randf_range(.92, 1.04))
	if k < .50: return Color(.030, .036, .055) * r.randf_range(1.0, 2.6)
	if k < .66: return Color(.05, .09, .22) * r.randf_range(.9, 2.0)
	if k < .78: return Color(.42, .34, .22) * r.randf_range(.6, 1.2)
	return Color.from_hsv(r.randf(), r.randf_range(.30, .70), r.randf_range(.40, .80)).srgb_to_linear()

## 0 到 1。熱門區先滿，冷門區仍會零星有人
func set_density(d: float) -> void:
	if absf(d - _density) < .001: return
	_density = d
	for g in _groups:
		var f := clampf(d * lerpf(g.weight, 1.0, d * d), 0.0, 1.0)
		var top := int(round(g.count * f)); for k in g.nodes.size(): if g.nodes[k]: g.nodes[k].multimesh.visible_instance_count = top if k == 0 else g.of[k - 1].bsearch(top); g.nodes[k].visible = f > 0.0
func people() -> int:
	var k := 0; for g in _groups: k += g.nodes[0].multimesh.visible_instance_count
	return k
## energy 0 到 1：同樣是歡呼，小比賽的動作幅度較小
func set_mood(m: int, instant := false, energy := 1.0) -> void:
	_goal = MOODS[m]
	if energy < 1.0: _goal = _goal.duplicate(); for i in [0, 1, 4]: _goal[i] *= lerpf(.35, 1.0, energy)
	if instant: _now = _goal.duplicate(); _push()
func set_rain(v: float) -> void:
	for m in [_card, _body]: m.set_shader_parameter("rain", clampf(v * 2.2, 0.0, 1.0))
func set_night(v: float) -> void: _card.set_shader_parameter("night", v)
## focus 為馬群位置，觀眾會看向那裡，靠近的人會起身、舉手
func update(dt: float, focus: Vector3) -> void:
	_clock = fposmod(_clock + dt, 3600.0); var k := 1.0 - exp(-dt * 2.6)
	if _now != _goal:
		_now = _now.duplicate()
		for i in _now.size() - 1: _now[i] = lerpf(_now[i], _goal[i], k); if absf(_now[i] - _goal[i]) < .002: _now[i] = _goal[i]
		_now[-1] = _goal[-1]   # 節奏直接換，避免相位亂跳
		_push()
	for m in [_card, _body]: m.set_shader_parameter("clock", _clock); m.set_shader_parameter("focus", focus)
func _push() -> void:
	for m in [_card, _body]: for i in KEYS.size(): m.set_shader_parameter(KEYS[i], _now[i])
