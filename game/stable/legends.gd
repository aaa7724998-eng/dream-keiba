class_name Legends
## 傳說名馬：日本賽馬史上的名馬，偶爾出現在牠們成名的比賽。
## 會不會出現由比賽決定，重開也一樣。同場之後能力會成長，有機會學到牠的特性。

const CHANCE := 0.12          ## 每場對應的比賽出現的機率
const MAX_TRAITS := 5
const BAD := ["timid", "nervous", "slow_start", "puller", "loafer"]      ## 可以被名馬帶著克服的缺點

## [名字, 中文俗稱, 牝馬, 毛色, 跑法, 步幅, 頭, 抬膝, 實力, 擅長的能力, 特性（第一個是會教的）, 成名的比賽, 介紹]
const LIST := [
	["ディープインパクト", "大震撼", false, "bay", 3, 0.8, -0.5, 0.2, 84, ["speed", "accel", "stamina"], ["burst", "corner"], ["日本ダービー", "菊花賞", "天皇賞・春", "有馬記念"], "2005 年的無敗三冠馬。總是落在最後面，直線像飛一樣追過所有對手。"],
	["シンボリルドルフ", "魯道夫象徵", false, "bay", 1, 0.3, 0.2, 0.4, 84, ["stamina", "obedience", "spirit"], ["star", "corner"], ["皐月賞", "菊花賞", "ジャパンカップ", "有馬記念"], "1984 年史上第一匹無敗三冠馬，拿下七座 G1，被稱為「皇帝」。"],
	["オルフェーヴル", "黃金巨匠", false, "chestnut", 2, 0.4, 0.3, 0.7, 83, ["accel", "spirit", "power"], ["fighter", "burst"], ["菊花賞", "宝塚記念", "有馬記念"], "2011 年三冠馬。脾氣火爆，認真起來沒有馬擋得住。"],
	["ナリタブライアン", "成田白仁", false, "dark_bay", 1, 0.6, -0.8, 0.3, 83, ["speed", "stamina", "accel"], ["grinder", "corner"], ["皐月賞", "日本ダービー", "菊花賞", "阪神大賞典"], "1994 年三冠馬，臉上的白色鼻羈是牠的招牌，菊花賞贏了七個馬身。"],
	["コントレイル", "飛機雲", false, "black", 2, 0.4, 0.0, 0.4, 81, ["accel", "agility", "speed"], ["burst", "threader"], ["皐月賞", "日本ダービー", "菊花賞", "ジャパンカップ"], "2020 年無敗三冠馬，父親ディープインパクト也是無敗三冠。"],
	["ミスターシービー", "千明代表", false, "dark_bay", 3, 0.5, 0.2, 0.5, 80, ["accel", "stamina", "spirit"], ["burst", "mudder"], ["皐月賞", "菊花賞", "天皇賞・秋"], "1983 年三冠馬。菊花賞從最後面在上坡就發動，打破了當時的常識。"],
	["シンザン", "", false, "bay", 1, 0.0, 0.1, 0.4, 81, ["power", "stamina", "obedience"], ["star", "grinder"], ["菊花賞", "有馬記念"], "1964 年三冠馬，生涯 19 戰全部跑進前兩名。"],
	["アーモンドアイ", "杏目", true, "bay", 2, 0.6, 0.0, 0.4, 84, ["speed", "accel", "agility"], ["burst", "corner"], ["桜花賞", "秋華賞", "ジャパンカップ", "天皇賞・秋"], "2018 年牝馬三冠，生涯 G1 九勝。2018 年ジャパンカップ跑出 2 分 20 秒 6。"],
	["ジェンティルドンナ", "貴婦人", true, "bay", 1, 0.2, 0.0, 0.5, 82, ["power", "spirit", "stamina"], ["fighter", "threader"], ["オークス", "秋華賞", "ジャパンカップ", "有馬記念"], "2012 年牝馬三冠，ジャパンカップ史上第一匹連霸的馬。"],
	["ウオッカ", "伏特加", true, "bay", 2, 0.7, 0.2, 0.5, 82, ["speed", "accel", "spirit"], ["burst", "star"], ["日本ダービー", "安田記念", "ヴィクトリアマイル", "天皇賞・秋"], "2007 年以牝馬身分拿下日本ダービー，是相隔 64 年的壯舉。"],
	["ダイワスカーレット", "大和赤驥", true, "chestnut", 0, 0.3, 0.1, 0.5, 81, ["speed", "gate", "stamina"], ["grinder", "rocket"], ["桜花賞", "秋華賞", "エリザベス女王杯", "有馬記念"], "生涯 12 戰全部跑進前兩名，2008 年有馬記念領先到底。"],
	["イクイノックス", "春秋分", false, "black", 1, 0.8, 0.0, 0.3, 85, ["speed", "stamina", "accel"], ["grinder", "corner"], ["天皇賞・秋", "ジャパンカップ", "有馬記念", "宝塚記念"], "2023 年天皇賞・秋跑出 1 分 55 秒 2，當年被評為世界第一。"],
	["キタサンブラック", "北部玄駒", false, "bay", 0, 0.5, 0.2, 0.5, 82, ["stamina", "power", "gate"], ["grinder", "mudder"], ["菊花賞", "天皇賞・春", "天皇賞・秋", "ジャパンカップ", "有馬記念"], "2016、2017 年的年度代表馬，體格壯碩，在前面跑就很難被追過。"],
	["テイエムオペラオー", "好歌劇", false, "chestnut", 1, 0.1, 0.1, 0.4, 83, ["spirit", "stamina", "agility"], ["threader", "fighter"], ["天皇賞・春", "宝塚記念", "ジャパンカップ", "有馬記念"], "2000 年整年八戰全勝。有馬記念被團團包圍，仍從縫隙衝出來獲勝。"],
	["スペシャルウィーク", "特別週", false, "dark_bay", 2, 0.4, 0.0, 0.4, 81, ["accel", "stamina", "speed"], ["burst", "fighter"], ["日本ダービー", "天皇賞・春", "天皇賞・秋", "ジャパンカップ"], "1998 年日本ダービー贏了五個馬身，隔年春秋連霸天皇賞。"],
	["グラスワンダー", "草上飛", false, "chestnut", 2, 0.0, -0.2, 0.3, 82, ["power", "accel", "spirit"], ["burst", "fighter"], ["朝日杯FS", "宝塚記念", "有馬記念"], "1998、1999 年連霸有馬記念，第二次只以幾公分差距獲勝。"],
	["エルコンドルパサー", "神鷹", false, "dark_bay", 1, 0.4, 0.1, 0.4, 82, ["speed", "power", "obedience"], ["grinder", "dirt_tank"], ["NHKマイルC", "ジャパンカップ"], "1998 年以 3 歲拿下ジャパンカップ，隔年遠征法國凱旋門賞得到第二。"],
	["サイレンススズカ", "無聲鈴鹿", false, "chestnut", 0, 0.6, -0.3, 0.3, 76, ["speed", "gate", "agility"], ["runaway", "corner", "rocket"], ["金鯱賞", "宝塚記念", "毎日王冠"], "1998 年用沒有馬跟得上的速度領先到底，連贏六場。擅長大逃，而且撐得住。"],
	["トウカイテイオー", "東海帝皇", false, "bay", 1, 0.3, 0.6, 0.8, 81, ["agility", "spirit", "speed"], ["star", "corner"], ["皐月賞", "日本ダービー", "ジャパンカップ", "有馬記念"], "骨折三次仍不放棄，1993 年休養一整年後直接拿下有馬記念。"],
	["メジロマックイーン", "目白麥昆", false, "grey", 1, 0.4, 0.0, 0.4, 82, ["stamina", "power", "obedience"], ["grinder", "corner"], ["菊花賞", "天皇賞・春", "阪神大賞典", "宝塚記念"], "1991、1992 年連霸天皇賞・春，長距離幾乎沒有弱點。"],
	["ライスシャワー", "米浴", false, "dark_bay", 1, -0.1, -0.3, 0.3, 79, ["stamina", "spirit", "obedience"], ["grinder", "fighter"], ["菊花賞", "天皇賞・春"], "身材嬌小的長距離專家，1993、1995 年兩度拿下天皇賞・春。"],
	["ビワハヤヒデ", "琵琶晨光", false, "grey", 1, 0.2, 0.1, 0.4, 81, ["stamina", "obedience", "agility"], ["corner", "grinder"], ["菊花賞", "天皇賞・春", "宝塚記念"], "ナリタブライアン的哥哥，生涯前 15 戰全部跑進前兩名。"],
	["ウイニングチケット", "勝利獎券", false, "dark_bay", 2, 0.3, 0.0, 0.5, 77, ["accel", "spirit", "agility"], ["threader", "fighter"], ["日本ダービー"], "1993 年日本ダービー馬，讓名騎師第一次圓了德比的夢。"],
	["オグリキャップ", "小栗帽", false, "grey", 2, 0.3, -0.7, 0.4, 82, ["spirit", "power", "accel"], ["fighter", "burst"], ["安田記念", "マイルCS", "有馬記念"], "從地方賽場一路打進中央。1990 年有馬記念的引退戰獲勝，全場高喊牠的名字。"],
	["タマモクロス", "玉藻十字", false, "grey", 3, 0.2, -0.2, 0.5, 80, ["accel", "spirit", "stamina"], ["burst", "threader"], ["天皇賞・春", "宝塚記念", "天皇賞・秋"], "1988 年史上第一匹同一年拿下春秋兩座天皇賞的馬。"],
	["ミホノブルボン", "美浦波旁", false, "chestnut", 0, -0.2, 0.0, 0.5, 80, ["gate", "power", "obedience"], ["grinder", "rocket"], ["皐月賞", "日本ダービー"], "1992 年靠坡道苦練，把短途血統練成無敗的二冠馬，步調像時鐘一樣準。"],
	["ゴールドシップ", "黃金船", false, "grey", 3, 0.7, 0.4, 0.7, 81, ["stamina", "power", "spirit"], ["grinder", "slow_start"], ["皐月賞", "菊花賞", "宝塚記念", "有馬記念", "天皇賞・春"], "G1 六勝，心情好壞決定一切。從最後面長長地加速，一路追到底。"],
	["サクラバクシンオー", "櫻花進王", false, "bay", 1, -0.4, 0.0, 0.6, 81, ["speed", "gate", "accel"], ["rocket", "corner"], ["スプリンターズS"], "1993、1994 年連霸スプリンターズS，1400 公尺以下只輸過一次。"],
	["ロードカナロア", "龍王", false, "bay", 1, 0.0, 0.0, 0.5, 84, ["speed", "accel", "power"], ["burst", "corner"], ["高松宮記念", "安田記念", "スプリンターズS"], "短途賽史上最強候選，還連續兩年贏得香港的短途 G1。"],
	["タイキシャトル", "大樹快車", false, "chestnut", 1, 0.2, 0.0, 0.5, 83, ["speed", "power", "obedience"], ["mudder", "fighter"], ["安田記念", "マイルCS", "スプリンターズS"], "1998 年遠征法國贏得 G1，同年安田記念在大雨的爛泥中輕鬆獲勝。"],
	["カルストンライトオ", "", false, "dark_bay", 0, -0.3, -0.1, 0.6, 76, ["gate", "speed", "accel"], ["rocket", "mudder"], ["アイビスサマーダッシュ", "スプリンターズS"], "2002 年在新潟的直線 1000 公尺跑出 53 秒 7，紀錄保持了 24 年。"],
	["ツインターボ", "雙渦輪", false, "bay", 0, -0.3, 0.3, 0.7, 74, ["gate", "speed", "spirit"], ["runaway", "puller", "rocket"], ["七夕賞", "オールカマー"], "一出閘就全力大逃的人氣馬，不是一路逃到底，就是直線整個沒力。1993 年連贏七夕賞和オールカマー。"],
	["ステイゴールド", "黃金旅程", false, "dark_bay", 2, 0.0, 0.3, 0.5, 77, ["agility", "spirit", "stamina"], ["threader", "fighter"], ["目黒記念", "日経新春杯"], "一直拿第二、第三的個性派，2000 年終於贏得目黒記念，引退戰在香港拿下 G1。"],
	["ヒシアマゾン", "菱亞馬遜", true, "dark_bay", 3, 0.4, 0.0, 0.5, 79, ["accel", "power", "spirit"], ["burst", "fighter"], ["エリザベス女王杯"], "1994 年連贏六場重賞的女傑，從最後面大外圈一口氣追上來。"],
	["ソダシ", "", true, "white", 1, 0.0, 0.0, 0.5, 78, ["speed", "gate", "obedience"], ["star", "rocket"], ["阪神JF", "桜花賞", "札幌記念", "ヴィクトリアマイル"], "世界第一匹贏得 G1 的白毛馬，2021 年拿下桜花賞。"],
	["クロフネ", "黑船", false, "grey", 1, 0.6, 0.0, 0.4, 83, ["speed", "power", "accel"], ["dirt_tank", "grinder"], ["NHKマイルC", "武蔵野S", "チャンピオンズカップ"], "2001 年秋天改跑泥地，兩場都用破紀錄的時間大勝。"],
	["スマートファルコン", "醒目飛鷹", false, "chestnut", 0, 0.3, 0.0, 0.5, 82, ["speed", "gate", "stamina"], ["dirt_tank", "rocket"], ["帝王賞", "東京大賞典"], "泥地的逃馬之王，2010、2011 年連霸東京大賞典。"],
	["ホクトベガ", "", true, "bay", 2, 0.3, 0.0, 0.4, 80, ["power", "stamina", "spirit"], ["dirt_tank", "grinder"], ["エリザベス女王杯", "帝王賞"], "1993 年エリザベス女王杯爆冷獲勝，後來在各地泥地連勝，被稱為「泥地女王」。"],
	["ハイセイコー", "", false, "bay", 1, 0.2, 0.1, 0.6, 78, ["power", "spirit", "speed"], ["star", "dirt_tank"], ["皐月賞", "中山記念"], "從大井賽場轉戰中央，1973 年贏得皐月賞，掀起全國的賽馬熱潮。"],
]

