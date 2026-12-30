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
var _track := Vector2.ZERO    ## 側面鏡頭平滑後的前後與內外位置
var _spot := 0.0             ## 定點鏡頭的位置（離終點公尺數）
## 晃動幅度（公尺）與傾斜角度（度）。越貼近馬越晃
const SHAKE := {"low": 0.035, "chase": 0.05, "rider": 0.03, "close": 0.018, "face": 0.014, "duel": 0.02, "pass": 0.02, "front": 0.03, "side": 0.03, "finish": 0.02, "incident": 0.03}
const ROLL := {"low": -5.0, "duel": 4.0, "chase": 3.0, "pass": -3.0}

func _init(r: RaceRecording, c: CourseVisual, h: Array[RaceHorse]) -> void:
	rec = r
	course = c
	rigs = h

## focus 為 -1 時拍領先集團。cut 為 true 時直接切換，否則平滑跟隨。u 為這個鏡頭播到幾成。
func apply(cam: Camera3D, kind: String, focus: int, t: float, dt: float, cut: bool, u := 0.0) -> void:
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
			# 直式畫面左右只看得到約八公尺，所以盯住最前面，第二名靠近時才往後讓出空間
			var gap := 3.0 if focus >= 0 or o.size() < 2 else rec.setup.distance - rec.sample(rec.s, o[1], now) - rem
			var want := Vector2(clampf(gap * 0.5 + 1.1, 1.1, 2.6), la)
			_track = want if cut or dt <= 0.0 else _track.lerp(want, 1.0 - exp(-dt * 2.5))
			var c := rem + _track.x
			pos = course.point(c - 1.2, _track.y + 14.0, 3.3)
			look = course.point(c, _track.y + 0.6, 1.2)
			fov = 50.0
			stiff = true
		"front":
			pos = course.point(rem - 18.0, la + 5.5, 3.2)
			look = course.point(rem + 7.0, la + 1.0, 1.3)
			fov = 34.0
		"rear":
			pos = course.point(rem + 13.0, la + 3.0, 4.2)
			look = course.point(rem - 14.0, la, 1.0)
		"aerial":
			pos = course.point(mid + 26.0, 10.0, 25.0)
			look = course.point(mid, 4.0, 0.0)
		"low":      # 貼地迎面，蹄子衝向鏡頭
			pos = course.point(rem - 4.6, la + 2.3, 0.42)
			look = course.point(rem + 2.2, la + 0.2, 1.35)
			fov = 58.0
			stiff = true
		"duel":     # 領先兩匹的四分之三側面，外側那匹在前景
			var j: int = o[1] if o[0] == i else o[0]
			if absf(rec.sample(rec.s, j, now) - rec.sample(rec.s, i, now)) > 7.0:
				j = i
			var lb := rec.sample(rec.lat, j, now)
			var rb := rec.setup.distance - rec.sample(rec.s, j, now)
			pos = course.point(minf(rem, rb) - 3.4, maxf(la, lb) + 4.6, 1.75)
			look = course.point((rem + rb) * 0.5 + 0.9, (la + lb) * 0.5, 1.55)
			fov = 44.0
			stiff = true
		"chase":    # 緊追在後，看得到前面還有幾匹
			pos = course.point(rem + 6.2, la + 1.3, 2.3)
			look = course.point(rem - 9.0, la - 0.4, 1.35)
			fov = lerpf(58.0, 70.0, u)
			stiff = true
		"face":     # 騎師與馬頭的正面特寫
			pos = course.point(rem - 4.6, la + 2.4, 2.0)
			look = course.point(rem + 0.75, la + 0.1, 1.78)
			fov = lerpf(31.0, 26.0, u)
			stiff = true
		"pass":     # 架在場邊不動，馬群從面前呼嘯而過
			if cut:
				_spot = rem - 26.0
			pos = course.point(_spot, la + 6.5, 1.0)
			look = course.point(rem + 1.0, la, 1.3)
			fov = clampf(rad_to_deg(2.0 * atan(3.4 / maxf(pos.distance_to(look), 1.0))), 22.0, 56.0)
			stiff = true
		"sweep":    # 第四彎出口的升降鏡頭，由高處俯衝到馬群面前
			var k2 := smoothstep(0.0, 1.0, u)
			pos = course.point(rem - lerpf(40.0, 17.0, k2), lerpf(w * 0.9, la + 4.5, k2), lerpf(17.0, 1.9, k2))
			look = course.point(rem + lerpf(12.0, 3.0, k2), la + 1.5, 1.2)
			fov = lerpf(44.0, 36.0, k2)
		"rider":
			var x := rigs[i].global_transform
			pos = x * Vector3(0.0, 2.45, -0.35)
			look = x * Vector3(0.0, 1.5, 9.0)
			fov = 72.0
			stiff = true
		"close":
			pos = course.point(rem - 1.4, la + 7.5 * _side, (1.6 if _side > 0.0 else 2.7) + _lift)      # 內側要高一點，欄杆才不會擋住馬身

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
			fov = clampf(rad_to_deg(2.0 * atan(lerpf(14.0, 6.5, clampf((pos.distance_to(look) - 80.0) / 250.0, 0.0, 1.0)) / pos.distance_to(look))), 9.0, 58.0)
		"finish":
			pos = course.point(-3.5, maxf(la + 11.0, w * 0.62), 2.3)
			look = course.point(clampf(rem + 1.5, -9.0, 60.0), la + 0.6, 1.3)
			fov = clampf(rad_to_deg(2.0 * atan(4.6 / pos.distance_to(look))), 11.0, 48.0)      # 遠的時候拉近，馬衝過來時大小不變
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
	# 手持感：只由比賽時間決定，暫停時不晃，重播時結果相同
	var a: float = SHAKE.get(kind, 0.0) * clampf(rec.sample(rec.v, i, now) / 16.0, 0.0, 1.0) * (1.0 if t > 0.0 else 0.0)
	if a > 0.0:
		var f := fov / 50.0
		cam.rotate_object_local(Vector3.RIGHT, a * 0.35 * f * (sin(t * 23.0) + 0.6 * sin(t * 41.0 + 1.0)))
		cam.rotate_object_local(Vector3.UP, a * 0.25 * f * (sin(t * 19.0 + 2.0) + 0.5 * sin(t * 37.0)))
	if ROLL.has(kind):
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(ROLL[kind]))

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
