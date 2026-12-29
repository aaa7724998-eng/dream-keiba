extends SceneTree
## 跑姿測試。godot --headless --path . -s tests/test_motion.gd
var bad := 0

func check(ok: bool, what: String) -> void:
	print(("通過  " if ok else "失敗  ") + what)
	if not ok:
		bad += 1

func _init() -> void:
	var src: Node = load("res://game/placeholder/horse.gltf").instantiate()
	var lib := GaitLibrary.new(src.find_children("*", "Skeleton3D", true, false)[0], src.find_children("*", "AnimationPlayer", true, false)[0])
	src.free()
	for stride in [6.5, 7.1, 7.7]:
		var t := lib.gallop(stride, 0.5, 1)
		var slip := 0.0
		var lift := 0.0
		for leg: String in GaitLibrary.CONTACT:
			var u0: float = GaitLibrary.CONTACT[leg]
			# 著地中段：蹄相對地面應靜止
			var a := lib.hoof(t, leg, u0 + GaitLibrary.DUTY * 0.15)
			var b := lib.hoof(t, leg, u0 + GaitLibrary.DUTY * 0.85)
			slip = maxf(slip, absf((b.z - a.z) + stride * GaitLibrary.DUTY * 0.7))
			lift = maxf(lift, maxf(absf(a.y), absf(b.y)))
		check(slip < 0.16, "步幅 %.1f m 著地滑步 %.2f m" % [stride, slip])
		check(lift < 0.09, "步幅 %.1f m 著地時蹄離地 %.2f m" % [stride, lift])
	var l := lib.gallop(7.1, 0.5, 1)
	var r := lib.gallop(7.1, 0.5, -1)
	check(lib.hoof(l, "FL", 0.6).distance_to(lib.hoof(r, "FR", 0.6) * Vector3(-1, 1, 1)) < 0.05, "左右領先腳互為鏡像")
	_race()
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)

func _race() -> void:
	var same := true
	var freq := [9.0, 0.0]
	var bend := 0
	var inside := 0
	var step := 0.0
	var tired := 0.0
	var fresh := 0.0
	for k in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + k
		var x := RaceSim.run(RaceSetup.random(rng))
		var m := HorseMotion.new(x)
		var c := x.setup.course
		var a := HorseMotion.Sample.new()
		var b := HorseMotion.Sample.new()
		for i in x.n:
			if x.times[i] < 0.0:
				continue
			for q in range(20, int(x.times[i]), 3):
				m.sample(i, q, a)
				if a.speed > 15.0:
					var f := a.speed / a.stride_length
					freq = [minf(freq[0], f), maxf(freq[1], f)]
				if c.radius_at(x.setup.distance - x.sample(x.s, i, q)) > 0.0 and c.radius_at(x.setup.distance - x.sample(x.s, i, q) + 60.0) > 0.0:
					bend += 1
					inside += 1 if a.lead * c.dir > 0.0 else 0
				m.sample(i, q + 0.05, b)
				var want := a.speed * 0.05 / a.stride_length
				step = maxf(step, absf(fposmod(b.stride_phase - a.stride_phase, 1.0) - want))
			fresh += m.sample(i, 25.0).stride_length
			tired += m.sample(i, x.times[i] - 1.0).stride_length * m.sample(i, 25.0).speed / m.sample(i, x.times[i] - 1.0).speed
		var p := m.sample(0, 33.33)
		m.sample(1, 60.0)
		var z := HorseMotion.new(x).sample(0, 33.33)
		same = same and p.stride_phase == z.stride_phase and p.head_height == z.head_height and p.lead == z.lead
	check(same, "同一時間取樣結果一致，可重播")
	check(freq[0] > 1.9 and freq[1] < 3.1, "奔跑步頻落在合理範圍 %.2f 到 %.2f 次/秒" % freq)
	check(inside > bend * 0.97, "彎道使用內側領先腳（%d / %d）" % [inside, bend])
	check(step < 0.02, "步伐相位與速度一致")
	check(tired < fresh * 0.99, "疲勞後步幅縮短")
