class_name HorseNames
extends RefCounted

const NAMES := ["櫻花吹雪", "北野帝王", "風之飛箭", "黃金之星", "白銀騎士", "黑鐵猛虎", "青空之翼", "星之微笑", "月之圓舞曲", "大和武士", "武藏疾風",
	"朱雀綻放", "青龍電光", "神威彗星", "曉之歌", "夕陽利刃", "皇家寶石", "幸運火箭", "永恆希望", "雷霆君主", "水晶之心", "大洋流星", "寂靜新月", "紅寶女王",
	"銀河旅人", "琥珀夜曲", "蒼穹之歌", "流浪詩人", "雪原狐狸", "炎之舞者", "深紅勳章", "紫電一閃", "花見日和", "海風少年", "千里之夢", "極光傳說", "甘栗將軍", "翡翠之森", "鋼鐵之心", "銀杏小路", "午夜列車", "向日葵微笑", "金色浪花", "破曉騎兵", "星塵國王", "無敵糰子", "竹林之虎", "晴空閃電"]

## 只在新聞上出現的其他馬
const HEAD := ["北方", "南風", "黎明", "黃昏", "銀翼", "赤色", "蒼藍", "黃金", "神速", "無雙", "幸福", "榮光", "英雄", "鑽石", "星空", "春日", "真夏", "秋色", "冬之", "東方"]
const TAIL := ["奇蹟", "傳說", "旋風", "騎士", "公主", "皇帝", "之夢", "樂章", "彗星", "飛翔", "進行曲", "勇者", "女神", "先鋒", "約定", "閃光", "之心", "凱旋", "舞步", "疾馳"]
static func other(rng: RandomNumberGenerator) -> String:
	return HEAD[rng.randi() % HEAD.size()] + TAIL[rng.randi() % TAIL.size()]

static func assign(r: RaceSetup, rng: RandomNumberGenerator) -> void:
	var p := NAMES.duplicate()
	for e in r.entries:
		var k := rng.randi() % p.size()
		e.name = p[k]
		p.remove_at(k)
