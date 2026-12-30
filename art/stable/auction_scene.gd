class_name AuctionScene
extends Node3D
## 拍賣會場：半圓形展示場、拍賣台、大螢幕與階梯式買家席。自帶燈光與 WorldEnvironment，不含相機。
## 用法：build(場次名稱) 一次；每匹馬 lot(...)，牽馬員把馬牽進場；有人出價 bid(...)；喊價 ask(次數)；落槌 hammer(...)。
## 每個畫面呼叫 update(dt)，鏡頭用 camera() = [Transform3D, 視角]（世界座標）。鏡頭平穩不晃動，主角都放在畫面上半部。
## 馬為已 setup() 的 RaceHorse，由呼叫端持有；換回馬房前呼叫 finish()。

enum Shot { ENTER, RING, BUYER, ME, DESK, HEAD, RESULT }
const ME := -1
const ENTER := 5.2                ## 進場走幾秒
const V := 1.45                   ## 步行速度
const STOP_X := -.55              ## 馬停下時原點的位置，馬頭朝 +X
const ROW := 1.15
const RISE := .36
const FIRST := 6.3                ## 第一排的 z
## 坐下時比站著低多少（同 crowd_types.gdshaderinc 的 SEAT），腿藏在桌子後面
const SINK := [.331, .267, .326, .239, .276, .211, .222, .146, .019, .0, .383, .278]
## 買家：[排, x, 種類, 款式, 衣服顏色]，順序同 Auction.RIVALS；最後一位是玩家
const BUYERS := [
	[0, -2.75, 4, 0, Color(.12,.20,.10)], [1, 2.6, 5, 1, Color(.62,.58,.52)], [0, 3.5, 2, 0, Color(.09,.10,.13)], [1, -3.7, 11, 0, Color(.20,.05,.04)],
	[1, -1.8, 2, 1, Color(.16,.17,.21)], [0, -4.7, 6, 0, Color(.22,.17,.12)], [1, 4.5, 1, 1, Color(.30,.36,.56)], [0, 5.4, 10, 1, Color(.17,.18,.22)],
	[0, 1.55, 0, 0, Color(.05,.13,.34)]]
const WOOD := Color(.205,.128,.080)
const DARK := Color(.085,.050,.034)
const RED := Color(.21,.018,.028)
const GOLD := Color(.56,.40,.17)
var shot := Shot.RING
var horse: RaceHorse
var _size := 1.0
var _mat: ShaderMaterial
var _glow: ShaderMaterial
var _paper: ShaderMaterial
var _confetti: MeshInstance3D
var _buyers: PeopleSet
var _staff: PeopleSet
var _groom: PeopleSet
var _crowd: CrowdVisual
var _lead: MultiMesh
var _env: Environment
var _sun: DirectionalLight3D
var _title: Label3D
var _price: Label3D
var _who: Label3D
var _paddles: MultiMesh
var _nums: Array[Label3D] = []
var _gavel: MeshInstance3D
var _raise := PackedFloat32Array()
var _want := PackedFloat32Array()
var _hold := PackedFloat32Array()
var _t := 0.0                     ## 這匹馬上場後的秒數
var _shot_t := 0.0
var _left := 0.0                  ## 插入鏡頭還剩幾秒
var _look_at := 0                 ## 插入鏡頭拍第幾位買家
var _calm := 1.0                  ## 會場亮度，喊到最後一次時變暗
var _calm_to := 1.0
var _desk := 0.0
var _desk_to := 0.0
var _over := -1.0                 ## 落槌後的秒數
var _sold := false
var _clock := 0.0
var _fresh := true
var _next := 9.0

