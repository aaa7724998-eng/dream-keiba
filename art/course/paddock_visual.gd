class_name PaddockVisual
extends Node3D
## 圍場：橢圓步道、草坪、內外欄、階梯看台與人潮。節點原點為圍場中心，X 為長軸。
## 馬的位置用 place(u, lane)：u 為沿步道前進的公尺（逆時針），lane 為離步道中心的公尺（正值往外）。

const HALF := 13.0                ## 直線段的一半
const R := 10.5                   ## 步道中心線的彎道半徑
const WIDE := 4.4                 ## 步道寬
const ROWS := 7                   ## 觀眾排數
const LOOP := 4.0 * HALF + TAU * R
var crowd: CrowdVisual
var _mats := {}
var _grooms: PeopleSet
var _leads: MultiMesh
var _board: Label3D

## 步道上的位置與朝向（世界座標）
func place(u: float, lane := 0.0) -> Transform3D: return global_transform * local(u, lane)
func local(u: float, lane := 0.0) -> Transform3D:
	var q := fposmod(u, LOOP); var r := R + lane; var p := Vector3.ZERO; var a := 0.0; var L := HALF * 2.0; var B := PI * R
	if q < L: p = Vector3(-HALF + q, 0, r)
	elif q < L + B: a = (q - L) / R; p = Vector3(HALF + sin(a) * r, 0, cos(a) * r)
	elif q < 2 * L + B: a = PI; p = Vector3(HALF - (q - L - B), 0, -r)
	else: a = PI + (q - 2 * L - B) / R; p = Vector3(-HALF + sin(a) * r, 0, cos(a) * r)
	return Transform3D(Basis(Vector3.UP, PI * .5 + a), p)

