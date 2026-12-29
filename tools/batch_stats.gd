extends SceneTree
## 大量模擬統計。
## godot --headless --path . -s tools/batch_stats.gd -- [場數] [起始種子] [輸出 json]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var count := int(a[0]) if a.size() > 0 else 200
	var base := int(a[1]) if a.size() > 1 else 1
	var ev := {}
	var sty := {}
	var tra := {}
	var crs := {}
	var races := {}    # 至少發生一次的場數
	var rk := [0, 0, 0, 0, 0]
	var starters := 0
	var t0 := Time.get_ticks_msec()
	var spread := 0.0
	var close := 0.0
	var leads := 0
	for k in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = base * 1000003 + k
		var r := RaceSetup.random(rng)
		var x := RaceSim.run(r)
		var seen := {}
		for e in x.events:
			ev[e.type] = ev.get(e.type, 0) + 1
			seen[e.type] = true
			if e.type == "lead": leads += 1
		for q in seen: races[q] = races.get(q, 0) + 1
		var by := range(x.n)
		by.sort_custom(func(p, q): return r.entries[p].overall() > r.entries[q].overall())
		var win: int = x.order[0]
		var pos := by.find(win)
		rk[mini(pos, 4)] += 1
		starters += x.n
		for i in x.n:
			var e := r.entries[i]
			var place := x.order.find(i)
			_add(sty, e.style, place, x.n)
			for q in e.traits: _add(tra, q, place, x.n)
			_add(crs, "%s/%s" % [r.course.name, RaceEntry.STYLE_NAMES[e.style]], place, x.n)
		spread += x.times[x.finish_order[-1]] - x.times[x.finish_order[0]]
		close += x.times[x.finish_order[1]] - x.times[x.finish_order[0]]
		var key := "%s%d" % [r.course.name, r.distance]
		if r.wetness == 0.0:
			var z: Array = crs.get("T " + key, [0, 0.0, 0.0])
			crs["T " + key] = [z[0] + 1, z[1] + x.times[win], 0.0]
	var out := {"count": count, "starters": starters, "events": ev, "races": races, "style": sty, "trait": tra, "course": crs,
		"rank": rk, "spread": spread, "close": close, "leads": leads, "ms": Time.get_ticks_msec() - t0}
	if a.size() > 2:
		var f := FileAccess.open(a[2], FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
		f.close()
	else:
		print(JSON.stringify(out, "  "))
	quit()

## [出賽, 勝, 期望勝]；期望勝以 1/頭數 累加，勝率指數 = 勝 / 期望勝
func _add(d: Dictionary, k: Variant, place: int, n: int) -> void:
	var z: Array = d.get(k, [0, 0.0, 0.0])
	z[0] += 1
	z[1] += 1.0 if place == 0 else 0.0
	z[2] += 1.0 / n
	d[k] = z
