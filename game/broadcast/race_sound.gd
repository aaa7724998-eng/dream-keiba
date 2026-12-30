class_name RaceSound
extends Node
## 現場音：蹄聲、觀眾、雨、閘門。音檔剪接自 CC0 的真實錄音（assets/sfx/CREDITS.md）。觀眾少的比賽聽得到馬蹄聲。

var on := true
var duck := false        ## 播報說話時把現場音壓低，聽得清楚台詞
var _duck := 1.0
var _p := {}
var _gasped := {}
var _t := -99.0

func _ready() -> void:
	for n in ["murmur", "roar", "rain", "hooves", "gasp", "gate"]:
		var s: AudioStreamWAV = looped(n) if n in ["murmur", "roar", "rain", "hooves"] else load("res://assets/sfx/%s.wav" % n)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		_p[n] = p
		if s.loop_mode:
			p.play()

static func looped(n: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://assets/sfx/%s.wav" % n).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)   # 匯入時會壓縮，不能用資料大小換算
	return s

func _vol(n: String, x: float, k: float) -> void:
	var p: AudioStreamPlayer = _p[n]
	p.volume_db = linear_to_db(maxf(lerpf(db_to_linear(p.volume_db), x * _duck if on else 0.0, k), 0.0001))

## far：鏡頭離馬群的距離；rate：播放倍率；live：不是重播
func update(dt: float, t: float, crowd: Crowd, far: float, speed: float, rain: float, rate: float, live: bool) -> void:
	var k := 1.0 - exp(-dt * 6.0)
	var run := rate > 0.0
	var e := crowd.excitement(t)
	var size := lerpf(0.12, 1.0, crowd.stand)
	_duck = lerpf(_duck, 0.3 if duck else 0.8, 1.0 - exp(-dt * 5.0))
	_vol("murmur", size * 0.3 * float(run), k)
	_vol("roar", size * pow(e, 1.4) * (0.6 if live else 0.25) * float(run), k)
	_vol("rain", rain * 0.5 * float(run), k)
	_vol("hooves", clampf(speed / 14.0, 0.0, 1.0) * clampf(1.15 - far / 85.0, 0.06, 1.0) * float(run), k)
	_p.hooves.pitch_scale = clampf(speed / 16.5, 0.5, 1.15) * clampf(rate, 0.35, 1.0) if run else 1.0
	if live and t >= 0.0 and _t < 0.0 and _t > -1.0:
		_shot("gate", 0.8)
	if live and crowd.mood(t) == Crowd.Mood.GASP and crowd.mood(_t) != Crowd.Mood.GASP and absf(t - _t) < 0.5:
		_shot("gasp", size)
	_t = t

func _shot(n: String, v: float) -> void:
	if on:
		_p[n].volume_db = linear_to_db(maxf(v * 0.7, 0.001))
		_p[n].play()