# ---------- 給玩法端 ----------
func build(sale: String) -> void:
	_materials(); _lights(); var m := MeshKit.new(); _hall(m); _ring(m); _dais(m); _seats(m); _node(m.commit(), _mat); var c := MeshKit.new(); _ceiling(c); _node(c.commit(), _mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _beams(); _screen(sale); _people(); _party()

## 換一匹馬。size 為體型比例（1 歲馬約 0.92），quick 為真時馬已站在場中
func lot(h: RaceHorse, number: int, note: String, price: String, size := 1.0, quick := false) -> void:
	horse = h; _size = size; h.visual.bare = true; _t = ENTER + 1.0 if quick else 0.0; _over = -1.0; _fresh = true; _calm = 1.0; _calm_to = 1.0; _desk_to = .46; _left = 0.0; _next = 9.0
	_title.text = "%d 號　%s" % [number, note]; _price.text = price; _who.text = "起標"; _who.modulate = Color(.62,.68,.78); _paper.set_shader_parameter("t", 0.0); _confetti.visible = false
	for i in _want.size(): _want[i] = 0.0; _raise[i] = 0.0; _hold[i] = 0.0; _buyers.pose(i, 0.0)
	_go(Shot.RING if quick else Shot.ENTER)
	update(0.0)

## who 為 Auction.RIVALS 的編號，-1 是玩家。big 為大幅加價，舉手較久
func bid(who: int, price: String, name_: String, big := false) -> void:
	var i := BUYERS.size() - 1 if who == ME else clampi(who, 0, BUYERS.size() - 2); _price.text = price; _who.text = name_; _who.modulate = Color(.45,.95,.60) if who == ME else Color(1.0,.80,.32)
	for k in _hold.size(): if k != i: _hold[k] = minf(_hold[k], .25)
	_want[i] = 1.0; _hold[i] = 2.4 if big else 1.6; _calm_to = 1.0; _desk_to = .46; _look_at = i; for l in _nums: l.text = str(11 + i * 7 % 60 if who != ME else 88)
	_arrive(); _go(Shot.ME if who == ME else Shot.BUYER); _left = 1.5 if who == ME else 1.25

## 鑑定人喊「還有嗎」。count 為 0 到 2，越多次燈光越暗、氣氛越緊
func ask(count: int) -> void:
	_calm_to = [1.0, .80, .58][clampi(count, 0, 2)]; _desk_to = [.46, .62, 1.0][clampi(count, 0, 2)]
	if count >= 1 and _t > ENTER: _go(Shot.HEAD if count == 1 else Shot.DESK); _left = 1.6

## 落槌。sold 為假是主取り（賣方買回）；price 為最後的金額
func hammer(sold: bool, who: int, price := "") -> void:
	if price != "": _price.text = price
	_over = 0.0; _sold = sold; _arrive(); _desk_to = .46; _desk = 1.0; _calm_to = 1.0 if sold else .80; _left = 0.0; _go(Shot.DESK)
	_who.text = "落札" if sold else "主取り"; _who.modulate = Color(1.0,.36,.26) if sold else Color(.62,.68,.78)
	for i in _want.size(): _hold[i] = 0.0
	if sold and who == ME: _confetti.visible = true; _want[BUYERS.size() - 1] = 1.0; _hold[BUYERS.size() - 1] = 3.0

func finish() -> void:
	if is_instance_valid(horse): var v := horse.visual; v.look = 0.0; v.ears = 0.0; v.head_height = 0.0; v.fatigue = 0.0; v.sweat = 0.0
	horse = null

func update(dt: float) -> void:
	dt = clampf(dt, 0.0, .1); _t += dt; _clock = fposmod(_clock + dt, 600.0); _shot_t += dt
	if _over >= 0.0:
		_over += dt
		if _over > 1.1 and shot == Shot.DESK: _go(Shot.RESULT)
	elif _left > 0.0:
		_left -= dt
		if _left <= 0.0: _go(Shot.RING)
	elif shot == Shot.ENTER and _t >= ENTER: _go(Shot.RING); _fresh = true      # 停步的瞬間切鏡頭並直接換成站姿，不會看到腳滑動
	elif shot in [Shot.RING, Shot.HEAD] and _shot_t > _next: _go(Shot.HEAD if shot == Shot.RING else Shot.RING); _next = 5.0 if shot == Shot.HEAD else 9.0
	var k := 1.0 - exp(-dt * 2.2); _calm = lerpf(_calm, _calm_to, k); _desk = lerpf(_desk, _desk_to, 1.0 - exp(-dt * (16.0 if _over >= 0.0 else 6.0)))
	_env.ambient_light_energy = lerpf(.36, .86, _calm); _sun.light_energy = lerpf(1.0, 1.10, _calm); _glow.set_shader_parameter("power", lerpf(1.35, .80, _calm))
	for i in _want.size():
		_hold[i] = maxf(0.0, _hold[i] - dt); if _hold[i] <= 0.0: _want[i] = 0.0
		var was := _raise[i]; _raise[i] = lerpf(was, _want[i], 1.0 - exp(-dt * 9.0)); if absf(was - _raise[i]) > .001: _buyers.pose(i, _raise[i])
	_buyers.clock(_clock); _staff.clock(_clock); _staff.pose(0, _desk); _crowd.update(dt, global_position)
	if _confetti.visible: _paper.set_shader_parameter("t", maxf(_over, 0.0))
	_walk(dt); _hold_things()

func camera() -> Array:
	var p := Vector3.ZERO; var at := Vector3.ZERO; var f := 42.0; var y := .29; var u := smoothstep(0.0, 9.0, _shot_t)
	match shot:
		Shot.ENTER: var w := smoothstep(0.0, ENTER, _t); p = Vector3(lerpf(4.0, 2.4, w), 1.45, lerpf(4.6, 5.7, w)); at = Vector3(_horse_x(_t) + .55, 1.30, 0); f = 48.0
		Shot.RING: p = Vector3(lerpf(.8, -.8, u), 1.62, 9.3); at = Vector3(-.10, 1.62, 0); f = 45.0
		Shot.HEAD: p = Vector3(lerpf(3.9, 3.6, u), 1.75, lerpf(3.3, 3.6, u)); at = Vector3(.75, 1.62, 0); f = 42.0
		Shot.BUYER: var q := _spot(_look_at); p = q + Vector3(-signf(q.x) * .7, 1.62, -3.5); at = q + Vector3(.14, 1.56, 0); f = 54.0
		Shot.ME: var q := _spot(_look_at); p = Vector3(.95, 2.45, 9.35); at = Vector3(lerpf(q.x, 0.0, .42), 1.62, lerpf(q.z, 0.0, .42)); f = 52.0
		Shot.DESK: p = Vector3(3.9, 2.35, -.7 + .15 * u); at = Vector3(DESK.x - .15, 2.50, DESK.z - .5); f = 40.0
		Shot.RESULT: var w := smoothstep(0.0, 6.0, _shot_t); p = Vector3(lerpf(.9, .2, w), 1.55, lerpf(7.0, 9.0, w)); at = Vector3(0, 1.60, 0); f = 46.0
	var t := Transform3D(Basis.IDENTITY, p).looking_at(at, Vector3.UP); t = t * Transform3D(Basis(Vector3.RIGHT, -atan((1.0 - 2.0 * y) * tan(deg_to_rad(f) * .5))), Vector3.ZERO)      # 往下看，讓主角落在畫面上方 y 處
	return [global_transform * t, f]

# ---------- 動作 ----------
## 還沒走到就有人出價：直接站定
func _arrive() -> void: if _t < ENTER: _t = ENTER + .5; _fresh = true
func _go(s: int) -> void: shot = s as Shot; _shot_t = 0.0
## 進場：等速走，最後 1.4 公尺放慢停下
func _horse_x(t: float) -> float:
	var slow := 1.9; var a := ENTER - slow; var d := V * slow * .5; return STOP_X - d - V * (a - t) if t < a else STOP_X - d + d * (1.0 - pow(1.0 - clampf((t - a) / slow, 0.0, 1.0), 2.0))
func _walk(dt: float) -> void:
	if not is_instance_valid(horse) or not horse.is_inside_tree(): return
	var x := _horse_x(_t); var speed := (_horse_x(_t + .02) - _horse_x(_t - .02)) / .04; var v := horse.visual; horse.visible = true; horse.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI * .5).scaled(Vector3.ONE * _size), Vector3(x, FLOOR, 0))
	v.lean = 0.0; v.look = (.30 * sin(_clock * .47) + .22 * sin(_clock * 1.03)) * smoothstep(ENTER - .5, ENTER + 1.0, _t); v.head_height = .30 + .20 * sin(_clock * .37); v.ears = clampf(.5 + .5 * sin(_clock * .8), -1.0, 1.0)
	horse.stroll(HorseVisual.Gait.WALK if _t < ENTER else HorseVisual.Gait.STAND, (x + 40.0) / _size, maxf(speed, 0.0) / _size, dt, _fresh); _fresh = false
	_groom.put(0, Transform3D(Basis(Vector3.UP, PI * .5), Vector3(x + .84 * _size, FLOOR, -.70))); _groom.walk(x + 40.0, clampf(speed / 1.2, 0.0, 1.0))
	var a := _groom.hand(0); var b: Vector3 = v.bit_position(1); var m := (a + b) * .5 - Vector3(0, .06, 0); var n := 0
	for q in [[a, m], [m, b]]: var d: Vector3 = q[1] - q[0]; _lead.set_instance_transform(n, Transform3D(Basis.looking_at(d, Vector3.UP).scaled_local(Vector3(1, 1, d.length())), (q[0] + q[1]) * .5)); n += 1
