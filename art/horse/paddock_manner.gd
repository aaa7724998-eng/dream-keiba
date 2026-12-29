class_name PaddockManner
extends RefCounted
## 圍場裡看得出來的個性與狀態。完全由 clock（秒）決定，可任意跳轉。
## 大舞台巨星：人越多越昂首；怕吵：人多就流汗、甩頭、側步；當日狀態好：昂首、耳朵朝前；狀態差：垂頭、耳朵無力、很少張望。

## e 為 RaceEntry，crowd 為觀眾密度 0 到 1，i 只用來讓每匹馬不同步。roam = false 時不側步（例如要準確走進閘位）
static func apply(v: HorseVisual, e: Object, crowd: float, clock: float, i: int, roam := true) -> void:
	var fear := nerves(e, crowd); var up := pride(e, crowd); var dull := maxf(-float(e.condition), 0.0); var a := clock * .9 + i * 2.4
	v.proud = up; v.sweat = fear * .85
	v.look = sin(a * .43) * sin(a * .17 + 1.0) * lerpf(.55, .15, dull) + fear * .45 * sin(a * 1.1)
	v.head_height = .16 * sin(a * .61) * (1.0 - up) - 1.05 * dull + .45 * fear
	v.ears = clampf(.45 * sin(a * .37 + i) * (1.0 - dull) + .55 * up - .45 * dull + fear * .8 * sin(a * 1.9), -1.0, 1.0)
	# 側步：每 7 秒一個時段，越緊張越常出現
	var s := clock + i * 3.7; var k := floori(s / 7.0); var x := s - k * 7.0; var on := _r(i, k, 1) < fear * 1.1 and x < 5.2 and roam
	v.sidle = (1.0 if _r(i, k, 2) < .5 else -1.0) * smoothstep(0.0, 1.5, x) * smoothstep(5.2, 3.7, x) * lerpf(.5, 1.0, fear) if on else 0.0
	# 甩頭與噴氣：緊張時約每 5 秒一次，平常偶爾噴氣
	var gap := lerpf(13.0, 5.0, fear); s = clock + i * 2.9 + 1.0; k = floori(s / gap); x = s - k * gap; var q := _r(i, k, 3); var F := HorseVisual.Fidget
	v.fidget = F.NONE
	if q < fear * .65: v.fidget = F.TOSS
	elif q < fear * .65 + .35 * (1.0 - dull * .7): v.fidget = F.SNORT
	v.fidget_time = x
	if x > HorseVisual.FIDGET_TIME[v.fidget]: v.fidget = F.NONE
## 與 race_sim.gd 的「怕吵」相同的人潮門檻：觀眾 40% 以下不受影響
static func nerves(e: Object, crowd: float) -> float: return smoothstep(.4, 1.0, crowd) if e.has("nervous") else 0.0
static func pride(e: Object, crowd: float) -> float: return clampf((smoothstep(.35, .9, crowd) if e.has("star") else 0.0) + maxf(e.condition, 0.0) * .6, 0.0, 1.0) * (1.0 - nerves(e, crowd))
static func _r(i: int, k: int, n: int) -> float: return fposmod(sin(i * 12.9898 + k * 78.233 + n * 37.719) * 43758.5453, 1.0)
