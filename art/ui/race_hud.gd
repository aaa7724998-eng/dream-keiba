class_name RaceHud
extends Control
## 比賽轉播的介面：上方賽事資訊、左側順位、下方馬群位置圖、馬頭上的號碼、分割畫面與張力特效。
## 只顯示資料，不控制比賽。每格呼叫 update()；點順位或位置圖上的馬會送出 picked。

signal picked(i: int)
const ROW := 38.0
const MAP_H := 158.0
const PLATE := ["close", "rider", "chase", "face", "low", "duel", "gate_face"]      ## 這些鏡頭在下方顯示主角的名牌

var rec: RaceRecording
var odds: Odds
var form: RaceForm
var mine := -1
var bets: Array = []           ## 有買馬券的馬，全程標「券」
var title := ""
var grade := 0
var sky := ""
var can_pick := true
var hours := ""
var fx: RaceFx
var cut: CutIn
var bottom := 84.0             ## 下方按鈕佔用的高度
var _tags: Control
var _top: Control
var _board: Control
var _map: Control
var _low: Control
var _big: Control
var t := 0.0
var rank: Array = []
var seg := {}
var say := ""
var say_who := 0
var last := false              ## 頒獎段落
var _clock := 0.0
var _span := 30.0
var _y := PackedFloat32Array()        ## 順位列目前的位置（列數）
var _on := PackedFloat32Array()       ## 該列的顯示程度
var _oy := PackedFloat32Array()       ## 位置圖上避開重疊的偏移
var _px := PackedVector2Array()       ## 位置圖上每匹馬的座標
var _glow := PackedFloat32Array()     ## 勢頭標示的淡入，正為強、負為弱
var _cam: Camera3D
var _rigs: Array[RaceHorse] = []
var _leads: Array = []
var _home_t := 0.0
var _win_t := 0.0
var _mini := PackedVector2Array()
var _lane := PackedVector2Array()      ## 小賽道圖上的起跑延伸道
var _bounds := Rect2()
var _live := true
var _pulse := 0.0
var _mark := 9999
var _turn := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	fx = RaceFx.new(); _add(fx)
	_tags = _pen(_draw_tags); _map = _pen(_draw_map); _board = _pen(_draw_board); _low = _pen(_draw_low)
	cut = CutIn.new(); _add(cut)
	_top = _pen(_draw_top); _big = _pen(_draw_big)

func _add(c: Control) -> void: c.set_anchors_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE; add_child(c)
func _pen(f: Callable) -> Control: var c := Control.new(); _add(c); c.draw.connect(f); return c

func setup(r: RaceRecording, o: Odds, home_t: float, my: int, name_: String, rigs: Array[RaceHorse]) -> void:
	rec = r; odds = o; mine = my; _rigs = rigs; grade = Odds.grade(r.setup); title = name_; _home_t = home_t; _win_t = r.times[r.finish_order[0]]
	form = RaceForm.new(r, home_t, my); cut.clear(); cut._dir = float(r.setup.course.dir); var n := r.n
	_y.resize(n); _on.resize(n); _oy.resize(n); _glow.resize(n); _px.resize(n); _on.fill(0.0); _oy.fill(0.0); _glow.fill(0.0); for i in n: _y[i] = i
	visible = false; seg = {}; rank = []
	_leads = r.events.filter(func(e): return e.type == "lead" and e.t > home_t - 25.0 and e.t < _win_t - 1.0)
	var c := r.setup.course; _bounds = UiKit.track_bounds(c, r.setup.distance); _mini.clear(); _lane.clear(); for k in 97: _mini.append(c.loop(c.lap * k / 96.0, c.width * .5)[0])
	if c.join < r.setup.distance: for k in 17: _lane.append(c.locate(lerpf(c.join, r.setup.distance, k / 16.0), c.width * .5)[0])

func mini_point(q: Vector2, box: Rect2) -> Vector2: return UiKit.track_at(q, _bounds, box)

