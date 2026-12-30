class_name Music
extends AudioStreamPlayer
## 配樂。馬房輪流播三首；重賞開場號角與頒獎由轉播畫面指定。比賽進行中沒有音樂，只有現場音。

const BARN := ["barn_1", "barn_2", "barn_3"]
static var _next := 0          ## 換畫面後接著播下一首，不會一直聽到同一首的開頭
var list := false
var quiet := false             ## 有人說話時降低
var level := -6.0
var _gap := 0.0

func barn() -> void:
	list = true
	_play_next()
	finished.connect(func(): _gap = 6.0)

func _play_next() -> void:
	_song(BARN[_next % BARN.size()])
	_next += 1

func once(id: String, db := -6.0) -> void:
	level = db
	_song(id)

func _song(id: String) -> void:
	stream = load("res://assets/music/%s.ogg" % id)
	volume_db = _want()
	play()

func _want() -> float:
	return (level - (9.0 if quiet else 0.0)) if Prefs.on("music") else -80.0

func _process(dt: float) -> void:
	volume_db = move_toward(volume_db, _want(), dt * (30.0 if Prefs.on("music") else 200.0))
	if list and _gap > 0.0:
		_gap -= dt
		if _gap <= 0.0:
			_play_next()
