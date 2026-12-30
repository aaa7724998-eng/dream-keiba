class_name UiKit
extends RefCounted
## 介面共用的顏色、字體與繪圖小工具。全遊戲的面板都是深墨藍底、象牙白字、金色重點，斜切的邊代表速度。

const INK := Color("0b1220")          ## 面板底
const INK2 := Color("18243a")         ## 較亮的底：列、按鈕
const LINE := Color("34466a")
const IVORY := Color("f6f1e3")
const SOFT := Color("a9b8d3")
const GOLD := Color("f4c44e")
const HOT := Color("ff5a2c")          ## 強：火
const HOT2 := Color("ffc23d")
const COLD := Color("58b2ff")         ## 弱：冰
const GOOD := Color("63d99a")
const BAD := Color("ff6f6a")
const GRADE := [Color("5b6b85"), Color("2f8f63"), Color("c23a4b"), Color("2457d6")]      ## 未勝利、條件、重賞、G1
const GRADE_NAMES := ["未勝利", "條件賽", "重賞", "G1"]
const SKEW := .22

static var _font: Font
static var _slant: FontVariation
static func font() -> Font:
	if not _font: _font = load("res://assets/ui_font.tres")
	return _font
## 斜體，用在名次、距離、標題
static func slant() -> Font:
	if not _slant: _slant = FontVariation.new(); _slant.base_font = font(); _slant.variation_transform = Transform2D(Vector2(1, 0), Vector2(.20, 1), Vector2.ZERO)
	return _slant

## 枠色與上面的字色
static func frame_of(i: int, n: int) -> int: return clampi(i * 8 / maxi(n, 8), 0, 7)
static func frame_color(i: int, n: int) -> Color: return RaceHorse.FRAMES[frame_of(i, n)]
static func frame_ink(i: int, n: int) -> Color: return Color("14181f") if frame_of(i, n) in [0, 4, 7] else Color.WHITE

static func state_color(s: int) -> Color:
	match s:
		RaceForm.HOT: return HOT
		RaceForm.UP: return HOT2
		RaceForm.FADE: return COLD
		RaceForm.SLIP: return Color("8fc4ee")
		RaceForm.BLOCK: return Color("d6a6ff")
		RaceForm.OUT: return Color("8b8f98")
	return IVORY

## 斜切的長方形
static func slab(c: CanvasItem, r: Rect2, col: Color, skew := SKEW) -> void:
	var k := r.size.y * skew
	c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x + k, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)
static func slab_line(c: CanvasItem, r: Rect2, col: Color, w := 2.0, skew := SKEW) -> void:
	var k := r.size.y * skew; var a := r.position + Vector2(k, 0)
	c.draw_polyline(PackedVector2Array([a, Vector2(r.end.x + k, r.position.y), r.end, Vector2(r.position.x, r.end.y), a]), col, w, true)
## 左實右透明的漸層底
static func fade(c: CanvasItem, r: Rect2, col: Color, to := Color(0, 0, 0, 0)) -> void:
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([col, to, to, col]))

static func width(t: String, z: int, f: Font = null) -> float: return (f if f else font()).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
## p 為文字左邊的垂直中心。al：0 靠左 1 置中 2 靠右（以 p 為準）
static func text(c: CanvasItem, p: Vector2, t: String, z: int, col := IVORY, al := 0, f: Font = null, edge := 0, edge_col := Color(0, 0, 0, .75)) -> float:
	if not f: f = font()
	var w := width(t, z, f); var q := p + Vector2(-w * .5 * al, (f.get_ascent(z) - f.get_descent(z)) * .5)
	if edge > 0: c.draw_string_outline(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, z, edge, edge_col)
	c.draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, z, col)
	return w
## 太長時縮小字級
static func fit(t: String, z: int, room: float) -> int:
	var w := width(t, z); return z if w <= room else maxi(11, int(z * room / w))

## 馬號方塊
static func chip(c: CanvasItem, r: Rect2, i: int, n: int, z := 0) -> void:
	slab(c, r, frame_color(i, n), .12)
	if frame_of(i, n) == 1: slab_line(c, r, Color(1, 1, 1, .55), 1.5, .12)
	text(c, r.get_center() + Vector2(r.size.y * .06, 0), str(i + 1), z if z > 0 else int(r.size.y * .74), frame_ink(i, n), 1)
## 上下箭頭。k 為 1 向上，-1 向下
static func arrow(c: CanvasItem, p: Vector2, s: float, k: int, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * k), p + Vector2(s, s * .15 * k), p + Vector2(s * .42, s * .15 * k), p + Vector2(s * .42, s * k), p + Vector2(-s * .42, s * k), p + Vector2(-s * .42, s * .15 * k), p + Vector2(-s, s * .15 * k)]), col)

## 賽道外框（賽道平面座標），由實際路線取樣，不假設形狀
static func track_bounds(c: Course, dist := 0.0) -> Rect2:
	var r := Rect2(c.loop(0.0, c.width)[0], Vector2.ZERO)
	for k in 97: for la: float in [0.0, c.width]: r = r.expand(c.loop(c.lap * k / 96.0, la)[0]).expand(c.locate(dist * k / 96.0, la)[0])
	return r
## 賽道平面座標換成 box 裡的畫面座標
static func track_at(q: Vector2, b: Rect2, box: Rect2) -> Vector2: return box.get_center() + (q - b.get_center()) * Vector2(1, -1) * minf(box.size.x / b.size.x, box.size.y / b.size.y)

static func clock(x: float) -> String: return "%d:%04.1f" % [int(x) / 60, fmod(x, 60.0)]
## 著差，說法與播報相同。m 為公尺
static func margin(m: float) -> String: return "同著" if m < .02 else TalkBook.GAP_ZH[Commentary.gap_i(m)]

static func box(c: Color, r := 10, pad := 12, line := Color(0, 0, 0, 0), w := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(r); b.set_content_margin_all(pad); b.border_color = line; b.set_border_width_all(w); b.anti_aliasing = true; return b
## 按鈕外觀。main 為主要按鈕（金色）
static func dress(b: Button, main := false) -> void:
	var a := GOLD if main else Color(INK2, .92); var n := box(a, 8, 8, Color("fbe3a0") if main else LINE, 2); n.skew.x = .10
	var p := box(GOLD.darkened(.2) if main else LINE, 8, 8, GOLD, 2); p.skew.x = .10; var d := box(Color(INK, .7), 8, 8, Color(LINE, .5), 2); d.skew.x = .10
	for q in ["normal", "hover"]: b.add_theme_stylebox_override(q, n)
	b.add_theme_stylebox_override("pressed", p); b.add_theme_stylebox_override("disabled", d); b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for q in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(q, Color("241a05") if main else IVORY)
