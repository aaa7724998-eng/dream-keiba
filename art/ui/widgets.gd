class_name Widgets
## 馬房介面的小圖形：號碼牌、賽事等級、數值環、能力雷達、比賽卡上的賽道輪廓、標題字、名次大字。

static func _pen(p: Node, size: Vector2, f: Callable) -> Control:
	var c := Control.new(); c.custom_minimum_size = size; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(f.bind(c)); p.add_child(c); return c

## 枠色號碼
static func chip(p: Node, i: int, n: int) -> Control:
	return _pen(p, Vector2(46, 32), func(c): UiKit.chip(c, Rect2(2, 1, 38, 30), i, n, 21))
## 按鈕左側的號碼或單字圖示
static func badge(b: Button, t: String, col: Color, ink := Color.WHITE) -> void:
	var c := _pen(b, Vector2.ZERO, func(q):
		var h: float = minf(q.size.y - 16.0, 48.0); var r := Rect2(12, (q.size.y - h) * .5, h * 1.02, h); UiKit.slab(q, r, col, .10); UiKit.slab_line(q, r, Color(1, 1, 1, .28), 1.5, .10); UiKit.text(q, r.get_center() + Vector2(h * .05, 0), t, int(h * (.62 if t.length() < 2 else .50)), ink, 1))
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.resized.connect(c.queue_redraw)
	for k in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBox = b.get_theme_stylebox(k).duplicate(); s.content_margin_left = 74; b.add_theme_stylebox_override(k, s)
static func runner(b: Button, i: int, n: int) -> void: badge(b, str(i + 1), UiKit.frame_color(i, n), UiKit.frame_ink(i, n))

## 賽事等級：RaceCalendar.Cls 對應的顏色
static func cls_color(k: int) -> Color: return UiKit.GRADE[3 if k >= 5 else (2 if k == 4 else (1 if k >= 1 else 0))]
static func grade(p: Node, k: int, t: String) -> Control:
	return _pen(p, Vector2(UiKit.width(t, 21) + 34, 36), func(c): var r := Rect2(0, 1, c.size.x - 8, 34); UiKit.slab(c, r, cls_color(k)); UiKit.text(c, r.get_center() + Vector2(3, 0), t, 21, Color.WHITE, 1, UiKit.slant()))
## 賽道輪廓，橘色為這場要跑的距離
static func track(p: Node, idx: int, dist: float) -> Control:
	var c0 := Course.load_index(idx); return _pen(p, Vector2(150, 74), func(c):
		var mid := Vector2(c0.straight * .5 - c0.home, c0.radius * c0.dir); var ext := Vector2(c0.straight + 2.0 * (c0.radius + c0.width), 2.0 * (c0.radius + c0.width)); var k := minf(c.size.x / ext.x, c.size.y / ext.y)
		var at := func(rem: float) -> Vector2: return c.size * .5 + (c0.locate(rem, c0.width * .5)[0] - mid) * Vector2(1, -1) * k
		var ring := PackedVector2Array(); for q in 49: ring.append(at.call(c0.lap * q / 48.0))
		c.draw_polyline(ring, Color(1, 1, 1, .22), 7.0, true); var run := PackedVector2Array(); for q in 41: run.append(at.call(minf(dist, c0.lap) * q / 40.0))
		c.draw_polyline(run, UiKit.HOT2, 3.5, true); c.draw_circle(run[-1], 5.0, UiKit.IVORY); c.draw_circle(run[0], 6.5, UiKit.HOT))

## 數值環
static func ring(p: Node, label: String, x: float, value: String, col: Color, note := "") -> Control:
	var q := _pen(p, Vector2(0, 176), func(c):
		var m := Vector2(c.size.x * .5, 72); c.draw_style_box(UiKit.box(Color(UiKit.INK2, .75), 14, 0, Color(UiKit.LINE, .8), 2), Rect2(Vector2.ZERO, c.size)); c.draw_arc(m, 50, deg_to_rad(135), deg_to_rad(405), 48, Color(1, 1, 1, .12), 13.0, true)
		if x > .5: c.draw_arc(m, 50, deg_to_rad(135), deg_to_rad(135 + 270 * clampf(x / 100.0, 0.0, 1.0)), 48, col, 13.0, true)
		UiKit.text(c, m + Vector2(-3, 0), value, 36 if value.length() < 4 else 26, UiKit.IVORY, 1, UiKit.slant()); UiKit.text(c, Vector2(m.x, 119), label, 21, UiKit.SOFT, 1); UiKit.text(c, Vector2(m.x, 151), note, 21, col, 1))
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return q
## 能力雷達。vals 0 到 100
static func radar(p: Node, names: Array, vals: Array, letters: Array) -> Control:
	return _pen(p, Vector2(0, 330), func(c):
		var m := Vector2(c.size.x * .5, 165); var R := 112.0; var n := names.size(); var at := func(i: int, r: float) -> Vector2: return m + Vector2.from_angle(TAU * i / n - PI * .5) * r
		for g in [1.0, .75, .5, .25]:
			var o := PackedVector2Array(); for i in n + 1: o.append(at.call(i % n, R * g))
			if g == 1.0: c.draw_colored_polygon(o.slice(0, n), Color(UiKit.INK, .8))
			c.draw_polyline(o, Color(1, 1, 1, .30 if g == 1.0 else .12), 2.0, true)
		var s := PackedVector2Array(); for i in n: c.draw_line(m, at.call(i, R), Color(1, 1, 1, .12), 1.5); s.append(at.call(i, R * clampf((vals[i] - 10.0) / 80.0, .06, 1.0)))
		c.draw_colored_polygon(s, Color(UiKit.HOT2, .38)); s.append(s[0]); c.draw_polyline(s, UiKit.HOT2, 3.5, true)
		for i in n: c.draw_circle(s[i], 5.0, UiKit.IVORY); var q: Vector2 = at.call(i, R + 31.0); q.x += signf(roundf(q.x - m.x)) * 22.0; UiKit.text(c, q + Vector2(-13, 0), names[i], 20, UiKit.SOFT, 1); UiKit.text(c, q + Vector2(22, 0), letters[i], 27, letter_color(letters[i]), 1, UiKit.slant()))
