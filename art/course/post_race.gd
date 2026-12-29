class_name PostRace
extends Node3D
## 賽後：冠軍在看台前慢跑揮手 → 走向看台扶帽致意 → 頒獎合照。完全由時間 u（秒）決定，可任意跳轉。
## 用法同 PreRace：setup() 一次、每個畫面 apply(u, dt)、camera(u)；離開時呼叫 finish() 讓其他馬重新出現。

enum Stage { LAP, SALUTE, PHOTO }
const TIMES: Array[float] = [9.0, 9.0, 12.0]
const LENGTH := 30.0
const CANTER := 6.8
const WALK := 1.5
const STOP := 3.6                 ## 致意段走幾秒後停下
var course: Node3D
var rec: Object
var horses: Array = []
var win := 0
var _stage := -1
var _u := -1.0
var _set: Node3D                  ## 頒獎區：看板、地毯、獎盃、人員、彩帶
var _people: ShaderMaterial
var _paper: ShaderMaterial
var _wreath: BoneAttachment3D

func setup(course_: Node3D, rec_: Object, horses_: Array) -> void:
	finish(); course = course_; rec = rec_; horses = horses_; win = rec.finish_order[0]; _stage = -1; _u = -1.0
	if _set: _set.queue_free()
	_build()
func finish() -> void:
	for h in horses: if is_instance_valid(h): h.visible = true
	if is_instance_valid(_wreath): _wreath.queue_free()
	_wreath = null
	if is_instance_valid(_set): _set.visible = false
	_stage = -1
static func stage_at(u: float) -> Array:      ## [階段, 該階段已過秒數]
	var x := clampf(u, 0.0, LENGTH - .001)
	for k in 3:
		if x < TIMES[k]: return [k, x]
		x -= TIMES[k]
	return [Stage.PHOTO, TIMES[2]]

func apply(u: float, dt: float) -> void:
	var q := stage_at(u); var k: int = q[0]; var x: float = q[1]; var cut: bool = k != _stage or u < _u or u - _u > .6; _stage = k; _u = u; var V := HorseVisual.Gait; var J := HorseVisual.Jockey; var w: float = rec.setup.course.width
	for i in horses.size(): horses[i].visible = i == win
	course.gate.visible = false; _set.visible = k == Stage.PHOTO
	var h: Node3D = horses[win]; var v: HorseVisual = h.visual; v.goggles = k == Stage.LAP; v.smile = 1.0; v.lean = 0.0; v.effort = .1; v.fatigue = .45; v.ears = .3 + .5 * sin(u * .9); v.lead = HorseVisual.Lead.LEFT if rec.setup.course.dir > 0 else HorseVisual.Lead.RIGHT
	if not _wreath: _wreath = _make_wreath(v)
	_wreath.visible = k == Stage.PHOTO
	match k:
		Stage.LAP:
			h.transform = course.place(_front(x), w * .70); v.look = .35 * rec.setup.course.dir * -1.0 * smoothstep(1.0, 2.5, x); v.head_height = -.25 + .12 * sin(u * 1.3); v.jockey = J.WAVE if x > .8 else J.CRUISE; h.stroll(V.CANTER, CANTER * x, CANTER, dt, cut)
		Stage.SALUTE:
			var left := STOP - x; var s := WALK * (minf(x, STOP - 1.0) if left > 1.0 else STOP - 1.0 + (1.0 - maxf(left, 0.0) * maxf(left, 0.0)) * .5); v.look = .3 * sin(u * .7); v.head_height = .35 + .2 * sin(u * 1.1)
			h.transform = _facing(38.0, w - 10.6 + s, PI * .5); v.jockey = J.CRUISE if x < STOP + .2 else (J.SALUTE if x < STOP + 2.5 else J.WAVE); h.stroll(V.WALK if left > .15 else V.STAND, s, WALK, dt, cut)
		Stage.PHOTO:
			v.look = .15 * sin(u * .8); v.head_height = .40 + .10 * sin(u * .9); h.transform = _facing(30.0, w - 6.0, -.62); v.jockey = J.WAVE if x > 1.5 else J.CRUISE; h.stroll(V.STAND, 0.0, 0.0, dt, cut)
			_people.set_shader_parameter("clock", u); _paper.set_shader_parameter("t", x)
			_paper.set_shader_parameter("light", clampf(course.sun.light_energy * .8, .55, 1.0))

