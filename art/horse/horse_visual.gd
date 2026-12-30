class_name HorseVisual
extends Node3D
## 一匹馬加騎師的外觀。玩法端每個畫面設定下列欄位（名稱同規格第 4 節），再呼叫 refresh(delta)。
## 本節點的 transform 就是 position / heading；模型朝 +Z、原點在地面。

enum Gait { STAND, WALK, TROT, CANTER, GALLOP, STUMBLE, FALL, DOWN, RISE, JUMP, START }
enum Lead { LEFT, RIGHT }
enum Fall { FORWARD, SIDE }
enum Jockey { CRUISE, PUSH, WHIP, RESTRAIN, UNSEATED, CELEBRATE, WAVE, SALUTE }      ## WAVE 揮手、SALUTE 扶帽致意：任何步態都可用

enum Fidget { NONE, TOSS, SNORT }                                                ## 站立或步行時的小動作：甩頭、噴氣

const FIDGET_TIME: Array[float] = [0.0, 1.6, 1.3]
const SIDLE_YAW := 0.36           ## 弧度，sidle = 1 時馬身與前進方向的夾角，同 tools/horse_anim.py
const WALK_STRIDE := 1.75
const TROT_STRIDE := 2.9          ## 快步約 3 到 5 m/s
const CANTER_STRIDE := 4.6        ## 慢跑約 5 到 9 m/s
const LEAN_MAX := 0.30            ## 弧度，lean = 1 時
const CLIP := 2.0                 ## 步態片段長度（秒），等於一個週期
const STUMBLE_STRIDES := 2.0      ## 踉蹌動作佔兩個完整步
const JUMP_STRIDES := 3.0         ## 跳躍動作佔三個完整步
const JUMP_APEX := 1.45           ## 從該步相位 0 起算，幾步後馬身在障礙正上方
const START_LENGTH := 19.0        ## 出閘動作涵蓋的距離（公尺），之後接奔跑
const DOWN_LOOP := 4.0
const FALL_TIME: Array[float] = [1.8, 1.6]   ## 前跌、側跌片段長度；約 1.2 秒時身體落定
const RISE_TIME := 3.8
const UNSEAT_TIME := 4.4          ## 落馬 → 翻滾 → 坐起
const UNSEAT_FLIGHT := 0.5        ## 落馬後保持原速的時間
const UNSEAT_SLIDE := 0.95        ## 著地後減速到停的時間
const EFFORT_DROP := 0.050        ## 同 tools/horse_anim.py
const FATIGUE_DROP := 0.015
const BIT := Vector3(0.058, -0.335, 0.29)   ## 銜鐵相對 Head 骨

var gait: Gait = Gait.STAND
var speed := 0.0
var stride_length := 7.1
var stride_phase := 0.0           ## 0 = 非領先側後腿著地
var lead: Lead = Lead.LEFT
var lean := 0.0                   ## -1 左、+1 右
var head_height := 0.0
var look := 0.0                   ## -1 左、+1 右
var ears := 0.0
var dirt := 0.0
var jockey: Jockey = Jockey.CRUISE
var fall_kind: Fall = Fall.FORWARD   ## 進入 FALL 之前設定
var fall_side := -1                  ## -1 往左倒、+1 往右倒；騎師也往同側落馬
## 目前動作（跌倒、倒地、起身）已進行的秒數。負值 = 由 refresh(delta) 自動累計；重播跳時間時可自行指定。
var action_time := -1.0
## 出閘後已前進的公尺數。負值 = 由 speed 自動累計；玩法端有里程時請直接指定。
var start_distance := -1.0
var knee_action := 0.5            ## 0 貼地掠過，0.5 標準，1 高抬膝
var effort := 0.0                 ## 0.3 以下為巡航，0.95 為全力：身體壓低、後軀收放加大、頭頸前送
var fatigue := 0.0                ## 毛色隨出汗變深；0.55 以上步伐開始垮：後軀僵硬、點頭加重、身體搖晃

var proud := 0.0                  ## 0 到 1，昂首步行：拱頸、收下巴、抬膝高。只在步行時有效
var sidle := 0.0                  ## 側步：-1 馬頭偏右、+1 偏左，身體斜著走。只在步行時有效，前進方向仍是節點朝向；請平滑變化
var fidget: Fidget = Fidget.NONE
var fidget_time := -1.0           ## 小動作已進行的秒數；負值 = 由 refresh(delta) 自動累計
## 馬房與放牧用：不顯示馬鞍、號碼布、騎師與韁繩，頭上只留籠頭
var bare := false:
	set(v): bare = v; if horse_mat: _undress()
var graze := 0.0                  ## 0 到 1，低頭吃草。只在站立時使用；0.5 約為胸前高度的草架
var sweat := 0.0                  ## 緊張出汗；與疲勞出汗取較大者，不影響呼吸與動作

var horse_mat: ShaderMaterial
var jockey_mat: ShaderMaterial
var horse_skel: Skeleton3D
var jockey_skel: Skeleton3D
var _ht: AnimationTree
var _jt: AnimationTree
var _w := {walk = 0.0, trot = 0.0, canter = 0.0, gallop = 0.0, j_trot = 0.0, j_canter = 0.0, lead = 0.0, j_walk = 0.0, cruise = 0.0, push = 0.0, whip = 0.0, restrain = 0.0, celebrate = 0.0, tall = 0.0, wave = 0.0, tip = 0.0}
var _wave_t := 0.0
var _whip_on := true
var _style := 0.0                 ## 個性與狀態的疊加量；特殊動作期間淡出
var _sweat := -1.0
var _fid_t := 0.0
var _fid_prev: Fidget = Fidget.NONE
var _fid_node: AnimationNodeAnimation
var _puff: MeshInstance3D
static var _puff_mesh: ArrayMesh
var _breath := 0.0
var _run := {stumble = 0.0, jump = 0.0, start = 0.0, act = 0.0, unseat = 0.0}
var _gait_prev: Gait = Gait.STAND
var _act_t := 0.0
var _act_seek := 0.0              ## 淡出時停在最後一格
var _lock := 99.0                 ## 踉蹌或跳躍已進行的步數；負值 = 等下一步開始
var _start_d := 0.0
var _phase_prev := 0.0
var _act_node: AnimationNodeAnimation
var _un_node: AnimationNodeAnimation
var _unseated := false
var _un_t := 0.0
var _un_xf := Transform3D.IDENTITY
var _un_speed := 0.0
var _jockey_root: Node3D
var _arm_tracks: Array[String] = []
var _reins: Array[MeshInstance3D] = []
var _head := -1
var _hands: Array[int] = []
var goggles := false              ## 護目鏡：true 戴上（雨雪、泥地），false 推到帽上
var smile := 0.0                  ## 騎師的笑容 0 到 1
var _goggles := false; var _smile := 0.0; var _blink_t := 0.0; var _look := Vector4.ZERO
var outline_mat: ShaderMaterial; var horse_outline: ShaderMaterial
var _dirt := -1.0
static var _rein_mesh: BoxMesh
static var _rein_mat: StandardMaterial3D

