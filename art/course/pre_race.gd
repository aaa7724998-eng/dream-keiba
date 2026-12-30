class_name PreRace
extends Node3D
## 賽前進場：圍場繞行 → 快步入場 → 看台前慢跑 → 逐匹入閘。完全由時間 u（秒）決定，可任意跳到任何一刻。
## 用法：setup() 一次；每個畫面 apply(u, dt)，鏡頭可用 camera(u)。u 到 LENGTH 時全部站在閘內，接著照常播放比賽。

enum Stage { PADDOCK, TROT, CANTER, LOAD }
const TIMES: Array[float] = [10.0, 7.0, 8.0, 19.0]
const LENGTH := 44.0
const WALK := 1.6                 ## 公尺／秒
const TROT := 4.2
const CANTER := 7.6
const RING := 4.6                 ## 閘後繞圈的半徑
const RING_BACK := 20.0           ## 圓心在閘後幾公尺
const GAP := 2.5                  ## 入閘間隔（秒）
const LATE := 6                   ## 畫面上看得到入閘的匹數，其餘已在閘內
var course: Node3D                ## CourseVisual
var rec: Object                   ## RaceRecording
var horses: Array = []            ## RaceHorse，順序同 rec
var _late := {}                   ## 馬的索引 -> {path, len, at}
var _d := 0.0
var _stage := -1
var _u := -1.0

func setup(course_: Node3D, rec_: Object, horses_: Array) -> void:
	course = course_; rec = rec_; horses = horses_; _d = rec.setup.distance; _late.clear(); _stage = -1; _u = -1.0; var n: int = horses.size()
	# 先奇數、後偶數，由內而外；最後幾匹在鏡頭前入閘
	var order := range(0, n, 2); order.append_array(range(1, n, 2)); var show := order.slice(maxi(0, n - LATE)); var offs := []
	for i: int in show: _late[i] = _path(rec.sample(rec.lat, i, 0.0))
	for j in show.size(): offs.append(j * GAP + (_late[show[j]].len - _late[show[0]].len) / WALK)
	for j in show.size(): _late[show[j]].at = TIMES[Stage.LOAD] - 2.0 - offs.max() + offs[j]

static func stage_at(u: float) -> Array:      ## [階段, 該階段已過秒數]
	var x := clampf(u, 0.0, LENGTH - .001)
	for k in 4:
		if x < TIMES[k]: return [k, x]
		x -= TIMES[k]
	return [Stage.LOAD, TIMES[3]]

func apply(u: float, dt: float) -> void:
	var q := stage_at(u); var k: int = q[0]; var x: float = q[1]; var cut: bool = k != _stage or u < _u or u - _u > .6; _stage = k; _u = u; var n := horses.size(); var V := HorseVisual.Gait
	if k == Stage.PADDOCK:
		var us := []; for i in n: us.append(_paddock_u(i, x))
		course.paddock.set_grooms(us, .35, WALK * .9 * x); course.paddock.crowd.set_mood(CrowdVisual.Mood.EXPECT, cut); course.paddock.crowd.update(dt, course.paddock.global_position)
	elif cut: course.paddock.set_grooms([])
	for i in n:
		var h: Node3D = horses[i]; var v: HorseVisual = h.visual      # 張望、點頭、甩頭、側步依個性與當日狀態
		PaddockManner.apply(v, rec.setup.entries[i], rec.setup.crowd, u, i, k == Stage.PADDOCK); v.goggles = k == Stage.LOAD and (h.wetness > .45 or RaceHorse.snow > .3); v.smile = 0.0; v.dirt = 0.0; v.lean = 0.0; v.effort = .2; v.fatigue = 0.0; v.jockey = HorseVisual.Jockey.CRUISE; v.lead = HorseVisual.Lead.LEFT if rec.setup.course.dir > 0 else HorseVisual.Lead.RIGHT
		match k:
			Stage.PADDOCK: var pu := _paddock_u(i, x); h.global_transform = course.paddock.place(pu, .35); h.stroll(V.WALK, pu, WALK * .9, dt, cut)
			Stage.TROT: h.transform = _file(i, x, TROT); h.stroll(V.TROT, TROT * x + i * 1.3, TROT, dt, cut)
			Stage.CANTER: h.transform = _file(i, x, CANTER); v.head_height -= .15; h.stroll(V.CANTER, CANTER * x + i * 1.7, CANTER, dt, cut)
			Stage.LOAD: _load(i, h, x, dt, cut)
	if k == Stage.PADDOCK: course.paddock.set_leads(horses)
	course.gate.set_race_time(-1.0); course.gate.visible = k == Stage.LOAD      # 有些距離的閘門就在看台前的直線上
	for i in n: course.gate.set_rear(i, 0.0 if k != Stage.LOAD else (1.0 - smoothstep(.4, 1.3, x - _late[i].at) if _late.has(i) else 0.0))