## live：不是重播，也不是頒獎
func update(dt: float, time: float, order: Array, p: Dictionary, kind: String, cam: Camera3D, is_last: bool, line: String, who: int, real: bool) -> void:
	visible = true; _clock = fposmod(_clock + dt, 600.0); t = time; rank = order; _cam = cam; last = is_last; say = line; say_who = who; _live = not p.replay
	seg = {"kind": kind, "focus": p.focus if real else mine, "replay": p.replay, "t0": p.t0, "tag": p.tag}
	var ease := 1.0 - exp(-dt * 9.0); var now := maxf(t, 0.0)
	for i in rec.n:
		var s := form.at(i, now); var g := 1.0 if s == RaceForm.HOT else (.45 if s == RaceForm.UP else (-1.0 if s == RaceForm.FADE else (-.45 if s == RaceForm.SLIP else 0.0)))
		_glow[i] = lerpf(_glow[i], g if t > 0.0 and not last else 0.0, 1.0 - exp(-dt * 6.0))
	_rows(ease)
	var rem := left(); var mark := int(ceil(rem / 200.0)) * 200
	if mark != _mark: _pulse = 1.0 if t > 1.0 and rem < 1001.0 else 0.0; _mark = mark
	_pulse = maxf(0.0, _pulse - dt * 1.2)
	cut.step(dt, t, form.moments, _rigs, rec.n, rec.setup.entries, _live and real and t > 0.0 and not last, seg)
	var tense := smoothstep(_home_t, _win_t - 2.0, t) if _live and t < _win_t + .4 and t > 0.0 else 0.0
	fx.step(dt, tense, kind, t, _win_t, cut.busy())
	var play := t > -2.5 and not last
	for c in [_board, _map]: c.visible = play and not (c == _board and t > _win_t + .5 and _live)
	_tags.visible = t > 0.0 and not last
	_tags.queue_redraw(); _big.queue_redraw(); _turn = not _turn      # 其餘面板輪流重畫，每格只畫一半，省手機的運算
	for c in ([_map, _low] if _turn else [_board, _top]): c.queue_redraw()

## 勢頭的強度，-1 失速到 1 末腳全開，給 3D 的馬使用
func glow(i: int) -> float: return _glow[i] if i < _glow.size() else 0.0
func left() -> float: return maxf(0.0, rec.setup.distance - rec.sample(rec.s, rank[0], maxf(t, 0.0))) if rec and rank.size() else 0.0

# ---------- 上方：賽事資訊 ----------
func _draw_top() -> void:
	if not rec or last and t - seg.t0 > 18.0: return
	var c := _top; var r := rec.setup; var W := size.x
	if t < -22.5: return _draw_title()
	UiKit.slab(c, Rect2(-20, 38, 420, 40), Color(UiKit.INK, .88)); UiKit.slab(c, Rect2(-20, 78, 378, 28), Color(UiKit.INK2, .82))
	UiKit.slab(c, Rect2(-20, 38, 104, 40), UiKit.GRADE[grade]); UiKit.text(c, Vector2(44, 58), UiKit.GRADE_NAMES[grade], 24 if grade != 3 else 30, Color.WHITE, 1, UiKit.slant())
	UiKit.text(c, Vector2(102, 58), title, UiKit.fit(title, 25, 280), UiKit.IVORY)
	UiKit.text(c, Vector2(12, 92), "%s %dm　%s　%s" % [Course.label(Course.find(r.course.id)), r.distance, sky, UiKit.clock(t) if t > 0.0 and t < _win_t else (UiKit.clock(_win_t) if t > 0.0 else "%d 匹" % rec.n)], 18, UiKit.SOFT)
	if seg.replay:
		var a := .75 + .25 * sin(_clock * 5.0); UiKit.slab(c, Rect2(W - 196, 40, 200, 58), Color(UiKit.HOT, a)); UiKit.text(c, Vector2(W - 94, 69), "REPLAY", 38, Color.WHITE, 1, UiKit.slant()); return
	if t <= 0.0 or last: return
	# 剩餘距離與小賽道圖
	var rem := left(); var hot := rem < 401.0; var z := int(50 + _pulse * 16)
	UiKit.slab(c, Rect2(W - 232, 38, 250, 62), Color(UiKit.HOT if hot else UiKit.INK, .90)); UiKit.text(c, Vector2(W - 196, 72), "剩", 24, Color.WHITE if hot else UiKit.SOFT, 1)
	UiKit.text(c, Vector2(W - 44, 68), str(int(rem)), z, Color.WHITE if hot else UiKit.GOLD, 2, UiKit.slant()); UiKit.text(c, Vector2(W - 34, 78), "m", 24, Color.WHITE if hot else UiKit.SOFT)
	var box := Rect2(W - 190, 112, 172, 78); UiKit.slab(c, Rect2(box.position - Vector2(18, 6), box.size + Vector2(40, 12)), Color(UiKit.INK, .62), .1)
	var k := PackedVector2Array(); for q in _mini: k.append(mini_point(q, box))
	c.draw_polyline(k, Color(1, 1, 1, .30), 5.0, true)
	var e := PackedVector2Array(); for q in _lane: e.append(mini_point(q, box))
	if e.size() > 1: c.draw_polyline(e, Color(1, 1, 1, .30), 5.0, true)
	var course := r.course; var run := PackedVector2Array(); var D := float(r.distance); var done := D - rem
	for q in 25: run.append(mini_point(course.locate(rem + minf(done, course.lap * .98) * (q / 24.0), course.width * .5)[0], box))
	c.draw_polyline(run, Color(UiKit.HOT2, .9), 4.0, true)
	c.draw_line(mini_point(course.locate(0.0, -course.width * .8)[0], box), mini_point(course.locate(0.0, course.width * 1.8)[0], box), Color.WHITE, 2.5)
	c.draw_circle(run[0], 7.0, UiKit.INK); c.draw_circle(run[0], 5.0, UiKit.HOT if hot else UiKit.GOLD)

