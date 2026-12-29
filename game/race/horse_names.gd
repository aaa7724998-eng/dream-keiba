class_name HorseNames
extends RefCounted

const NAMES := ["櫻花吹雪", "北野帝王", "風之飛箭", "黃金之星", "白銀騎士", "黑鐵猛虎", "青空之翼", "星之微笑", "月之圓舞曲", "大和武士", "武藏疾風",
	"朱雀綻放", "青龍電光", "神威彗星", "曉之歌", "夕陽利刃", "皇家寶石", "幸運火箭", "永恆希望", "雷霆君主", "水晶之心", "大洋流星", "寂靜新月", "紅寶女王",
	"銀河旅人", "琥珀夜曲", "蒼穹之歌", "流浪詩人", "雪原狐狸", "炎之舞者", "深紅勳章", "紫電一閃", "花見日和", "海風少年", "千里之夢", "極光傳說", "甘栗將軍", "翡翠之森", "鋼鐵之心", "銀杏小路", "午夜列車", "向日葵微笑", "金色浪花", "破曉騎兵", "星塵國王", "無敵糰子", "竹林之虎", "晴空閃電"]

static func assign(r: RaceSetup, rng: RandomNumberGenerator) -> void:
	var p := NAMES.duplicate()
	for e in r.entries:
		var k := rng.randi() % p.size()
		e.name = p[k]
		p.remove_at(k)
