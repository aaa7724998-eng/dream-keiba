extends SceneTree
## 把整場轉播從頭播到尾，檢查不會卡住，換馬、換鏡頭、跳過、重看都正常。
## godot --headless --path . -s res://tests/test_show.gd
var bad := 0
var v

func check(ok: bool, what: String) -> void:
	print("通過  " if ok else "失敗  ", what)
	bad += int(not ok)

func _init() -> void:
	v = load("res://game/view3d/race_3d.tscn").instantiate()
	root.add_child(v)
	await process_frame
	v.set_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4195
	var r := RaceSetup.random(rng)
	HorseNames.assign(r, rng)
	var t0 := Time.get_ticks_msec()
	v.show_race(r)
	print("準備一場比賽 %d ms" % (Time.get_ticks_msec() - t0))
	var n: int = v.director.program.size()
	var x := _play(0)
	check(x.done and x.segs.size() == n, "導播模式播完 %d / %d 段" % [x.segs.size(), n])
	check(x.replays >= 2, "有播出重播 %d 段" % x.replays)
	check(x.said.size() > v.talk.lines.size() * 0.95, "字幕出現 %d / %d 句" % [x.said.size(), v.talk.lines.size()])
	check(x.back == 0, "實況時間不倒退")
	v.restart()
	check(v.t == -Director.INTRO and v.seg == 0, "重看回到開頭")
	v._skip()
	check(v.t == -2.5 and v.director.program[v.seg].kind == "gate", "跳過進場直接到開閘")
	x = _play(1)
	check(x.done, "中途一直換馬、換鏡頭仍能播完")
	check(v.rigs.all(func(h): return h.visual != null), "馬匹完整")
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)

func _play(fiddle: int) -> Dictionary:
	var o := {"done": false, "segs": {}, "replays": 0, "said": {}, "back": 0}
	var last: float = v.t
	for k in 9000:
		if fiddle and k % 170 == 60:
			v.pick((k / 170) % v.rec.n if k % 340 != 60 else -1)
		if fiddle and k % 230 == 100:
			v._next_cam()
		var live: bool = not v.director.program[v.seg].replay
		o.segs[v.seg] = true
		v._process(0.04)
		if v._line >= 0:
			o.said[v._line] = true
		if live and not v.director.program[v.seg].replay and v.t < last - 0.001:
			o.back += 1
		last = v.t
		if v.seg == v.director.program.size() - 1 and v.t >= v.director.program[-1].t1 - 0.001:
			o.done = true
			break
	for s in o.segs:
		if s < v.director.program.size() and v.director.program[s].replay:
			o.replays += 1
	return o