## 開場的賽事名稱
func _draw_title() -> void:
	var c := _top; var u := t + Director.INTRO; var a := smoothstep(.2, .7, u) * smoothstep(3.5, 3.0, u); var y := size.y * .36; var W := size.x; var x := (1.0 - smoothstep(.2, .8, u)) * -120.0
	c.draw_set_transform(Vector2(x, 0)); UiKit.slab(c, Rect2(-40, y - 74, W + 100, 190), Color(UiKit.INK, .86 * a)); UiKit.slab(c, Rect2(-40, y - 82, W + 100, 8), Color(UiKit.GOLD, a)); UiKit.slab(c, Rect2(-40, y + 116, W + 100, 5), Color(UiKit.GRADE[grade], a))
	var gw := 128.0; UiKit.slab(c, Rect2(44, y - 50, gw, 52), Color(UiKit.GRADE[grade], a)); UiKit.text(c, Vector2(44 + gw * .5 + 6, y - 24), UiKit.GRADE_NAMES[grade], 34, Color(1, 1, 1, a), 1, UiKit.slant())
	UiKit.text(c, Vector2(204, y - 24), "%s　%s %d m" % [rec.setup.course.name, Course.label(Course.find(rec.setup.course.id)), rec.setup.distance], 28, Color(UiKit.SOFT, a)); UiKit.text(c, Vector2(44, y + 40), title, UiKit.fit(title, 62, W - 90), Color(UiKit.IVORY, a), 0, UiKit.slant())
	UiKit.text(c, Vector2(46, y + 92), "%s　%s　%d 匹出賽" % [sky, hours, rec.n], 22, Color(UiKit.GOLD, a)); c.draw_set_transform(Vector2.ZERO)

# ---------- 左側：順位 ----------
func shown() -> Array:
	var o: Array = rank.slice(0, 5); var now := maxf(t, 0.0); var more := 0
	if t > _home_t - 6.0:      # 直線上，後方猛追的馬也列出來
		for i in rank.slice(5):
			if more < 1 and rank.find(i) < 10 and form.at(i, now) == RaceForm.HOT: o.append(i); more += 1
	for i in [mine] + bets.slice(0, 3):
		if i >= 0 and not o.has(i): o.append(i)
	o.sort_custom(func(a, b): return rank.find(a) < rank.find(b)); return o

func _rows(k: float) -> void:
	var o := shown()
	for i in rec.n:
		var q := o.find(i); if q >= 0 and _on[i] < .02: _y[i] = q + .6
		_y[i] = lerpf(_y[i], float(q), k) if q >= 0 else _y[i]; _on[i] = move_toward(_on[i], float(q >= 0), .12)

