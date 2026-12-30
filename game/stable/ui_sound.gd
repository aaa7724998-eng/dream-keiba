class_name UiSound
extends Node
## 介面音效。音檔由 tools/ui_sfx.py 合成。

const NAMES := ["tap", "main", "back", "up", "win", "coin", "bad"]
var _p := {}

func _ready() -> void:
	for n in NAMES:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sfx/ui_%s.wav" % n)
		p.volume_db = -8.0
		add_child(p)
		_p[n] = p

func play(n: String) -> void:
	if Prefs.on("sound"):
		_p[n].play()