func _ready() -> void:
	var dir: String = get_script().resource_path.get_base_dir()
	horse_mat = ShaderMaterial.new(); horse_mat.shader = load(dir + "/horse.gdshader")
	horse_outline = ShaderMaterial.new(); horse_outline.shader = load(dir + "/horse_outline.gdshader"); horse_mat.next_pass = horse_outline
	horse_mat.set_shader_parameter("number_tex", load(dir + "/numbers.png")); horse_mat.set_shader_parameter("mud_tex", load(dir + "/mud.png"))
	jockey_mat = ShaderMaterial.new(); jockey_mat.shader = load(dir + "/jockey.gdshader"); jockey_mat.set_shader_parameter("mud_tex", load(dir + "/mud.png")); jockey_mat.set_shader_parameter("shade_tex", load(dir + "/face_shade.png"))
	outline_mat = ShaderMaterial.new(); outline_mat.shader = load(dir + "/jockey_outline.gdshader"); jockey_mat.next_pass = outline_mat
	var h := _part(dir + "/horse.glb", horse_mat); var j := _part(dir + "/jockey.glb", jockey_mat)
	_jockey_root = j[2]; horse_skel = h[0]; jockey_skel = j[0]; set_hair(0, 2, 0)
	var wa: Animation = j[1].get_animation("ride_wave"); _arm_tracks.clear()
	for i in wa.get_track_count():
		var tp := str(wa.track_get_path(i)); if tp.get_slice(":", 1) in ["UpperArm.R", "ForeArm.R", "Hand.R"] and not _arm_tracks.has(tp): _arm_tracks.append(tp)
	_ht = _tree(h[1], _horse_graph()); _jt = _tree(j[1], _jockey_graph())
	_head = horse_skel.find_bone("Head"); _hands = [jockey_skel.find_bone("Hand.L"), jockey_skel.find_bone("Hand.R")]
	if not _rein_mesh:
		_rein_mesh = BoxMesh.new(); _rein_mesh.size = Vector3(0.012, 0.022, 1.0)
		_rein_mat = StandardMaterial3D.new(); _rein_mat.albedo_color = Color(0.13, 0.08, 0.05); _rein_mesh.material = _rein_mat
	for i in 2:
		var r := MeshInstance3D.new(); r.mesh = _rein_mesh; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visibility_range_end = 30.0; add_child(r); _reins.append(r)
	if bare: _undress()
	_snap(); refresh(0.0)

func _undress() -> void:
	horse_mat.set_shader_parameter("bare", bare); horse_outline.set_shader_parameter("bare", bare)
	_jockey_root.visible = not bare
	for r in _reins: r.visible = not bare
func set_horse_look(coat: Color, points: Color, hair: Color, dark_points: float, socks: int, face: int) -> void:
	for p in [["coat", coat], ["points", points], ["hair", hair], ["dark_points", dark_points], ["socks", socks], ["face_mark", face]]:
		horse_mat.set_shader_parameter(p[0], p[1])
	for p in [["coat", coat], ["hair", hair]]: horse_outline.set_shader_parameter(p[0], p[1])
func set_silks(number: int, cloth: Color, a: Color, b: Color, cap: Color, pattern: int, sleeve_stripe := false) -> void:
	horse_mat.set_shader_parameter("number", number); horse_mat.set_shader_parameter("cloth", cloth)
	for p in [["silk", a], ["silk2", b], ["cap", cap], ["pattern", pattern], ["sleeve_stripe", sleeve_stripe]]: _jm(p[0], p[1])

## 髮色與瞳色各有主色和第二色（髮尾、虹膜下半），主色壓低彩度，讓騎手服當畫面最鮮豔的顏色
const HAIR := [[Color(.13,.12,.18), Color(.27,.30,.47)], [Color(.29,.19,.17), Color(.52,.34,.28)], [Color(.47,.30,.22), Color(.74,.50,.34)], [Color(.86,.72,.49), Color(.96,.88,.72)], [Color(.76,.78,.85), Color(.54,.62,.80)], [Color(.47,.17,.20), Color(.78,.37,.35)], [Color(.17,.23,.39), Color(.38,.55,.76)], [Color(.84,.61,.65), Color(.96,.82,.80)], [Color(.23,.40,.45), Color(.52,.73,.71)], [Color(.49,.43,.64), Color(.75,.67,.86)]]
const IRIS := [[Color(.62,.30,.10), Color(.98,.76,.36)], [Color(.12,.32,.78), Color(.46,.84,.96)], [Color(.07,.42,.36), Color(.64,.88,.46)], [Color(.72,.40,.08), Color(1.0,.86,.42)], [Color(.38,.20,.68), Color(.90,.62,.90)], [Color(.62,.10,.18), Color(1.0,.58,.44)], [Color(.10,.44,.56), Color(.56,.92,.84)], [Color(.44,.20,.46), Color(.98,.70,.46)]]
## 騎師長相由種子決定（二次元畫風）：性別、臉型、眼型、膚色、髮色、瞳色、眉毛、髮型。female 可指定 0 男、1 女，-1 由種子決定
func set_face(seed_: int, female := -1) -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed_; var f: bool = r.randf() < .5; if female >= 0: f = female == 1
	var hair: Array = HAIR[r.randi() % HAIR.size()] if r.randf() < .75 else HAIR[r.randi() % 4]; var eye: Array = IRIS[r.randi() % IRIS.size()]
	# 男生短髮為主、偶有束髮；女生一半綁起來、一半放下
	var tail := 0; var back := 1
	if f: tail = [0, 0, 0, 1, 1, 2, 3][r.randi() % 7]; back = 1 if tail else 2 + r.randi() % 2
	elif r.randf() < .15: tail = 1
	_blink_t = r.randf() * 4.0
	for p in [["female", float(f)], ["skin", Color(1.0, .90, .84).lerp(Color(.92, .70, .57), pow(r.randf(), 3.0))], ["hair", hair[0]], ["hair2", hair[1]], ["iris", eye[0]], ["iris2", eye[1]], ["brow", r.randf()], ["jaw", r.randf() * .30 if f else .60 + r.randf() * .40], ["tilt", r.randf_range(-1.0, .7) if f else r.randf_range(-.2, 1.0)], ["side_hair", f]]: _jm(p[0], p[1])
	set_hair(r.randi() % 4, back, tail)
