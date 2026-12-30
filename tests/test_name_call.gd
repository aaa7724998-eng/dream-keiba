extends SceneTree
## 自取名的讀音、重音與手機合成。godot --headless --path . -s res://tests/test_name_call.gd
var bad := 0
func want(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("失敗：", what)

func _init() -> void:
	want(NameCall.ready(), "合成程式與模型可載入")
	for q in [["サクラフブキ", "サクラフブキ", 4], ["桜吹雪", "サクラフブキ", 4], ["櫻吹雪", "サクラフブキ", 4], ["さくら", "サクラ", 0], ["ディープ", "ディープ", 1], ["トウカイ", "トーカイ", 0]]:
		var r := NameCall.look_up(q[0])
		want(r == [q[1], q[2]], "%s 查到 %s" % [q[0], r])
	want(NameCall.look_up("ABC").is_empty() and not NameCall.valid("ABC") and not NameCall.valid("ン") and not NameCall.valid("ーア") and not NameCall.valid(""), "唸不出來的要擋掉")
	want(NameCall.moras("キャットー") == PackedStringArray(["キャ", "ッ", "ト", "ー"]), "拆拍")
	# 每一個假名在每級語氣都合得出聲音
	var tried := 0
	var kana: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voice/kana.json"))
	for k in kana:
		var w := NameCall.clip("0%d0@%sラ%s/2" % [tried % 4, k, k])
		tried += 1
		want(w != null and w.get_length() > 0.1 and w.get_length() < 3.0, "%s 合成 %s 秒" % [k, w.get_length() if w else -1.0])
	var a := NameCall.clip("020@サクラフブキ/4")
	NameCall._clips.clear()
	want(a.data == NameCall.clip("020@サクラフブキ/4").data, "同一個名字每次都一樣")
	want(a.data != NameCall.clip("020@サクラフブキ/1").data, "重音會改變唸法")
	# 播報會用到，解說員與沒有讀音的名字喊馬號
	want(TalkBook.say_name("珍珠奶茶", 3).begins_with("@"), "自取名用合成")
	want(TalkBook.say_name("珍珠奶茶", 3, 1) == "4番" and TalkBook.say_name("XYZ", 3) == "4番", "其餘喊馬號")
	want(TalkBook.say_name("櫻花吹雪", 3) == TalkBook.NAMES["櫻花吹雪"], "名單上的名字仍用錄音")
	want(Voice.length(PackedStringArray(["000@サクラ/0"])) > 0.2, "片段長度")
	# 自訂讀音跟著存檔
	var h := Horse.create(RandomNumberGenerator.new(), 50.0, 20.0)
	h.name = "小白"
	h.keep_say(["シロチャン", 1])
	NameCall.spoken.clear()
	Horse.from_dict(h.to_dict())
	want(NameCall.code("小白") == "@シロチャン/1", "存檔後讀音還在")
	var old := h.to_dict()
	old.erase("say")
	Horse.from_dict(old)
	want(NameCall.code("小白") != "@シロチャン/1", "舊存檔照查到的唸")
	print("合成 %d 個讀音" % tried)
	print("全部通過" if bad == 0 else "失敗 %d 項" % bad)
	quit(0 if bad == 0 else 1)