## 有買馬券的記號
func _ticket(c: Control, r: Rect2, a := 1.0) -> void: UiKit.slab(c, r, Color(UiKit.GOOD, a), .12); UiKit.text(c, r.get_center() + Vector2(1, 0), "券", int(r.size.y * .74), Color(Color("10241a"), a), 1)
func _row_rect(i: int) -> Rect2: return Rect2(6, 122 + _y[i] * ROW, 236, ROW - 4)
func _draw_board() -> void:
	var c := _board; var now := maxf(t, 0.0); var o := range(rec.n); o.sort_custom(func(a, b): return _y[a] > _y[b])
	for i: int in o:
		var a := _on[i]; if a < .02: continue
		var r := _row_rect(i); r.position.x -= (1.0 - a) * 60.0; var s := form.at(i, now); var g := _glow[i]; var me := i == mine
		if absf(g) > .05: UiKit.slab(c, Rect2(r.position, r.size), Color(UiKit.INK, .84 * a)); UiKit.slab(c, Rect2(r.position, r.size), Color(UiKit.HOT if g > 0.0 else UiKit.COLD, absf(g) * (.60 + .16 * sin(_clock * 9.0) * float(g > .7)) * a))
		else: UiKit.slab(c, r, Color(UiKit.INK2 if me else UiKit.INK, .84 * a))
		if me: UiKit.slab_line(c, r, Color(UiKit.GOLD, a), 2.5)
		elif bets.has(i): UiKit.slab_line(c, r, Color(UiKit.GOOD, a), 2.5)
		var y := r.get_center().y; UiKit.text(c, Vector2(r.position.x + 25, y), str(rank.find(i) + 1), 25, Color(UiKit.GOLD if rank[0] == i else UiKit.IVORY, a), 1, UiKit.slant())
		UiKit.chip(c, Rect2(r.position.x + 44, y - 13, 32, 26), i, rec.n, 19); var name_: String = rec.setup.entries[i].name; UiKit.text(c, Vector2(r.position.x + 86, y - 2), name_, UiKit.fit(name_, 21, 118 if bets.has(i) else 146), Color(UiKit.IVORY, a))
		if bets.has(i): _ticket(c, Rect2(r.end.x - 30, y - 13, 24, 22), a)
		var left_: float = rec.sample(rec.reserve, i, now); var bar := Rect2(r.position.x + 86, r.end.y - 6, 140, 3.5); c.draw_rect(bar, Color(0, 0, 0, .55 * a)); c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * left_, bar.size.y)), Color((UiKit.GOOD if left_ > .4 else (UiKit.HOT2 if left_ > .15 else UiKit.BAD)), a))
		if s != RaceForm.EVEN and t > 0.0:      # 勢頭：箭頭加文字
			var col := UiKit.state_color(s); var w := UiKit.width(RaceForm.NAMES[s], 18) + 34; var q := Rect2(r.end.x + 5, r.position.y + 3, w, r.size.y - 6); UiKit.slab(c, q, Color(col, .95 * a)); var ink := Color("1a1206") if s != RaceForm.HOT else Color.WHITE; ink.a = a
			if s in [RaceForm.HOT, RaceForm.UP]: UiKit.arrow(c, q.position + Vector2(18, q.size.y * .5 + sin(_clock * 10.0) * 2.0), 8.0, 1, ink)
			elif s in [RaceForm.FADE, RaceForm.SLIP]: UiKit.arrow(c, q.position + Vector2(18, q.size.y * .5 + sin(_clock * 5.0) * 1.5), 8.0, -1, ink)
			else: c.draw_line(q.position + Vector2(13, 10), q.position + Vector2(23, 20), ink, 3.0); c.draw_line(q.position + Vector2(23, 10), q.position + Vector2(13, 20), ink, 3.0)
			UiKit.text(c, q.position + Vector2(31, q.size.y * .5), RaceForm.NAMES[s], 18, ink)

