class_name CutIn
extends Control
## 分割畫面：進入直線的三個主角、末腳全開的特寫、最後的正面對決。
## 每格是一個小視窗，只拍指定的那匹馬（用圖層隔開），背景以速度線代替，所以不用重畫整個賽場。

const LAYER := 17            ## 第 18 到 20 層留給分割畫面
var _views: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _now := {}
var _u := 0.0
var _clock := 0.0
var _rigs: Array[RaceHorse] = []
var _lit: Array = []         ## 目前加了圖層的節點 [節點, 圖層]
var _n := 18
var _dir := 1.0            ## 賽道方向：入彎時馬會傾斜，要從內側拍才看得到騎師
var _entries: Array = []

func busy() -> bool: return not _now.is_empty()
func solo() -> bool: return busy() and _now.type == "corner"

func _build() -> void:
	for k in 3:
		var v := SubViewport.new(); v.transparent_bg = true; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; v.msaa_3d = Viewport.MSAA_2X; v.positional_shadow_atlas_size = 0; add_child(v)
		var c := Camera3D.new(); c.cull_mask = 1 << (LAYER + k); c.near = .1; c.far = 40.0
		var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 1.4; c.environment = e; v.add_child(c); c.current = true; _views.append(v); _cams.append(c)

## 分割畫面的相機只看得到自己那一層，主光也要加入這幾層才照得到
static func light(sun: Light3D) -> void: sun.layers |= 7 << LAYER

func clear() -> void:
	for q in _lit: if is_instance_valid(q[0]): q[0].layers &= ~(1 << q[1])
	_lit.clear(); _now = {}
	for v in _views: v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	queue_redraw()

func step(dt: float, t: float, moments: Array, rigs: Array[RaceHorse], n: int, entries: Array, on: bool, seg: Dictionary) -> void:
	_clock = fposmod(_clock + dt, 100.0); var hit := {}
	if on and not seg.tag in ["fall", "pileup", "unseated", "jump_over", "finish"]:
		for m in moments:
			if t < m.t or t >= m.t + m.dur: continue
			if m == _now or not (m.type == "kick" and seg.focus == m.who[0] and seg.kind in RaceHud.PLATE): hit = m      # 主鏡頭已經在拍同一匹就不用再切
	if hit != _now:
		clear(); _now = hit
		if not hit.is_empty(): _rigs = rigs; _n = n; _entries = entries; _open()
	if _now.is_empty(): return
	_u = t - _now.t; _aim(); queue_redraw()

func _open() -> void:
	if _views.is_empty(): _build()
	for k in _now.who.size():
		var s := _shape(k); var b := _bounds(s); _views[k].size = Vector2i(b.size * (1.0 if _now.type == "kick" else .8)); _views[k].render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for g: VisualInstance3D in _rigs[_now.who[k]].find_children("*", "GeometryInstance3D", true, false): g.layers |= 1 << (LAYER + k); _lit.append([g, LAYER + k])

func _aim() -> void:
	for k in _now.who.size():
		var x := _rigs[_now.who[k]].global_transform; var c := _cams[k]; var side := (1.0 if k % 2 else -1.0) if _now.type == "duel" else -_dir; var shake := Vector3(sin(_clock * 31.0 + k), sin(_clock * 37.0 + k * 2.0), 0) * .012; var push := 1.0 - .10 * _u
		match _now.type:
			"corner": c.fov = 33.0; c.look_at_from_position(x * (Vector3(2.0 * side, 2.15, 4.7) * Vector3(push, 1, push) + shake), x * (Vector3(0, 1.72, .75) + shake))
			"duel": c.fov = 24.0; c.look_at_from_position(x * (Vector3(3.6 * side, 2.0, 3.0) * Vector3(push, 1, push) + shake), x * (Vector3(0, 1.80, .72) + shake))
			_: c.fov = 19.0; c.look_at_from_position(x * (Vector3(-3.7, 1.95, 3.0) * Vector3(push, 1, push) + shake), x * (Vector3(0, 1.88, .12) + shake))

## 每格的四個角
func _shape(k: int) -> PackedVector2Array:
	var W := size.x; var H := size.y
	match _now.type:
		"corner":
			var y0 := 236.0; var y1 := H - 262.0; var w := W / 3.0; var s := 34.0; var a := k * w; var b := (k + 1) * w
			return PackedVector2Array([Vector2(a + (s if k > 0 else 0.0) + 3, y0), Vector2(b + (s if k < 2 else 0.0) - 3, y0), Vector2(b - (s if k < 2 else 0.0) - 3, y1), Vector2(a - (s if k > 0 else 0.0) + 3, y1)])
		"duel":
			var y1 := _base() - 4.0; var y0 := y1 - 262.0; var m := W * .5
			return PackedVector2Array([Vector2(0, y0 + 26), Vector2(m + 42, y0), Vector2(m - 48, y1 - 12), Vector2(0, y1)]) if k == 0 else PackedVector2Array([Vector2(m + 52, y0), Vector2(W, y0 - 26), Vector2(W, y1 - 26), Vector2(m - 38, y1 - 12)])
	var y := _base(); return PackedVector2Array([Vector2(0, y - 232), Vector2(W, y - 268), Vector2(W, y - 36), Vector2(0, y)])
