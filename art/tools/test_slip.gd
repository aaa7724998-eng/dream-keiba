extends SceneTree
## 量測著地蹄在世界座標中的滑動。godot --headless -s res://art/tools/test_slip.gd
const SOLE := {"HoofF.L": Vector3(0, -.075, .03), "HoofF.R": Vector3(0, -.075, .03), "HoofH.L": Vector3(0, -.075, .03), "HoofH.R": Vector3(0, -.075, .03)}
func _init() -> void:
	await process_frame
	var h: Node3D = load("res://art/horse/horse_visual.gd").new(); root.add_child(h); await process_frame
	var bad := 0
	for c in [[4, 0, 6.5, 0.], [4, 1, 6.5, 0.], [4, 0, 6.8, 0.], [4, 0, 7.1, 0.], [4, 1, 7.1, 0.], [4, 0, 7.35, 0.], [4, 1, 7.6, 0.], [4, 0, 7.1, 1.], [4, 0, 6.0, 0.], [4, 0, 8.0, 0.], [1, 0, 1.75, 0.], [2, 0, 2.9, 0.], [3, 0, 4.6, 0.], [3, 1, 4.6, 0.],
		[4, 0, 7.1, 0., 0., 0., 0.], [4, 1, 6.5, 0., 1., 0., 0.], [4, 0, 7.6, 0., 1., 1., 0.], [4, 1, 7.1, 0., 0., 1., 0.], [4, 0, 6.0, 0., .3, 1., 0.], [4, 0, 8.0, 0., .3, 1., 0.], [4, 0, 6.5, 0., .3, .7, 1.], [4, 1, 7.1, 0., 0., 1., 1.], [4, 0, 7.6, 0., 1., .5, 1.]]:
		h.knee_action = c[4] if c.size() > 4 else .5; h.effort = c[5] if c.size() > 4 else 0.; h.fatigue = c[6] if c.size() > 4 else 0.
		h.gait = c[0]; h.lead = c[1]; h.stride_length = c[2]; h.head_height = c[3]
		for i in 30: h.refresh(.1)
		var n := 240; var out := []; var worst := 0.; var low := 0.; var res := {}
		for b in SOLE:
			var i: int = h.horse_skel.find_bone(b); var run := []; var best := 0.; var len := 0
			for f in n + 1:
				h.stride_phase = float(f) / n; h.refresh(0.0)
				var p: Vector3 = h.horse_skel.get_bone_global_pose(i) * SOLE[b]; low = minf(low, p.y)
				if p.y < .012: run.append(p.z + c[2] * f / n)
				else:
					if run.size() > 8: best = maxf(best, run.max() - run.min()); len = maxi(len, run.size())
					run = []
			if run.size() > 8: best = maxf(best, run.max() - run.min())
			res[b] = "%.0f" % (best * 1000); worst = maxf(worst, best)
		if worst > .06: bad += 1
		print("步態 %d 領先 %d 步幅 %.2f 頭 %.0f 抬膝/出力/疲勞 %s：滑動 mm %s，最低點 %.0f mm" % [c[0], c[1], c[2], c[3], c.slice(4), res, low * 1000])
	# 步行的變化：連馬身斜向一起量，前進方向固定為 +Z
	h.knee_action = .5; h.effort = 0.0; h.fatigue = 0.0; h.gait = 1; h.head_height = 0.0; h.stride_length = 7.1
	for c in [[1.0, 0.0], [.5, 0.0], [0.0, 1.0], [0.0, -1.0], [0.0, .5], [.8, -.6]]:
		h.proud = c[0]; h.sidle = c[1]; var worst := 0.0; var low := 0.0; var wide := 0.0
		for i in 30: h.refresh(.1)
		for b in SOLE:
			var i: int = h.horse_skel.find_bone(b); var at := Vector2.INF
			for f in 481:
				h.stride_phase = f / 240.0; h.refresh(0.0); var p: Vector3 = h.horse_skel.transform * (h.horse_skel.get_bone_global_pose(i) * SOLE[b]); low = minf(low, p.y); wide = maxf(wide, absf(p.x)); var q := Vector2(p.x, p.z + 1.75 * f / 240.0)
				if p.y > .008: at = Vector2.INF
				elif at == Vector2.INF: at = q
				else: worst = maxf(worst, q.distance_to(at))
		if worst > .06 or low < -.02: bad += 1
		print("步行 昂首 %.1f 側步 %.1f：滑動 %.0f mm，最低點 %.0f mm" % [c[0], c[1], worst * 1000, low * 1000])
	print("超過 6 cm 的組合：", bad); quit(1 if bad else 0)
