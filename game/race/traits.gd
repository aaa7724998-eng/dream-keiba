class_name Traits
## 特性的識別碼與文字。行為規則在 RaceSim，外觀由美術端決定。

const INFO := {
	"rocket": ["火箭起步", "出閘快，但體力較早開始消耗"],
	"burst": ["末腳爆發", "直線有一次短暫的高加速，被擋住就浪費"],
	"grinder": ["長腳持久", "能提早加速並維持，瞬間加速較弱"],
	"fighter": ["不服輸", "並排時更拚，會主動靠近對手"],
	"timid": ["膽小", "避開馬群，被包夾就退縮"],
	"threader": ["鑽縫高手", "敢走窄縫，碰撞風險高"],
	"puller": ["暴衝", "前段不聽指揮，浪費體力"],
	"loafer": ["獨走懶散", "領先太多會放鬆"],
	"mudder": ["雨中蛟龍", "濕滑場地損失小"],
	"dirt_tank": ["泥地坦克", "泥地強，草地較慢"],
	"corner": ["彎道高手", "過彎幾乎不減速"],
	"star": ["大舞台巨星", "觀眾越多越賣力，小賽事提不起勁"],
	"nervous": ["怕吵", "觀眾多時賽前就消耗體力"],
	"slow_start": ["慢半拍", "偶爾出閘慢"],
	"runaway": ["大逃", "跑法為逃時，會遠遠甩開馬群；撐不住就在直線腿軟"],
}

## 很少見的特性，不會隨機抽到
const RARE := ["runaway"]

static func common() -> Array:
	return INFO.keys().filter(func(k): return not RARE.has(k))

## 性格相反、不會同時出現的組合
const CLASH := [["rocket", "slow_start"], ["burst", "grinder"], ["fighter", "timid"], ["threader", "timid"],
	["star", "nervous"], ["puller", "loafer"], ["mudder", "dirt_tank"], ["runaway", "loafer"], ["runaway", "slow_start"]]

static func clashes(have: Array, id: String) -> bool:
	for p in CLASH:
		if p.has(id) and (have.has(p[0]) or have.has(p[1])):
			return true
	return have.has(id)

static func pair(a: String, b: String) -> bool:
	return CLASH.any(func(p): return p.has(a) and p.has(b))

static func label(id: String) -> String:
	return INFO[id][0]