# ---------- 下方：馬群位置圖 ----------
func map_rect() -> Rect2: return Rect2(10, size.y - bottom - MAP_H, size.x - 20, MAP_H)
func _draw_map() -> void:
	var c := _map; var R := map_rect(); var now := maxf(t, 0.0); var fwd := float(rec.setup.course.dir); var lead: float = rec.sample(rec.s, rank[0], now); var D := float(rec.setup.distance)
	var run := rank.filter(func(i): return rec.state_at(i, now) != 2 and rec.state_at(i, now) != 3)
	var tail: float = lead - rec.sample(rec.s, run[-1], now) if run.size() else 0.0; _span = lerpf(_span, clampf(tail + 4.0, 26.0, 72.0), .04); var px := (R.size.x - 92.0) / _span
	var F := R.position.x + R.size.x * .5 + fwd * (R.size.x * .5 - 46.0)      # 領先馬的位置
	c.draw_rect(R, Color(UiKit.INK, .90)); var G := Rect2(R.position.x + 3, R.position.y + 30, R.size.x - 6, R.size.y - 33); var dirt: bool = rec.setup.course.surface == 1
	c.draw_rect(G, Color("6d5136") if dirt else Color("1f5a35"))
	for k in range(int((lead - _span - 12.0) / 6.0), int((lead + 6.0) / 6.0) + 1):      # 草皮的深淺帶隨里程捲動，看得出速度
		if k % 2 == 0: continue
		var x0 := F + fwd * (k * 6.0 - lead) * px; var x1 := x0 + fwd * 6.0 * px; var a := clampf(minf(x0, x1), G.position.x, G.end.x); var b := clampf(maxf(x0, x1), G.position.x, G.end.x)
		if b > a: c.draw_rect(Rect2(a, G.position.y, b - a, G.size.y), Color(1, 1, 1, .055))
	c.draw_line(G.position + Vector2(0, 5), Vector2(G.end.x, G.position.y + 5), Color(1, 1, 1, .9), 3.0)      # 內欄
	for k in range(int((lead - _span - 8.0) / 4.0), int((lead + 6.0) / 4.0) + 1):
		var x := F + fwd * (k * 4.0 - lead) * px; if x > G.position.x and x < G.end.x: c.draw_line(Vector2(x, G.position.y + 5), Vector2(x, G.position.y + 11), Color(1, 1, 1, .6), 2.0)
	var goal := F + fwd * (D - lead) * px
	if goal > G.position.x and goal < G.end.x: c.draw_line(Vector2(goal, G.position.y), Vector2(goal, G.end.y), Color("ff4141"), 5.0)
	# 標尺：每五個馬身一格
	UiKit.text(c, Vector2(R.position.x + 12, R.position.y + 15), "馬群位置", 18, UiKit.GOLD); UiKit.text(c, Vector2(R.end.x - 12, R.position.y + 15), "內側", 16, UiKit.SOFT, 2)
	for k in range(1, int(_span / 12.0) + 1):
		var x := F - fwd * k * 12.0 * px; if x < R.position.x + 118 or x > R.end.x - 70: continue
		c.draw_line(Vector2(x, R.position.y + 25), Vector2(x, G.end.y), Color(1, 1, 1, .20), 1.5); UiKit.text(c, Vector2(x, R.position.y + 15), "%d 馬身" % (k * 5), 15, UiKit.SOFT, 1)
	# 馬：位置照實際里程與內外側，太近時上下錯開
	var y0 := G.position.y + 25.0; var y1 := G.end.y - 14.0; var wide := 9.0
	for i in run: wide = maxf(wide, rec.sample(rec.lat, i, now) + 1.0)
	var at := PackedVector2Array(); at.resize(rec.n)
	for i in rec.n: at[i] = Vector2(clampf(F - fwd * (lead - rec.sample(rec.s, i, now)) * px, G.position.x + 18, G.end.x - 18), lerpf(y0, y1, clampf(rec.sample(rec.lat, i, now) / wide, 0.0, 1.0)))
	var push := PackedFloat32Array(); push.resize(rec.n)
	for it in 5:
		for a in rec.n:
			for b in range(a + 1, rec.n):
				if absf(at[a].x - at[b].x) > 35.0: continue
				var dy := (at[b].y + push[b]) - (at[a].y + push[a]); var need := 23.0 - absf(dy)
				if need > 0.0: var g := (1.0 if dy > 0.0 or (dy == 0.0 and b > a) else -1.0) * need * .5; push[a] -= g; push[b] += g
		for i in rec.n: push[i] = clampf(at[i].y + push[i], y0 - 3.0, y1 + 3.0) - at[i].y
	var o := rank.duplicate(); o.reverse()
	for i in bets + [mine]:
		if i >= 0: o.erase(i); o.append(i)
	for i: int in o:
		_oy[i] = lerpf(_oy[i], push[i], .15); var p := at[i] + Vector2(0, _oy[i]); _px[i] = p; _token(c, p, i, fwd, now)

func _token(c: Control, p: Vector2, i: int, f: float, now: float) -> void:
	var s := form.at(i, now); var g := _glow[i]; var out := s == RaceForm.OUT; var body := func(k: float) -> PackedVector2Array:
		return PackedVector2Array([p + Vector2(-15 * f - k * f, -11 - k), p + Vector2(9 * f, -11 - k), p + Vector2((19 + k * 1.3) * f, 0), p + Vector2(9 * f, 11 + k), p + Vector2(-15 * f - k * f, 11 + k)])
	if g > .1:      # 火焰拖在後面
		for q in 3:
			var l := (20.0 + 13.0 * sin(_clock * 17.0 + q * 2.1 + i)) * g; var y := (q - 1) * 7.5
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-13 * f, y - 5), p + Vector2((-16 - l) * f, y), p + Vector2(-13 * f, y + 5)]), Color(UiKit.HOT2 if q == 1 else UiKit.HOT, .9))
		c.draw_colored_polygon(body.call(4.5), Color(UiKit.HOT, g))
	elif g < -.1: c.draw_colored_polygon(body.call(4.0), Color(UiKit.COLD, -g))
	if i == mine or bets.has(i): c.draw_colored_polygon(body.call(5.0 if absf(g) < .1 else 7.0), UiKit.GOLD if i == mine else UiKit.GOOD); if absf(g) > .1: c.draw_colored_polygon(body.call(3.5), UiKit.HOT if g > 0.0 else UiKit.COLD)
	c.draw_colored_polygon(body.call(1.6), Color(.03, .04, .06, .9)); var col := UiKit.frame_color(i, rec.n); if g < -.3: col = col.lerp(Color(.35, .42, .55), .35)
	if out: col = Color(.4, .4, .42)
	c.draw_colored_polygon(body.call(0.0), col); UiKit.text(c, p + Vector2(-f, 0), str(i + 1), 18, UiKit.frame_ink(i, rec.n) if not out else Color(1, 1, 1, .6), 1)
	if g < -.3: UiKit.arrow(c, p + Vector2(-25 * f, sin(_clock * 5.0 + i) * 2.0), 6.0, -1, UiKit.COLD)