static func find(n: String) -> int:
	return LIST.find_custom(func(x): return x[0] == n)

static func has(n: String) -> bool:
	return find(n) >= 0

## 名字後面加上中文俗稱
static func title(i: int) -> String:
	return LIST[i][0] + ("（%s）" % LIST[i][1] if LIST[i][1] != "" else "")

## 這場比賽會出現哪一匹，沒有則為 -1。還沒遇過的比較容易出現
static func at(s: Stable, r: Dictionary) -> int:
	if r.cls < RaceCalendar.Cls.GRADED:
		return -1
	var g := RandomNumberGenerator.new()
	g.seed = hash([r.id, "legend"])
	var pool := []
	for i in LIST.size():
		if LIST[i][11].has(r.name):
			for k in (1 if s.legends.has(LIST[i][0]) else 3):
				pool.append(i)
	var show := g.randf() < CHANCE
	return pool[g.randi() % pool.size()] if show and not pool.is_empty() else -1

static func entry(i: int, up := 0.0) -> RaceEntry:
	var x: Array = LIST[i]
	var own := RandomNumberGenerator.new()
	own.seed = hash([x[0], "legend"])
	var e := RaceEntry.random(own)
	e.name = x[0]
	e.look = own.randi() % (1 << 30) + 1
	e.coat = x[3]
	e.style = x[4]
	e.stride = x[5]
	e.head = x[6]
	e.knee = x[7]
	for k in Horse.ABILITIES:
		e.set(k, clampf(x[8] + up * 0.5 - 14.0 + (9.0 if x[9].has(k) else 0.0) + own.randf_range(-2.0, 2.0), 5.0, 98.0))
	e.traits.assign(x[10])
	for k in ["j_judge", "j_pace", "j_nerve", "j_push"]:
		e.set(k, 85.0)
	e.condition = 0.3
	return e

