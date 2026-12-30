class_name RaceHorse
extends Node3D
## 把玩法端的 RaceEntry 與 HorseMotion.Sample 接到 HorseVisual。介面同 game/view3d/horse_rig.gd：setup()、apply()。
## 另外呼叫 bind() 後，會自動處理出閘、提前起跳與重播跳時間。

const COATS := {  # 毛色, 末端, 鬃毛, 末端變深
	bay = [Color(.36,.175,.085), Color(.035,.026,.022), Color(.035,.027,.024), 1.],
	dark_bay = [Color(.17,.088,.052), Color(.025,.02,.018), Color(.024,.02,.018), 1.],
	chestnut = [Color(.50,.235,.095), Color(.33,.15,.065), Color(.52,.28,.13), 0.],
	black = [Color(.075,.052,.043), Color(.02,.017,.016), Color(.02,.017,.016), 1.],
	grey = [Color(.60,.60,.60), Color(.20,.20,.21), Color(.42,.42,.43), 1.],
	liver = [Color(.27,.105,.045), Color(.15,.065,.035), Color(.22,.10,.05), 0.],
	white = [Color(.88,.86,.83), Color(.80,.77,.74), Color(.86,.84,.80), 0.]}
const FRAMES := [Color(.93,.93,.93), Color(.05,.05,.06), Color(.8,.06,.06), Color(.06,.2,.65), Color(.95,.8,.08), Color(.08,.5,.18), Color(.95,.42,.05), Color(.95,.5,.65)]
const NOSE := 1.5                 ## 錄製的 s 是馬鼻位置，模型原點在鼻後 1.5 公尺
const LOOK_AHEAD := 40.0          ## 障礙前幾公尺開始調整步幅
const DOWN_SECONDS := 9.0         ## 同 race_sim.gd 的倒地時間

var visual: HorseVisual
var near := true                  ## 相容 HorseRig；韁繩的顯示距離由 HorseVisual 自行處理
var jockey: Node3D
var silk_a := Color.WHITE           ## 彩衣主色與副色，應援旗可沿用
var silk_b := Color.WHITE
var wetness := 0.0                ## 場地濕度，影響蹄後的泥水量
static var snow := 0.0            ## 積雪量，由 CourseVisual.set_weather() 設定
var spray := 1.0                  ## 草屑與泥水的數量，0 關閉
var surface := 0                  ## 0 草地 1 沙地。bind() 後取自賽場；決定泥漬與揚土的顏色和種類
var _soil := Vector3(-1, 0, 0)
var _mess := Vector2.ZERO
var _spray: MeshInstance3D
var _mat: ShaderMaterial
var _rec: Object
var _i := -1
var _hurdles: Array = []          ## [{t, s}]：何時越過、障礙中心的 s
var _t := -1.0
var _s := 0.0
var _phase := 0.0                 ## 累計步數
static var _spray_mesh: ArrayMesh

func setup(e: Object, num: int, field := 18) -> void:
	visual = HorseVisual.new(); add_child(visual); jockey = visual._jockey_root
	var rng := RandomNumberGenerator.new(); rng.seed = e.look if e.look != 0 else hash([e.name, e.speed, "look"])      # look 由玩法端指定時，能力成長不會改變外觀
	var c: Array = COATS[["bay", "bay", "bay", "bay", "dark_bay", "dark_bay", "chestnut", "chestnut", "liver", "black", "grey"][rng.randi() % 11]] if rng.randf() > .01 else COATS.white
	if e.get("coat"): c = COATS[e.coat]
	visual.set_horse_look(c[0], c[1], c[2], c[3], rng.randi() % 16 if rng.randf() < .55 else 0, [0,0,1,3,2,1][rng.randi() % 6])
	var a := Color.from_hsv(rng.randf(), .74, .78); var b := Color.WHITE if rng.randf() < .55 else Color.from_hsv(rng.randf(), .62, .88)
	silk_a = a; silk_b = b
	visual.set_silks(num, Color(.93,.93,.93), a, b, FRAMES[clampi((num - 1) * 8 / maxi(field, 8), 0, 7)], rng.randi() % 7, rng.randf() < .5)
	visual.set_face(hash([e.jockey.name if "jockey" in e and e.jockey else e.name, "face"]))
	visual.fall_kind = rng.randi() % 2 as HorseVisual.Fall; visual.fall_side = -1 if rng.randf() < .5 else 1
	_mess = Vector2(rng.randf(), rng.randf()); _phase = rng.randf() * .9; visual._ht.advance(rng.randf() * 3.0)
	if not _spray_mesh: _spray_mesh = _make_spray()
	_mat = ShaderMaterial.new(); _mat.shader = load(get_script().resource_path.get_base_dir() + "/hoof_spray.gdshader")
	_spray = MeshInstance3D.new(); _spray.mesh = _spray_mesh; _spray.material_override = _mat; _spray.custom_aabb = AABB(Vector3(-2, -.1, -9), Vector3(4, 3, 10)); _spray.visibility_range_end = 45.0
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_spray)