func _spot(i: int) -> Vector3: var b: Array = BUYERS[i]; return Vector3(b[1], RISE * (b[0] + 1), FIRST + ROW * b[0] + .60)
func _hold_things() -> void:
	for i in _raise.size():
		var q := _buyers.palm(i); var up := (Vector3.UP * .8 - q.basis.y * .3).normalized(); var z := (_buyers._show[i] as Transform3D).basis.z; var x := up.cross(global_basis * z).normalized(); var size := smoothstep(.25, .7, _raise[i]); var at := Transform3D(Basis(x, up, x.cross(up)), q.origin); _paddles.set_instance_transform(i, at.scaled_local(Vector3.ONE * maxf(size, .001)))
		if i == _look_at: for k in 2: _nums[k].visible = size > .5; _nums[k].global_transform = at * Transform3D(Basis(Vector3.UP, PI * k), Vector3(0, .30, .014 if k == 0 else -.014))
	var g := _staff.palm(0); _gavel.global_transform = Transform3D(g.basis * Basis(Vector3.RIGHT, -1.35), g.origin)

# ---------- 會場 ----------
const FLOOR := .12
const DESK := Vector3(1.75, 0, -4.6)
func _node(mesh: Mesh, mat: Material) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = mat; add_child(n); return n
func _materials() -> void:
	_mat = ShaderMaterial.new(); _mat.shader = load("res://art/stable/stable.gdshader"); _mat.set_shader_parameter("night", 1.0); _glow = ShaderMaterial.new(); _glow.shader = load("res://art/stable/spot.gdshader")
