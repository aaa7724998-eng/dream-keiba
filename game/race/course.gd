class_name Course
extends RefCounted
## 賽道幾何：兩條直線加兩個半圓。
## 模擬使用 (s, lat)：s 是沿內欄的前進距離，lat 是離內欄的公尺數。

enum Surface { TURF, DIRT }

## lap 一圈、straight 直線全長、home 最後直線、dir 1 左回 -1 右回
## slopes: [離終點起, 離終點迄, 坡度]，正值為上坡；night 夜賽
const LIST: Array[Dictionary] = [
	{"id": "suihara", "name": "翠原", "note": "長直線大場", "lap": 2200.0, "straight": 640.0, "home": 526.0, "width": 26.0,
		"dir": 1, "surface": Surface.TURF, "dists": [1200, 1400, 1600, 2400, 3200], "slopes": [[460.0, 300.0, 0.012]], "night": false},
	{"id": "minato", "name": "港灣", "note": "急彎短直線", "lap": 1450.0, "straight": 370.0, "home": 290.0, "width": 20.0,
		"dir": -1, "surface": Surface.TURF, "dists": [1000, 1700, 2100, 2400], "slopes": [], "night": false},
	{"id": "mineyama", "name": "嶺山", "note": "終點前陡坡", "lap": 1700.0, "straight": 420.0, "home": 310.0, "width": 22.0,
		"dir": -1, "surface": Surface.TURF, "dists": [1000, 1600, 1800, 2000, 2500], "slopes": [[180.0, 70.0, 0.022], [900.0, 760.0, -0.012]], "night": false},
	{"id": "hoshiyo", "name": "星夜", "note": "泥地夜間賽場", "lap": 1400.0, "straight": 400.0, "home": 330.0, "width": 20.0,
		"dir": 1, "surface": Surface.DIRT, "dists": [1000, 1400, 1600, 2100], "slopes": [], "night": true},
	{"id": "sakyu", "name": "砂丘", "note": "海邊的大型泥地", "lap": 1660.0, "straight": 470.0, "home": 400.0, "width": 22.0,
		"dir": -1, "surface": Surface.DIRT, "dists": [1200, 1600, 1800, 2000], "slopes": [[260.0, 160.0, 0.010]], "night": false},
	{"id": "kitahara", "name": "北原", "note": "平坦寬闊，適合一路加速", "lap": 2000.0, "straight": 580.0, "home": 460.0, "width": 24.0,
		"dir": 1, "surface": Surface.TURF, "dists": [1200, 1400, 2000, 2400, 3000], "slopes": [], "night": false},
]

var name := ""
var note := ""
var lap := 0.0
var straight := 0.0
var home := 0.0
var width := 20.0
var dir := 1
var surface := Surface.TURF
var dists: Array = []
var slopes: Array = []
var night := false
var radius := 0.0
var bend := 0.0      ## 半圓沿內欄的長度

static func load_index(i: int) -> Course:
	var d := LIST[i]
	var c := Course.new()
	for k in d:
		if k != "id":
			c.set(k, d[k])
	c.radius = (c.lap - 2.0 * c.straight) / TAU
	c.bend = PI * c.radius
	return c

## 離終點 rem 公尺處的彎道半徑；直線回傳 0
func radius_at(rem: float) -> float:
	var q := fposmod(rem, lap)
	if q < home:
		return 0.0
	if q < home + bend:
		return radius
	if q < home + bend + straight:
		return 0.0
	return radius if q < home + 2.0 * bend + straight else 0.0

func slope_at(rem: float) -> float:
	var q := fposmod(rem, lap)
	for x in slopes:
		if q <= x[0] and q > x[1]:
			return x[2]
	return 0.0

## 回傳 [平面座標, 前進方向角]。終點在原點、朝 +x 衝線；y 為場地平面。
func locate(rem: float, lat: float) -> Array:
	var q := fposmod(rem, lap)
	var r := radius + lat
	var p := Vector2.ZERO
	var a := 0.0
	if q < home:
		p = Vector2(-q, -lat)
	elif q < home + bend:
		a = (q - home) / radius
		p = Vector2(-home, radius) + r * Vector2(-sin(a), -cos(a))
		a = -a
	elif q < home + bend + straight:
		p = Vector2(-home + q - home - bend, 2.0 * radius + lat)
		a = PI
	elif q < home + 2.0 * bend + straight:
		a = (q - home - bend - straight) / radius
		p = Vector2(straight - home, radius) + r * Vector2(sin(a), cos(a))
		a = PI - a
	else:
		p = Vector2(lap - q, -lat)
	if dir < 0:
		p.y = -p.y
		a = -a
	return [p, a]

## 開賽時刻由種子決定，不動用亂數序列，相同種子的比賽結果不變。日場約四分之一是黃昏
func pick_hour(s: int) -> float:
	var k := absi(hash([s, "hour"]))
	return [19.0, 19.5, 20.0, 20.5][k % 4] if night else [11.0, 12.5, 13.5, 14.5, 15.0, 15.5, 16.8, 17.3][k % 8]