## rec 為 RaceRecording，i 為馬的索引。提供里程與未來事件。
func bind(rec: Object, i: int) -> void:
	_rec = rec; _i = i; surface = rec.setup.course.surface; _hurdles.clear(); _t = -1.0; visual.sweat = PaddockManner.nerves(rec.setup.entries[i], rec.setup.crowd) * .85      # 怕吵的馬賽前就流汗
	for e in rec.events:
		if e.type == "jump_over" and e.a == i and e.b >= 0: 
			var x: float = e.t      # 倒地的馬還會往前滑，以真正越過的時刻與位置為準
			while rec.state_at(e.b, e.t + .05) == 2 and x < e.t + 2.0 and rec.sample(rec.s, i, x) < rec.sample(rec.s, e.b, x): x += .05
			_hurdles.append({t = x, s = rec.sample(rec.s, e.b, x)})

## 過彎的傾斜，正值向左傾。彎道半徑在入彎點會突然改變，這裡讓傾斜在前後 EASE 公尺內漸變：入彎前開始傾，出彎後才回正。
## 只由里程與速度決定，快轉、倒帶、回放都一致
const EASE := 38.0
static func bank(c: Object, rem: float, speed: float, feel := 1.0) -> float:
	var key := [c.get_instance_id(), c.get("join")]
	if key != _bend_of: _bend_of = key; _bends = _find_bends(c)
	var k := 0.0
	for b: Vector3 in _bends:
		if rem > b.x - EASE and rem < b.y + EASE: k += b.z * (smootherstep(-EASE, EASE, rem - b.x) - smootherstep(-EASE, EASE, rem - b.y))
	return tanh(speed * speed * k / 9.8 * 2.6 * feel) * c.dir
static var _bend_of := []
static var _bends: Array[Vector3] = []      ## 比賽路線上的彎道：離終點起、迄、曲率。兩端彎道的半徑可以不同
static func _find_bends(c: Object) -> Array[Vector3]:
	var o: Array[Vector3] = []; var last := 0.0; var from := -400.0; var q := -400.0
	while q < 4400.0:
		var r: float = c.radius_at(q); var k := 1.0 / r if r > 0.0 else 0.0
		if k != last:
			if last > 0.0: o.append(Vector3(from, q - 1.0, last))
			from = q - 1.0; last = k
		q += 2.0
	return o
static func smootherstep(a: float, b: float, x: float) -> float: var t := clampf((x - a) / (b - a), 0.0, 1.0); return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

## 場地、濕度或積雪改變時才更新顏色
func _soil_colour() -> void:
	var key := Vector3(surface, snappedf(wetness, .05), snappedf(snow, .05))
	if key == _soil: return
	_soil = key; var c := (Color(.105, .068, .036) if surface == 0 else Color(.235, .165, .100)) * lerpf(1.0, .52, wetness)
	visual.set_mud(c.lerp(Color(.60, .64, .70), snow * .75), wetness * (1.0 - snow), _mess); _mat.set_shader_parameter("soil", Vector3(c.r, c.g, c.b)); _mat.set_shader_parameter("grass", 1.0 - float(surface))

