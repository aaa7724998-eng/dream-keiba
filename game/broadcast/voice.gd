class_name Voice
extends RefCounted
## 用裝置內建語音唸出播報。播報員較高亢，解說員較低沉。沒有中文語音時只顯示字幕。

var on := true
var _ids: Array[String] = []
var _next := 0

## 手機的語音引擎啟動要一兩秒，找不到時每秒再試一次
func _find() -> void:
	if not _ids.is_empty() or Time.get_ticks_msec() < _next:
		return
	_next = Time.get_ticks_msec() + 1000
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var best := []
	for v in DisplayServer.tts_get_voices():
		var l: String = String(v.get("language", "")).to_lower().replace("_", "-")
		var s := 0
		if "tw" in l or "hant" in l: s = 3
		elif l.begins_with("zh") or l.begins_with("cmn"): s = 2
		if s > 0 and not ("hk" in l or "yue" in l):
			best.append([s, v.id])
	best.sort_custom(func(a, b): return a[0] > b[0])
	for x in best:
		if x[0] == best[0][0]:
			_ids.append(x[1])

func available() -> bool:
	_find()
	return not _ids.is_empty()

func say(line: Dictionary) -> void:
	if not on or not available():
		return
	var id := _ids[1] if line.who == 1 and _ids.size() > 1 else _ids[0]
	var pitch: float = 0.88 if line.who == 1 else 1.0 + 0.18 * line.heat
	DisplayServer.tts_speak(line.text, id, 90, pitch, 1.15 + 0.4 * line.heat, 0, true)

func stop() -> void:
	if not _ids.is_empty():
		DisplayServer.tts_stop()
