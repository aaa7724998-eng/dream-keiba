class_name GaitLibrary
extends RefCounted
## 步態表。軀幹取自佔位模型的動作片段，四條腿由蹄的軌跡反算，
## 因此步幅、領先腳、抬膝都能依每匹馬產生，且著地時不滑步。
## 只服務佔位模型；美術端交付正式動作後整個檔案可以移除。

const SCALE := 0.47          ## 模型單位轉公尺
const KEYS := 32
const DUTY := 0.18           ## 奔跑時每隻腳著地占週期的比例
const CANTER_DUTY := 0.36
const CANTER_STRIDE := 3.6
## 左領先腳的著地順序：右後、左後、右前、左前，之後四腳騰空
const CONTACT := {"BR": 0.0, "BL": 0.15, "FR": 0.35, "FL": 0.52}
const CLIP_SHIFT := 0.39     ## 片段中右後腳著地的時間

class Table:
	var keys := 0
	var loop := true
	var length := 1.0
	var pos := PackedVector3Array()
	var rot: Array[Quaternion] = []

class Leg:
	var front := false
	var shoulder := 0
	var top := 0       ## 肘或髖
	var mid := 0       ## 後腿膝；前腿同 low
	var low := 0
	var foot := 0      ## 球節
	var toe := 0
	var x := 0.0
	var a := 0.0       ## 等效上段長
	var b := 0.0       ## 等效下段長
	var l1 := 0.0
	var l3 := 0.0
	var contact := Vector2.ZERO   ## 球節到蹄底，(y, z)
	var home_z := 0.0

var n := 0
var parent := PackedInt32Array()
var rest: Array[Transform3D] = []
var grest: Array[Transform3D] = []
var idx := {}
var legs := {}
var walk: Table
var idle: Table
var jump: Table
var fall: Table
var canter_l: Table
var canter_r: Table
var _anim: AnimationPlayer
var _cache := {}

## 著地期間蹄的位置（公尺，相對馬身），供測試量測滑步
func hoof(t: Table, leg: String, phase: float) -> Vector3:
	var l: Leg = legs[leg]
	var x := fposmod(phase, 1.0) * t.keys
	var a := int(x) % t.keys
	var b := (a + 1) % t.keys
	var f := x - floorf(x)
	var p := t.pos[a * n + l.foot].lerp(t.pos[b * n + l.foot], f)
	var q := t.rot[a * n + l.foot].slerp(t.rot[b * n + l.foot], f)
	var c := (grest[l.foot].basis.inverse() * Vector3(0, l.contact.x, l.contact.y))
	return (p + Basis(q) * c) * SCALE

func _init(sk: Skeleton3D, player: AnimationPlayer) -> void:
	_anim = player
	n = sk.get_bone_count()
	for b in n:
		parent.append(sk.get_bone_parent(b))
		rest.append(sk.get_bone_rest(b))
		grest.append(sk.get_bone_global_rest(b))
		idx[sk.get_bone_name(b)] = b
	for side in ["L", "R"]:
		legs["F" + side] = _leg(side, true)
		legs["B" + side] = _leg(side, false)
	walk = _clip("Walk", 24, true)
	idle = _clip("Idle", 24, true)
	jump = _clip("Gallop_Jump", 24, false)
	fall = _clip("Death", 24, false)
	canter_l = gallop(CANTER_STRIDE, 0.55, 1, CANTER_DUTY)
	canter_r = gallop(CANTER_STRIDE, 0.55, -1, CANTER_DUTY)

func _yz(v: Vector3) -> Vector2:
	return Vector2(v.y, v.z)

