class_name Odds
extends RefCounted
## 賽前人氣與單勝賠率。看得到大致能力與大部分的特性效果，看不到當日狀態，所以人氣馬不一定會贏。

const SHARP := 1.3    ## 實力換成勝率的係數。2560 場的最佳值是 1.4，太低會讓熱門馬穩賺
const SEEN := 0.9     ## 市場看得出的特性效果（最佳值 1.1）；留一點給懂得看特性的玩家
const GRADES := ["未勝利賽", "條件賽", "重賞", "G1"]

var odds := PackedFloat32Array()   ## 單勝賠率
var rank := PackedInt32Array()     ## 每匹馬的人氣，1 為最高
var p := PackedFloat32Array()      ## 市場認為的獲勝機率
var by_rank: Array[int] = []       ## 依人氣排列的馬

static func grade(r: RaceSetup) -> int:
	return 0 if r.crowd < 0.2 else (1 if r.crowd < 0.5 else (2 if r.crowd < 0.8 else 3))

## 依距離估計的實力。係數由大量模擬比賽的名次迴歸而來，race_sim 的公式改動後要重算
const SHORT := {"speed": 0.050, "accel": 0.042, "stamina": 0.006, "power": 0.010, "agility": 0.008, "spirit": 0.012, "obedience": 0.017, "gate": 0.005}
const LONG := {"speed": 0.022, "accel": 0.008, "stamina": 0.062, "power": 0.022, "agility": 0.016, "spirit": 0.012, "obedience": 0.013, "gate": 0.002}
const STYLE := [[1.0, 0.7, 0.6, 0.0], [-0.7, -0.2, -0.15, 0.0]]
static func rating(e: RaceEntry, dist: float) -> float:
	var far := clampf((dist - 1000.0) / 1600.0, 0.0, 1.2)
	var x := lerpf(STYLE[0][e.style], STYLE[1][e.style], far)
	for k in SHORT:
		x += (e.get(k) - 50.0) * lerpf(SHORT[k], LONG[k], far)
	return x

func _init(r: RaceSetup) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([r.race_seed, "odds"])
	var n := r.entries.size()
	var w := PackedFloat32Array()
	var sum := 0.0
	for e in r.entries:
		var x := exp(rating(e, r.distance) * SHARP + FormGuide.total(r, e) * SEEN + rng.randfn(0.0, 0.22))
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
