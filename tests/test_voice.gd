extends SceneTree
## 日語錄音檔與台詞本一致，且每個片段都能解碼。godot --headless --path . -s res://tests/test_voice.gd
func _init() -> void:
	var all := TalkBook.all()
	var idx := Voice.index()
	var bad := 0
	var miss := all.filter(func(c): return not idx.has(c))
	var extra := idx.keys().filter(func(c): return not all.has(c))
	for c in idx:
		var s := Voice.clip(c)
		if s == null or absf(s.get_length() - idx[c][2]) > 0.06:
			bad += 1
	var unread := HorseNames.NAMES.filter(func(n): return not TalkBook.NAMES.has(n))
	print("片段 %d、缺 %d、多餘 %d、壞檔或長度不符 %d、沒有讀音的馬名 %d" % [idx.size(), miss.size(), extra.size(), bad, unread.size()])
	var ok := miss.is_empty() and extra.is_empty() and bad == 0 and unread.is_empty()
	print("全部通過" if ok else "失敗")
	quit(0 if ok else 1)