static func letter_color(l: String) -> Color: return {"S": Color("ffdf6b"), "A": Color("ff8a4c"), "B": Color("ff7f9d"), "C": Color("b48cff"), "D": UiKit.COLD, "E": Color("7fd0b4")}.get(l, Color("9aa6bd"))
## 能力條：右側為等級與數值
static func stat(p: Node, label: String, x: float, letter: String) -> Control:
	return _pen(p, Vector2(0, 34), func(c):
		var col := letter_color(letter); UiKit.text(c, Vector2(0, 17), label, 23, UiKit.SOFT); var b := Rect2(62, 10, c.size.x - 62 - 112, 14); UiKit.slab(c, b, Color(1, 1, 1, .10), .5); UiKit.slab(c, Rect2(b.position, Vector2(b.size.x * clampf(x / 100.0, 0.0, 1.0), b.size.y)), col, .5)
		for k in range(1, 10): c.draw_line(Vector2(b.position.x + b.size.x * k / 10.0 + 7, b.position.y), Vector2(b.position.x + b.size.x * k / 10.0, b.end.y), Color(UiKit.INK, .8), 2.0)
		UiKit.text(c, Vector2(c.size.x - 78, 17), letter, 29, col, 1, UiKit.slant()); UiKit.text(c, Vector2(c.size.x - 4, 17), str(roundi(x)), 24, UiKit.IVORY, 2))

## 標題畫面的遊戲名稱
static func logo(p: Control) -> Control:
	var q := _pen(p, Vector2.ZERO, func(c):
		var W: float = c.size.x; var y := 176.0; UiKit.fade(c, Rect2(0, 60, W, 230), Color(UiKit.INK, .86), Color(UiKit.INK, .10)); UiKit.slab(c, Rect2(-30, y + 62, W * .74, 10), UiKit.HOT); UiKit.slab(c, Rect2(-30, y + 78, W * .52, 5), UiKit.GOLD)
		UiKit.text(c, Vector2(34, y), "夢想賽馬", 116, UiKit.IVORY, 0, UiKit.slant(), 18, Color(UiKit.INK, .95)); UiKit.text(c, Vector2(36, y - 82), "DREAM KEIBA", 30, UiKit.GOLD, 0, UiKit.slant(), 8))
	q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return q
## 賽後報告的名次
static func place(p: Node, n: int, name_: String, race: String, of: int) -> Control:
	var q := _pen(p, Vector2(0, 156), func(c):
		var col: Color = [UiKit.GOLD, Color("d8dde6"), Color("d99a5b")][n - 1] if n in [1, 2, 3] else UiKit.LINE; var ink := Color("241a05") if n in [1, 2, 3] else UiKit.IVORY; var W: float = c.size.x; UiKit.slab(c, Rect2(-4, 6, W - 28, 144), Color(UiKit.INK2, .95)); UiKit.slab(c, Rect2(-4, 6, 186, 144), col)
		if n > 0: UiKit.text(c, Vector2(84, 74), str(n), 116, ink, 1, UiKit.slant()); UiKit.text(c, Vector2(136 if n < 10 else 166, 116), "名", 34, ink, 1)
		else: UiKit.text(c, Vector2(100, 78), "未完賽", 42, ink, 1, UiKit.slant())
		UiKit.text(c, Vector2(216, 52), name_, UiKit.fit(name_, 40, W - 260), UiKit.GOLD if n == 1 else UiKit.IVORY); UiKit.text(c, Vector2(210, 102), "%s　%d 匹" % [race, of], UiKit.fit("%s　%d 匹" % [race, of], 23, W - 260), UiKit.SOFT))
	return q
