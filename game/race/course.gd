class_name Course
extends RefCounted
## 賽道幾何。模擬使用 (rem, lat)：rem 是沿內欄離終點的距離，lat 是離內欄的公尺數。
## 平面座標以終點為原點、朝 +x 衝線。

enum Surface { TURF, DIRT }

const LIST := CourseList.LIST
const MAIN := 100.0      ## 這個長度以上的直線才算主要直線，起跑延伸道接在它後面

var id := ""
var name := ""
var ring := ""           ## 內圈、外圈，沒有分的為空字串
var note := ""
var lap := 0.0
var home := 0.0
var width := 20.0
var dir := 1
var surface := Surface.TURF
var dists: Array = []
var chutes := {}
var turf_start: Array = []
var segs: Array = []
var hills: Array = []
var night := false

var slopes: Array = []   ## [離終點起, 離終點迄, 坡度]，正值為上坡
var bend := 0.0          ## 三四角的長度
var straight := 0.0      ## 主直線全長（含過終點後的部分）
var radius := 0.0        ## 跑道前後距離的一半
var tight := 0.0         ## 最急的彎道半徑
var extent := 0.0        ## 跑道左右長度
var middle := Vector2.ZERO      ## 跑道中心
var join := INF          ## 起跑延伸道接回跑道的位置；沒有延伸道時為無限大
var _p: Array = []       ## [起點, 長度, 半徑, 座標, 朝向]
var _c: Array = []       ## 延伸道，格式相同

static func load_index(i: int, dist := 0.0) -> Course:
	var c := Course.new()
	for k in LIST[i]:
		c.set(k, LIST[i][k])
	c._build()
	c.start_from(dist)
	return c

static func find(k: String) -> int:
	return LIST.find_custom(func(x): return x.id == k)

## 選單與看板用的跑道名稱
static func label(i: int) -> String:
	return "%s%s" % ["草地" if LIST[i].surface == Surface.TURF else "泥地", LIST[i].ring]

func _build() -> void:
	var s: Array = segs.duplicate()
	straight = s[0][0]
	s[0] = [home, 0]
	s.append([straight - home, 0])
	_p = _trace(s, 0.0, Vector2.ZERO, 0.0)
	bend = 0.0
	for x in _p.slice(1):
		if x[2] == 0.0 and x[1] >= MAIN:
			break
		bend += x[1]
	tight = INF
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for x in _p:
		if x[2] > 0.0:
			tight = minf(tight, x[2])
	for k in 200:
		var q := _at(_p, lap * k / 200.0, 0.0)[0] as Vector2
		lo = lo.min(q)
		hi = hi.max(q)
	middle = (lo + hi) * 0.5 * Vector2(1, dir)
	radius = (hi.y - lo.y) * 0.5
	extent = hi.x - lo.x
	slopes = []
	var h := [[0.0, 0.0]] + hills + [[lap, 0.0]]
	for k in h.size() - 1:
		if absf(h[k][1] - h[k + 1][1]) > 0.001:
			slopes.append([float(h[k + 1][0]), float(h[k][0]), (h[k][1] - h[k + 1][1]) / float(h[k + 1][0] - h[k][0])])
	# 畫面端用平路補足首尾高度差，整圈都有坡度時留 1 公尺平路
	var rest := lap
	for x in slopes:
		rest -= x[0] - x[1]
	if rest < 1.0:
		slopes[-1][0] -= 1.0

## 設定這場比賽的距離。起點不在跑道上時，建立起跑延伸道
func start_from(dist: float) -> void:
	join = INF
	_c = []
	if dist <= 0.0:
		return
	var turn := floorf(dist / lap) * lap
	var q := dist - turn
	var own: Array = chutes.get(int(dist), [])
	var tail := []
	if not own.is_empty():
		join = own[0] + turn
		tail = own.slice(1)
	else:
		var k := _p.find_custom(func(x): return q > x[0] and q <= x[0] + x[1])
		if k <= 0 or k == _p.size() - 1 or (_p[k][2] == 0.0 and _p[k][1] >= MAIN):
			return
		while _p[k][2] > 0.0 or (_p[k][1] < MAIN and k > 0):
			k -= 1
		join = _p[k][0] + _p[k][1] + turn
	var o := _at(_p, fposmod(join, lap), 0.0)
	_c = _trace(tail + [[INF, 0]], join, o[0], o[1])

static func _trace(s: Array, from: float, p: Vector2, a: float) -> Array:
	var o := []
	for x in s:
		var r := float(x[1])
		o.append([from, float(x[0]), r, p, a])
		if x[0] == INF:
			break
		var e := _at(o, from + x[0], 0.0)
		from += x[0]
		p = e[0]
		a = e[1]
	return o

## 左回的平面座標與前進方向
static func _at(path: Array, q: float, lat: float) -> Array:
	var x: Array = path[-1]
	for k in path:
		if q <= k[0] + k[1]:
			x = k
			break
	var d: float = q - x[0]
	var a: float = x[4]
	var p: Vector2 = x[3]
	if x[2] > 0.0:
		var c: Vector2 = p + Vector2(-sin(a), cos(a)) * x[2]
		a -= d / x[2]
		p = c - Vector2(-sin(a), cos(a)) * x[2]
	else:
		p -= Vector2(cos(a), sin(a)) * d
	return [p - Vector2(-sin(a), cos(a)) * lat, a]

func on_chute(rem: float) -> bool:
	return rem > join

## 彎道半徑；直線回傳 0
func radius_at(rem: float) -> float:
	var path := _c if rem > join else _p
	var q := rem if rem > join else fposmod(rem, lap)
	for x in path:
		if q <= x[0] + x[1]:
			return x[2]
	return 0.0

## 延伸道是平的
func slope_at(rem: float) -> float:
	if rem > join:
		return 0.0
	var q := fposmod(rem, lap)
	for x in slopes:
		if q <= x[0] and q > x[1]:
			return x[2]
	return 0.0

## 比賽路線（含起跑延伸道）的 [平面座標, 前進方向角]
func locate(rem: float, lat: float) -> Array:
	return _side(_at(_c, rem, lat) if rem > join else _at(_p, fposmod(rem, lap), lat))

## 環形跑道本身，不含起跑延伸道。鋪地面與圍欄用
func loop(rem: float, lat: float) -> Array:
	return _side(_at(_p, fposmod(rem, lap), lat))

func _side(o: Array) -> Array:
	return o if dir > 0 else [Vector2(o[0].x, -o[0].y), -o[1]]

## 開賽時刻由種子決定，不動用亂數序列，相同種子的比賽結果不變。日場約四分之一是黃昏
func pick_hour(s: int) -> float:
	var k := absi(hash([s, "hour"]))
	return [19.0, 19.5, 20.0, 20.5][k % 4] if night else [11.0, 12.5, 13.5, 14.5, 15.0, 15.5, 16.8, 17.3][k % 8]
