class_name RouteMap
extends Control
## 賽後路線圖：俯視賽道、自己的路線與編號的關鍵時刻；下方是順位變化。

const LINE := UiKit.HOT2
var rep := {}

func show_report(r: Dictionary) -> void:
	rep = r
	custom_minimum_size = Vector2(0, 420)
	queue_redraw()

func _draw() -> void:
	if rep.is_empty():
		return
	var font := get_theme_default_font()
	var c := Course.load_index(rep.race.course, rep.dist)
	var box := Rect2(26, 20, size.x - 52, 230)
	var ext := UiKit.track_bounds(c, rep.dist)
	var k := minf(box.size.x / ext.size.x, box.size.y / ext.size.y)
	var mid := ext.get_center()
	var WIDE := 2.2      # 橫向誇張畫，才看得出內外側
	var at := func(rem: float, la: float) -> Vector2:
		var a: Vector2 = c.locate(rem, 0.0)[0]
		var b: Vector2 = c.locate(rem, 1.0)[0]
		var p := a + (b - a) * la * WIDE - mid
		return box.get_center() + Vector2(p.x, -p.y) * k * 0.94
	for la: float in [0.0, c.width]:
		var ring := PackedVector2Array()
		for q in 121:
			var e: Vector2 = c.loop(c.lap * q / 120.0, la * WIDE)[0] - mid
			ring.append(box.get_center() + Vector2(e.x, -e.y) * k * 0.94)
		draw_polyline(ring, Color(1, 1, 1, 0.45), 2.5, true)
	draw_line(at.call(0.0, 0.0), at.call(0.0, c.width), Color.WHITE, 3.0)
	var pts := PackedVector2Array()
	for p: Vector2 in rep.path:
		pts.append(at.call(p.x, p.y))
	if pts.size() > 1:
		draw_polyline(pts, LINE, 4.0, true)
	draw_string(font, at.call(0.0, 0.0) + Vector2(-18, -10 * c.dir + 6), "終點", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	var used: Array[Vector2] = []
	for m in rep.moments.size():
		var x: Dictionary = rep.moments[m]
		var p: Vector2 = at.call(x.rem, x.lat)
		var q := p
		for tries in 12:      # 編號重疊時往旁邊移
			if not used.any(func(u): return u.distance_to(q) < 27.0):
				break
			q = p + Vector2.from_angle(tries * 0.9) * (20.0 + tries * 4.0)
		used.append(q)
		if q != p:
			draw_line(p, q, Color(1, 1, 1, 0.6), 1.5)
		draw_circle(q, 16.0, UiKit.INK)
		draw_circle(q, 14.0, UiKit.HOT)
		draw_string(font, q + Vector2(-14, 7), str(m + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 19, Color.WHITE)
	# 順位
	var g := Rect2(60, 292, size.x - 90, 100)
	draw_string(font, Vector2(8, 280), "順位變化", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.7))
	draw_rect(g, Color(UiKit.INK, 0.8))
	var n: int = rep.n
	draw_string(font, Vector2(8, g.position.y + 16), "1", HORIZONTAL_ALIGNMENT_CENTER, 44, 18)
	draw_string(font, Vector2(8, g.end.y), str(n), HORIZONTAL_ALIGNMENT_CENTER, 44, 18)
	var r := PackedVector2Array()
	for i in rep.ranks.size():
		r.append(Vector2(g.position.x + g.size.x * (i + 1) / 20.0, g.position.y + 8 + (g.size.y - 16) * (rep.ranks[i] - 1) / maxf(1.0, n - 1)))
	if r.size() > 1:
		draw_polyline(r, LINE, 4.0, true)
	var home: float = g.position.x + g.size.x * (1.0 - c.home / rep.dist)
	draw_line(Vector2(home, g.position.y), Vector2(home, g.end.y), Color(1, 1, 1, 0.4), 1.5)
	draw_string(font, Vector2(home + 5, g.end.y + 18), "最後直線", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.6))
