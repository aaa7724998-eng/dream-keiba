class_name Crowd
extends RefCounted
## 觀眾：人數、隨賽況變化的情緒、應援哪些馬。外觀由 CrowdView（之後由美術端）負責。

enum Mood { CALM, EXPECT, TENSE, CHEER, STUNNED, GASP }
const MOOD_NAMES := ["平靜", "期待", "緊張", "歡呼", "錯愕", "驚呼"]
const WEATHER_TURNOUT := [1.0, 1.0, 0.75, 0.5, 0.85, 0.9, 0.55]

var rec: RaceRecording
var odds: Odds
var grade := 0
var stand := 0.0            ## 看台填滿比例 0 到 1
var rows := 0               ## 圍場前排人數（排）
var fans: Array[Dictionary] = []   ## [{horse, share}]：應援旗分配
var upset := 0              ## 0 一般、1 人氣馬獲勝、-1 爆冷
var _home := 0.0
var _win := 0.0
var _gasps: Array[float] = []

func _init(r: RaceRecording, o: Odds, home_time: float, mine := -1) -> void:
	rec = r
	odds = o
	grade = Odds.grade(r.setup)
	var k: float = WEATHER_TURNOUT[r.setup.weather]
	stand = clampf(r.setup.crowd * k, 0.02, 1.0)
	rows = [0, 1, 3, 6][grade] if k > 0.6 else [0, 0, 2, 4][grade]
	var sum := 0.0
	for q in mini(5, rec.n):
		var h := odds.by_rank[q]
		fans.append({"horse": h, "share": 1.0 / odds.odds[h]})
	if mine >= 0 and not fans.any(func(f): return f.horse == mine):
		fans.append({"horse": mine, "share": 0.08})
	for f in fans:
		sum += f.share
	for f in fans:
		f.share /= sum
	_home = home_time
	_win = rec.times[rec.finish_order[0]]
	var p := odds.rank[rec.finish_order[0]]
	upset = 1 if p <= 3 else (-1 if p >= maxi(8, rec.n / 2) else 0)
	for e in rec.events:
		if e.type in ["fall", "pileup", "unseated"]:
			_gasps.append(e.t)

func mood(t: float) -> int:
	for g in _gasps:
		if t >= g + 0.15 and t < g + 3.0:
			return Mood.GASP
	if t < 0.0:
		return Mood.EXPECT
	if t < 4.0:
		return Mood.CHEER
	if t < _home:
		return Mood.TENSE if t > _home - 12.0 else Mood.CALM
	if t < _win or upset >= 0:
		return Mood.CHEER if t < _win + 14.0 else Mood.CALM
	return Mood.STUNNED

## 激動程度 0 到 1；比賽越大，起伏越大
func excitement(t: float) -> float:
	var top: float = [0.35, 0.6, 0.85, 1.0][grade]
	var x := 0.08
	if t < 0.0:
		x = lerpf(0.1, 0.35, clampf(1.0 + t / 10.0, 0.0, 1.0))
	elif t < 6.0:
		x = lerpf(0.6, 0.12, t / 6.0)
	elif t < _home:
		x = lerpf(0.12, 0.45, clampf((t - _home + 15.0) / 15.0, 0.0, 1.0))
	elif t < _win:
		x = lerpf(0.45, 1.0, (t - _home) / maxf(_win - _home, 1.0))
	else:
		var a := t - _win
		x = (1.0 if upset > 0 else (0.75 if upset == 0 else 0.25)) * exp(-a / 9.0)
		x = lerpf(1.0, x, clampf(a / 0.8, 0.0, 1.0))
	if mood(t) == Mood.GASP:
		x *= 0.5
	return x * top
