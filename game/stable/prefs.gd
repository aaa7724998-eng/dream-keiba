class_name Prefs
## 裝置設定（音效、語音），和存檔分開

const PATH := "user://settings.cfg"
static var _c: ConfigFile

static func on(id: String) -> bool:
	if _c == null:
		_c = ConfigFile.new()
		_c.load(PATH)
	return _c.get_value("audio", id, true)

static func put(id: String, v: bool) -> void:
	on(id)
	_c.set_value("audio", id, v)
	_c.save(PATH)