func _lights() -> void:
	_env = Environment.new(); _env.background_mode = Environment.BG_COLOR; _env.background_color = Color(.020,.015,.018); _env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; _env.ambient_light_color = Color(.80,.74,.78); _env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; _env.tonemap_white = 1.4
	var w := WorldEnvironment.new(); w.environment = _env; add_child(w)
	_sun = DirectionalLight3D.new(); _sun.shadow_enabled = true; _sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; _sun.directional_shadow_max_distance = 22.0; _sun.shadow_blur = 1.5; _sun.light_color = Color(1.0,.955,.90); _sun.rotation_degrees = Vector3(-54, 24, 0); add_child(_sun)
func _hall(m: MeshKit) -> void:
	var Z := -7.6
	m.quad(Vector3(-14, 0, Z), Vector3(14, 0, Z), Vector3(14, 0, 18), Vector3(-14, 0, 18), Color(.085,.040,.042))      # 地毯
	# 正面木牆：直木板、腰線與立柱
	m.quad(Vector3(-14, 0, Z), Vector3(14, 0, Z), Vector3(14, 7.5, Z), Vector3(-14, 7.5, Z), WOOD, 1, [Vector2(-14, 0), Vector2(14, 0), Vector2(14, 7.5), Vector2(-14, 7.5)])
	for y in [.2, 1.25]: m.box(Vector3(0, y, Z + .06), Vector3(28, .16, .14), DARK)
	for x in [-7.6, -5.2, 5.2, 7.6]: m.box(Vector3(x, 3.7, Z + .14), Vector3(.34, 7.5, .30), DARK); m.box(Vector3(x, 2.9, Z + .34), Vector3(.10, .46, .10), Color(1.0,.72,.38), 5); m.box(Vector3(x, 2.62, Z + .33), Vector3(.20, .07, .18), GOLD)
	# 兩側布幕，馬從左側的門進場
	for s: float in [-1.0, 1.0]:
		for i in 16:
			var a := i * .32; var z0 := Z + .5 + a; var d := .10 * (1 if i % 2 else -1); m.quad(Vector3(s * 9.2 + d, 2.9, z0), Vector3(s * 9.2 - d, 2.9, z0 + .32), Vector3(s * 9.2 - d, 7.2, z0 + .32), Vector3(s * 9.2 + d, 7.2, z0), RED * (1.15 if i % 2 else .75))
		m.quad(Vector3(s * 9.6, 0, Z), Vector3(s * 9.6, 0, 18), Vector3(s * 9.6, 7.5, 18), Vector3(s * 9.6, 7.5, Z), WOOD * .7, 1, [Vector2(0, 0), Vector2(25, 0), Vector2(25, 7.5), Vector2(0, 7.5)])
		m.box(Vector3(s * 9.5, 1.35, 0), Vector3(.12, 2.7, 3.0), Color(.012,.010,.012)); for z in [-1.55, 1.55]: m.box(Vector3(s * 9.42, 1.4, z), Vector3(.18, 2.8, .14), GOLD * .8)
		m.box(Vector3(s * 9.42, 2.83, 0), Vector3(.18, .14, 3.3), GOLD * .8)
	# 後牆與出口燈（買家的背後）
	m.quad(Vector3(-14, 0, 17.5), Vector3(14, 0, 17.5), Vector3(14, 7.5, 17.5), Vector3(-14, 7.5, 17.5), WOOD * .8, 1, [Vector2(-14, 0), Vector2(14, 0), Vector2(14, 7.5), Vector2(-14, 7.5)])
	for x in [-6.0, -3.0, 0.0, 3.0, 6.0]: m.box(Vector3(x, 5.6, 17.3), Vector3(1.5, .12, .12), Color(1.0,.78,.48), 5)
	for x in [-4.2, 4.2]: m.box(Vector3(x, 4.7, 17.3), Vector3(1.0, 1.3, .08), RED); m.box(Vector3(x, 4.7, 17.24), Vector3(.62, .06, .05), GOLD)
