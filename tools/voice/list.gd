extends SceneTree
## 列出要錄的片段：godot --headless --path . -s res://tools/voice/list.gd -- 輸出.json
func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(TalkBook.all()))
	print(TalkBook.all().size(), " 個片段")
	quit()