func _leg(side: String, front: bool) -> Leg:
	var l := Leg.new()
	l.front = front
	var p := "Front" if front else "Back"
	l.shoulder = idx[p + "Shoulder." + side]
	l.top = idx[("FrontUpperLeg." if front else "BackLeg.") + side]
	l.mid = idx["BackUpperLeg." + side] if not front else -1
	l.low = idx[p + "LowerLeg." + side]
	l.foot = idx["IK%sLeg.%s" % [p, side]]
	l.toe = idx[("FF." if front else "FFB.") + side]
	var t := _yz(grest[l.top].origin)
	var k := _yz(grest[l.low].origin)
	var f := _yz(grest[l.foot].origin)
	if front:
		l.a = t.distance_to(k)
		l.b = k.distance_to(f)
	else:
		# 馬的後腿膝與飛節連動，大腿與管骨近乎平行，可化成兩段
		var m := _yz(grest[l.mid].origin)
		l.l1 = t.distance_to(m)
		l.l3 = k.distance_to(f)
		l.a = l.l1 + l.l3
		l.b = m.distance_to(k)
	l.contact = Vector2(-f.x, _yz(grest[l.toe].origin).y - f.y + 0.04 / SCALE)
	l.home_z = t.y + (0.02 if front else -0.06) / SCALE
	return l

func _clip(name: String, keys: int, loop: bool) -> Table:
	var an := _anim.get_animation(name)
	var t := Table.new()
	t.keys = keys
	t.loop = loop
	t.length = an.length
	var tp := {}
	var tr := {}
	for k in an.get_track_count():
		var b: int = idx.get(str(an.track_get_path(k).get_subname(0)), -1)
		if an.track_get_type(k) == Animation.TYPE_POSITION_3D:
			tp[b] = k
		elif an.track_get_type(k) == Animation.TYPE_ROTATION_3D:
			tr[b] = k
	for k in keys:
		var x := an.length * k / (keys if loop else keys - 1)
		for b in n:
			t.pos.append(an.position_track_interpolate(tp[b], x) if tp.has(b) else rest[b].origin)
			t.rot.append(an.rotation_track_interpolate(tr[b], x) if tr.has(b) else rest[b].basis.get_rotation_quaternion())
	return t

## 依個性產生一張奔跑表。stride 公尺，knee 0 到 1，lead 1 左 -1 右
func gallop(stride: float, knee: float, lead: int, duty := DUTY) -> Table:
	var key := "%.2f/%.2f/%d/%.2f" % [stride, knee, lead, duty]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("base"):
		_cache["base"] = _clip("Gallop", KEYS, true)
	var base: Table = _cache["base"]
	var t := Table.new()
	t.keys = KEYS
	var body: int = idx["Body"]
	var slow := duty > 0.25
	var g: Array[Transform3D] = []
	g.resize(n)
	for k in KEYS:
		var ph := float(k) / KEYS
		var src := fposmod(ph + CLIP_SHIFT, 1.0) * KEYS
		var k0 := int(src) % KEYS
		var k1 := (k0 + 1) % KEYS
		var fr := src - floorf(src)
		# 軀幹：沿用片段的起伏，幅度縮小
		for b in n:
			var amp := 0.55 if b <= 4 else (0.42 if b <= 8 else 0.8)
			if slow:
				amp *= 0.7
			var q := base.rot[k0 * n + b].slerp(base.rot[k1 * n + b], fr)
			q = rest[b].basis.get_rotation_quaternion().slerp(q, amp)
			var p := rest[b].origin
			if b == body:
				p = p.lerp(base.pos[k0 * n + b].lerp(base.pos[k1 * n + b], fr), 0.5)
				p.y -= (0.035 if slow else 0.075) / SCALE
			var x := Transform3D(Basis(q), p)
			g[b] = x if parent[b] < 0 else g[parent[b]] * x
		for name: String in legs:
			var side := name.right(1)
			if lead < 0:
				side = "L" if side == "R" else "R"
			var l: Leg = legs[name]
			_solve(l, g, fposmod(ph - CONTACT[name.left(1) + side], 1.0), stride, knee, duty)
		for b in n:
			var x := g[b] if parent[b] < 0 else g[parent[b]].affine_inverse() * g[b]
			t.pos.append(x.origin)
			t.rot.append(x.basis.get_rotation_quaternion())
	_cache[key] = t
	return t