func _front(x: float) -> float: return 125.0 - CANTER * x
## 站在離終點 rem、離內欄 lat；turn = 0 朝前進方向，PI/2 朝看台
func _facing(rem: float, lat: float, turn: float) -> Transform3D: return course.place(rem, lat, turn * rec.setup.course.dir * -1.0 * _out())
func _out() -> float:      # 前進方向轉到朝外側是正轉還是負轉
	var f: Vector3 = course.place(38.0, 5.0).basis.z; var o: Vector3 = course.point(38.0, 6.0) - course.point(38.0, 5.0); return -signf(f.cross(o).y) * rec.setup.course.dir

## 建議鏡頭：[位置, 注視點, 視角]
func camera(u: float) -> Array:
	var q := stage_at(u); var x: float = q[1]; var w: float = rec.setup.course.width
	match q[0]:
		Stage.LAP: var f := _front(x); return [course.point(f - 6.5 + x * .9, w * .70 - 7.0, 1.9), course.point(f - .1, w * .70, 2.0), 46.0]
		Stage.SALUTE:
			if x > STOP - .25: return [course.point(38.0 - 1.9 + x * .06, w - .5, 2.0), course.point(38.0, w - 6.2, 2.28), 27.0]      # 停步收腿會滑，切到騎師近景
			return [course.point(38.0 - 2.2 + x * .15, w - .5, 1.9), course.point(38.0, w - 7.2, 1.70), 52.0 - x * .7]
	return [course.point(30.5 - x * .04, w - 17.4 + x * .12, 1.9), course.point(30.0, w - 6.0, 2.45), 52.0]