## 天花板的燈桁架，不投影，免得影子落在馬背上
func _ceiling(m: MeshKit) -> void:
	for z in [-2.6, 2.6]:
		for y in [5.7, 6.1]: m.box(Vector3(0, y, z), Vector3(13, .06, .06), Color(.10,.105,.12))
		for i in 14: m.box(Vector3(-6.0 + i * .92, 5.9, z), Vector3(.05, .42, .05), Color(.10,.105,.12))
		for i in 5: var x := -4.4 + i * 2.2; m.box(Vector3(x, 5.42, z), Vector3(.30, .34, .30), Color(.03,.03,.035)); m.box(Vector3(x, 5.23, z), Vector3(.22, .04, .22), Color(1.0,.90,.70), 5)
func _ring(m: MeshKit) -> void:
	const R := 4.7; const N := 40; var S := Color(.36,.285,.20)
	for i in N:
		var a := TAU * i / N; var b := TAU * (i + 1) / N; var A := Vector3(cos(a) * R * 1.12, 0, sin(a) * R * .72); var B := Vector3(cos(b) * R * 1.12, 0, sin(b) * R * .72); var H := Vector3(0, FLOOR, 0)
		m.tri(H, B + H, A + H, S, 3, [Vector2.ZERO, Vector2(B.x, B.z), Vector2(A.x, A.z)]); m.quad(A, B, B * 1.05 + H * 1.4, A * 1.05 + H * 1.4, DARK); m.quad(A * 1.05 + H * 1.4, B * 1.05 + H * 1.4, B * 1.09 + H * 1.4, A * 1.09 + H * 1.4, GOLD * .7); m.quad(A * 1.09 + H * 1.4, B * 1.09 + H * 1.4, B * 1.09, A * 1.09, DARK)
		if absf(A.x) > R * 1.02: continue      # 兩側留給馬進出
		var P := A * 1.07
		if i % 2 == 0: m.tube([P, P + Vector3(0, .92, 0)], .028, 6, GOLD); m.tube([P + Vector3(0, .92, 0), P + Vector3(0, 1.0, 0)], .048, 6, GOLD)
		if i % 2 == 0 and absf(cos(TAU * (i + 2) / N)) * R * 1.12 <= R * 1.02:
			var Q := Vector3(cos(TAU * (i + 2) / N) * R * 1.12, 0, sin(TAU * (i + 2) / N) * R * .72) * 1.07; var pts := []; for k in 7: var u := k / 6.0; pts.append(P.lerp(Q, u) + Vector3(0, .88 - .26 * sin(PI * u), 0))
			m.tube(pts, .022, 5, RED * 1.6)
	m.quad(Vector3(-9.4, .02, -1.2), Vector3(-4.6, .02, -1.2), Vector3(-4.6, .02, 1.2), Vector3(-9.4, .02, 1.2), S, 3, [Vector2(-9.4, -1.2), Vector2(-4.6, -1.2), Vector2(-4.6, 1.2), Vector2(-9.4, 1.2)])
	m.quad(Vector3(-6.4, .02, -1.2), Vector3(-5.0, FLOOR + .01, -1.2), Vector3(-5.0, FLOOR + .01, 1.2), Vector3(-6.4, .02, 1.2), S, 3, [Vector2(-6.4, -1.2), Vector2(-5.0, -1.2), Vector2(-5.0, 1.2), Vector2(-6.4, 1.2)])