## 髮型：bangs 0 中央一束 1 旁分 2 中分 3 交錯；back 1 短髮 2 及肩 3 鮑伯；tail 0 無 1 馬尾 2 雙馬尾 3 辮子（綁髮請配 back 1）
func set_hair(bangs: int, back: int, tail: int) -> void:
	for m: MeshInstance3D in jockey_skel.find_children("*", "MeshInstance3D", true, false): m.visible = m.name in ["Body", "Bangs%d" % bangs, "Back%d" % back, "Tail%d" % tail]
## 表情：眉、眼、口分開控制再疊加。拚搏時壓眉瞇眼，力竭時張口喘氣冒汗，平時每幾秒眨一次眼。只在近到有描邊時更新
func _express(delta: float) -> void:
	_blink_t = fposmod(_blink_t + delta, 4.0); var tired := smoothstep(.55, .95, fatigue)
	var e := Vector4(smoothstep(.30, .85, effort) * (1.0 - .6 * tired) * (1.0 - smile), tired * (1.0 - smile), smoothstep(.45, .90, fatigue) * (1.0 - .5 * smile), 1.0 - minf(absf(_blink_t - .10) / .09, 1.0))
	for k in 4:
		if absf(e[k] - _look[k]) > .02: _look[k] = e[k]; jockey_mat.set_shader_parameter(["grit", "pant", "sweat", "blink"][k], e[k])
## 頭髮、衣襬、領巾的飄動。每一組是一個單擺：想垂向「重力＋風阻＋慣性」的合力方向，用彈簧追上去，所以加速、起伏、轉彎時會落後與回彈
static var air := Vector3.ZERO        ## 場地的風（世界座標，m/s），由 CourseVisual 等場景設定
## 角頻率、阻尼比、受風、跟著哪根骨頭（0 頭 1 臀 2 胸）。0 髮根，1 到 3 髮尾慢中快，4 到 7 四片下擺，8 領巾
const FLOW := [[13.0, .36, .95, 0], [5.8, .20, 1.40, 0], [7.8, .24, 1.22, 0], [10.5, .28, 1.05, 0], [10.4, .26, .62, 1], [12.6, .22, .58, 1], [11.0, .22, .66, 1], [13.6, .26, .56, 1], [14.0, .38, .40, 2]]
var _fl_d := PackedVector3Array(); var _fl_v := PackedVector3Array()
var _fl_at := Vector3.INF; var _fl_vel := Vector3.ZERO; var _fl_acc := Vector3.ZERO; var _fl_clock := 0.0; var _fl_far := 1.0
var _fl_bones := PackedInt32Array()
func _flow(delta: float) -> void:
	if bare or not is_inside_tree(): return
	if not _line:      # 遠處：每 0.4 秒更新一次平均姿態
		_fl_far += delta; if _fl_far < .4 and delta > 0.0: return
		_fl_far = 0.0
	if _fl_bones.is_empty(): for n in ["Head", "Hips", "Chest"]: _fl_bones.append(jockey_skel.find_bone(n))
	var xf := jockey_skel.global_transform; var P: Array[Transform3D] = []; for b in _fl_bones: P.append(jockey_skel.get_bone_global_pose(b))
	_jm("head_rot", P[0].basis.orthonormalized())
	var at: Vector3 = xf * P[0].origin; var jump := at.distance_to(_fl_at); var snap := not _line or jump > maxf(1.0, delta * 45.0)
	if delta <= 0.0 and not snap: return
	if snap: _fl_vel = global_basis.z.normalized() * speed * float(not _unseated); _fl_acc = Vector3.ZERO
	else:
		var vel := (at - _fl_at) / delta; _fl_acc = _fl_acc.lerp(((vel - _fl_vel) / delta).limit_length(22.0), 1.0 - exp(-delta * 25.0)); _fl_vel = vel
	_fl_at = at; var rel := air - _fl_vel; var inv := xf.basis.orthonormalized().inverse(); var out := PackedVector3Array(); out.resize(FLOW.size())
	if _fl_d.is_empty(): _fl_d.resize(FLOW.size()); _fl_v.resize(FLOW.size())
	var rest: Array[Vector3] = []; for p in P: rest.append(-(xf.basis * p.basis).y.normalized())
	var pull := Vector3.DOWN * 9.8 - _fl_acc * .55; var steps := ceili(minf(delta, .1) * 45.0); var h := minf(delta, .1) / maxf(steps, 1.0)
	for i in FLOW.size():
		var F: Array = FLOW[i]; var goal: Vector3 = (pull + rel * float(F[2])).normalized() - rest[F[3]]
		if snap: _fl_d[i] = goal; _fl_v[i] = Vector3.ZERO
		else:      # 隱式積分：任何幀率都不會發散，60 fps 時一步就夠
			var w2: float = F[0] * F[0] * h; var den: float = 1.0 + 2.0 * F[1] * F[0] * h + w2 * h; var d := _fl_d[i]; var v := _fl_v[i]
			for k in steps: v = (v + (goal - d) * w2) / den; d = (d + v * h).limit_length(1.5)
			_fl_d[i] = d; _fl_v[i] = v
		out[i] = inv * _fl_d[i]
	var front: Vector3 = P[2].basis.z.normalized(); out[8] -= front * minf(front.dot(out[8]), 0.0)      # 領巾不陷進胸口
	front = P[1].basis.z.normalized(); var up := P[1].basis.y.normalized()
	for i in range(4, 8): var o := out[i]; o -= front * maxf(front.dot(o) - .22, 0.0); out[i] = (o - up * maxf(up.dot(o) - .28, 0.0)).limit_length(.8)      # 衣襬不翻到大腿前面，也不翻到背上
	var gust := smoothstep(1.0, 17.0, rel.length()) * float(_line); _fl_clock = fposmod(_fl_clock + delta * (1.0 + 1.6 * gust), TAU); var side := (inv * rel).cross(Vector3.UP); side = side.normalized() if side.length() > .1 else Vector3.RIGHT
	var fl := (side + Vector3(0, .55, 0)) * gust * .17
	for q in [["flow1", out[0]], ["flow2", out.slice(1, 4)], ["hem", out.slice(4, 8)], ["scarf", out[8]], ["flutter", Vector4(fl.x, fl.y, fl.z, _fl_clock)], ["head_c", P[0] * Vector3(0, .085, -.01)], ["back_a", P[1].origin], ["back_b", P[2] * Vector3(0, .12, 0)], ["back_n", -front], ["hip_a", P[1] * Vector3(.075, -.022, -.010)], ["hip_b", P[1] * Vector3(-.075, -.022, -.010)]]: _jm(q[0], q[1])