# ---------- 馬頭上的號碼 ----------
func _draw_tags() -> void:
	if not _cam or not is_instance_valid(_cam) or not _cam.is_inside_tree() or cut.solo(): return
	var c := _tags; var used: Array[Rect2] = []; var o: Array = rank.duplicate(); var kind: String = seg.kind; var near := kind in PLATE; var names := 0; var top := 130.0 + shown().size() * ROW
	for i in bets + [mine]:
		if i >= 0: o.erase(i); o.push_front(i)
	var k := Vector2(size.x / get_viewport_rect().size.x, 1.0); var now := maxf(t, 0.0)
	for i: int in o:
		if near and i == seg.focus and kind != "duel": continue
		var w := _rigs[i].global_position + Vector3(0, 2.5, 0); if _cam.is_position_behind(w): continue
		var d := _cam.global_position.distance_to(w) * tan(deg_to_rad(_cam.fov) * .5); if d > 46.0: continue
		var p := _cam.unproject_position(w) * k; if p.x < 14 or p.x > size.x - 14 or p.y < 110 or p.y > size.y - bottom - MAP_H - 20: continue
		if p.y < top and p.x < 400: continue
		var z := clampf(1.35 - d / 34.0, .72, 1.1); var g := _glow[i]; var r := Rect2(p.x - 17 * z, p.y - 26 * z, 34 * z, 25 * z); var paid := bets.has(i); var tell: bool = (i == mine or paid or i == rank[0] or absf(g) > .7) and names < 4 and d < 26.0
		var name_: String = rec.setup.entries[i].name; var nw := UiKit.width(name_, 17) + 14.0 if tell else 0.0; var hit := Rect2(r.position, Vector2(r.size.x + nw, r.size.y)); var ok := false
		for up in 3:
			if not used.any(func(u): return u.intersects(hit)): ok = true; break
			hit.position.y -= r.size.y + 3; r.position.y -= r.size.y + 3
		if not ok: continue
		used.append(hit); c.draw_line(p, Vector2(p.x, r.end.y), Color(1, 1, 1, .7), 2.0)
		if absf(g) > .2: c.draw_rect(r.grow(4.0 + absf(g) * 1.5), Color(UiKit.HOT if g > 0.0 else UiKit.COLD, .95))
		elif i == mine or paid: c.draw_rect(r.grow(3.5), UiKit.GOLD if i == mine else UiKit.GOOD)
		if tell: names += 1; c.draw_rect(Rect2(r.end.x, r.position.y, nw, r.size.y), Color(UiKit.INK, .82)); UiKit.text(c, Vector2(r.end.x + 7, r.get_center().y), name_, 17, UiKit.GOLD if i == mine else (UiKit.GOOD if paid else UiKit.IVORY))
		c.draw_rect(r, UiKit.frame_color(i, rec.n)); UiKit.text(c, r.get_center(), str(i + 1), int(20 * z), UiKit.frame_ink(i, rec.n), 1)
		if g > .3: UiKit.arrow(c, Vector2(r.get_center().x, r.position.y - 13 + sin(_clock * 10.0) * 2.0), 8.0, 1, UiKit.HOT if g > .7 else UiKit.HOT2)
		elif g < -.3: UiKit.arrow(c, Vector2(r.get_center().x, r.position.y - 13 + sin(_clock * 5.0) * 2.0), 8.0, -1, UiKit.COLD)