func build(mats: Dictionary, id := "") -> void:
	_mats = mats; var g := MeshKit.new(); var n := 72; var at := func(i: int, lane: float, y: float) -> Vector3: var t := local(LOOP * i / n, lane); return Vector3(t.origin.x, y, t.origin.z)
	var E := WIDE * .5; var stepw := .85; var rise := .34; var o0 := E + 1.5
	for i in n:
		var ring := func(l0: float, y0: float, l1: float, y1: float, col: Color) -> void: g.quad(at.call(i, l0, y0), at.call(i + 1, l0, y0), at.call(i + 1, l1, y1), at.call(i, l1, y1), col)
		ring.call(-E, .05, E, .05, Color(.21, .105, .075) if i % 2 else Color(.20, .10, .07)); ring.call(E, .05, E + .25, .12, Color(.52,.52,.50)); ring.call(E + .25, .12, o0, .12, Color(.105,.17,.045))
		for k in ROWS: var y := .12 + rise * k; ring.call(o0 + stepw * k, y, o0 + stepw * k, y + rise, Color(.34,.34,.33)); ring.call(o0 + stepw * k, y + rise, o0 + stepw * (k + 1), y + rise, Color(.44,.43,.41))
		var top := .12 + rise * ROWS; ring.call(o0 + stepw * ROWS, top, o0 + stepw * ROWS + 1.6, top, Color(.40,.39,.37)); ring.call(o0 + stepw * ROWS + 1.6, top, o0 + stepw * ROWS + 1.6, 0.0, Color(.50,.50,.48))
	_add(g.commit(), _mats.structure)
	# 草坪沿用場地材質（UV 固定在一般草地的範圍），花木用植物材質
	var turf := MeshKit.new(); var lawn := MeshKit.new(); var uv := []; uv.resize(4); uv.fill(Vector2(1000.0, -3.0))
	for i in n: turf.tri(Vector3(0, .10, 0), at.call(i + 1, -E - .15, .08), at.call(i, -E - .15, .08), Color.WHITE, 0, uv); turf.quad(at.call(i + 1, -E, .05), at.call(i, -E, .05), at.call(i, -E - .15, .08), at.call(i + 1, -E - .15, .08), Color.WHITE, 0, uv)
	_add(turf.commit(), _mats.ground)
	var rng := RandomNumberGenerator.new(); rng.seed = 6
	for q in [Vector3(-9, 0, 2.5), Vector3(-6.2, 0, 4.0), Vector3(8.5, 0, 3.6), Vector3(10.6, 0, 1.8), Vector3(0, 0, 5.2)]:
		var s := rng.randf_range(.9, 1.5); lawn.blob(q + Vector3(0, s * .55, 0), Vector3(1.25, .8, 1.25) * s, Color(.10,.20,.05), rng, s * .7, s * 1.4, .12)
	lawn.blob(Vector3(0, .12, 1.2), Vector3(4.6, .30, 1.7), Color(.08,.15,.04), rng, .1, .5, .05)
	for i in 70: var a := i * 2.4; var d := sqrt((i + .5) / 70.0); lawn.blob(Vector3(cos(a) * 4.1 * d, .46 - .22 * d * d, 1.2 + sin(a) * 1.45 * d), Vector3(.17, .10, .17), [Color(.50,.06,.10), Color(.62,.45,.06), Color(.60,.55,.58)][int(d * 2.99)], rng, .2, .5, .1)
	_add(lawn.commit(), _mats.hedge)
	# 內外欄：外欄較高，附面板掛應援布條
	var f := MeshKit.new(); var W := Color(.88,.89,.88)
	for q in [[-E - .1, .95], [-E - .1, .55], [E + .1, 1.05], [E + .1, .60]]: var pts := []; for i in n + 1: pts.append(at.call(i, q[0], q[1])); f.tube(pts, .035, 5, W)
	for i in n: for q in [[-E - .1, .95], [E + .1, 1.05]]: f.box(at.call(i, q[0], q[1] * .5), Vector3(.05, q[1], .05), W)
	# 電子看板
	f.box(Vector3(0, 6.2, -R - 11.2), Vector3(13.0, 4.6, .8), Color(.16,.18,.20)); f.box(Vector3(0, 6.2, -R - 10.78), Vector3(12.4, 4.0, .06), Color(.010,.030,.060), 4)
	for x in [-4.5, 4.5]: f.box(Vector3(x, 2.2, -R - 11.3), Vector3(.5, 4.4, .5), Color(.45,.47,.48))
	_add(f.commit(), _mats.structure)
	_board = Label3D.new(); _board.font_size = 110; _board.pixel_size = .0105; _board.outline_size = 0; _board.modulate = Color(.95,.93,.80); _board.double_sided = false; _board.position = Vector3(0, 6.2, -R - 10.72); add_child(_board)
	# 人潮：越前排越先站滿
	crowd = CrowdVisual.new(); add_child(crowd); var origin := global_transform; var parts := {}
	var ready := true; for k in 16: ready = crowd.reuse("%s_paddock_%d" % [id, k], 1.0) and ready
	for k in 0 if ready else ROWS:
		var lane := o0 + stepw * (k + .45); var u := 0.0
		while u < LOOP:
			u += rng.randf_range(.50, .74) * R / (R + lane * .55); var t := local(u, lane + rng.randf_range(-.16, .16)); var key := int(clampf(u / LOOP * 8.0, 0.0, 7.0)) + (0 if k < 3 else 8)      # 前三排用模型，後面用圖卡
			if absf(t.origin.x) < 6.8 and t.origin.z < -R - 7.6: continue      # 看板下方
			if not parts.has(key): parts[key] = []
			parts[key].append([origin * (t.origin + Vector3(0, .12 + rise * (k + 1), 0)), (k + rng.randf() * 2.2) / (ROWS + 2.2)])
	crowd.top_level = true; crowd.global_transform = Transform3D.IDENTITY     # 位置已是世界座標，朝向也以世界座標計算
	for key in parts: crowd.add_group(parts[key], false, false, 1.0, key < 8, "%s_paddock_%d" % [id, key])
	crowd.set_density(.3)
	# 牽馬人員
	_grooms = PeopleSet.new(); add_child(_grooms); var list := []
	for i in 18: list.append({kind = [4, 10, 3, 11, 0, 4, 5, 10][i % 8], style = [0, 1, 0, 1, 1, 0, 0, 1][i % 8], colour = [Color(.03,.06,.16), Color(.05,.16,.10), Color(.22,.04,.05), Color(.10,.10,.11)][(i * 5 + i / 8) % 4], r = rng.randf(), g = rng.randf()})
	_grooms.build(list, 1.0); _grooms.set_count(0)
	_leads = MultiMesh.new(); _leads.transform_format = MultiMesh.TRANSFORM_3D; var bar := BoxMesh.new(); bar.size = Vector3(.018, .018, 1.0); _leads.mesh = bar; _leads.instance_count = 36; _leads.visible_instance_count = 0
	var ln := MultiMeshInstance3D.new(); ln.multimesh = _leads; ln.top_level = true; ln.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 200, 8000)); var lm := StandardMaterial3D.new(); lm.albedo_color = Color(.42, .10, .08); lm.roughness = 1.0; ln.material_override = lm; add_child(ln)

func set_board(text: String) -> void: _board.text = text
## 馬匹目前的 u 與 lane；牽馬人員走在馬頭內側。walked 為累計步行公尺，用來擺腿
func set_grooms(us: Array, lane := 0.0, walked := 0.0) -> void:
	_leads.visible_instance_count = 0; _grooms.set_count(us.size()); _grooms.walk(walked)
	for i in us.size(): _grooms.put(i, local(us[i] + 1.10, lane - .66))
## 牽繩：從牽馬人員的手到銜鐵環，微微下垂。馬匹 refresh() 之後呼叫，horses 順序與 set_grooms 相同
func set_leads(horses: Array) -> void:
	_leads.visible_instance_count = horses.size() * 2
	for i in horses.size():
		var a: Vector3 = _grooms.hand(i); var b: Vector3 = horses[i].visual.bit_position(1); var m := (a + b) * .5 - Vector3(0, .05, 0)
		for q in [[0, a, m], [1, m, b]]: var d: Vector3 = q[2] - q[1]; _leads.set_instance_transform(i * 2 + q[0], Transform3D(Basis.looking_at(d, Vector3.UP).scaled_local(Vector3(1, 1, d.length())), (q[1] + q[2]) * .5))
func _add(m: Mesh, mat: Material) -> void:
	var n := MeshInstance3D.new(); n.mesh = m; n.material_override = mat; add_child(n)