## 本體與描邊共用的參數
func _jm(n: String, v: Variant) -> void:
	jockey_mat.set_shader_parameter(n, v)
	if n in ["skin", "hair", "silk", "cap", "goggles", "side_hair", "female", "jaw", "flow1", "flow2", "hem", "scarf", "flutter", "head_rot", "head_c", "back_a", "back_b", "back_n", "hip_a", "hip_b"]: outline_mat.set_shader_parameter(n, v)

## 位移由玩法端控制；若玩法端只給速度，可用這個推進相位。
func advance_phase(delta: float) -> void:
	if gait == Gait.START:
		var d := (_start_now() if gait == _gait_prev else 0.0) + (speed * delta if start_distance < 0.0 else 0.0)
		if d < START_LENGTH: stride_phase = fposmod(start_phase(d), 1.0); return
	stride_phase = fposmod(stride_phase + speed * delta / stride_of(gait, stride_length), 1.0)
## 各步態走一個完整步的距離。走、快步、慢跑固定，奔跑以上用這匹馬自己的步幅
static func stride_of(g: Gait, own: float) -> float:
	return CANTER_STRIDE if g == Gait.CANTER else (own if g >= Gait.GALLOP else (TROT_STRIDE if g == Gait.TROT else WALK_STRIDE))

## 出閘後前進 d 公尺時的步數（小數部分即 stride_phase）。只在 d <= START_LENGTH 有效。
static func start_phase(d: float) -> float: return (sqrt(2.56 + 1.76 * maxf(d, 0.0)) - 1.6) / 0.88
## 出閘後前進 d 公尺時建議的步幅：由短漸長，再平順接到這匹馬自己的步幅
static func start_stride(d: float, own: float) -> float:
	return 1.6 + 0.88 * start_phase(d) if d < START_LENGTH else move_toward(6.0, own, (d - START_LENGTH) * 0.05)
## 距離障礙中心 distance 公尺時，怎麼調整步幅才能剛好在頂點越過。每個畫面呼叫到起跳為止。
## 回傳 stride_length，以及 jump：true 表示現在就該把 gait 設為 JUMP。
static func jump_approach(distance: float, phase: float, stride: float) -> Dictionary:
	var k0 := maxf(0.0, roundf(distance / stride - JUMP_APEX + phase)); var k := k0; var best := INF
	for q: float in [k0, k0 + 1.0, k0 - 1.0]:   # 步幅必須落在 6 到 8 m，其中挑最接近原本的
		var x := distance / maxf(q + JUMP_APEX - phase, 0.1); var cost := absf(x - stride) + 100.0 * absf(x - clampf(x, 5.99, 8.01))
		if q >= 0.0 and cost < best: best = cost; k = q
	return {stride_length = clampf(distance / maxf(k + JUMP_APEX - phase, 0.1), 6.0, 8.0), jump = k == 0.0 and phase < 0.6}

## 騎師回到馬背、清除進行中的動作。換場或把重播往回拉時呼叫。
func reset() -> void:
	_unseated = false; _whip_on = true; jockey_mat.set_shader_parameter("whip", true); _jockey_root.top_level = false; _jockey_root.transform = Transform3D.IDENTITY
	_lock = 99.0; _start_d = 0.0; _act_t = 0.0; _gait_prev = gait; _phase_prev = stride_phase
	for n in _run: _run[n] = 0.0
	_snap()

## 目前的踉蹌、跌倒或起身是否播完
func is_action_done() -> bool:
	if gait != _gait_prev: return false   # 剛設定、還沒 refresh
	match gait:
		Gait.STUMBLE: return _lock >= STUMBLE_STRIDES
		Gait.JUMP: return _lock >= JUMP_STRIDES
		Gait.START: return _start_now() >= START_LENGTH
		Gait.FALL: return _action_now() >= FALL_TIME[fall_kind]
		Gait.RISE: return _action_now() >= RISE_TIME
	return true
## 落馬騎師目前的地面位置（世界座標）
func jockey_position() -> Vector3:
	return _jockey_root.global_transform * Vector3(-1.15 * fall_side, 0, 0.45) if _unseated else global_position
func is_unseated() -> bool: return _unseated

func _action_now() -> float: return action_time if action_time >= 0.0 else _act_t
func _start_now() -> float: return start_distance if start_distance >= 0.0 else _start_d
func _side() -> String: return "R" if fall_side > 0 else "L"

func _start_gait() -> void:
	_act_t = 0.0
	match gait:
		# 踉蹌從步伐相位 0 開始才不會滑步；剛過 0 就直接接上，否則等下一步
		Gait.STUMBLE: _lock = stride_phase if stride_phase < 0.2 else stride_phase - 1.0
		# 跳躍的前 0.69 步與一般奔跑相同，可以晚一點接上
		Gait.JUMP: _lock = stride_phase if stride_phase < 0.6 else stride_phase - 1.0
		Gait.START: _start_d = 0.0
		Gait.FALL: _act_node.animation = "fall_%s_%s" % ["fwd" if fall_kind == Fall.FORWARD else "side", _side()]
		Gait.DOWN: _act_node.animation = "down_" + _side()
		Gait.RISE: _act_node.animation = "rise_" + _side()

func _unseat() -> void:
	_unseated = true; _un_t = 0.0; _un_speed = speed; _un_xf = global_transform.orthonormalized()
	_un_node.animation = "unseat_" + _side(); _jockey_root.top_level = true
	jockey_mat.set_shader_parameter("whip", false)

