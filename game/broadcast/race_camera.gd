class_name RaceCamera
extends RefCounted
## 各種鏡頭的取景。直向畫面很窄，所以側面鏡頭站得比較遠。

var rec: RaceRecording
var course: CourseVisual
var rigs: Array[RaceHorse]
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _side := 1.0             ## 特寫站在外側 1 或內側 -1
var _lift := 0.0

func _init(r: RaceRecording, c: CourseVisual, h: Array[RaceHorse]) -> void:
	rec = r
	course = c
	rigs = h

## focus 為 -1 時拍領先集團。cut 為 true 時直接切換，否則平滑跟隨。
func apply(cam: Camera3D, kind: String, focus: int, t: float, dt: float, cut: bool) -> void:
	var now := maxf(t, 0.0)
	var o := rec.ranking(now)
	var i: int = focus if focus >= 0 else o[0]
	var rem := rec.setup.distance - rec.sample(rec.s, i, now)
	var la := rec.sample(rec.lat, i, now)
	var w := rec.setup.course.width
	var mid := rem + (0.0 if focus >= 0 else 5.0)
	if cut and kind in ["close", "incident"]:
		_choose_side(i, now, rem, la)
	var pos: Vector3
	var look: Vector3
	var fov := 48.0
	var stiff := false
	match kind:
		"side":
			pos = course.point(mid, w + 13.0, 6.5)
			look = course.point(mid, 4.0, 1.2)
			fov = 44.0
		"front":
			pos = course.point(rem - 18.0, la + 5.5, 3.2)
			look = course.point(rem + 7.0, la + 1.0, 1.2)
			fov = 46.0
		"rear":
			pos = course.point(rem + 13.0, la + 3.0, 4.2)
			look = course.point(rem - 14.0, la, 1.0)
		"aerial":
			pos = course.point(mid + 26.0, 10.0, 25.0)
			look = course.point(mid, 4.0, 0.0)
		"rider":
			var x := rigs[i].global_transform
			pos = x * Vector3(0.0, 2.45, -0.35)
			look = x * Vector3(0.0, 1.5, 9.0)
			fov = 72.0
			stiff = true
		"close":
			pos = course.point(rem - 1.4, la + 7.5 * _side, 1.6 + _lift)
			look = course.point(rem + 1.4, la, 1.25)
			fov = 42.0
			stiff = true
		"incident":
			pos = course.point(rem - 5.0, la + 9.0 * _side, 4.2 + (_lift if _side > 0.0 else 2.4))   # 內側要越過欄杆往下看
			look = course.point(rem + 1.0, la, 0.9)
			fov = 44.0
		"tv":      # 看台上的固定機位，邊轉邊拉近
			pos = course.point(70.0, w + 31.0, 15.0)
			look = course.point(mid + 2.0, 4.5, 1.0)
			fov = clampf(rad_to_deg(2.0 * atan(lerpf(24.0, 13.0, clampf((pos.distance_to(look) - 80.0) / 250.0, 0.0, 1.0)) / pos.distance_to(look))), 9.0, 58.0)
		"finish":
			pos = course.point(-3.0, w + 4.0, 4.4)
			look = course.point(clampf(rem + 3.0, -8.0, 40.0), 3.5, 1.0)
			fov = 52.0
		"line":    # 正對終點線
			pos = course.point(-3.2, w + 2.0, 2.6)     # 站在標竿旁邊，避免被擋住
			look = course.point(0.6, 3.0, 1.0)
			fov = 46.0
		"gate":
			var d := rec.setup.distance
			var s := d - rem
			pos = course.point(d - 16.0 - s * 0.55, w * 0.72, 2.8)
			look = course.point(d - s * 0.9 + 1.0, w * 0.36, 1.3)
			fov = 56.0
		"gate_face":
			pos = course.point(rem - 5.0, la + 1.6, 2.0)
			look = course.point(rem + 0.8, la, 1.75)
			fov = 34.0
		"crowd":
			var k := t * 1.5
			pos = course.point(95.0 + k, w * 0.35, 5.0)
			look = course.point(45.0 + k, w + 44.0, 9.0)
			fov = 62.0
	var q := 1.0 if cut or stiff or dt <= 0.0 else 1.0 - exp(-dt * 8.0)
	_eye = _eye.lerp(pos, q)
	_aim = _aim.lerp(look, q)
	cam.fov = fov
	cam.look_at_from_position(_eye, _aim)

## 特寫前先看哪一側沒有別的馬擋住；兩側都有就把鏡頭架高
func _choose_side(i: int, t: float, rem: float, la: float) -> void:
	var block := [0.0, 0.0]
	for x in [0.0, 0.7, 1.4]:
		for q in rec.n:
			if q == i:
				continue
			var ds := rec.sample(rec.s, q, t + x) - rec.sample(rec.s, i, t + x)
			var dl := rec.sample(rec.lat, q, t + x) - rec.sample(rec.lat, i, t + x)
			if ds > -3.2 and ds < 4.5 and absf(dl) < 9.0 and absf(dl) > 0.3:
				block[0 if dl > 0.0 else 1] += 1.0
	# 內側要退到內欄裡面，稍微扣分
	_side = 1.0 if block[0] <= block[1] + 0.5 else -1.0
	_lift = 1.7 if minf(block[0], block[1]) > 0.5 else 0.0
