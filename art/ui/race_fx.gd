class_name RaceFx
extends Control
## 氣氛特效：上下壓暗、直線兩側的暖色光、開閘與衝線的柔和閃光。只畫三角形，不讀畫面，手機負擔很小。
## 刻意不放速度線，也不讓任何東西在畫面四周閃動：周邊視野的快速流動會讓人頭暈

var tense := 0.0          ## 直線的緊張程度 0 到 1，緩慢變化
var flash := 0.0
var _t := -99.0

func step(dt: float, tension: float, _kind: String, t: float, win_t: float, _busy: bool) -> void:
	tense = lerpf(tense, tension, 1.0 - exp(-dt * 1.5)); flash = maxf(0.0, flash - dt * 1.4)
	if absf(t - _t) < .5 and _t < win_t and t >= win_t: flash = .6
	_t = t; queue_redraw()

func _draw() -> void:
	var W := size.x; var H := size.y; var none := Color(0, 0, 0, 0)
	var top := Color(.02, .03, .07, .50); var low := Color(.02, .03, .07, .62)
	_grad(Rect2(0, 0, W, 210), top, none); _grad(Rect2(0, H - 420, W, 420), none, low)
	if tense > .02:      # 直線越接近終點，兩側越暖
		var c := Color(1.0, .30, .08, .18 * tense); var e := 90.0 + 40.0 * tense
		_side(Rect2(0, 0, e, H), c, none); _side(Rect2(W - e, 0, e, H), none, c)
	if flash > .01: draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash * flash * .85))

func _grad(r: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))
func _side(r: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, b, b, a]))
