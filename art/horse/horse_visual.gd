class_name HorseVisual
extends Node3D
## 一匹馬加騎師的外觀。玩法端每個畫面設定下列欄位（名稱同規格第 4 節），再呼叫 refresh(delta)。
## 本節點的 transform 就是 position / heading；模型朝 +Z、原點在地面。

enum Gait { STAND, WALK, TROT, CANTER, GALLOP, STUMBLE, FALL, DOWN, RISE, JUMP }
enum Lead { LEFT, RIGHT }
enum Jockey { CRUISE, PUSH, WHIP, RESTRAIN, UNSEATED, CELEBRATE }

const WALK_STRIDE := 1.75
const LEAN_MAX := 0.30            ## 弧度，lean = 1 時
const CLIP := 2.0                 ## 步態片段長度（秒），等於一個週期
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
# 尚未接上動作的欄位，先保留介面
var knee_action := 0.5
var effort := 0.0
var fatigue := 0.0

var horse_mat: ShaderMaterial
var jockey_mat: ShaderMaterial
var horse_skel: Skeleton3D
var jockey_skel: Skeleton3D
var _ht: AnimationTree
var _jt: AnimationTree
var _w := {walk = 0.0, gallop = 0.0, lead = 0.0, j_walk = 0.0, cruise = 0.0, push = 0.0, whip = 0.0, restrain = 0.0}
var _reins: Array[MeshInstance3D] = []
var _head := -1
var _hands: Array[int] = []
var _dirt := -1.0
static var _rein_mesh: BoxMesh
static var _rein_mat: StandardMaterial3D

func _ready() -> void:
	var dir: String = get_script().resource_path.get_base_dir()
	horse_mat = ShaderMaterial.new(); horse_mat.shader = load(dir + "/horse.gdshader")
	horse_mat.set_shader_parameter("number_tex", load(dir + "/numbers.png"))
	jockey_mat = ShaderMaterial.new(); jockey_mat.shader = load(dir + "/jockey.gdshader")
	var h := _part(dir + "/horse.glb", horse_mat); var j := _part(dir + "/jockey.glb", jockey_mat)
	horse_skel = h[0]; jockey_skel = j[0]
	_ht = _tree(h[1], _horse_graph()); _jt = _tree(j[1], _jockey_graph())
	_head = horse_skel.find_bone("Head"); _hands = [jockey_skel.find_bone("Hand.L"), jockey_skel.find_bone("Hand.R")]
	if not _rein_mesh:
		_rein_mesh = BoxMesh.new(); _rein_mesh.size = Vector3(0.012, 0.022, 1.0)
		_rein_mat = StandardMaterial3D.new(); _rein_mat.albedo_color = Color(0.13, 0.08, 0.05); _rein_mesh.material = _rein_mat
	for i in 2:
		var r := MeshInstance3D.new(); r.mesh = _rein_mesh; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visibility_range_end = 30.0; add_child(r); _reins.append(r)
	_snap(); refresh(0.0)

func set_horse_look(coat: Color, points: Color, hair: Color, dark_points: float, socks: int, face: int) -> void:
	for p in [["coat", coat], ["points", points], ["hair", hair], ["dark_points", dark_points], ["socks", socks], ["face_mark", face]]:
		horse_mat.set_shader_parameter(p[0], p[1])
func set_silks(number: int, cloth: Color, a: Color, b: Color, cap: Color, pattern: int, sleeve_stripe := false) -> void:
	horse_mat.set_shader_parameter("number", number); horse_mat.set_shader_parameter("cloth", cloth)
	for p in [["silk", a], ["silk2", b], ["cap", cap], ["pattern", pattern], ["sleeve_stripe", sleeve_stripe]]: jockey_mat.set_shader_parameter(p[0], p[1])

## 位移由玩法端控制；若玩法端只給速度，可用這個推進相位。
func advance_phase(delta: float) -> void:
	stride_phase = fposmod(stride_phase + speed * delta / (stride_length if gait >= Gait.CANTER else WALK_STRIDE), 1.0)

func refresh(delta: float) -> void:
	var run := gait >= Gait.CANTER; var moving := gait != Gait.STAND
	var k := 1.0 - exp(-delta * 8.0)
	_to("walk", moving, k); _to("gallop", run, k); _to("j_walk", moving, k); _to("cruise", run, k)
	_to("push", jockey == Jockey.PUSH, k); _to("whip", jockey == Jockey.WHIP, k); _to("restrain", jockey == Jockey.RESTRAIN, k)
	_w.lead = move_toward(_w.lead, float(lead), delta * 5.0)
	var t := fposmod(stride_phase, 1.0) * CLIP
	for s in ["walk", "gallop"]: _ht["parameters/seek_%s/seek_request" % s] = t
	_ht["parameters/walk/blend_amount"] = _w.walk; _ht["parameters/gallop/blend_amount"] = _w.gallop
	_ht["parameters/lead/blend_amount"] = _w.lead
	_ht["parameters/L/blend_position"] = stride_length; _ht["parameters/R/blend_position"] = stride_length
	_ht["parameters/head/add_amount"] = clampf(head_height, -1, 1); _ht["parameters/look/add_amount"] = clampf(look, -1, 1); _ht["parameters/ears/add_amount"] = clampf(ears, -1, 1)
	_ht.advance(delta)
	_jt["parameters/seek_walk/seek_request"] = t; _jt["parameters/seek_ride/seek_request"] = t
	for n in ["j_walk", "cruise", "push", "whip", "restrain"]: _jt["parameters/%s/blend_amount" % n] = _w[n]
	_jt.advance(delta)
	var r := Vector3(0, 0, lean * LEAN_MAX)
	horse_skel.rotation = r; jockey_skel.rotation = r
	if absf(dirt - _dirt) > 0.01:
		_dirt = dirt; horse_mat.set_shader_parameter("dirt", dirt); jockey_mat.set_shader_parameter("dirt", dirt)
	_update_reins()

