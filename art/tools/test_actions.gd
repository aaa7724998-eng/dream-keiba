extends SceneTree
## 踉蹌、跌倒、起身、落馬的銜接測試：不瞬移、不穿地、起身時蹄不滑。
## godot --headless --path <專案> -s res://art/tools/test_actions.gd
const HV := preload("../horse/horse_visual.gd")
const SOLE := Vector3(0, -.075, .03)
const DT := 1.0 / 60
var bad := 0
func check(ok: bool, t: String) -> void:
	print("  ok  " if ok else " FAIL ", t); bad += int(not ok)
func pose(s: Skeleton3D) -> PackedVector3Array:
	var a := PackedVector3Array(); for b in s.get_bone_count(): a.append(s.transform * s.get_bone_global_pose(b).origin)
	return a
func _init() -> void:
	await process_frame
	var h: Node3D = HV.new(); root.add_child(h); await process_frame
	var G := HV.Gait
	for lead in 2: for st in [6.0, 6.5, 7.1, 8.0]: for p0 in [0.05, 0.5]:
		h.reset(); h.gait = G.GALLOP; h.lead = lead; h.stride_length = st; h.speed = 15.; h.stride_phase = p0; h.position = Vector3.ZERO
		for i in 60: h.refresh(DT)
		h.gait = G.STUMBLE; var slip := 0.; var run := {}; var low := 9.; var z := 0.; var n := 0; var jump := 0.; var prev := pose(h.horse_skel)
		while not h.is_action_done() and n < 400:
			n += 1; h.advance_phase(DT * .25); z += 15. * DT * .25; h.refresh(DT * .25); var q := pose(h.horse_skel)
			for b in q.size(): jump = maxf(jump, q[b].distance_to(prev[b]))
			prev = q; low = minf(low, h.horse_skel.get_bone_global_pose(h.horse_skel.find_bone("Chest")).origin.y)
			for b in ["HoofF.L", "HoofF.R", "HoofH.L", "HoofH.R"]:
				var w: Vector3 = h.horse_skel.get_bone_global_pose(h.horse_skel.find_bone(b)) * SOLE
				if w.y < .006:
					if not run.has(b): run[b] = w.z + z
					slip = maxf(slip, absf(w.z + z - run[b]))
				else: run.erase(b)
		check(slip < .08 and low < 1.12 and jump < .16 and n < 400, "踉蹌 領先 %d 步幅 %.1f 起始相位 %.2f：滑動 %.0f mm，胸口最低 %.2f m，單格位移 %.0f mm" % [lead, st, p0, slip * 1000, low, jump * 1000])
	for kind in 2: for side in [-1, 1]:
		h.reset(); h.position = Vector3.ZERO; h.gait = G.GALLOP; h.jockey = 0; h.speed = 16.; h.stride_phase = .3; h.head_height = -1.
		for i in 60: h.refresh(DT)
		h.fall_kind = kind; h.fall_side = side; var seam := 0.; var jump := 0.; var low := 9.; var prev := pose(h.horse_skel); var jl := 9.; var foot := {}; var drift := 0.
		for q in [[G.FALL, HV.FALL_TIME[kind]], [G.DOWN, 5.], [G.RISE, HV.RISE_TIME], [G.STAND, 1.]]:
			h.gait = q[0]; var tt := 0.
			while tt < q[1]:
				h.speed = maxf(0, h.speed - 14 * DT); h.refresh(DT); var p := pose(h.horse_skel); var m := 0.
				for b in p.size(): m = maxf(m, p[b].distance_to(prev[b])); low = minf(low, p[b].y)
				if tt == 0. and q[0] != G.FALL: seam = maxf(seam, m)
				jump = maxf(jump, m); prev = p
				for b in pose(h.jockey_skel): jl = minf(jl, (h.jockey_skel.get_parent().get_parent() as Node3D).position.y + b.y)
				if q[0] == G.RISE and tt > 1.85 and tt < 2.3:
					for b in ["HoofF.L", "HoofF.R", "HoofH.L", "HoofH.R"]:
						var w: Vector3 = h.horse_skel.get_bone_global_pose(h.horse_skel.find_bone(b)) * SOLE
						if not foot.has(b): foot[b] = w
						drift = maxf(drift, w.distance_to(foot[b]))
				tt += DT
		check(seam < .06 and jump < .40 and low > -.05 and drift < .05, "跌倒 %d 側 %d：接縫 %.0f mm，單格最大位移 %.0f mm，骨骼最低 %.0f mm，起身蹄滑動 %.0f mm" % [kind, side, seam * 1000, jump * 1000, low * 1000, drift * 1000])
		check(h.is_unseated() and jl > -.05 and absf(h.jockey_position().x - 1.15 * -side) < .01, "　騎師同側落馬，最低 %.0f mm，落點 %.1f, %.1f m" % [jl * 1000, h.jockey_position().x, h.jockey_position().z])
	h.reset(); h.jockey = 0; h.refresh(DT); check(not h.is_unseated() and h.jockey_skel.global_position.length() < .01, "reset() 後騎師回到馬背")
	print("失敗：", bad); quit(1 if bad else 0)
