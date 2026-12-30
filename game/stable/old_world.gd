class_name OldWorld
## 1.0 以前是虛構的賽場與比賽。讀到舊存檔時，把成績、獎盃與紀錄換成對應的日本賽場與比賽。

const COURSES := ["tokyo_turf", "kokura_turf", "nakayama_in", "ooi_out", "chukyo_dirt", "niigata_out"]
const PLACES := {"翠原": "東京 ", "港灣": "小倉 ", "嶺山": "中山 ", "星夜": "大井 ", "砂丘": "中京 ", "北原": "新潟 "}
const CLASSES := {"未勝利賽": "未勝利", "一勝級": "1勝クラス", "二勝級": "2勝クラス", "公開賽": "オープン"}
const RACES := {"冬星盃": "フェブラリーS", "櫻花大賞": "皐月賞", "翠原春季盃": "天皇賞・春", "翠原德比": "日本ダービー", "海風短途盃": "高松宮記念", "砂丘王座": "帝王賞",
	"嶺山秋季盃": "天皇賞・秋", "翠原國際賽": "ジャパンカップ", "北原菊花盃": "菊花賞", "星夜冠軍賽": "東京大賞典", "北原速度王": "マイルCS", "年度大獎賽": "有馬記念",
	"新春紀念": "中山金杯", "砂丘新年盃": "プロキオンS", "港灣金盃": "小倉大賞典", "早春錦標": "東京新聞杯", "雪解賞": "中山記念", "三月短途賞": "オーシャンS",
	"若葉錦標": "青葉賞", "翠原錦標": "マイラーズC", "長途紀念": "阪神大賞典", "砂塵賞": "アンタレスS", "五月盃": "新潟大賞典", "星夜皇冠": "平安S",
	"雨季紀念": "函館記念", "夏至盃": "エプソムC", "疾風賞": "函館スプリントS", "北原夏季盃": "小倉記念", "砂丘前哨": "エルムS", "嶺山紀念": "関屋記念",
	"沙塵錦標": "東海S", "晚夏盃": "京成杯オータムH", "九月賞": "オールカマー", "金秋紀念": "毎日王冠", "星夜前哨": "みやこS", "北原前哨": "スワンS",
	"菊月長途賞": "アルゼンチン共和国杯", "閃電賞": "京阪杯", "三歲三冠": "三冠", "秋季三冠": "秋古馬三冠"}

static func name(n: String) -> String:
	if RACES.has(n):
		return RACES[n]
	for p in PLACES:
		for c in CLASSES:
			if n == p + c:
				return PLACES[p] + CLASSES[c]
	return n

static func convert(s: Stable) -> void:
	for h in s.horses + s.studs + s.nursery + s.public_studs:
		for q in h.record:
			q.name = name(q.name)
			q.course = Course.find(COURSES[clampi(q.course, 0, 5)])
	for t in s.trophies + s.summary.get("trophies", []):
		t.name = name(t.name)
	for q in s.rivals:
		if q.has("cv"):
			q.cv.best = name(q.cv.best)
	var c := {}
	for k in s.champs:
		c[name(k)] = s.champs[k]
	s.champs = c
	# 這週還沒開獎的馬券退錢，看到一半的報告與新聞不再顯示
	for b in s.bets:
		s.money += b.amount
	s.bets = []
	s.staked = 0
	s.used = []
	s.report = {}
	s.news = []