## 拍賣台：三個人的長桌與盆花
func _dais(m: MeshKit) -> void:
	var z := DESK.z; m.box(Vector3(0, .42, z - .9), Vector3(7.6, .84, 3.0), DARK); m.box(Vector3(0, .85, z - .9), Vector3(7.7, .05, 3.1), GOLD * .6); m.box(Vector3(0, 1.32, z), Vector3(6.2, .95, .55), WOOD * 1.1); m.box(Vector3(0, 1.82, z), Vector3(6.5, .07, .75), DARK)
	for i in 7: m.box(Vector3(-2.7 + i * .9, 1.32, z + .285), Vector3(.05, .74, .03), GOLD)
	m.box(Vector3(DESK.x - .20, 1.98, z - .02), Vector3(.54, .26, .40), WOOD * 1.3); m.box(Vector3(DESK.x - .20, 1.98, z + .19), Vector3(.36, .14, .02), GOLD)
	m.tube([Vector3(DESK.x - .36, 1.86, z + .1), Vector3(DESK.x - .32, 2.30, z)], .010, 4, Color(.06,.06,.07)); m.tube([Vector3(DESK.x - .32, 2.28, z), Vector3(DESK.x - .30, 2.36, z - .02)], .028, 6, Color(.06,.06,.07))
	m.box(Vector3(DESK.x + .26, 1.87, z + .12), Vector3(.24, .05, .24), WOOD * 1.7)
	for x in [-1.6, 2.6]: m.box(Vector3(x, 1.99, z - .02), Vector3(.52, .32, .04), Color(.04,.04,.05)); m.box(Vector3(x, 1.99, z - .045), Vector3(.48, .28, .01), Color(.20,.34,.52), 5)
	var r := RandomNumberGenerator.new(); r.seed = 4
	for s: float in [-1.0, 1.0]:
		m.tube([Vector3(s * 4.5, 0, z + .8), Vector3(s * 4.5, .7, z + .8)], .22, 10, Color(.60,.58,.54)); m.blob(Vector3(s * 4.5, 1.0, z + .8), Vector3(.52, .42, .46), Color(.08,.18,.05), r, .2, .8, .14)
		for i in 26: var a := r.randf() * TAU; var h := r.randf(); m.blob(Vector3(s * 4.5 + cos(a) * .50 * sqrt(1.0 - h * h * .8), 1.0 + h * .45, z + .8 + sin(a) * .46 * sqrt(1.0 - h * h * .8)), Vector3(.09, .075, .09), [Color(.72,.70,.66), Color(.60,.10,.16), Color(.72,.38,.46)][i % 3], r, .1, .2, .1)