func _to(n: String, on: bool, k: float) -> void:
	var v: float = lerpf(_w[n], float(on), k); _w[n] = float(on) if absf(v - float(on)) < 0.01 else v
func _snap() -> void:
	_w.walk = float(gait != Gait.STAND); _w.j_walk = _w.walk; _w.gallop = float(gait >= Gait.CANTER); _w.cruise = _w.gallop; _w.lead = float(lead)

func _update_reins() -> void:
	var hd := horse_skel.transform * horse_skel.get_bone_global_pose(_head)
	for i in 2:
		var a := hd * (BIT * Vector3(1 - 2 * i, 1, 1)); var hp := jockey_skel.transform * jockey_skel.get_bone_global_pose(_hands[i])
		var b := hp * Vector3(0, -0.045, 0.0); var d := b - a
		_reins[i].transform = Transform3D(Basis.looking_at(d, Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length())), (a + b) * 0.5)

func _part(path: String, mat: Material) -> Array:
	var n: Node3D = load(path).instantiate(); add_child(n)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat; m.custom_aabb = AABB(Vector3(-0.9, -0.1, -1.9), Vector3(1.8, 2.7, 4.0))
	return [n.find_children("*", "Skeleton3D", true, false)[0], n.find_children("*", "AnimationPlayer", true, false)[0]]

func _tree(p: AnimationPlayer, g: AnimationNodeBlendTree) -> AnimationTree:
	var t := AnimationTree.new(); t.tree_root = g; t.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	p.get_parent().add_child(t); t.anim_player = t.get_path_to(p); t.active = true; return t
func _anim(n: String) -> AnimationNodeAnimation: var a := AnimationNodeAnimation.new(); a.animation = n; return a
func _chain(g: AnimationNodeBlendTree, names: Array) -> void:
	# names: [[混合節點, 輸入], ...]，由下往上疊
	for i in range(1, names.size()):
		g.add_node(names[i][0], AnimationNodeBlend2.new()); g.connect_node(names[i][0], 0, names[i - 1][0]); g.connect_node(names[i][0], 1, names[i][1])

func _horse_graph() -> AnimationNodeBlendTree:
	var g := AnimationNodeBlendTree.new(); g.add_node("idle", _anim("idle")); g.add_node("c_walk", _anim("walk"))
	for s in ["L", "R"]:
		var b := AnimationNodeBlendSpace1D.new(); b.min_space = 6.0; b.max_space = 8.0
		for q in [["xquick", 6.0], ["quick", 6.5], ["std", 7.1], ["long", 7.6], ["xlong", 8.0]]: b.add_blend_point(_anim("gallop_%s_%s" % [s, q[0]]), q[1])
		g.add_node(s, b)
	g.add_node("lead", AnimationNodeBlend2.new()); g.connect_node("lead", 0, "L"); g.connect_node("lead", 1, "R")
	for q in [["seek_walk", "c_walk"], ["seek_gallop", "lead"]]: g.add_node(q[0], AnimationNodeTimeSeek.new()); g.connect_node(q[0], 0, q[1])
	_chain(g, [["idle"], ["walk", "seek_walk"], ["gallop", "seek_gallop"]])
	var prev := "gallop"
	for q in [["head", "add_head_low", "add_head_high"], ["look", "add_look_left", "add_look_right"], ["ears", "add_ears_back", "add_ears_fwd"]]:
		g.add_node(q[0], AnimationNodeAdd3.new()); g.add_node(q[1], _anim(q[1])); g.add_node(q[2], _anim(q[2]))
		g.connect_node(q[0], 0, q[1]); g.connect_node(q[0], 1, prev); g.connect_node(q[0], 2, q[2]); prev = q[0]
	g.connect_node("output", 0, prev); return g

func _jockey_graph() -> AnimationNodeBlendTree:
	var g := AnimationNodeBlendTree.new(); g.add_node("idle", _anim("ride_idle")); g.add_node("c_walk", _anim("ride_walk"))
	for n in ["cruise", "push", "whip", "restrain"]: g.add_node("c_" + n, _anim("ride_" + n))
	_chain(g, [["c_cruise"], ["push", "c_push"], ["whip", "c_whip"], ["restrain", "c_restrain"]])
	for q in [["seek_walk", "c_walk"], ["seek_ride", "restrain"]]: g.add_node(q[0], AnimationNodeTimeSeek.new()); g.connect_node(q[0], 0, q[1])
	_chain(g, [["idle"], ["j_walk", "seek_walk"], ["cruise", "seek_ride"]])
	g.connect_node("output", 0, "cruise"); return g
