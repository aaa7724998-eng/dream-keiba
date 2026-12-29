extends SceneTree
## 導播、播報、觀眾的檢查。godot --headless --path . -s res://tests/test_broadcast.gd [-- 起始種子 場數]
## 事故很少見，所以另外指定幾個必有事故的種子。
const ACCIDENTS := [4339, 4336, 4830, 5134, 4226, 4807]
var bad := 0

func check(ok: bool, what: String) -> void:
	print("通過  " if ok else "失敗  ", what)
	bad += int(not ok)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var from := int(a[0]) if a.size() > 0 else 0
	var many := int(a[1]) if a.size() > 1 else 24
	var seeds := range(from, from + many)
	if from == 0:
		seeds.append_array(ACCIDENTS)
	var big := 0
	var seen := 0
	var gap := 0
	var short := 0
	var shots := 0
	var fin := 0
	var again := 0
	var overlap := 0
	var spoil := 0
	var fast := [0, 0, 0]
	var silence := 0.0
	var share := 0.0
	var stable := true
	var kinds := {}
	var fav_win := 0
	var fav3 := 0
	var hot := 0
	var said := {}
	var miss := {}
	var levels := [0, 0, 0, 0]
	var talk_time := 0.0
	for k in seeds:
		var rng := RandomNumberGenerator.new()
		rng.seed = k
		var r := RaceSetup.random(rng)
		HorseNames.assign(r, rng)
		var rec := RaceSim.run(r)
		var odds := Odds.new(r)
		var d := Director.new(rec, odds, k % rec.n)
		var c := Commentary.new(rec, odds, d)
		var crowd := Crowd.new(rec, odds, d.time_at(r.course.home), k % rec.n)
		for e in rec.events:
			if e.type in ["fall", "pileup", "unseated", "interference"] and e.t > 3.0 and e.t < d.live_end - 1.0:
				big += 1
				if d.covers(e):
					seen += 1
				else:
					print("  漏拍 %d %s %.1f 秒" % [k, e.type, e.t])
		var near := 0.0
		for q in d.program.size():
			var p: Dictionary = d.program[q]
			kinds[p.kind] = kinds.get(p.kind, 0) + 1
			if not p.replay and q + 1 < d.program.size() and not d.program[q + 1].replay and absf(p.t1 - d.program[q + 1].t0) > 0.001:
				gap += 1
			if p.t1 <= p.t0:
				gap += 1
			if not p.replay and p.t0 > 0.0:
				shots += 1
				short += int(p.t1 - p.t0 < 0.95)
				if p.focus == d.mine and p.kind != "post":      # 只算比賽實況，頒獎不算
					near += p.t1 - p.t0
		share = maxf(share, near / d.live_end)
		var w := rec.times[rec.finish_order[0]]
		fin += int(d.program.any(func(p): return not p.replay and p.kind == "finish" and p.t0 <= w - 1.0 and p.t1 >= w + 1.0) and d.program.any(func(p): return p.replay and p.tag == "finish" and p.t0 < w and p.t1 > w))
		var used := {}
		for q in c.lines.size():
			var x: Dictionary = c.lines[q]
			if used.has(x.text) and x.t - used[x.text] < Commentary.REPEAT:
				again += 1
			used[x.text] = x.t
			talk_time += x.dur / rec.times[rec.finish_order[0]] if x.t < w else 0.0
			levels[TalkBook.level(x.heat)] += 1
			for s in x.clips:
				said[s] = true
				if not Voice.index().has(s):
					miss[s] = true
			if q > 0:
				var prev: Dictionary = c.lines[q - 1]
				overlap += int(prev.t + prev.dur > x.t + 0.01)
				if x.t > 5.0 and x.t < w:
					var quiet: float = x.t - prev.t - prev.dur
					if quiet > 8.0:
						print("  沉默 %d %.1f 到 %.1f 秒，直線 %.1f" % [k, prev.t + prev.dur, x.t, d.time_at(r.course.home)])
					silence = maxf(silence, quiet)
			if x.t < w and ("獲勝" in x.text or "贏了" in x.text):
				spoil += 1
		fast[c.pace(d.time_at(r.distance * 0.58)) + 1] += 1
		var again_c := Commentary.new(rec, odds, d)
		stable = stable and again_c.lines == c.lines
		hot += int(crowd.excitement(w - 0.5) > crowd.excitement(20.0) * 2.0)
		fav_win += int(odds.rank[rec.finish_order[0]] == 1)
		fav3 += int(odds.rank[rec.finish_order[0]] <= 3)
	var n := seeds.size()
	check(seen == big, "重大事故都有鏡頭 %d / %d" % [seen, big])
	check(gap == 0, "鏡頭銜接沒有空檔")
	check(short <= shots / 50, "過短的鏡頭 %d / %d" % [short, shots])
	check(fin == n, "衝線有實況與重播 %d / %d" % [fin, n])
	check(share < 0.45, "自己的馬最多佔 %.0f%% 的鏡頭" % (share * 100))
	check(again == 0 and overlap == 0, "播報不重複、不重疊")
	check(spoil == 0, "播報不劇透")
	check(silence < 9.0, "比賽中最長沉默 %.1f 秒" % silence)
	check(miss.is_empty(), "每句都有日語錄音，用到 %d 種片段%s" % [said.size(), "" if miss.is_empty() else "，缺 %s" % [miss.keys().slice(0, 8)]])
	check(levels.min() > 0, "四級語氣都有用到 %s，比賽中有 %.0f%% 時間在說話" % [levels, 100.0 * talk_time / n])
	check(stable, "相同比賽得到相同播報")
	check(hot == n, "最後直線觀眾情緒升高 %d / %d" % [hot, n])
	print("配速 慢/中/快 ", fast, "　人氣第一獲勝 %d、前三人氣獲勝 %d / %d　鏡頭 %s" % [fav_win, fav3, n, kinds])
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)
