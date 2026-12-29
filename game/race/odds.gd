class_name Odds
extends RefCounted
## 賽前人氣與單勝賠率。只看得到大致能力，看不到當日狀態，所以人氣馬不一定會贏。

const GRADES := ["未勝利賽", "條件賽", "重賞", "G1"]

var odds := PackedFloat32Array()   ## 單勝賠率
var rank := PackedInt32Array()     ## 每匹馬的人氣，1 為最高
var p := PackedFloat32Array()      ## 市場認為的獲勝機率
var by_rank: Array[int] = []       ## 依人氣排列的馬

static func grade(r: RaceSetup) -> int:
	return 0 if r.crowd < 0.2 else (1 if r.crowd < 0.5 else (2 if r.crowd < 0.8 else 3))

func _init(r: RaceSetup) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([r.race_seed, "odds"])
	var n := r.entries.size()
	var w := PackedFloat32Array()
	var sum := 0.0
	for e in r.entries:
		var x := exp((e.overall() + rng.randfn(0.0, 2.0) - 50.0) * 0.17)
		w.append(x)
		sum += x
	odds.resize(n)
	rank.resize(n)
	for i in n:
		odds[i] = clampf(snappedf(0.8 * sum / w[i], 0.1), 1.1, 300.0)
		by_rank.append(i)
		p.append(w[i] / sum)
	by_rank.sort_custom(func(a, b): return w[a] > w[b])
	for k in n:
		rank[by_rank[k]] = k + 1
