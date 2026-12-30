class_name RaceForm
extends RefCounted
## 每匹馬每一刻的勢頭：現在很強、正在變弱、被擋住。只讀錄製資料，全部在開賽前算好。
## 勢頭只看當下與過去的速度、體力，不看結果，所以不會劇透。

enum { OUT = -3, FADE = -2, SLIP = -1, EVEN = 0, UP = 1, HOT = 2, BLOCK = 3 }
const NAMES := {OUT: "落馬", FADE: "失速", SLIP: "吃力", EVEN: "", UP: "進逼", HOT: "末腳全開", BLOCK: "受阻"}
const DT := 0.2
const HOLD := 7              ## 一個狀態至少維持幾格，避免閃爍

var rec: RaceRecording
var n := 0
var frames := 0
var heat := PackedFloat32Array()     ## 相對速度，正值比周圍快（公尺/秒），frame * n + horse
var state := PackedInt32Array()
var moments: Array[Dictionary] = []  ## 分割畫面的時機 [{t, type, who:[...], text, note}]

func _init(r: RaceRecording, home_t: float, mine := -1) -> void:
	rec = r; n = rec.n; frames = int(rec.length() / DT) + 1
	heat.resize(frames * n); state.resize(frames * n)
	var peak := PackedFloat32Array(); peak.resize(n)
	var keep := PackedInt32Array(); keep.resize(n)
	var now := PackedInt32Array(); now.resize(n)
	var home: float = rec.setup.course.home; var D: float = rec.setup.distance
	for f in frames:
		var t := f * DT; var order: Array = rec.ranking(t); var ref := 0.0; var c := 0
		for i in order:      # 以前半段的馬為基準
			if c < maxi(4, n / 2) and rec.state_at(i, t) < 2: ref += rec.sample(rec.v, i, t); c += 1
		ref /= maxf(c, 1.0); var fast: Array = range(n); fast.sort_custom(func(a, b): return heat[maxi(f - 1, 0) * n + a] > heat[maxi(f - 1, 0) * n + b])
		for i in n:
			var k := f * n + i; var v: float = rec.sample(rec.v, i, t); var st: int = rec.state_at(i, t); var rem := D - rec.sample(rec.s, i, t); var left: float = rec.sample(rec.reserve, i, t); var flag: int = rec.flag_at(i, t)
			heat[k] = lerpf(heat[k - n], v - ref, .3) if f > 0 else 0.0
			peak[i] = maxf(peak[i] * .9985, v); var want := EVEN; var h := heat[k]; var late := rem < maxf(home, 500.0) and rem < D * .6
			if st == 2 or st == 3: want = OUT
			elif t < 6.0 or rem < 0.0: want = EVEN
			elif flag & 1 and late and flag & 2: want = BLOCK
			elif late:
				if h > .45 and flag & 2 and fast.find(i) < 4: want = HOT
				elif h > .18: want = UP
				elif (h < -.55 and left < .16) or (left < .05 and v < peak[i] - 1.0): want = FADE
				elif h < -.28 and left < .30: want = SLIP
			elif h > .75: want = UP
			elif h < -.75 and left < .35: want = SLIP
			if want == OUT or (want != now[i] and keep[i] >= HOLD): now[i] = want; keep[i] = 0
			keep[i] += 1; state[k] = now[i]
	_plan(home_t, mine)

func at(i: int, t: float) -> int: return state[clampi(int(t / DT), 0, frames - 1) * n + i]
func heat_at(i: int, t: float) -> float: return heat[clampi(int(t / DT), 0, frames - 1) * n + i]

## 找出值得切分割畫面的時刻
func _plan(home_t: float, mine: int) -> void:
	var win_t := INF; for x: float in rec.times: if x > 0.0: win_t = minf(win_t, x)
	if win_t == INF: return
	var used := {}; var last := -99.0; var o: Array = rec.ranking(home_t)
	var ok := func(i: int, t: float) -> bool: return rec.state_at(i, t) < 1 and rec.state_at(i, minf(t + 2.5, rec.length())) < 2
	# 進入直線：三個主角
	var cast: Array = []
	for i: int in ([mine] if mine >= 0 else []) + o:
		if cast.size() < 3 and not cast.has(i) and ok.call(i, home_t - 2.6): cast.append(i)
	cast.sort_custom(func(a, b): return o.find(a) < o.find(b))
	if cast.size() == 3: moments.append({"t": home_t - 2.6, "dur": 2.3, "type": "corner", "who": cast, "text": "最後直線", "note": ""}); last = home_t
	# 末腳全開：直線上勢頭最猛的馬，最多兩次
	var two := _duel(win_t); var stop: float = minf(win_t - 3.6, two.t - 2.6 if not two.is_empty() else INF); var got := 0
	for f in range(int(home_t / DT), int(stop / DT)):
		var t := f * DT; if t < last + 2.4 or got > 1: continue
		var rank: Array = rec.ranking(t); var best := -1; var top := 0.0
		for i in n:
			if used.has(i) or at(i, t) != HOT or rank.find(i) > maxi(4, n / 2) or not ok.call(i, t): continue
			var x := heat_at(i, t) + (.5 if i == mine else 0.0) - rank.find(i) * .02
			if x > top: top = x; best = i
		if best >= 0:
			used[best] = true; last = t; got += 1
			moments.append({"t": t + .15, "dur": 1.9, "type": "kick", "who": [best], "text": "末腳全開", "note": "第 %d 位猛追" % (rank.find(best) + 1) if rank.find(best) > 0 else "領先再加速"})
	if not two.is_empty() and two.t > last + 2.2: moments.append(two)
	moments.sort_custom(func(a, b): return a.t < b.t)

## 最後 230 到 90 公尺之間，前兩名貼在一起
func _duel(win_t: float) -> Dictionary:
	var D: float = rec.setup.distance
	for f in range(maxi(0, int((win_t - 14.0) / DT)), int((win_t - 4.4) / DT)):
		var t := f * DT; var o: Array = rec.ranking(t); if o.size() < 2: return {}
		var a: float = rec.sample(rec.s, o[0], t); var b: float = rec.sample(rec.s, o[1], t)
		if D - a < 230.0 and a - b < 1.3 and rec.state_at(o[0], t + 2.0) < 1 and rec.state_at(o[1], t + 2.0) < 1:
			return {"t": t, "dur": 2.2, "type": "duel", "who": [o[0], o[1]], "text": "正面對決", "note": ""}
	return {}