## u 為自著地起的週期比例
func _solve(l: Leg, g: Array[Transform3D], u: float, stride: float, knee: float, duty: float) -> void:
	var sweep := stride * duty / SCALE
	var ground := func(q: float) -> Array:
		# 著地段：蹄固定在地面，相對身體等速後退；末段腳跟先離地
		var tilt := 0.16 * smoothstep(0.35, 0.0, q) + 0.22 * sin(PI * q) - 0.95 * smoothstep(0.62, 1.0, q)
		var c := Vector2(0.0, l.home_z + l.contact.y + sweep * (0.5 - q))
		return [c - _turn(l.contact, tilt), tilt]
	var foot := Vector2.ZERO
	var tilt := 0.0
	var flex := 0.0
	var w := 0.0
	if u < duty:
		var x: Array = ground.call(u / duty)
		foot = x[0]
		tilt = x[1]
	else:
		var q := (u - duty) / (1.0 - duty)
		var a: Array = ground.call(1.0)
		var b: Array = ground.call(0.0)
		var pa: Vector2 = a[0]
		var pb: Vector2 = b[0]
		var tan := -sweep * 0.55
		var h00 := 2 * q * q * q - 3 * q * q + 1
		var h10 := q * q * q - 2 * q * q + q
		var h11 := q * q * q - q * q
		foot.y = h00 * pa.y + h10 * tan + (1.0 - h00) * pb.y + h11 * tan
		var lift := (0.26 + 0.30 * knee if l.front else 0.24 + 0.16 * knee) / SCALE
		if duty > 0.25:
			lift *= 0.6
		foot.x = lerpf(pa.x, pb.x, q) + lift * pow(sin(PI * pow(q, 0.85)), 1.2)
		tilt = lerpf(a[1], b[1], smoothstep(0.0, 1.0, q))
		w = smoothstep(0.0, 0.25, q) * smoothstep(1.0, 0.72, q)
		flex = -1.25 if l.front else -0.95
	# 肩胛前後滑動，補足前腿的伸展範圍
	if l.front:
		var sh := g[l.shoulder]
		sh.origin.z += clampf((foot.y - l.home_z) * 0.24, -0.4, 0.4)
		g[l.shoulder] = sh
	else:
		g[l.shoulder] = g[parent[l.shoulder]] * rest[l.shoulder]
	var top := g[l.shoulder] * rest[l.top]
	var o := _yz(top.origin)
	var d := foot - o
	var reach := (l.a + l.b) * 0.997
	if d.length() > reach:
		d = d.normalized() * reach
		foot = o + d
	var len := maxf(d.length(), absf(l.a - l.b) * 1.02)
	var ca := clampf((l.a * l.a + len * len - l.b * l.b) / (2.0 * l.a * len), -1.0, 1.0)
	var dir := atan2(d.y, -d.x)
	var up := dir + acos(ca)                       # 前腿膝、後腿膝都向前彎
	var v1 := Vector2(-cos(up), sin(up))
	var v2 := (d - v1 * l.a) / l.b
	var down := atan2(v2.y, -v2.x)
	var shank := 0.0
	if l.front:
		_aim(g, l.top, o, up, l.low)
		_aim(g, l.low, o + v1 * l.a, down, l.foot)
		shank = down - _angle(l.low, l.foot)
	else:
		_aim(g, l.top, o, up, l.mid)
		_aim(g, l.mid, o + v1 * l.l1, down, l.low)
		_aim(g, l.low, o + v1 * l.l1 + v2 * l.b, up, l.foot)
		shank = up - _angle(l.low, l.foot)
	tilt = lerpf(tilt, shank + flex, w)
	var fb := Basis(Vector3.RIGHT, -tilt) * grest[l.foot].basis
	g[l.foot] = Transform3D(fb, Vector3(grest[l.foot].origin.x, foot.x, foot.y))
	g[l.toe] = g[l.foot] * rest[l.toe]

## 以 (y, z) 表示的向量繞 X 軸轉動，正值為向前擺
func _turn(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) + v.y * sin(a), v.y * cos(a) - v.x * sin(a))

func _angle(b: int, child: int) -> float:
	var v := _yz(grest[child].origin - grest[b].origin)
	return atan2(v.y, -v.x)

func _aim(g: Array[Transform3D], b: int, at: Vector2, a: float, child: int) -> void:
	g[b] = Transform3D(Basis(Vector3.RIGHT, -(a - _angle(b, child))) * grest[b].basis, Vector3(grest[b].origin.x, at.x, at.y))
