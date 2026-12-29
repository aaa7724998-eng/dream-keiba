extends SceneTree
## 跳躍：越過一匹躺著的馬、落地不滑；出閘：不同加速度都不滑、能接上奔跑。
const HV := preload("../horse/horse_visual.gd")
const SOLE := Vector3(0, -.075, .03)
const FEET := ["HoofF.L", "HoofF.R", "HoofH.L", "HoofH.R"]
var bad := 0
func check(ok: bool, t: String) -> void:
	print("  ok  " if ok else " FAIL ", t); bad += int(not ok)
func pose(s: Skeleton3D) -> PackedVector3Array:
	var a := PackedVector3Array(); for b in s.get_bone_count(): a.append(s.get_bone_global_pose(b).origin)
	return a
func track(h: Node3D, z: float, run: Dictionary, slip: float) -> float:
	for b in FEET:
		var w: Vector3 = h.horse_skel.get_bone_global_pose(h.horse_skel.find_bone(b)) * SOLE
		if w.y < .006:
			if not run.has(b): run[b] = w.z + z
			slip = maxf(slip, absf(w.z + z - run[b]))
		else: run.erase(b)
	return slip
func _init() -> void:
	await process_frame
	var h: Node3D = HV.new(); root.add_child(h); await process_frame
	var G := HV.Gait; var dt := 1. / 240
	for lead in 2: for own in [6.3, 7.1, 7.7]: for d0 in [30., 33., 36.]:
		h.reset(); h.gait = G.GALLOP; h.lead = lead; h.speed = 15.; h.stride_phase = .3; h.stride_length = own
		for i in 40: h.refresh(.05)
		var z: float = -d0; var run := {}; var slip := 0.; var jump := 0.; var prev := pose(h.horse_skel); var clear := 9.; var n := 0; var apex := 9.
		while not (h.gait == G.JUMP and h.is_action_done()) and n < 2000:
			n += 1
			if h.gait == G.GALLOP:
				var q: Dictionary = HV.jump_approach(-z, h.stride_phase, own); h.stride_length = q.stride_length
				if q.jump: h.gait = G.JUMP
			h.advance_phase(dt); z += h.speed * dt; h.refresh(dt); slip = track(h, z, run, slip); var p := pose(h.horse_skel)
			for b in p.size():
				jump = maxf(jump, p[b].distance_to(prev[b]))
			for b in FEET:
				var w: Vector3 = h.horse_skel.get_bone_global_pose(h.horse_skel.find_bone(b)) * SOLE; if absf(w.z + z) < .9: clear = minf(clear, w.y)
			if absf(h._lock - HV.JUMP_APEX) < .01: apex = absf(z)
			prev = p
		check(slip < .08 and jump < .16 and clear > .50 and apex < .6, "跳躍 領先 %d 步幅 %.1f 起點 %.0f m：障礙 ±0.9 m 內蹄底最低 %.2f m，頂點偏差 %.2f m，滑動 %.0f mm，單格位移 %.0f mm" % [lead, own, d0, clear, apex, slip * 1000, jump * 1000])
	for lead in 2: for a in [2.5, 4.2, 7.]: for own in [6.3, 7.7]:
		h.reset(); h.gait = G.STAND; h.lead = lead; h.speed = 0.; h.stride_length = own; h.stride_phase = .4
		for i in 40: h.refresh(.05)
		var z := 0.; var run := {}; var slip := 0.; var jump := 0.; var seam := 0.; var prev := pose(h.horse_skel); var n := 0; h.gait = G.START
		while z < 45. and n < 4000:
			n += 1; h.speed = minf(h.speed + a * dt, 16.5); h.stride_length = HV.start_stride(z, own); var was: bool = h.gait == G.START
			if h.gait == G.START and h.is_action_done(): h.gait = G.GALLOP
			h.advance_phase(dt); z += h.speed * dt; h.refresh(dt); slip = track(h, z, run, slip); var p := pose(h.horse_skel); var m := 0.
			for b in p.size(): m = maxf(m, p[b].distance_to(prev[b]))
			jump = maxf(jump, m); prev = p
			if absf(z - HV.START_LENGTH) < 1.: seam = maxf(seam, m)
		check(slip < .08 and jump < .16 and seam < .13, "出閘 領先 %d 加速 %.1f 步幅 %.1f：滑動 %.0f mm，單格位移 %.0f mm，接縫 %.0f mm" % [lead, a, own, slip * 1000, jump * 1000, seam * 1000])
	print("失敗：", bad); quit(1 if bad else 0)