## m 為 HorseMotion.Sample，t 為比賽時間（請直接傳 t，不要加偏移）
func apply(m: Object, t: float) -> void:
	_soil_colour(); var v := visual; var G := HorseVisual.Gait; var dt := t - _t; var cut := _t < 0.0 or dt < -0.001 or dt > 0.6; _t = t
	var s: float = _rec.sample(_rec.s, _i, t) if _rec else _s + m.speed * maxf(dt, 0.0); var ds := 0.0 if cut else maxf(s - _s, 0.0); _s = s
	if cut: dt = 0.0
	v.speed = m.speed; v.lead = HorseVisual.Lead.LEFT if m.lead > 0.0 else HorseVisual.Lead.RIGHT
	var tilt: float = -bank(_rec.setup.course, _rec.setup.distance - s, m.speed, 1.3 if _rec.setup.entries[_i].has("corner") else 1.0) if _rec else -m.lean
	v.lean = tilt; v.look = clampf(-m.head_turn + tilt * .40, -1.0, 1.0); v.head_height = m.head_height; v.ears = m.ears; v.dirt = m.dirt; v.effort = m.effort; v.fatigue = m.fatigue; v.knee_action = m.knee_action; v.proud = 0.0; v.sidle = 0.0; v.fidget = HorseVisual.Fidget.NONE; v.goggles = wetness > .45 or snow > .3; v.smile = float(m.jockey == 5)
	v.jockey = [HorseVisual.Jockey.CRUISE, HorseVisual.Jockey.PUSH, HorseVisual.Jockey.WHIP, HorseVisual.Jockey.RESTRAIN, HorseVisual.Jockey.UNSEATED, HorseVisual.Jockey.CELEBRATE][m.jockey]
	v.action_time = -1.0; if _rec: v.start_distance = s
	# 步態。HorseMotion.Gait：0 站 1 走 2 慢跑 3 奔跑 4 踉蹌 5 跌倒 6 跳躍
	var starting: bool = _rec != null and s < HorseVisual.START_LENGTH and m.gait < 4
	var own: float = clampf(m.stride_length, 6.0, 8.0); v.stride_length = own
	if m.gait != 5 or m.gait_time < DOWN_SECONDS or cut: v.rotation.y = 0.0; _side_prev = -1.0
	if m.gait == 5: _fallen(m.gait_time)
	elif starting: v.gait = G.START if s > 0.01 else G.STAND
	elif m.gait <= 1: v.gait = G.WALK if m.gait == 1 and m.speed > .3 else G.STAND
	elif v.gait == G.JUMP and not cut and not v.is_action_done(): v.stride_length = _jump_stride
	elif m.gait == 4 and v.gait != G.STUMBLE and m.gait_time < .5: v.gait = G.STUMBLE
	elif v.gait != G.STUMBLE or v.is_action_done() or cut:      # 收步時由奔跑降到慢跑、快步
		v.gait = G.GALLOP if m.speed > (8.0 if v.gait == G.GALLOP else 9.0) or m.gait == 3 else (G.CANTER if m.speed > 5.0 else G.TROT)
	if v.gait == G.GALLOP: _approach(s, t, own)
	# 步伐相位依實際里程推進，任何速度變化都不滑步；出閘段由里程直接決定
	if v.gait == G.START: _phase = HorseVisual.start_phase(s)
	else: _phase += ds / HorseVisual.stride_of(v.gait, v.stride_length)
	v.stride_phase = fposmod(_phase, 1.0)
	if cut: v.reset(); jockey.visible = not v.bare and not (m.jockey == 4 and m.jockey_time > 1.0)
	v.refresh(maxf(dt, 0.0))
	var on: bool = spray > 0.0 and m.speed > 5.0 and v.gait in [G.GALLOP, G.CANTER, G.STUMBLE, G.START, G.JUMP]; _spray.visible = on
	if on:
		for q in [["stride_count", fposmod(_phase, 512.0)], ["speed", m.speed], ["stride", v.stride_length], ["right_lead", float(v.lead)], ["amount", spray * lerpf(.62, 1.0, maxf(wetness, snow)) * clampf(m.speed / 14.0, 0.0, 1.0)], ["wet", wetness], ["snow", snow]]: _mat.set_shader_parameter(q[0], q[1])

## 勢頭：1 為末腳全開（火焰尾跡與橘色描邊），負值為失速（冰藍描邊），0 為平常
const FIRE := Color(1.0, .30, .06); const ICE := Color(.25, .62, 1.0)
static var _trail_mesh: ArrayMesh
var _trail: MeshInstance3D
var _trail_mat: ShaderMaterial
var _trail_t := 0.0
func set_form(g: float, dt: float) -> void:
	var c := FIRE if g > 0.0 else ICE; c.a = clampf(absf(g) * 1.1 - .15, 0.0, .9); visual.set_aura(c)
	if g > .5 and not _trail:
		if not _trail_mesh: _trail_mesh = _make_trail()
		_trail_mat = ShaderMaterial.new(); _trail_mat.shader = load(get_script().resource_path.get_base_dir() + "/speed_trail.gdshader")
		_trail = MeshInstance3D.new(); _trail.mesh = _trail_mesh; _trail.material_override = _trail_mat; _trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _trail.visibility_range_end = 120.0; add_child(_trail)
	if not _trail: return
	var p := smoothstep(.45, 1.0, g); _trail.visible = p > .01
	if p > .01: _trail_t = fposmod(_trail_t + dt, 100.0); _trail_mat.set_shader_parameter("power", p); _trail_mat.set_shader_parameter("clock", _trail_t)