func _actions(delta: float) -> void:
	if gait != _gait_prev: _start_gait(); _gait_prev = gait
	else: _act_t += delta
	var dp := fposmod(stride_phase - _phase_prev, 1.0); _phase_prev = stride_phase
	if dp < 0.5 and _lock < 90.0: _lock += dp
	if gait == Gait.START: _start_d += speed * delta
	var on := gait in [Gait.FALL, Gait.DOWN, Gait.RISE]; var st := gait == Gait.STUMBLE and _lock >= 0.0 and _lock < STUMBLE_STRIDES; var ju := gait == Gait.JUMP and _lock >= 0.0 and _lock < JUMP_STRIDES
	_run.act = move_toward(_run.act, float(on), delta / (0.14 if on else 0.3)); _run.stumble = move_toward(_run.stumble, float(st), delta / 0.06); _run.jump = move_toward(_run.jump, float(ju), delta / 0.06)
	# 這三種動作結尾與一般奔跑相同，播完直接切換；中途離開才淡出
	if _lock >= STUMBLE_STRIDES: _run.stumble = 0.0
	if _lock >= JUMP_STRIDES: _run.jump = 0.0
	if _start_now() >= START_LENGTH: _run.start = 0.0
	else: _run.start = 1.0 if gait == Gait.START else move_toward(_run.start, 0.0, delta / 0.06)
	if gait == Gait.DOWN or gait == Gait.RISE: _run.act = 1.0
	if (jockey == Jockey.UNSEATED or on) and not _unseated: _unseat()
	elif _unseated: _un_t += delta
	_run.unseat = move_toward(_run.unseat, float(_unseated), delta / 0.10) if _unseated else 0.0
	_ht["parameters/act/blend_amount"] = _run.act; 
	for n in ["stumble", "jump", "start"]: _ht["parameters/%s/blend_amount" % n] = _run[n]; _jt["parameters/j_%s/blend_amount" % n] = _run[n]
	var at := _action_now()
	match gait:
		Gait.DOWN: _act_seek = fmod(at, DOWN_LOOP)
		Gait.FALL: _act_seek = minf(at, FALL_TIME[fall_kind] - 0.001)
		Gait.RISE: _act_seek = minf(at, RISE_TIME - 0.001)
	if _run.act > 0.0: _ht["parameters/seek_act/seek_request"] = _act_seek
	var lk := clampf(_lock, 0.0, INF)
	# 沒在播的動作不必更新（混合權重為 0 時引擎也不會計算）
	for q in [["stumble", minf(lk, STUMBLE_STRIDES - 0.001)], ["jump", minf(lk, JUMP_STRIDES - 0.001)], ["start", minf(start_phase(_start_now()), 4.999)]]:
		if _run[q[0]] <= 0.0: continue
		_ht["parameters/seek_%s/seek_request" % q[0]] = q[1] * CLIP; _jt["parameters/seek_%s/seek_request" % q[0]] = q[1] * CLIP
	if _run.stumble + _run.jump + _run.start > 0.0:
		for q in ["SL", "SR", "JL", "JR"]: _ht["parameters/%s/blend_position" % q] = stride_length
		for q in ["s_lead", "j_lead", "g_lead"]: _ht["parameters/%s/blend_amount" % q] = _w.lead
	_jt["parameters/unseat/blend_amount"] = _run.unseat
	if _unseated: _jt["parameters/seek_unseat/seek_request"] = minf(_un_t, UNSEAT_TIME - 0.001)
	if _unseated:
		var u := clampf((_un_t - UNSEAT_FLIGHT) / UNSEAT_SLIDE, 0.0, 1.0)
		var d := _un_speed * (minf(_un_t, UNSEAT_FLIGHT) + UNSEAT_SLIDE * (u - u * u * 0.5))
		_jockey_root.global_transform = _un_xf.translated_local(Vector3(0, 0, d))
	for i in 2: _reins[i].visible = not _unseated and not bare

const OUTLINE_M := 18.0      ## 鏡頭多近才描邊，省下遠處的重複繪製
var _line := true
func _outline() -> void:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	var on := c == null or c.global_position.distance_to(global_position) * tan(deg_to_rad(c.fov) * .5) < OUTLINE_M * .5
	if on != _line: _line = on; jockey_mat.next_pass = outline_mat if on else null; horse_mat.next_pass = horse_outline if on else null

## 勢頭的描邊光：alpha 為強度，0 為平常的深色描邊
var _aura := Color(0, 0, 0, 0)
func set_aura(c: Color) -> void:
	c.a = snappedf(c.a, .05)
	if c.a == _aura.a and (c.a == 0.0 or c == _aura): return
	_aura = c; outline_mat.set_shader_parameter("aura", c); horse_outline.set_shader_parameter("aura", c)

## 把環境的霧交給馬與騎師的著色器，理由見 haze.gdshaderinc
var _fog := Color(0, 0, 0, 0)
func _haze() -> void:
	var e := get_world_3d().environment if is_inside_tree() else null; var on := e != null and e.fog_enabled
	var f := Color(e.fog_light_color, e.fog_density) if on else Color(0, 0, 0, 0)
	if f == _fog: return
	_fog = f; var c := f.srgb_to_linear()
	for m in [horse_mat, jockey_mat]: m.set_shader_parameter("fog_col", Vector3(c.r, c.g, c.b) * (e.fog_light_energy if on else 0.0)); m.set_shader_parameter("fog_d", f.a)