# ---------- 頒獎區 ----------
func _build() -> void:
	_set = Node3D.new(); add_child(_set); _set.visible = false; var w: float = rec.setup.course.width; var e: Object = rec.setup.entries[win]
	# 本地座標：+Z 朝鏡頭（內場），X 沿賽道
	var o: Vector3 = course.point(30.0, w - 6.0); var z: Vector3 = (course.point(30.0, w - 7.0) - o) * Vector3(1, 0, 1); z = z.normalized(); _set.transform = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), o)
	var m := MeshKit.new(); var gold := Color(.62,.42,.07); m.box(Vector3(0, .02, .15), Vector3(7.0, .05, 4.6), Color(.36,.015,.03)); for s: float in [-1.0, 1.0]: m.box(Vector3(0, .05, .15 + s * 2.16), Vector3(7.0, .012, .10), gold)
	var back := Color(.012,.030,.095); m.box(Vector3(0, 4.25, -2.6), Vector3(5.0, 2.00, .10), back)      # 橫幅看板，高過馬背才看得到字
	for s: float in [-1.0, 1.0]: m.box(Vector3(s * 2.4, 2.6, -2.66), Vector3(.10, 5.3, .10), Color(.60,.61,.62)); m.box(Vector3(0, 4.25 + s * 1.02, -2.56), Vector3(5.1, .07, .10), gold)
	# 獎盃與台座
	var c := Vector3(-1.75, 0, 1.75); m.box(c + Vector3(0, .46, 0), Vector3(.52, .84, .52), Color(.72,.70,.66)); m.box(c + Vector3(0, .90, 0), Vector3(.60, .05, .60), back)
	m.tube([c + Vector3(0, .92, 0), c + Vector3(0, .98, 0)], .13, 10, gold); m.tube([c + Vector3(0, .98, 0), c + Vector3(0, 1.14, 0)], .035, 8, gold * 1.3)
	var prof := [[1.14, .05], [1.20, .13], [1.32, .17], [1.46, .165], [1.50, .19]]
	for i in prof.size() - 1: for k in 12: var a := TAU * k / 12; var b := TAU * (k + 1) / 12; m.quad(c + Vector3(cos(a) * prof[i][1], prof[i][0], sin(a) * prof[i][1]), c + Vector3(cos(b) * prof[i][1], prof[i][0], sin(b) * prof[i][1]), c + Vector3(cos(b) * prof[i + 1][1], prof[i + 1][0], sin(b) * prof[i + 1][1]), c + Vector3(cos(a) * prof[i + 1][1], prof[i + 1][0], sin(a) * prof[i + 1][1]), gold * (1.1 + .5 * absf(cos(a - .8))))
	for s: float in [-1.0, 1.0]: m.tube([c + Vector3(s * .16, 1.44, 0), c + Vector3(s * .27, 1.40, 0), c + Vector3(s * .25, 1.26, 0), c + Vector3(s * .14, 1.22, 0)], .016, 5, gold * 1.3)
	var n := MeshInstance3D.new(); n.mesh = m.commit(); n.material_override = course._mats.structure; _set.add_child(n)
	var tm: float = rec.times[win]
	for q in [["優　勝", .0040, Vector3(0, 4.88, -2.53), Color(.95,.74,.25), 150], [e.name, .0050, Vector3(0, 4.22, -2.53), Color(.96,.96,.93), 110], ["%s %dm　%d:%04.1f" % [rec.setup.course.name, int(rec.setup.distance), int(tm / 60.0), fmod(tm, 60.0)], .0042, Vector3(0, 3.62, -2.53), Color(.80,.84,.92), 80]]:
		var l := Label3D.new(); l.text = q[0]; l.pixel_size = q[1]; l.position = q[2]; l.modulate = q[3]; l.font_size = q[4]; l.outline_size = 0; l.double_sided = false; _set.add_child(l)
	# 馬主、練馬師、牽馬人員與團隊：左右兩群，馬身前方留空
	var P := [[-2.25, .55, .2, 0, 0], [-2.65, -.45, .1, 0, 0], [-1.75, -.75, .1, 1, 0], [-2.75, .95, .15, 0, 1], [2.30, .55, -.25, 0, 0], [2.65, -.40, -.1, 1, 0], [1.85, -.80, -.1, 0, 0], [2.75, 1.00, -.2, 0, 1], [1.95, 1.35, -.15, 0, 0]]
	var K := [Color(.030,.035,.060), Color(.42,.05,.10), Color(.10,.12,.16), Color(.55,.50,.42), Color(.02,.10,.07), Color(.50,.20,.32), Color(.035,.035,.045), Color(.12,.20,.42), Color(.32,.30,.28)]
	_people = ShaderMaterial.new(); _people.shader = load("res://art/course/crowd_body.gdshader"); _people.set_shader_parameter("guided", 2.0); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = CrowdVisual._person; mm.instance_count = P.size()
	for i in P.size(): mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, P[i][2]).scaled(Vector3.ONE * (.95 + .04 * (i % 3))), Vector3(P[i][0], .04, P[i][1]))); mm.set_instance_color(i, K[i]); mm.set_instance_custom_data(i, Color(fposmod(i * .37 + .1, 1.0), fposmod(i * .53 + .2, 1.0), P[i][3], P[i][4]))
	var pn := MultiMeshInstance3D.new(); pn.multimesh = mm; pn.material_override = _people; pn.custom_aabb = AABB(Vector3(-6, 0, -4), Vector3(12, 4, 8)); _set.add_child(pn)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 420:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf()); var r := Vector2(rng.randf(), rng.randf())
		for uv in [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]: st.set_uv(uv); st.set_uv2(r); st.add_vertex(p)
	_paper = ShaderMaterial.new(); _paper.shader = load("res://art/course/confetti.gdshader"); var cn := MeshInstance3D.new(); cn.mesh = st.commit(); cn.material_override = _paper; cn.custom_aabb = AABB(Vector3(-6, 0, -4), Vector3(12, 11, 8)); cn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cn.position.z = .5; _set.add_child(cn)

## 優勝花圈：繞過頸根，跟著胸骨動
func _make_wreath(v: HorseVisual) -> BoneAttachment3D:
	var a := BoneAttachment3D.new(); v.horse_skel.add_child(a); a.bone_name = "Chest"; var rest: Vector3 = v.horse_skel.get_bone_global_rest(v.horse_skel.find_bone("Chest")).origin; var m := MeshKit.new(); var rng := RandomNumberGenerator.new(); rng.seed = 3
	for i in 44:
		var g := TAU * i / 44.0; var p := Vector3(sin(g) * WREATH[0], 0, 0) + WREATH_TOP.lerp(WREATH_LOW, .5 - .5 * cos(g)) - rest; var c: Color = [Color(.55,.02,.05), Color(.62,.03,.07), Color(.70,.50,.10), Color(.55,.02,.05), Color(.05,.16,.05)][i % 5]
		m.blob(p, Vector3.ONE * (.062 if i % 5 != 4 else .052), c, rng, p.y - .05, p.y + .06, .10)
	var n := MeshInstance3D.new(); n.mesh = m.commit(); var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = .9; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; n.material_override = mat; a.add_child(n); return a
const WREATH := [.25]
const WREATH_TOP := Vector3(0, 1.66, .40)
const WREATH_LOW := Vector3(0, 1.10, .86)
