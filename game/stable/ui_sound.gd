class_name UiSound
extends Node
## 介面音效與馬房環境音。ui_* 由 tools/ui_sfx.py 合成，其餘是真實錄音（tools/race_sfx.py）。

const NAMES := ["tap", "main", "back", "up", "win", "coin", "bad"]
const NOW_AND_THEN := ["snort_a", "snort_b", "snort_a", "neigh"]
var _p := {}
var run := false           ## 正在播奔跑的訓練短片：改放蹄聲
var _barn := AudioStreamPlayer.new()
var _hooves := AudioStreamPlayer.new()
var _wait := 8.0
var _k := 0

func _ready() -> void:
	for n in NAMES:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sfx/ui_%s.wav" % n)
		p.volume_db = -8.0
		add_child(p)
		_p[n] = p
	for n in ["snort_a", "snort_b", "neigh"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sfx/%s.wav" % n)
		p.volume_db = -12.0
		add_child(p)
		_p[n] = p
	for q in [[_barn, "stable"], [_hooves, "hooves"]]:
		q[0].stream = RaceSound.looped(q[1])
		q[0].volume_db = -60.0
		add_child(q[0])
		q[0].play()

func _process(dt: float) -> void:
	var on := Prefs.on("sound")
	_barn.volume_db = move_toward(_barn.volume_db, (-22.0 if run else 0.0) if on else -60.0, dt * 60.0)
	_hooves.volume_db = move_toward(_hooves.volume_db, -10.0 if on and run else -60.0, dt * 90.0)
	_wait -= dt
	if _wait <= 0.0:
		_wait = randf_range(14.0, 34.0)
		if on and not run:
			_p[NOW_AND_THEN[_k % NOW_AND_THEN.size()]].play()
			_k += 1

func play(n: String) -> void:
	if Prefs.on("sound"):
		_p[n].play()
