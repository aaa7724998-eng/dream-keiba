class_name Voice
extends AudioStreamPlayer
## 播放預先錄好的日語播報。一句話由幾個片段接成（見 TalkBook），錄音集中在 ja.pack，用到才取出。
## 聲音以 Qwen3-TTS 產生，每級語氣各自演出，見 tools/voice/。

const DIR := "res://assets/voice/"
const JOIN := 0.03                     ## 片段之間的間隔
static var _index := {}                ## 編號 -> [位置, 大小, 秒]
static var _cache := {}

var on := true
var _queue: Array = []
var _wait := 0.0
var _left := 0.0

static func index() -> Dictionary:
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ja.json"))
	return _index

## 整句要說幾秒
static func length(clips: PackedStringArray) -> float:
	var s := 0.0
	for c in clips:
		s += seconds(c) + JOIN
	return s

static func seconds(c: String) -> float:
	if NameCall.is_code(c):
		var w := NameCall.clip(c)
		return w.get_length() if w else 1.0
	return index()[c][2] if index().has(c) else 1.0

static func clip(c: String) -> AudioStream:
	if NameCall.is_code(c):
		return NameCall.clip(c)
	if not index().has(c):
		push_warning("沒有錄音：" + c)
		return null
	if not _cache.has(c):
		if _cache.size() > 200:
			_cache.clear()
		var f := FileAccess.open(DIR + "ja.pack", FileAccess.READ)
		f.seek(int(_index[c][0]))
		_cache[c] = AudioStreamOggVorbis.load_from_buffer(f.get_buffer(int(_index[c][1])))
	return _cache[c]

func _ready() -> void:
	volume_db = 0.0
	if AudioServer.get_bus_effect_count(0) == 0:      # 避免播報加上歡呼時破音
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)

func say(line: Dictionary) -> void:
	hush()
	if on:
		_queue = Array(line.clips)
		_next()

## 正在說話（觀眾聲會稍微壓低）
func talking() -> bool:
	return not _queue.is_empty() or _left > 0.0

func hush() -> void:
	_queue.clear()
	_wait = 0.0
	_left = 0.0
	stop()

func _next() -> void:
	if _queue.is_empty():
		return
	var c: String = _queue.pop_front()
	stream_paused = false
	stream = Voice.clip(c)
	if stream:
		_left = seconds(c)
		play()

func _process(dt: float) -> void:
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			_wait = JOIN + _left
			_left = 0.0
	elif not _queue.is_empty():
		_wait -= dt
		if _wait <= 0.0:
			_next()