## 階梯式買家席，中間留走道給鏡頭
func _seats(m: MeshKit) -> void:
	for k in 8:
		var z := FIRST + ROW * k; var y := RISE * (k + 1); m.box(Vector3(0, y * .5, z + ROW * .5), Vector3(19, y, ROW), Color(.080,.036,.038)); m.box(Vector3(0, y - .02, z + .01), Vector3(19, .04, .04), GOLD * .5)
		for s: float in [-1.0, 1.0]:
			m.box(Vector3(s * 5.1, y + .36, z + .16), Vector3(7.8, .72, .05), WOOD * .95); m.box(Vector3(s * 5.1, y + .74, z + .26), Vector3(7.9, .05, .40), DARK * 1.3)
			for i in 9: m.box(Vector3(s * (1.55 + i * .88), y + .775, z + .27), Vector3(.24, .012, .17), Color(.66,.65,.60))      # 拍賣目錄
			for i in 9: m.box(Vector3(s * (1.55 + i * .88), y + .52, z + .86), Vector3(.52, .62, .06), RED * 1.2)
func _screen(sale: String) -> void:
	var m := MeshKit.new(); var z := -7.15; var o := Vector3(-1.75, 3.50, z); m.box(o, Vector3(4.7, 1.72, .20), Color(.05,.05,.06)); m.box(o + Vector3(0, 0, .105), Vector3(4.54, 1.56, .01), Color(.010,.022,.060), 5); m.box(o + Vector3(0, .42, .115), Vector3(4.54, .02, .01), Color(.55,.36,.10), 5)
	m.box(Vector3(0, 5.05, z), Vector3(9.4, .72, .12), RED * 1.2); m.box(Vector3(0, 5.05, z - .02), Vector3(9.56, .88, .10), GOLD); _node(m.commit(), _mat)
	_title = _label(o + Vector3(0, .60, .14), 52, Color(.80,.86,.95), 4.5); _price = _label(o + Vector3(0, .06, .14), 150, Color(1.0,.82,.34), 4.5); _who = _label(o + Vector3(0, -.54, .14), 60, Color.WHITE, 4.5); var n := _label(Vector3(0, 5.05, z + .08), 100, Color(1.0,.88,.60), 9.0); n.text = sale
func _label(at: Vector3, px: int, col: Color, w: float) -> Label3D:
	var l := Label3D.new(); l.font = UiKit.font(); l.font_size = px; l.pixel_size = .005; l.outline_size = 0; l.modulate = col; l.double_sided = false; l.position = at; l.width = w / .005; add_child(l); return l
