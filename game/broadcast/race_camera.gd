class_name RaceCamera
extends RefCounted
## 各種鏡頭的取景。直向畫面很窄，所以側面鏡頭站得比較遠。

var rec: RaceRecording
var course: CourseVisual
var rigs: Array[RaceHorse]
var _side := 1.0             ## 特寫站在外側 1 或內側 -1
var _lift := 0.0
var _who := -1               ## 正在跟拍的馬
var _soft := {}              ## 平滑中的數值 -> [目前值, 變化速度]
var _spot := 0.0             ## 定點鏡頭的位置（離終點公尺數）
## 傾斜角度（度）。鏡頭不加晃動：手機畫面小，抖動看起來像故障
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
	if focus < 0 and not cut and _who >= 0 and rec.sample(rec.s, i, now) - rec.sample(rec.s, _who, now) < 0.8 and now < rec.times[rec.finish_order[0]]:
		i = _who      # 領先互換時不要來回切，真的超過才換
	if cut:
		_soft.clear()
	elif i != _who and _who >= 0:      # 換拍另一匹馬時，從原來的位置滑過去
		_push("rem", rec.sample(rec.s, i, now) - rec.sample(rec.s, _who, now), _pace(i, now) - _pace(_who, now))
		_push("cross", rec.sample(rec.lat, _who, now) - rec.sample(rec.lat, i, now), 0.0)
		_soft.lat[0] += rec.sample(rec.lat, i, now) - rec.sample(rec.lat, _who, now)
	_who = i
	var rem := rec.setup.distance - rec.sample(rec.s, i, now) + _ease("rem", 0.0, dt, 1.2)
	var la := _ease("lat", rec.sample(rec.lat, i, now), dt, 0.45) + _ease("cross", 0.0, dt, 1.4)
	var w := rec.setup.course.width
	var mid := rem + (0.0 if focus >= 0 else 5.0)
	if cut and kind in ["close", "incident"]:
		_choose_side(i, now, rem, la)
	var pos: Vector3
	var look: Vector3
	var fov := 48.0
	match kind:
		"side":
			# 直式畫面左右只看得到約八公尺，所以盯住最前面，第二名靠近時才往後讓出空間
			var gap := 3.0 if focus >= 0 or o.size() < 2 else rec.setup.distance - rec.sample(rec.s, o[1], now) - rem
			var c := rem + _ease("gap", clampf(gap * 0.5 + 1.1, 1.1, 2.6), dt, 0.7)
			pos = course.point(c - 1.2, la + 14.0, 3.3)
			look = course.point(c, la + 0.6, 1.2)
			fov = 50.0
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
		"duel":     # 領先兩匹的四分之三側面，外側那匹在前景
			var j: int = o[1] if o[0] == i else o[0]
			if absf(rec.sample(rec.s, j, now) - rec.sample(rec.s, i, now)) > 7.0:
				j = i
			var lb := _ease("lat2", rec.sample(rec.lat, j, now) - rec.sample(rec.lat, i, now), dt, 1.0)
			var rb := _ease("rem2", rec.sample(rec.s, i, now) - rec.sample(rec.s, j, now), dt, 1.0)
			# 平均加上半個距離就是較大的一方；多加一點讓交會時不會突然轉折
			pos = course.point(rem + rb * 0.5 - sqrt(rb * rb * 0.25 + 0.2) - 3.4, la + lb * 0.5 + sqrt(lb * lb * 0.25 + 0.2) + 4.6, 1.75)
			look = course.point(rem + rb * 0.5 + 0.9, la + lb * 0.5, 1.55)
			fov = 44.0
		"gap":      # 大逃：從馬群後上方往前看，直向畫面剛好容得下整段差距
			var h2: int = o[0]
			var fol := h2
			for q in o:
				if q != h2 and rec.sample(rec.s, h2, now) - rec.sample(rec.s, q, now) > 9.0:
					fol = q
					break
			var span := _ease("span", rec.sample(rec.s, h2, now) - rec.sample(rec.s, fol, now), dt, 1.5)
			pos = course.point(rem + span + 24.0, 7.5, 13.5)
			# 水平朝向取領先馬與馬群的中間，往下看約二十度，馬群在下、領先馬在上
			var to_pack := (course.point(rem + span - 3.0, 4.0, 0.0) - pos) * Vector3(1, 0, 1)
			var to_top := (course.point(rem, 3.0, 0.0) - pos) * Vector3(1, 0, 1)
			look = pos + (to_pack.normalized() * 1.5 + to_top.normalized()).normalized() * 36.0 + Vector3.DOWN * 13.0
			fov = 42.0
		"chase":    # 緊追在後，看得到前面還有幾匹
			pos = course.point(rem + 6.2, la + 1.3, 2.3)
			look = course.point(rem - 9.0, la - 0.4, 1.35)
			fov = lerpf(58.0, 70.0, u)
		"face":     # 騎師與馬頭的正面特寫
			pos = course.point(rem - 4.6, la + 2.4, 2.0)
			look = course.point(rem + 0.75, la + 0.1, 1.78)
			fov = lerpf(31.0, 26.0, u)
		"pass":     # 架在場邊不動，馬群從面前呼嘯而過
			if cut:
				_spot = rem - 26.0
			pos = course.point(_spot, la + 6.5, 1.0)
			look = course.point(rem + 1.0, la, 1.3)
			fov = clampf(rad_to_deg(2.0 * atan(3.4 / maxf(pos.distance_to(look), 1.0))), 22.0, 56.0)
		"sweep":    # 第四彎出口的升降鏡頭，由高處俯衝到馬群面前
			var k2 := smoothstep(0.0, 1.0, u)
			pos = course.point(rem - lerpf(40.0, 17.0, k2), lerpf(w * 0.9, la + 4.5, k2), lerpf(17.0, 1.9, k2))
			look = course.point(rem + lerpf(12.0, 3.0, k2), la + 1.5, 1.2)
			fov = lerpf(44.0, 36.0, k2)
		"rider":
			pos = course.point(rem + RaceHorse.NOSE + 0.35, la, 2.45)
			look = course.point(rem + RaceHorse.NOSE - 9.0, la, 1.5)
			fov = 72.0
		"close":
			pos = course.point(rem - 1.4, la + 7.5 * _side, (1.6 if _side > 0.0 else 2.7) + _lift)      # 內側要高一點，欄杆才不會擋住馬身

			look = course.point(rem + 1.4, la, 1.25)
			fov = 42.0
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
			look = course.point(_limit(rem + 1.5, -9.0, 60.0), la + 0.6, 1.3)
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
	cam.fov = fov
	cam.look_at_from_position(pos, look)
	if ROLL.has(kind):
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(ROLL[kind]))