# ---------- 字幕與主角名牌 ----------
func _draw_low() -> void:
	var c := _low; var y := size.y - bottom - (MAP_H + 12.0 if _map.visible else 6.0); var W := size.x
	if say != "":
		var lines := _wrap(say, 25, W - 76); var h := lines.size() * 34.0 + 14.0; UiKit.fade(c, Rect2(0, y - h, W, h), Color(UiKit.INK, .86), Color(UiKit.INK, .45)); c.draw_rect(Rect2(0, y - h, 7, h), UiKit.COLD if say_who else UiKit.GOLD)
		for k in lines.size(): UiKit.text(c, Vector2(24, y - h + 24 + k * 34), lines[k], 25, Color("d8e8ff") if say_who else UiKit.IVORY)
		y -= h + 10.0
	var i: int = seg.focus
	if i >= 0 and seg.kind in PLATE and seg.kind != "duel" and t < _win_t and not seg.replay and not cut.solo():
		var e := rec.setup.entries[i]; var now := maxf(t, 0.0); var s := form.at(i, now) if t > 0.0 else 0; var R := Rect2(10, y - 66, 400, 62); UiKit.slab(c, R, Color(UiKit.INK, .88)); UiKit.slab(c, Rect2(10, y - 66, 9, 62), UiKit.GOLD if i == mine else UiKit.frame_color(i, rec.n))
		UiKit.chip(c, Rect2(38, y - 57, 50, 42), i, rec.n, 31); UiKit.text(c, Vector2(104, y - 48), e.name, UiKit.fit(e.name, 27, 190)); UiKit.text(c, Vector2(100, y - 18), "%d 人氣　%.1f 倍　%s" % [odds.rank[i], odds.odds[i], ["逃", "先", "差", "追"][e.style] + "型"], 17, UiKit.SOFT)
		if t > 0.0: UiKit.text(c, Vector2(396, y - 36), "第 %d 位" % (rank.find(i) + 1), 26, UiKit.GOLD, 2, UiKit.slant())
		if s != RaceForm.EVEN: var q := Rect2(424, y - 58, 150, 44); UiKit.slab(c, q, UiKit.state_color(s)); UiKit.text(c, q.get_center() + Vector2(4, 0), RaceForm.NAMES[s], 25, Color.WHITE if s == RaceForm.HOT else Color("14181f"), 1, UiKit.slant())

func _wrap(x: String, z: int, w: float) -> PackedStringArray:
	var o := PackedStringArray(); var a := ""
	for ch in x:
		if UiKit.width(a + ch, z) > w and not ch in "，。！？、": o.append(a); a = ""
		a += ch
	o.append(a); return o

# ---------- 大型面板：人氣、衝線、結果 ----------
func _draw_big() -> void:
	if t < -2.5 and t > -16.5 and t < -5.0: _draw_odds()
	elif last and t - seg.t0 < 18.0: _draw_result()
	elif t > _win_t + .35 and _live: _draw_winner()
	elif t > 0.0 and _live:
		for e in _leads:      # 領先易主
			var u: float = t - e.t; if u < 0.0 or u > 2.4 or cut.busy(): continue
			var a := smoothstep(0.0, .15, u) * smoothstep(2.4, 2.1, u); var y := 226.0; var r := Rect2(size.x - 316 + (1.0 - a) * 90.0, y, 340, 44); UiKit.slab(_big, r, Color(UiKit.GOLD, .95 * a)); UiKit.text(_big, Vector2(r.position.x + 22, y + 22), "領先易主", 22, Color("241a05", a), 0, UiKit.slant()); UiKit.chip(_big, Rect2(r.position.x + 124, y + 8, 34, 28), e.a, rec.n, 20)
			var nm: String = rec.setup.entries[e.a].name; UiKit.text(_big, Vector2(r.position.x + 168, y + 22), nm, UiKit.fit(nm, 22, 140), Color("241a05", a))

func _panel(y: float, h: float, head: String, a: float) -> void:
	_big.draw_rect(Rect2(0, y, 470, h), Color(UiKit.INK, .88 * a)); UiKit.slab(_big, Rect2(-20, y - 40, 300, 40), Color(UiKit.GOLD, a)); UiKit.text(_big, Vector2(18, y - 20), head, 25, Color("241a05", a), 0, UiKit.slant()); _big.draw_rect(Rect2(0, y + h, 470, 4), Color(UiKit.GOLD, a))
func _draw_odds() -> void:
	var a := smoothstep(-16.5, -16.0, t) * smoothstep(-5.0, -5.4, t); var y := 180.0; var n := mini(5, rec.n); _panel(y, n * 44 + 14, "單勝人氣", a)
	for k in n:
		var i: int = odds.by_rank[k]; var q := y + 29 + k * 44; var x := -(1.0 - smoothstep(0.0, .4, t + 16.3 - k * .1)) * 200.0; UiKit.text(_big, Vector2(26 + x, q), str(k + 1), 28, Color(UiKit.GOLD if k == 0 else UiKit.SOFT, a), 1, UiKit.slant()); UiKit.chip(_big, Rect2(52 + x, q - 16, 40, 32), i, rec.n, 23)
		UiKit.text(_big, Vector2(106 + x, q), rec.setup.entries[i].name, UiKit.fit(rec.setup.entries[i].name, 25, 220), Color(UiKit.GOLD if i == mine else UiKit.IVORY, a)); UiKit.text(_big, Vector2(452 + x, q), "%.1f" % odds.odds[i], 27, Color(UiKit.HOT2, a), 2, UiKit.slant())
		if bets.has(i): _ticket(_big, Rect2(344 + x, q - 14, 30, 28), a)