func refresh(delta: float) -> void:
	_outline(); _haze()
	var run := gait in [Gait.GALLOP, Gait.STUMBLE, Gait.FALL, Gait.JUMP, Gait.START]; var moving := run or gait in [Gait.WALK, Gait.TROT, Gait.CANTER]
	if gait == Gait.DOWN or gait == Gait.RISE: _w.walk = 0.0; _w.trot = 0.0; _w.canter = 0.0; _w.gallop = 0.0
	var k := 1.0 - exp(-delta * 8.0)
	var tr := gait == Gait.TROT or gait == Gait.CANTER or run; var ca := gait == Gait.CANTER or run; _to("walk", moving, k); _to("trot", tr, k); _to("canter", ca, k); _to("gallop", run, k); _to("j_trot", tr, k); _to("j_canter", ca, k); _to("j_walk", moving, k); _to("cruise", run, k)
	_to("push", jockey == Jockey.PUSH, k); _to("whip", jockey == Jockey.WHIP, k); _to("restrain", jockey == Jockey.RESTRAIN, k)
	_to("celebrate", jockey == Jockey.CELEBRATE, k)
	var wv := jockey == Jockey.WAVE or jockey == Jockey.SALUTE; _to("wave", wv, k); _to("tip", jockey == Jockey.SALUTE, k); _w.tall = _w.wave * _w.j_canter
	if wv: _wave_t = fposmod(_wave_t + delta, CLIP)
	elif _w.wave == 0.0: _wave_t = 0.0
	if not _unseated and _whip_on == wv: _whip_on = not wv; jockey_mat.set_shader_parameter("whip", _whip_on)
	_change_lead(run or gait == Gait.CANTER)
	if goggles != _goggles: _goggles = goggles; _jm("goggles", goggles)
	if absf(smile - _smile) > .01: _smile = smile; jockey_mat.set_shader_parameter("smile", smile)
	if _line: _express(delta)
	var t := fposmod(stride_phase, 1.0) * CLIP
	for s in ["walk", "trot", "canter", "gallop"]:      # 上層完全蓋住時不必更新下層
		if _w[s] > 0.0 and (s == "gallop" or _w.gallop < 1.0): _ht["parameters/seek_%s/seek_request" % s] = t
	_ht["parameters/trot/blend_amount"] = _w.trot; _ht["parameters/canter/blend_amount"] = _w.canter; _ht["parameters/c_lead/blend_amount"] = _w.lead
	_ht["parameters/walk/blend_amount"] = _w.walk; _ht["parameters/gallop/blend_amount"] = _w.gallop
	_ht["parameters/lead/blend_amount"] = _w.lead
	_ht["parameters/L/blend_position"] = stride_length; _ht["parameters/R/blend_position"] = stride_length
	var side: float = clampf(sidle, -1, 1); var walk_only: float = _w.walk * (1.0 - _w.trot)
	_ht["parameters/proud/blend_amount"] = clampf(proud, 0, 1) * (1.0 - absf(side)); _ht["parameters/side/blend_amount"] = absf(side); _ht["parameters/side_lr/blend_amount"] = float(side < 0.0)
	_actions(delta)
	var free: float = 1.0 - _run.act   # 倒地時不疊加頭頸姿勢，以免穿地
	_ht["parameters/head/add_amount"] = clampf(head_height, -1, 1) * free; _ht["parameters/look/add_amount"] = clampf(look, -1, 1) * free; _ht["parameters/ears/add_amount"] = clampf(ears, -1, 1)
	var tired := _add_style(delta, t); _fidget(delta, free * (1.0 - _w.trot))
	_ht.advance(delta)
	if _w.cruise < 1.0:
		for s in ["walk", "trot", "canter"]: _jt["parameters/seek_%s/seek_request" % s] = t
	_jt["parameters/seek_ride/seek_request"] = t
	for n in ["j_walk", "j_trot", "j_canter", "cruise", "push", "whip", "restrain", "celebrate"]: _jt["parameters/%s/blend_amount" % n] = _w[n]
	_jt["parameters/tall/blend_amount"] = _w.tall; _jt["parameters/wave/blend_amount"] = _w.wave
	if _w.tall > 0.0: _jt["parameters/seek_tall/seek_request"] = t
	if _w.wave > 0.0:
		_jt["parameters/tip/blend_amount"] = _w.tip
		for s in ["wave", "tip"]: _jt["parameters/seek_%s/seek_request" % s] = _wave_t
	_jt.advance(delta)
	var r := Vector3(0, side * SIDLE_YAW * walk_only * free, lean * LEAN_MAX * free + tired * .032 * sin((stride_phase - .15) * TAU))
	horse_skel.rotation = r; jockey_skel.rotation = Vector3.ZERO if _unseated else r
	jockey_skel.position.y = 0.0 if _unseated else -_drop
	if absf(dirt - _dirt) > 0.01:
		_dirt = dirt; horse_mat.set_shader_parameter("dirt", dirt); jockey_mat.set_shader_parameter("dirt", dirt)
	if graze > 0.0: _graze(delta)
	if not _unseated and not bare: _update_reins()
	_flow(delta)

## 泥漬的顏色（線性色）、濕亮程度與花樣位移。RaceHorse 會依場地自動設定
func set_mud(colour: Color, wet: float, offset: Vector2) -> void:
	for m: ShaderMaterial in [horse_mat, jockey_mat]: m.set_shader_parameter("soil", Vector3(colour.r, colour.g, colour.b)); m.set_shader_parameter("soil_wet", wet); m.set_shader_parameter("mess", offset)
## 頸部逐節往下，頭轉回接近垂直，嘴邊有細微的咀嚼起伏
const GRAZE := {"Neck1": 58.0, "Neck2": 48.0, "Neck3": 32.0, "Head": -70.0}
var _chew := 0.0
func _graze(delta: float) -> void:
	_chew = fposmod(_chew + delta, 60.0)
	for b: String in GRAZE:
		var i := horse_skel.find_bone(b); var a: float = GRAZE[b] * graze
		if b == "Head": a += (2.2 * sin(_chew * 7.5) * (.5 + .5 * sin(_chew * .9)) + 2.0 * sin(_chew * .7)) * graze
		horse_skel.set_bone_pose_rotation(i, horse_skel.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, deg_to_rad(a)))
## 甩頭、噴氣疊加在站立與步行上。跑起來就停
func _fidget(delta: float, w: float) -> void:
	if fidget != _fid_prev:
		_fid_prev = fidget; _fid_t = 0.0
		if fidget != Fidget.NONE: _fid_node.animation = "add_toss" if fidget == Fidget.TOSS else "add_snort"
	else: _fid_t += delta
	var ft := fidget_time if fidget_time >= 0.0 else _fid_t; var on: bool = fidget != Fidget.NONE and ft < FIDGET_TIME[fidget] and w > 0.0
	_ht["parameters/fid/add_amount"] = w if on else 0.0
	if on: _ht["parameters/seek_fid/seek_request"] = ft
	var blow := on and fidget == Fidget.SNORT and ft > .42
	if blow and not _puff: _make_puff()
	if _puff:
		_puff.visible = blow
		if blow: _puff.transform = horse_skel.transform * horse_skel.get_bone_global_pose(_head); _puff.material_override.set_shader_parameter("t", ft - .42)
func _make_puff() -> void:
	if not _puff_mesh:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 4
		for i in 12:
			var p := Vector3(rng.randf(), rng.randf(), rng.randf()); var q := Vector2(float(i % 2), rng.randf())
			for uv in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: st.set_uv(uv); st.set_uv2(q); st.add_vertex(p)
		_puff_mesh = st.commit()
	var m := ShaderMaterial.new(); m.shader = load(get_script().resource_path.get_base_dir() + "/breath_puff.gdshader")
	_puff = MeshInstance3D.new(); _puff.mesh = _puff_mesh; _puff.material_override = m; _puff.custom_aabb = AABB(Vector3(-1, -1.6, -.4), Vector3(2, 2.4, 2.4)); _puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _puff.visibility_range_end = 30.0; add_child(_puff)