## 讓數值柔順地移向目標（起步與停下都是漸進的），time 約為到達的秒數。切換鏡頭後第一次直接到位
func _ease(k: String, to: float, dt: float, time: float) -> float:
	if not _soft.has(k):
		_soft[k] = [to, 0.0]
	var x: Array = _soft[k]
	var w := 2.0 / time
	var left := maxf(dt, 0.0)
	var d: float = x[0] - to
	var c: float = x[1] + w * d
	var e := exp(-w * left)
	x[0] = to + (d + c * left) * e
	x[1] = (x[1] - w * c * left) * e
	return x[0]

func _push(k: String, by: float, speed: float) -> void:
	if _soft.has(k):
		_soft[k][0] += by
		_soft[k][1] += speed

func _pace(i: int, t: float) -> float:
	return (rec.sample(rec.s, i, t + 0.1) - rec.sample(rec.s, i, t - 0.1)) / 0.2

## 限制範圍，接近邊界時慢慢停下
static func _limit(x: float, lo: float, hi: float) -> float:
	const W := 5.0
	x = hi - W * log(1.0 + exp((hi - x) / W)) if x > lo + (hi - lo) * 0.5 else x
	return lo + W * log(1.0 + exp((x - lo) / W)) if x < lo + (hi - lo) * 0.5 else x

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
