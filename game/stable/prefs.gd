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

static func num(id: String, d: int) -> int:
	on("")
	return _c.get_value("num", id, d)

static func put_num(id: String, v: int) -> void:
	on("")
	_c.set_value("num", id, v)
	_c.save(PATH)
