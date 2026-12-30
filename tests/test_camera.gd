extends SceneTree
## 鏡頭穩定度：幀數忽快忽慢時，畫面中心的馬與鏡頭方向不能抖動。
## 執行：godot --headless --path . -s tests/test_camera.gd
## 抖動＝連續三格「馬在鏡頭裡的位置」的加速度，換算成畫面高度 1280 的像素
## 進彎瞬間鏡頭會跟著轉向，所以容許單次較大的變化，但平均值必須很小。pass 是馬從定點鏡頭前掠過，本來就轉得快

const KINDS := ["side", "front", "rear", "aerial", "low", "duel", "chase", "face", "pass", "sweep", "rider", "close", "incident", "tv", "finish"]
var bad := 0

func _init() -> void:
	await process_frame
	for sd in [7596, 21, 33]:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var rec := RaceSim.run(RaceSetup.random(rng))
		var course := CourseVisual.new()
		root.add_child(course)
		course.build(rec.setup.course, rec.setup.distance, rec.n)
		var rigs: Array[RaceHorse] = []
		for i in rec.n:
			var h := RaceHorse.new()
			root.add_child(h)
			h.setup(rec.setup.entries[i], i + 1, rec.n)
			rigs.append(h)
		var cam := Camera3D.new()
		root.add_child(cam)
		var eye := RaceCamera.new(rec, course, rigs)
		for kind in KINDS:
			var worst := 0.0
			var total := 0.0
			var count := 0
			var tilt := 0.0      ## 地平線傾斜（度）
			var zoom := 0.0      ## 視角每秒變化的比例
			for from in [12.0, 30.0, rec.times[rec.finish_order[0]] - 14.0, rec.times[rec.finish_order[0]] - 7.0]:
				var g := RandomNumberGenerator.new()
				g.seed = 5
				var t: float = from
				var old := []
				var cut := true
				var fov := 0.0
				while t < from + 6.0:
					var dt := g.randf_range(0.014, 0.036)
					t += dt
					for i in rec.n:
						var la := rec.sample(rec.lat, i, t)
						rigs[i].transform = course.place(rec.setup.distance - rec.sample(rec.s, i, t) + RaceHorse.NOSE, la)
					eye.apply(cam, kind, -1, t, dt, cut, (t - from) / 6.0)
					cut = false
					tilt = maxf(tilt, rad_to_deg(absf(asin(clampf(cam.global_basis.x.y, -1.0, 1.0)))))
					if fov > 0.0:
						zoom = maxf(zoom, absf(cam.fov / fov - 1.0) / dt)
					fov = cam.fov
					# 用固定的遠方方向量鏡頭轉動，用領先馬群的平均位置量平移
					var px := 640.0 / tan(deg_to_rad(cam.fov * 0.5))
					var dir := cam.global_basis.z
					var where := cam.global_position
					old.append([dir, where, dt, px])
					if old.size() > 3:
						old.pop_front()
					if old.size() == 3:
						var a: Vector3 = (old[2][0] - old[1][0]) / old[2][2] - (old[1][0] - old[0][0]) / old[1][2]
						var b: Vector3 = (old[2][1] - old[1][1]) / old[2][2] - (old[1][1] - old[0][1]) / old[1][2]
						var x: float = (a.length() * px + b.length() * px / 12.0) * 0.025
						worst = maxf(worst, x)
						if x > 9.0 and OS.has_environment("SPIKE"):
							print("尖峰 %s t %.2f 離終點 %.0f 轉 %.1f 移 %.1f 領先 %d" % [kind, t, rec.setup.distance - rec.sample(rec.s, rec.ranking(t)[0], t), a.length() * px * 0.025, b.length() * px / 12.0 * 0.025, rec.ranking(t)[0]])
						total += x
						count += 1
			var mean := total / maxf(count, 1.0)
			var ok: bool = count > 100 and total > 0.0 and mean < (2.0 if kind == "pass" else 0.6) and worst < 25.0 and tilt < 0.1 and (zoom < 0.01 or kind in ["pass", "tv", "finish"] and zoom < 1.5)
			if not ok:
				bad += 1
			print("%s  %d %s　平均 %.2f　最大 %.1f 像素　傾斜 %.1f 度　視角變化 %.2f" % ["通過" if ok else "失敗", sd, kind, mean, worst, tilt, zoom])
		for h in rigs:
			h.free()
		course.free()
		cam.free()
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)