var _drop := 0.0
## 抬膝、出力、疲勞疊加在奔跑上。回傳疲勞的動作強度
func _add_style(delta: float, t: float) -> float:
	var busy: float = maxf(maxf(_run.stumble, _run.jump), maxf(_run.start, _run.act))
	_style = move_toward(_style, float(gait == Gait.GALLOP), delta / 0.35) if delta > 0.0 else float(gait == Gait.GALLOP)
	var w: float = _style * _w.gallop * (1.0 - busy); var kn := clampf(knee_action * 2.0 - 1.0, -1.0, 1.0) * w; var ti := smoothstep(.55, 1.0, fatigue) * w; var ef := smoothstep(.30, .95, effort) * w * (1.0 - .45 * ti)
	_ht["parameters/knee/add_amount"] = kn; _ht["parameters/effort/add_amount"] = ef; _ht["parameters/fatigue/add_amount"] = ti; _drop = ef * EFFORT_DROP + ti * FATIGUE_DROP
	for q in [["knee_high", kn > 0.0], ["knee_low", kn < 0.0], ["effort_c", ef > 0.0], ["fatigue_c", ti > 0.0]]:
		if q[1]: _ht["parameters/seek_%s/seek_request" % q[0]] = t; _ht["parameters/lead_%s/blend_amount" % q[0]] = _w.lead
	# 汗水與呼吸。奔跑時一步呼吸一次；停下後越累喘得越快
	var sw := maxf(smoothstep(.15, .95, fatigue), sweat)
	if absf(sw - _sweat) > .01: _sweat = sw; horse_mat.set_shader_parameter("sweat", sw)
	if _w.gallop > .5: _breath = stride_phase + .45
	else: _breath = fposmod(_breath + delta * lerpf(.25, 1.9, fatigue), 1.0)
	horse_mat.set_shader_parameter("breath", (.5 + .5 * sin(_breath * TAU)) * lerpf(.25, 1.0, maxf(fatigue, effort * .5)))
	return ti

## 飛躍換腳：等到四腳騰空（相位 0.70 之後）才換，落地前換完，蹄子不會在地上滑
func _change_lead(run: bool) -> void:
	var p := fposmod(stride_phase, 1.0); var goal := float(lead); var a := 0.86 if gait == Gait.CANTER else 0.70; var b := 0.99 if gait == Gait.CANTER else 0.96      # 慢跑騰空較晚
	if _w.lead == goal: return
	if not run: _w.lead = goal
	elif p >= a and (_w.lead != 1.0 - goal or p < a + 0.10): _w.lead = lerpf(1.0 - goal, goal, smoothstep(a, b, p))
	elif _w.lead != 1.0 - goal: _w.lead = goal   # 已換到一半就跨進下一步
func _to(n: String, on: bool, k: float) -> void:
	var v: float = lerpf(_w[n], float(on), k); _w[n] = float(on) if absf(v - float(on)) < 0.01 else v
func _snap() -> void:
	_w.walk = float(gait != Gait.STAND); _w.j_walk = _w.walk; _w.gallop = float(gait in [Gait.GALLOP, Gait.STUMBLE, Gait.JUMP, Gait.START]); _w.cruise = _w.gallop; _w.canter = maxf(_w.gallop, float(gait == Gait.CANTER)); _w.trot = maxf(_w.canter, float(gait == Gait.TROT)); _w.j_trot = _w.trot; _w.j_canter = _w.canter; _w.lead = float(lead)

## 銜鐵環的世界座標，side 1 左 -1 右
func bit_position(side := 1) -> Vector3: return horse_skel.global_transform * horse_skel.get_bone_global_pose(_head) * (BIT * Vector3(side, 1, 1))
func _update_reins() -> void:
	var hd := horse_skel.transform * horse_skel.get_bone_global_pose(_head)
	for i in 2:
		var a := hd * (BIT * Vector3(1 - 2 * i, 1, 1)); var hp := jockey_skel.transform * jockey_skel.get_bone_global_pose(_hands[i])
		var b := hp * Vector3(0, -0.045, 0.0)
		if i == 1 and _w.whip + _w.celebrate + _w.wave > 0.0:   # 揮鞭或舉手慶祝時，兩條韁繩都交到左手
			var lh := jockey_skel.transform * jockey_skel.get_bone_global_pose(_hands[0]); b = b.lerp(lh * Vector3(-0.03, -0.045, 0.0), minf((_w.whip + _w.celebrate + _w.wave) * 2.0, 1.0))
		if not _jockey_root.visible:      # 沒有騎師時韁繩搭在頸上
			var nk := horse_skel.find_bone("Neck2"); b = horse_skel.transform * horse_skel.get_bone_global_pose(nk) * (horse_skel.get_bone_global_rest(nk).affine_inverse() * Vector3(.075 * (1 - 2 * i), 1.80, .82))
		var d := b - a
		_reins[i].transform = Transform3D(Basis.looking_at(d, Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length())), (a + b) * 0.5)

func _part(path: String, mat: Material) -> Array:
	var n: Node3D = load(path).instantiate(); add_child(n)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat; m.custom_aabb = AABB(Vector3(-1.8, -0.1, -1.9), Vector3(3.6, 2.9, 4.0))
	return [n.find_children("*", "Skeleton3D", true, false)[0], n.find_children("*", "AnimationPlayer", true, false)[0], n]

func _tree(p: AnimationPlayer, g: AnimationNodeBlendTree) -> AnimationTree:
	var t := AnimationTree.new(); t.tree_root = g; t.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	p.get_parent().add_child(t); t.anim_player = t.get_path_to(p); t.active = true; return t
func _anim(n: String) -> AnimationNodeAnimation: var a := AnimationNodeAnimation.new(); a.animation = n; return a
func _chain(g: AnimationNodeBlendTree, names: Array) -> void:
	# names: [[混合節點, 輸入], ...]，由下往上疊
	for i in range(1, names.size()):
		g.add_node(names[i][0], AnimationNodeBlend2.new()); g.connect_node(names[i][0], 0, names[i - 1][0]); g.connect_node(names[i][0], 1, names[i][1])