static func _make_trail() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 4
	for i in 22:
		var x := (r.randf_range(.30, .62) if i % 2 else -r.randf_range(.30, .62)); var y := r.randf_range(.12, 1.95) if i < 14 else r.randf_range(.04, .25); var z := r.randf_range(-.9, .5); var l := r.randf_range(2.2, 5.6); var w := r.randf_range(.030, .085); var s := r.randf()
		for ax in [Vector3(0, w, 0), Vector3(w, 0, 0)]:
			for u in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: st.set_uv(u); st.set_uv2(Vector2(s, 0)); st.add_vertex(Vector3(x, y, z - l * u.x) + ax * (u.y * 2.0 - 1.0) * (1.0 - u.x * .8))
	return st.commit()

## 不經比賽錄製的移動（賽前進場、賽後）。moved 為這段路已走的公尺數，步伐由它決定，不會滑步。
func stroll(gait: int, moved: float, speed: float, dt: float, cut := false) -> void:
	_soil_colour(); var v := visual; v.gait = gait as HorseVisual.Gait; v.speed = speed; v.stride_length = 6.0; _phase = moved / HorseVisual.stride_of(v.gait, 6.0)
	if gait != HorseVisual.Gait.STAND: v.stride_phase = fposmod(_phase, 1.0)
	if cut: v.reset(); jockey.visible = not v.bare
	v.rotation.y = 0.0; v.refresh(maxf(dt, 0.0)); _t = -1.0; _spray.visible = false
## 不經比賽錄製的奔跑（訓練短片）。from_gate 為真時 moved 從閘門起算，前 19 公尺用出閘動作
func gallop(moved: float, speed: float, dt: float, cut := false, from_gate := false) -> void:
	_soil_colour(); var v := visual; var G := HorseVisual.Gait; var L := HorseVisual.START_LENGTH; var own := 6.0 if from_gate else 7.0; v.speed = speed; v.stride_length = own; v.start_distance = moved if from_gate else 1000.0
	if from_gate and moved < L: v.gait = G.START if moved > .01 else G.STAND; _phase = HorseVisual.start_phase(moved)
	else: v.gait = G.GALLOP; _phase = HorseVisual.start_phase(L) + (moved - L) / own if from_gate else moved / own
	v.stride_phase = fposmod(_phase, 1.0)
	if cut: v.reset(); jockey.visible = not v.bare
	v.rotation.y = 0.0; v.refresh(maxf(dt, 0.0)); _t = -1.0; _spray.visible = spray > 0.0 and speed > 4.0
	for q in [["stride_count", fposmod(_phase, 512.0)], ["speed", speed], ["stride", own], ["right_lead", float(v.lead)], ["amount", spray * .75 * clampf(speed / 14.0, 0.0, 1.0)], ["wet", wetness], ["snow", snow]]: _mat.set_shader_parameter(q[0], q[1])
var _jump_stride := 7.1
var _side_prev := -1.0
func _approach(s: float, t: float, own: float) -> void:
	for h: Dictionary in _hurdles:
		var d: float = h.s - s
		if d <= 0.0 or d > LOOK_AHEAD or t > h.t: continue
		var q := HorseVisual.jump_approach(d, fposmod(_phase, 1.0), own); visual.stride_length = q.stride_length
		if q.jump: visual.gait = HorseVisual.Gait.JUMP; _jump_stride = q.stride_length
		return
func _fallen(gt: float) -> void:
	var v := visual; var G := HorseVisual.Gait; var up := DOWN_SECONDS - HorseVisual.RISE_TIME; var ft: float = HorseVisual.FALL_TIME[v.fall_kind]
	if gt < ft: v.gait = G.FALL; v.action_time = gt
	elif gt < up: v.gait = G.DOWN; v.action_time = gt - ft
	elif gt < DOWN_SECONDS: v.gait = G.RISE; v.action_time = gt - up
	else:      # 玩法端讓馬往外欄移動：轉向外側步行，走到定點後站住
		var la: float = _rec.sample(_rec.lat, _i, _t) if _rec else 0.0; var ld: float = la - _rec.sample(_rec.lat, _i, _t - .1) if _rec else 0.0
		v.gait = G.WALK if ld > .02 else G.STAND; v.speed = ld * 10.0
		# 呼叫端已依 lat 的變化轉了約 20 度，這裡補到正對外側
		if _rec: v.rotation.y = -_rec.setup.course.dir * smoothstep(0.0, 1.4, gt - DOWN_SECONDS) * (PI * .5 - atan(ld * 3.0))
		if _side_prev > 0.0: _phase += absf(la - _side_prev) / HorseVisual.WALK_STRIDE
		_side_prev = la

static func _make_spray() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 9
	for i in 116:
		var p := Vector3(r.randf(), r.randf(), r.randf()); var k := Vector2(i % 4, r.randf())
		for u in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: st.set_uv(u); st.set_uv2(k); st.add_vertex(p)
	return st.commit()