## 衝線後：差距極小時先顯示「照片判定」
func _draw_winner() -> void:
	var o := rec.finish_order; var i: int = o[0]; var close: bool = o.size() > 1 and rec.times[o[1]] - rec.times[i] < .07; var u := t - _win_t - .35; var c := _big; var y := 150.0; var W := size.x
	if close and u < 2.2: UiKit.slab(c, Rect2(-20, y, W + 60, 74), Color(UiKit.HOT, .80 + .2 * sin(_clock * 12.0))); UiKit.text(c, Vector2(W * .5, y + 37), "照片判定", 52, Color.WHITE, 1, UiKit.slant()); return
	if close: u -= 2.2
	var a := smoothstep(0.0, .2, u); var x := (1.0 - a) * -300.0; UiKit.slab(c, Rect2(-20 + x, y, W + 60, 104), Color(UiKit.INK, .92)); UiKit.slab(c, Rect2(-20 + x, y, 176, 104), UiKit.GOLD); UiKit.text(c, Vector2(76 + x, y + 52), "優勝", 58, Color("241a05"), 1, UiKit.slant()); UiKit.chip(c, Rect2(186 + x, y + 22, 66, 58), i, rec.n, 42)
	var nm: String = rec.setup.entries[i].name; UiKit.text(c, Vector2(274 + x, y + 38), nm, UiKit.fit(nm, 42, W - 300), UiKit.GOLD if i == mine else UiKit.IVORY); UiKit.text(c, Vector2(270 + x, y + 80), "%s　%s" % [UiKit.clock(_win_t), "差 " + UiKit.margin(_gap(i, o[1])).trim_suffix("差") if o.size() > 1 else ""], 23, UiKit.SOFT)
## 前一匹過線時，後一匹還差幾公尺
func _gap(a: int, b: int) -> float: return maxf(0.0, (rec.times[b] - rec.times[a]) * rec.sample(rec.v, b, rec.times[b]))
func _draw_result() -> void:
	var a := smoothstep(0.0, .4, t - seg.t0) * smoothstep(18.0, 17.5, t - seg.t0); var o: Array = rec.order.slice(0, 5);
	for i in [mine] + bets.slice(0, 3):
		if i >= 0 and rec.order.find(i) >= 5 and not o.has(i): o.append(i)
	o.sort_custom(func(p, q): return rec.order.find(p) < rec.order.find(q))
	var y := 180.0; _panel(y, o.size() * 48 + 14, "比賽結果　%s" % UiKit.clock(_win_t), a)
	for k in o.size():
		var i: int = o[k]; var pl := rec.order.find(i); var q := y + 31 + k * 48; var me := i == mine
		if me: _big.draw_rect(Rect2(0, q - 23, 470, 46), Color(UiKit.GOLD, .22 * a))
		UiKit.text(_big, Vector2(28, q), str(pl + 1), 32, Color([UiKit.GOLD, Color("d8dde6"), Color("d99a5b")][pl] if pl < 3 else UiKit.SOFT, a), 1, UiKit.slant()); UiKit.chip(_big, Rect2(54, q - 17, 42, 34), i, rec.n, 25); var nm: String = rec.setup.entries[i].name; UiKit.text(_big, Vector2(110, q - 1), nm, UiKit.fit(nm, 25, 190), Color(UiKit.GOLD if me else UiKit.IVORY, a))
		if bets.has(i): _ticket(_big, Rect2(306, q - 15, 30, 28), a)
		UiKit.text(_big, Vector2(456, q), "%d 人氣" % odds.rank[i] if pl == 0 else UiKit.margin(_gap(rec.order[pl - 1], i)), 19, Color(UiKit.SOFT, a), 2)

# ---------- 點選 ----------
func tap(p: Vector2) -> bool:
	if not can_pick or not rec: return false
	if _map.visible and map_rect().has_point(p):
		var best := -1; var d := 34.0
		for i in rec.n: if _px[i].distance_to(p) < d: d = _px[i].distance_to(p); best = i
		if best >= 0: picked.emit(best); return true
	if _board.visible:
		for i in rec.n: if _on[i] > .5 and _row_rect(i).has_point(p): picked.emit(i); return true
	return false