## 聚光燈的光錐
func _beams() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[Vector3(-4.4, 5.2, -2.6), Vector3(-.4, .1, 0), 1.5], [Vector3(4.4, 5.2, -2.6), Vector3(.4, .1, 0), 1.5], [Vector3(0, 5.2, -2.6), Vector3(DESK.x, 1.0, DESK.z), .9]]:
		var d: Vector3 = (q[1] - q[0]); var x := d.cross(Vector3.FORWARD).normalized(); var y := x.cross(d.normalized())
		for i in 20:
			var a := TAU * i / 20; var b := TAU * (i + 1) / 20; var A := x * cos(a) + y * sin(a); var B := x * cos(b) + y * sin(b)
			for v in [[A, 0], [B, 0], [B, 1], [A, 0], [B, 1], [A, 1]]: st.set_normal(v[0]); st.set_uv(Vector2(0, v[1])); st.add_vertex(q[0] + d * float(v[1]) + v[0] * (.12 if v[1] == 0 else q[2]))
	var n := _node(st.commit(), _glow); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _people() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 12; var list := []
	for b in BUYERS: list.append({kind = b[2], style = b[3], colour = b[4], r = r.randf_range(.05, .8), g = r.randf()}); _raise.append(0.0); _want.append(0.0); _hold.append(0.0)
	_buyers = PeopleSet.new(); add_child(_buyers); _buyers.build(list, 2.0); for i in BUYERS.size(): _buyers.put(i, Transform3D(Basis(Vector3.UP, atan2(-_spot(i).x, -_spot(i).z)), _spot(i) - Vector3(0, SINK[BUYERS[i][2]], 0)))
	_staff = PeopleSet.new(); add_child(_staff); _staff.build([{kind = 2, style = 0, colour = Color(.025,.025,.035), r = .30, g = .42}, {kind = 5, style = 0, colour = Color(.05,.07,.16), r = .12, g = .20}, {kind = 2, style = 1, colour = Color(.06,.07,.10), r = .55, g = .70}], 2.0)
	for q in [[0, DESK.x], [1, -1.6], [2, 2.6]]: _staff.put(q[0], Transform3D(Basis.IDENTITY, Vector3(q[1], .86, DESK.z - .62)))
	_groom = PeopleSet.new(); add_child(_groom); _groom.build([{kind = 0, style = 1, colour = Color(.03,.16,.11), r = .22, g = .35}], 1.0)
	_lead = MultiMesh.new(); _lead.transform_format = MultiMesh.TRANSFORM_3D; var bar := BoxMesh.new(); bar.size = Vector3(.018,.018,1.0); _lead.mesh = bar; _lead.instance_count = 2; var ln := MultiMeshInstance3D.new(); ln.multimesh = _lead; ln.top_level = true; ln.custom_aabb = AABB(Vector3(-20,-5,-20), Vector3(40,20,40)); var lm := StandardMaterial3D.new(); lm.albedo_color = Color(.42,.10,.08); lm.roughness = 1.0; ln.material_override = lm; add_child(ln)
	# 其他買家
	var spots := []
	for k in 8:
		for s: float in [-1.0, 1.0]:
			for i in 9:
				var x := s * (1.55 + i * .88) + r.randf_range(-.08, .08); if r.randf() < .16 or _taken(k, x): continue
				spots.append([Vector3(x, RISE * (k + 1), FIRST + ROW * k + .62), r.randf()])
	_crowd = CrowdVisual.new(); add_child(_crowd); if not _crowd.reuse("auction", 1.0): _crowd.add_group(spots, true, true, 1.0, true, "auction")
	_crowd.set_density(1.0)
	var pad := MeshKit.new(); pad.box(Vector3(0, .07, 0), Vector3(.022, .22, .016), DARK); pad.box(Vector3(0, .30, 0), Vector3(.30, .26, .018), GOLD * 1.2); pad.box(Vector3(0, .30, 0), Vector3(.27, .23, .022), Color(.80,.79,.75))
	_paddles = MultiMesh.new(); _paddles.transform_format = MultiMesh.TRANSFORM_3D; _paddles.mesh = pad.commit(); _paddles.instance_count = BUYERS.size(); var pn := MultiMeshInstance3D.new(); pn.multimesh = _paddles; pn.material_override = _mat; pn.top_level = true; pn.custom_aabb = AABB(Vector3(-20,-5,-20), Vector3(40,20,40)); add_child(pn)
	for k in 2: var l := _label(Vector3.ZERO, 40, Color(.05,.06,.10), 1.0); l.top_level = true; l.pixel_size = .0045; _nums.append(l)
	var gv := MeshKit.new(); gv.box(Vector3(0, .09, 0), Vector3(.022, .28, .022), WOOD * 1.8); gv.tube([Vector3(-.075, .23, 0), Vector3(.075, .23, 0)], .042, 8, WOOD * 1.3); for x in [-.06, .06]: gv.tube([Vector3(x - .008, .23, 0), Vector3(x + .008, .23, 0)], .046, 8, GOLD)
	_gavel = _node(gv.commit(), _mat); _gavel.top_level = true
## 主要買家的位子，以及會擋住他們與玩家視線的位子，不放其他人
func _taken(k: int, x: float) -> bool: return x > 0.0 and x < 2.4 and k in [1, 2, 3] and x < 1.9 or BUYERS.any(func(b): return b[0] == k and absf(b[1] - x) < .66 or b[0] == k + 1 and absf(b[1] - x) < .5)
func _party() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 9
	for i in 240:
		var p := Vector3(r.randf(), r.randf() * .35, r.randf()); var q := Vector2(r.randf(), r.randf())
		for u: Vector2 in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: st.set_uv(u); st.set_uv2(q); st.add_vertex(p)
	_paper = ShaderMaterial.new(); _paper.shader = load("res://art/course/confetti.gdshader"); _paper.set_shader_parameter("box", Vector3(8, 5.2, 7)); _confetti = _node(st.commit(), _paper); _confetti.custom_aabb = AABB(Vector3(-6,0,-6), Vector3(12,7,12)); _confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _confetti.visible = false
