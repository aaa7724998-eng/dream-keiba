class_name RaceText
extends RefCounted
## 事件轉成一句話，檢視器共用。正式播報在 M3。

static func nm(rec: RaceRecording, i: int) -> String:
	return "%d %s" % [i + 1, rec.setup.entries[i].name]

static func line(rec: RaceRecording, e: Dictionary) -> String:
	var a := nm(rec, e.a)
	var b := nm(rec, e.b) if e.b >= 0 else ""
	var x := ""
	match e.type:
		"lead": x = "%s 取得領先" % a
		"trait": x = "%s「%s」" % [a, Traits.label(e.trait)]
		"blocked": x = "%s 前面沒有路！" % a
		"contact": if e.sev > 0.15: x = "%s 與 %s 擦撞" % [a, b]
		"cut_off": x = "%s 被 %s 切入，收韁" % [a, b]
		"interference": x = "%s 受到嚴重干擾！" % a
		"stumble": x = "%s 踉蹌！" % a
		"unseated": x = "%s 騎師落馬！" % a
		"fall": x = "%s 跌倒了！" % a
		"pileup": x = "%s 閃避不及，被絆倒！" % a
		"jump_over": x = "%s 驚險跳過！" % a
		"demoted": x = "審議：%s 降至 %s 之後" % [a, b]
	return x