func _horse_graph() -> AnimationNodeBlendTree:
	var g := AnimationNodeBlendTree.new(); g.add_node("idle", _anim("idle")); g.add_node("c_walk", _anim("walk")); g.add_node("c_trot", _anim("trot")); g.add_node("CL", _anim("canter_L")); g.add_node("CR", _anim("canter_R"))
	for s in ["L", "R"]:
		var b := AnimationNodeBlendSpace1D.new(); b.min_space = 6.0; b.max_space = 8.0
		for q in [["xquick", 6.0], ["quick", 6.5], ["std", 7.1], ["long", 7.6], ["xlong", 8.0]]: b.add_blend_point(_anim("gallop_%s_%s" % [s, q[0]]), q[1])
		g.add_node(s, b)
		for k in [["S", "stumble"], ["J", "jump"]]:
			var c := AnimationNodeBlendSpace1D.new(); c.min_space = 6.0; c.max_space = 8.0
			for q in [["xquick", 6.0], ["std", 7.1], ["xlong", 8.0]]: c.add_blend_point(_anim("%s_%s_%s" % [k[1], s, q[0]]), q[1])
			g.add_node(k[0] + s, c)
		g.add_node("G" + s, _anim("start_" + s))
	for q in [["c_lead", "C"], ["s_lead", "S"], ["j_lead", "J"], ["g_lead", "G"]]:
		g.add_node(q[0], AnimationNodeBlend2.new()); g.connect_node(q[0], 0, q[1] + "L"); g.connect_node(q[0], 1, q[1] + "R")
	# 步行的變化共用同一個相位：一般 → 昂首 → 側步
	g.add_node("c_proud", _anim("walk_proud")); g.add_node("c_side_L", _anim("walk_side_L")); g.add_node("c_side_R", _anim("walk_side_R"))
	for q in [["proud", "c_walk", "c_proud"], ["side_lr", "c_side_L", "c_side_R"], ["side", "proud", "side_lr"]]: g.add_node(q[0], AnimationNodeBlend2.new()); g.connect_node(q[0], 0, q[1]); g.connect_node(q[0], 1, q[2])
	_act_node = _anim("down_L"); g.add_node("c_act", _act_node)
	g.add_node("lead", AnimationNodeBlend2.new()); g.connect_node("lead", 0, "L"); g.connect_node("lead", 1, "R")
	for q in [["seek_walk", "side"], ["seek_trot", "c_trot"], ["seek_canter", "c_lead"], ["seek_gallop", "lead"], ["seek_stumble", "s_lead"], ["seek_jump", "j_lead"], ["seek_start", "g_lead"], ["seek_act", "c_act"]]: g.add_node(q[0], AnimationNodeTimeSeek.new()); g.connect_node(q[0], 0, q[1])
	_chain(g, [["idle"], ["walk", "seek_walk"], ["trot", "seek_trot"], ["canter", "seek_canter"], ["gallop", "seek_gallop"], ["stumble", "seek_stumble"], ["jump", "seek_jump"], ["start", "seek_start"], ["act", "seek_act"]])
	var prev := "act"
	# 抬膝（高、低）、出力、疲勞：各有左右領先腳兩段
	for n in ["knee_high", "knee_low", "effort_c", "fatigue_c"]:
		var c: String = n.trim_suffix("_c")
		for s in ["L", "R"]: g.add_node("c_%s_%s" % [n, s], _anim("%s_%s" % [c, s]))
		g.add_node("lead_" + n, AnimationNodeBlend2.new()); g.connect_node("lead_" + n, 0, "c_%s_L" % n); g.connect_node("lead_" + n, 1, "c_%s_R" % n)
		g.add_node("seek_" + n, AnimationNodeTimeSeek.new()); g.connect_node("seek_" + n, 0, "lead_" + n)
	g.add_node("knee", AnimationNodeAdd3.new()); g.connect_node("knee", 0, "seek_knee_low"); g.connect_node("knee", 1, prev); g.connect_node("knee", 2, "seek_knee_high"); prev = "knee"
	for n in ["effort", "fatigue"]: g.add_node(n, AnimationNodeAdd2.new()); g.connect_node(n, 0, prev); g.connect_node(n, 1, "seek_%s_c" % n); prev = n
	for q in [["head", "add_head_low", "add_head_high"], ["look", "add_look_left", "add_look_right"], ["ears", "add_ears_back", "add_ears_fwd"]]:
		g.add_node(q[0], AnimationNodeAdd3.new()); g.add_node(q[1], _anim(q[1])); g.add_node(q[2], _anim(q[2]))
		g.connect_node(q[0], 0, q[1]); g.connect_node(q[0], 1, prev); g.connect_node(q[0], 2, q[2]); prev = q[0]
	_fid_node = _anim("add_toss"); g.add_node("c_fid", _fid_node); g.add_node("seek_fid", AnimationNodeTimeSeek.new()); g.connect_node("seek_fid", 0, "c_fid")
	g.add_node("fid", AnimationNodeAdd2.new()); g.connect_node("fid", 0, prev); g.connect_node("fid", 1, "seek_fid"); prev = "fid"
	g.connect_node("output", 0, prev); return g

func _jockey_graph() -> AnimationNodeBlendTree:
	var g := AnimationNodeBlendTree.new(); g.add_node("idle", _anim("ride_idle")); g.add_node("c_walk", _anim("ride_walk")); g.add_node("c_trot", _anim("ride_trot")); g.add_node("c_canter", _anim("ride_canter"))
	for n in ["cruise", "push", "whip", "restrain", "celebrate"]: g.add_node("c_" + n, _anim("ride_" + n))
	_chain(g, [["c_cruise"], ["push", "c_push"], ["whip", "c_whip"], ["restrain", "c_restrain"], ["celebrate", "c_celebrate"]])
	_un_node = _anim("unseat_L"); g.add_node("c_unseat", _un_node); 
	for n in ["stumble", "jump", "start", "tall", "wave", "tip"]: g.add_node("c_" + n, _anim("ride_" + n))
	for q in [["seek_walk", "c_walk"], ["seek_trot", "c_trot"], ["seek_canter", "c_canter"], ["seek_ride", "celebrate"], ["seek_stumble", "c_stumble"], ["seek_jump", "c_jump"], ["seek_start", "c_start"], ["seek_unseat", "c_unseat"], ["seek_tall", "c_tall"], ["seek_wave", "c_wave"], ["seek_tip", "c_tip"]]: g.add_node(q[0], AnimationNodeTimeSeek.new()); g.connect_node(q[0], 0, q[1])
	_chain(g, [["idle"], ["j_walk", "seek_walk"], ["j_trot", "seek_trot"], ["j_canter", "seek_canter"], ["tall", "seek_tall"], ["cruise", "seek_ride"], ["j_stumble", "seek_stumble"], ["j_jump", "seek_jump"], ["j_start", "seek_start"], ["unseat", "seek_unseat"]])
	# 揮手與致意只換右手臂，身體仍跟著原本的步態
	g.add_node("tip", AnimationNodeBlend2.new()); g.connect_node("tip", 0, "seek_wave"); g.connect_node("tip", 1, "seek_tip")
	var w := AnimationNodeBlend2.new(); w.filter_enabled = true
	for a: String in _arm_tracks: w.set_filter_path(NodePath(a), true)
	g.add_node("wave", w); g.connect_node("wave", 0, "unseat"); g.connect_node("wave", 1, "tip")
	g.connect_node("output", 0, "wave"); return g
