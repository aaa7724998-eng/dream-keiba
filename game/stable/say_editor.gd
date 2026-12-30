class_name SayEditor
extends VBoxContainer
## 設定播報員怎麼喊馬名：讀音、重音、試聽。讀音與重音會先查好，不改也可以。

var ui: Node                 ## 借用馬房介面的文字與按鈕樣式
var kana := ""
var acc := 0
var _auto := []
var _edit: LineEdit
var _note: Label
var _beats: HFlowContainer
var _try: HBoxContainer
var _out: AudioStreamPlayer

func _init(ui_: Node) -> void:
	ui = ui_
	add_theme_constant_override("separation", 10)
	ui._text(self, "日文讀音", 24, ui.GOLD)
	_edit = LineEdit.new()
	_edit.placeholder_text = "平假名或片假名"
	_edit.max_length = 16
	_edit.custom_minimum_size.y = 64
	add_child(_edit)
	_note = ui._text(self, "", 21, ui.SOFT)
	_beats = HFlowContainer.new()
	_beats.add_theme_constant_override("h_separation", 4)
	_beats.add_theme_constant_override("v_separation", 6)
	add_child(_beats)
	_try = ui._row(self)
	ui._button(_try, "試聽　平常", _play.bind(0))
	ui._button(_try, "試聽　衝刺", _play.bind(2))
	_out = AudioStreamPlayer.new()
	add_child(_out)
	_edit.text_changed.connect(_typed)

func open(n: String, say: Array) -> void:
	_auto = NameCall.look_up(n)
	var x := say if say.size() == 2 else _auto
	_edit.text = "" if x.is_empty() else x[0]
	acc = 0 if x.is_empty() else x[1]
	kana = _edit.text
	_draw_beats()

## [讀音, 重音]；讀音不能用時是空的
func value() -> Array:
	return [kana, acc] if NameCall.valid(kana) else []

func _typed(t: String) -> void:
	var x := NameCall.look_up(t)
	kana = NameCall.katakana(t)
	acc = 0
	if not x.is_empty() and NameCall.moras(x[0]).size() == NameCall.moras(kana).size():
		kana = x[0]      # コウ 唸成 コー
		acc = x[1]
	_draw_beats()

func _draw_beats() -> void:
	for c in _beats.get_children():
		_beats.remove_child(c)
		c.queue_free()
	var ok := NameCall.valid(kana)
	_try.visible = ok and NameCall.ready()
	_note.text = "點一下最後一個高音的字，聲音在它後面降下來；再點一次改成不降。" if ok else ("查不到這個名字的讀音，請用假名輸入；留空的話會喊馬號。" if kana == "" else "這個讀音唸不出來，請只用假名，兩個音以上。")
	if not ok:
		return
	var m := NameCall.moras(kana)
	for i in m.size():
		var high := i < acc and (i > 0 or acc == 1) or acc == 0 and i > 0
		var b: Button = ui._button(_beats, m[i], func(): acc = 0 if acc == i + 1 else i + 1; _draw_beats())
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size = Vector2(62, 74)
		b.add_theme_font_size_override("font_size", 25)
		for k in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(1, 1, 1, 0.05)
			box.border_color = ui.GOLD if high else Color(1, 1, 1, 0.35)
			box.set("border_width_top" if high else "border_width_bottom", 6)
			box.set_corner_radius_all(4)
			box.set_content_margin_all(8)
			if i + 1 == acc:
				box.border_width_right = 6
			b.add_theme_stylebox_override(k, box)

func _play(tone: int) -> void:
	_out.stream = NameCall.clip("0%d0%s%s/%d" % [tone, NameCall.MARK, kana, acc])
	_out.play()
