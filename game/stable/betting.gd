class_name Betting
## 四種馬券。組合的機率用 Harville 公式由單勝機率推算，再扣掉抽成。

enum Kind { WIN, PLACE, QUINELLA, TRIO }
const NAMES := ["單勝", "複勝", "馬連", "三連複"]
const NOTES := ["猜中冠軍", "選的馬跑進前三名", "猜中前兩名，不分順序", "猜中前三名，不分順序"]
const PICKS := [1, 1, 2, 3]
const KEEP := [0.80, 0.78, 0.74, 0.72]      ## 返還率；單勝直接用 Odds 的賠率
const WEEK_LIMIT := 100      ## 每週下注上限（萬）

static func _seq(p: PackedFloat32Array, a: int, b: int, c := -1) -> float:
	var x := p[a] * p[b] / maxf(1e-6, 1.0 - p[a])
	return x if c < 0 else x * p[c] / maxf(1e-6, 1.0 - p[a] - p[b])

static func chance(p: PackedFloat32Array, kind: int, picks: Array) -> float:
	match kind:
		Kind.WIN: return p[picks[0]]
		Kind.QUINELLA: return _seq(p, picks[0], picks[1]) + _seq(p, picks[1], picks[0])
		Kind.TRIO:
			var s := 0.0
			for q in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
				s += _seq(p, picks[q[0]], picks[q[1]], picks[q[2]])
			return s
	var i: int = picks[0]
	var s := p[i]
	for a in p.size():
		if a == i:
			continue
		s += _seq(p, a, i)
		for b in p.size():
			if b != i and b != a:
				s += _seq(p, a, b, i)
	return minf(s, 1.0)

static func price(o: Odds, kind: int, picks: Array) -> float:
	if kind == Kind.WIN:      # 與畫面上的賠率一致
		return snappedf(o.odds[picks[0]], 0.1)
	return clampf(snappedf(KEEP[kind] / maxf(1e-5, chance(o.p, kind, picks)), 0.1), 1.1, 9999.0)

static func hit(order: Array, kind: int, picks: Array) -> bool:
	match kind:
		Kind.WIN: return order.size() > 0 and order[0] == picks[0]
		Kind.PLACE: return order.slice(0, 3).has(picks[0])
		Kind.QUINELLA: return order.size() > 1 and picks.all(func(x): return order.slice(0, 2).has(x))
	return order.size() > 2 and picks.all(func(x): return order.slice(0, 3).has(x))
