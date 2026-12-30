class_name RaceFx
extends Control
## 張力特效：速度線、四周壓暗、直線上的熱色光、開閘與衝線的閃光。只畫三角形，不讀畫面，手機負擔很小。

var power := 0.0          ## 速度線強度 0 到 1
var tense := 0.0          ## 直線的緊張程度 0 到 1
var flash := 0.0
var _seed := 0
var _tick := 0.0
var _t := -99.0
var _rng := RandomNumberGenerator.new()

## 各鏡頭的速度線強度：貼地、追逐、騎師視角最強，遠景沒有
const KIND := {"low": .85, "chase": 1.0, "rider": .75, "close": .55, "face": .6, "duel": .7, "pass": .5, "front": .25, "side": .22, "finish": .35}

func step(dt: float, tension: float, kind: String, t: float, win_t: float, busy: bool) -> void:
	tense = tension; var k := 1.0 - exp(-dt * 5.0); var want: float = KIND.get(kind, 0.0) * lerpf(.28, 1.0, tense) if t > 1.5 and t < win_t + .5 else 0.0
	power = lerpf(power, want * (.6 if busy else 1.0), k); flash = maxf(0.0, flash - dt * 2.6)
	if absf(t - _t) < .5:
		if _t < 0.0 and t >= 0.0: flash = .55
		if _t < win_t and t >= win_t: flash = 1.0
	_t = t; _tick += dt
	if _tick > .07: _tick = 0.0; _seed = (_seed + 1) % 997
	queue_redraw()

func _draw() -> void:
	var W := size.x; var H := size.y; var none := Color(0, 0, 0, 0)
	var top := Color(.02, .03, .07, .50); var low := Color(.02, .03, .07, .62)
	_grad(Rect2(0, 0, W, 210), top, none); _grad(Rect2(0, H - 420, W, 420), none, low)
	if tense > .02:      # 直線越接近終點，兩側越熱
		var c := Color(1.0, .30, .08, .24 * tense * (.82 + .18 * sin(_seed * .9))); var e := 90.0 + 60.0 * tense
		_side(Rect2(0, 0, e, H), c, none); _side(Rect2(W - e, 0, e, H), none, c)
	if power > .03:
		_rng.seed = _seed; var mid := Vector2(W * .5, H * .47); var n := int(46 * power)
		for i in n:
			var a := _rng.randf() * TAU; var d := Vector2(cos(a) * W * .62, sin(a) * H * .60); var r := _rng.randf_range(.62, .88); var w := _rng.randf_range(.004, .013); var s := Vector2(-d.y, d.x) * w
			var tip := mid + d * r; var far := mid + d * 1.25; draw_primitive(PackedVector2Array([tip, far + s, far - s]), PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, .62 * power), Color(1, 1, 1, .62 * power)]), PackedVector2Array())
	if flash > .01: draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash * flash * .85))

func _grad(r: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))
func _side(r: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, b, b, a]))