func _paddock_u(i: int, x: float) -> float: return WALK * .9 * x + PaddockVisual.LOOP * i / horses.size()
## 兩匹一列，沿終點前直線前進
func _file(i: int, x: float, v: float) -> Transform3D:
	var w: float = rec.setup.course.width; return course.place(_front(x, v) + (i / 2) * (6.2 if v == TROT else 9.0) + (i % 2) * 2.4, w * .46 + (i % 2) * 2.6 + .5 * sin(i * 1.7))
func _front(x: float, v: float) -> float: return (105.0 if v == TROT else 120.0) - v * x      ## 帶頭馬離終點的公尺數

func _load(i: int, h: Node3D, x: float, dt: float, cut: bool) -> void:
	var lat: float = rec.sample(rec.lat, i, 0.0)
	if not _late.has(i): h.transform = course.place(_d + RaceHorse.NOSE, lat); h.stroll(HorseVisual.Gait.STAND, 0.0, 0.0, dt, cut); return
	var q: Dictionary = _late[i]; var left: float = q.at - x; var r := maxf(0.0, WALK * (left - .5)) if left > 1.0 else WALK * .5 * left * left * float(left > 0.0)      # 最後一秒減速停下
	var s: float = q.len - r; var a := _at(q, s - .5); var b := _at(q, s + .5); var p := _at(q, s); var f := b - a; var y := f.y
	h.transform = Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)) * Basis(Vector3.RIGHT, -atan2(y, Vector2(f.x, f.z).length())), p); h.stroll(HorseVisual.Gait.WALK if left > .15 else HorseVisual.Gait.STAND, s + 50.0, WALK, dt, cut)

## 閘後繞圈的切點 → 弧線 → 對正閘位直走
func _path(lat: float) -> Dictionary:
	var w: float = rec.setup.course.width; var c := w * .58; var P := PackedVector2Array(); var a := Vector2(c + RING, RING_BACK); var b := Vector2(lat, 6.0)
	for k in 25: P.append(a.bezier_interpolate(a - Vector2(0, 7.5), b + Vector2(0, 7.5), b, k / 24.0))
	P.append(Vector2(lat, RaceHorse.NOSE)); var L := PackedFloat32Array([0.0])
	for k in range(1, P.size()): L.append(L[-1] + P[k].distance_to(P[k - 1]))
	return {path = P, cum = L, len = L[-1], at = 0.0, c = c}
func _at(q: Dictionary, s: float) -> Vector3:
	var p: Vector2
	if s <= 0.0: var a := -s / RING; p = Vector2(q.c + cos(a) * RING, RING_BACK + sin(a) * RING)
	elif s >= q.len: p = q.path[-1] - Vector2(0, s - q.len)
	else:
		var k: int = clampi(q.cum.bsearch(s), 1, q.cum.size() - 1); p = q.path[k - 1].lerp(q.path[k], inverse_lerp(q.cum[k - 1], q.cum[k], s))
	return course.point(_d + p.y, p.x)

func _lat_last() -> float:
	var o := 0.0
	for i: int in _late: o = maxf(o, rec.sample(rec.lat, i, 0.0))
	return o
## 建議鏡頭：[位置, 注視點, 視角]
func camera(u: float) -> Array:
	var q := stage_at(u); var x: float = q[1]; var w: float = rec.setup.course.width
	match q[0]:
		Stage.PADDOCK: var t: Transform3D = course.paddock.global_transform; var a := x * .05; return [t * Vector3(-4.0 + x * .35, 1.8, -1.8), t * Vector3(-2.0 + x * .55 + sin(a), 1.55, -10.5), 56.0]
		Stage.TROT: var f := _front(x, TROT); return [course.point(f - 9.0 + x * .7, w * .46 - 3.2, 1.7), course.point(f + 5.0, w * .46 + 2.0, 1.75), 50.0]
		Stage.CANTER: var f := _front(x, CANTER) + 1.4; return [course.point(f - 6.0 + x * 1.3, .9, 1.9), course.point(f + .6, w * .46 + 3.0, 2.5), 54.0]
	if x < 9.5: return [course.point(_d + 31.0 - x * .4, w * .92, 5.2), course.point(_d + 9.0, w * .52, .9), 50.0]
	return [course.point(_d - 9.5, _lat_last() + 1.2 - (x - 9.5) * .1, 2.3), course.point(_d + 3.0, _lat_last() - 2.0, 1.6), 52.0]