## 同場之後的收穫。won：贏過牠；place 為自己的名次，0 是沒跑完。回傳說明文字
static func learn(h: Horse, i: int, place: int, won: bool, g: RandomNumberGenerator, dirt := false) -> Array:
	var x: Array = LIST[i]
	var tier := 2 if won else (1 if place in [1, 2, 3, 4, 5] else 0)
	var again: int = h.mentors.get(x[0], 0)
	h.mentors[x[0]] = again + 1
	var rate := 1.0 / (1.0 + again * 0.5)      # 同一匹馬跑越多次，新的收穫越少
	var o := []
	var grew := []
	for k in x[9]:
		h.cap[k] = minf(99.0, h.cap[k] + [1.0, 1.8, 3.0][tier] * rate)
		var old: float = h.now[k]
		h.now[k] = minf(h.cap[k], h.now[k] + [1.2, 2.0, 3.5][tier] * rate)
		grew.append("%s +%.1f" % [Horse.LABELS[k], h.now[k] - old])
	o.append("能力成長：" + "、".join(grew) + "，上限也提高了。")
	h.mood = minf(100.0, h.mood + 10.0)
	var t: String = x[10][1 if x[10][0] == "dirt_tank" and not dirt else 0]      # 泥地特性會讓草地變慢，在草地同場時教另一項
	if place == 0 or g.randf() > [0.25, 0.5, 1.0][tier]:
		if not h.traits.has(t):
			o.append("還沒學會牠的「%s」。名次越前面，越有機會學會。" % Traits.label(t))
		return o
	if h.traits.has(t):
		if not h.known.has(t):
			h.known.append(t)
			o.append("原來牠也有「%s」的才能！" % Traits.label(t))
		return o
	for b in BAD:      # 相反的缺點被帶著克服，另外也可能改掉一個舊毛病
		if h.traits.has(b) and (Traits.pair(b, t) or h.traits.size() >= MAX_TRAITS):
			h.traits.erase(b)
			h.known.erase(b)
			o.append("克服了「%s」！" % Traits.label(b))
			break
	if h.traits.size() < MAX_TRAITS and not Traits.clashes(h.traits, t):
		h.traits.append(t)
		h.known.append(t)
		o.append("學會了「%s」！%s。" % [Traits.label(t), Traits.INFO[t][1]])
	return o

## 比賽結束後記錄並學習，沒有傳說名馬時回傳空的
static func after(s: Stable, rec: RaceRecording, me: int, place: int) -> Dictionary:
	for k in rec.n:
		var i := find(rec.setup.entries[k].name)
		if i < 0 or k == me:
			continue
		var at_ := rec.order.find(k)
		var won := place > 0 and (at_ < 0 or place < at_ + 1)
		var q: Array = s.legends.get(LIST[i][0], [0, 0, s.year])
		s.legends[LIST[i][0]] = [q[0] + 1, q[1] + int(won), q[2]]
		return {"name": LIST[i][0], "won": won, "place": at_ + 1, "lines": learn(s.horse, i, place, won, s.rng, rec.setup.course.surface == Course.Surface.DIRT)}
	return {}