## 橫幅放在馬群下方的草地上，不遮住主畫面的馬
func _base() -> float: return size.y - 374.0
func _bounds(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO); for q in p: r = r.expand(q)
	return r

func _draw() -> void:
	if _now.is_empty(): return
	var a := smoothstep(0.0, .16, _u) * smoothstep(_now.dur, _now.dur - .16, _u); var W := size.x
	if _now.type == "corner": draw_rect(Rect2(0, 226, W, size.y - 478), Color(0, 0, 0, .72 * a))
	for k in _now.who.size():
		var i: int = _now.who[k]; var late := clampf(a * 1.6 - k * .2, 0.0, 1.0) if _u < .5 else a; var p := _shape(k); var off := Vector2((1.0 - late) * (-W if k % 2 == 0 else W), 0)
		if _now.type == "corner": off = Vector2(0, (1.0 - late) * (-900.0 if k % 2 == 0 else 900.0))
		for q in 4: p[q] += off
		var b := _bounds(p); var silk: Color = _rigs[i].silk_a; var c1 := silk.lerp(Color("0b1220"), .55); var c2 := (UiKit.HOT if _now.type != "corner" else silk).lerp(Color("0b1220"), .15)
		draw_polygon(p, PackedColorArray([c1, c2, c2.darkened(.3), c1.darkened(.4)])); _streaks(p, k); var uv := PackedVector2Array(); for q in p: uv.append((q - b.position) / b.size)
		draw_polygon(p, PackedColorArray([Color.WHITE]), uv, _views[k].get_texture())
		var ring := p.duplicate(); ring.append(p[0]); draw_polyline(ring, UiKit.IVORY, 5.0, true); _name(k, i, p, off, b)
	if _now.type != "corner": _words(a, W)
	else: UiKit.slab(self, Rect2(-20, 196, (W + 60) * a, 50), UiKit.HOT); UiKit.text(self, Vector2(W * .5, 221), _now.text, 40, Color(1, 1, 1, a), 1, UiKit.slant())

func _streaks(p: PackedVector2Array, k: int) -> void:
	for j in 13:
		var v := (j + .5) / 13.0; var l := lerpf(.15, .5, fposmod(sin(j * 91.7 + k * 13.0) * 43.7, 1.0)); var x := fposmod(j * .37 - _clock * (1.6 + fposmod(j * .61, 1.0)) * (1.0 if k % 2 == 0 else -1.0), 1.0 + l) - l; var a := clampf(x, 0.0, 1.0); var b := clampf(x + l, 0.0, 1.0)
		if b > a: draw_line(p[0].lerp(p[3], v).lerp(p[1].lerp(p[2], v), a), p[0].lerp(p[3], v).lerp(p[1].lerp(p[2], v), b), Color(1, 1, 1, .20), 3.0 + j % 3 * 3.0)

func _name(k: int, i: int, p: PackedVector2Array, _off: Vector2, b: Rect2) -> void:
	var nm: String = _entries[i].name
	match _now.type:
		"corner":
			var x := p[3].x + 10.0; var y := b.end.y - 96.0; var w := p[2].x - p[3].x - 18.0; draw_rect(Rect2(x - 4, y, w + 6, 84), Color(UiKit.INK, .86)); UiKit.chip(self, Rect2(x + 4, y + 8, 46, 36), i, _n, 27); UiKit.text(self, Vector2(x + 62, y + 26), ["逃", "先", "差", "追"][_entries[i].style] + "型", 21, UiKit.SOFT); UiKit.text(self, Vector2(x + 4, y + 63), nm, UiKit.fit(nm, 27, w - 8))
		"duel":
			var y := p[3].y - 40.0 if k == 0 else p[1].y + 24.0; var left := 14.0 if k == 0 else size.x - 260.0; UiKit.slab(self, Rect2(left, y - 20, 244, 42), Color(UiKit.INK, .9)); UiKit.chip(self, Rect2(left + 14, y - 15, 40, 32), i, _n, 24); UiKit.text(self, Vector2(left + 66, y + 1), nm, UiKit.fit(nm, 25, 168))

func _words(a: float, W: float) -> void:
	var x := (1.0 - a) * 260.0
	if _now.type == "duel": UiKit.slab(self, Rect2(W * .5 - 128, _base() - 46 + x * .3, 250, 56), Color(UiKit.HOT, a)); UiKit.text(self, Vector2(W * .5, _base() - 18 + x * .3), _now.text, 38, Color(1, 1, 1, a), 1, UiKit.slant()); return
	var i: int = _now.who[0]; var nm: String = _entries[i].name; var y := _base() - 108.0
	UiKit.text(self, Vector2(18 - x, y - 88), _now.note, 24, Color(UiKit.HOT2, a), 0, UiKit.slant(), 8); UiKit.chip(self, Rect2(16 - x, y - 30, 58, 50), i, _n, 36); UiKit.text(self, Vector2(88 - x, y - 4), nm, UiKit.fit(nm, 44, 280), Color(1, 1, 1, a), 0, UiKit.slant(), 12)
	UiKit.slab(self, Rect2(-10 - x, y + 42, 300, 58), Color(UiKit.HOT, a)); UiKit.text(self, Vector2(146 - x, y + 71), _now.text + "！", 42, Color(1, 1, 1, a), 1, UiKit.slant())
