extends SceneTree
## 從標題畫面一路操作到看完比賽、回馬房、讀檔，檢查每一頁都能開、都有內容。
## godot --headless --path . -s res://tests/test_career.gd
var bad := 0
func check(ok: bool, what: String) -> void:
	print("通過  " if ok else "失敗  ", what)
	bad += int(not ok)

func _wait() -> void:
	for i in 3:
		await process_frame

func _find(n: Node, t: String) -> Button:
	if n is Button and n.text.begins_with(t) and n.is_visible_in_tree() and not n.disabled and not n.is_queued_for_deletion():
		return n
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			var b := _find(c, t)
			if b:
				return b
	return null

func tap(t: String) -> bool:
	var b := _find(current_scene, t)
	if b == null:
		check(false, "找不到按鈕「%s」" % t)
		return false
	b.pressed.emit()
	await _wait()
	return true

func _init() -> void:
	seed(3)      # 開場第一次訓練偶爾會受傷，固定亂數才不會時過時不過
	Stable.path = "user://career_test_%d.save" % OS.get_process_id()
	for x in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + x)
	change_scene_to_file("res://game/stable/stable.tscn")
	await _wait()
	await tap("開始經營馬房")
	await tap("450 萬")
	await tap("買下這匹")
	await tap("就叫這個名字")
	check(Stable.current.horse.name == "", "沒輸入名字不能繼續")
	await tap("銀河旅人")
	await tap("就叫這個名字")
	check(Stable.current.horse.name == "銀河旅人" and _find(current_scene, "訓練") != null, "取名後進入馬房")
	for p in ["馬匹資料", "賽程", "馬房"]:
		await tap(p)
		check(current_scene.body.get_child_count() > 2, "%s有內容" % p)
		await tap("返回")
	await tap("訓練")
	await tap("強")
	await tap("速度")
	check(Stable.current.week == Stable.START + 1, "訓練後過一週")
	await tap("下一週")
	await tap("出賽")
	await tap("看看對手")
	await tap("搶前")
	await tap("貼內省距離")
	await tap("石田勝")
	await tap("馬券")
	await tap("馬連")
	var money := Stable.current.money
	for k in 2:
		var g: Array = current_scene.body.get_children().filter(func(c): return c is GridContainer and not c.is_queued_for_deletion())
		g[0].get_child(k).get_child(0).pressed.emit()
		await _wait()
	await tap("下注 10 萬")
	check(Stable.current.money == money - 10 and Stable.current.bets.size() == 1, "下注")
	var paid: Array = Stable.current.bets[0].picks.duplicate()
	await tap("返回")
	check(Stable.current.tactic.position == 1 and Stable.current.tactic.route == 1 and Stable.current.jockey == "石田勝", "戰術和騎師有記住")
	var week := Stable.current.week
	await tap("出賽！")
	for i in 20:
		await process_frame
	var v = current_scene
	check(v.scene_file_path.ends_with("race_3d.tscn") and v.career and v.mine >= 0 and v.rec.setup.entries[v.mine].name == "銀河旅人", "進入轉播，跟拍自己的馬")
	check(FileAccess.file_exists(Stable.path) and Stable.load_file().week == week + 1 and not Stable.load_file().report.is_empty(), "播放前已結算並存檔")
	check(paid.size() == 2 and v.hud.bets == paid and paid.all(func(i): return v.hud.shown().has(i)), "買的馬在轉播中一直列在順位表上")
	v.set_process(false)
	while v.seg < v.director.program.size() - 1:
		v._process(0.1)
	v._process(0.1)
	check(v.b_out.visible, "比賽結束後出現離開按鈕")
	await tap("看賽後報告")
	check(current_scene.head_l.text == "賽後報告" and current_scene.body.get_child_count() >= 6, "賽後報告")
	await tap("回馬房")
	check(Stable.current.report.is_empty() and _find(current_scene, "馬匹資料") != null, "回到馬房")
	await tap("本週賽事") if _find(current_scene, "本週賽事") else await tap("出賽")
	await tap("觀賽下注")
	await tap("只看結果")
	check(current_scene.head_l.text == "比賽結果", "看別人的比賽")
	await tap("回馬房")
	await tap("馬房")
	await tap("牧場與配種")
	check(_find(current_scene, "配種") == null, "沒有自己的繁殖馬時不能配種")
	await tap("返回")
	await tap("怎麼玩")
	await tap("返回")
	await tap("回標題畫面")
	await tap("繼續")
	check(Stable.current.horse.name == "銀河旅人" and Stable.current.horse.record.size() == 1, "讀檔後進度相同")
	# 特殊狀況的頁面
	var s := Stable.current
	s.horse.hurt = 2
	s.horse.hurt_name = "蹄部挫傷"
	current_scene.route()
	await _wait()
	await tap("休養一週")
	check(s.horse.hurt == 1, "休養")
	s.horse.hurt = 0
	s.week = 48
	s.train("rest", 0)
	current_scene.route()
	await _wait()
	check(await tap("迎接新的一年"), "年度總結")
	s.money = 30000
	await tap("馬房")
	await tap("馬房　0 級")
	await tap("訓練場")
	check(s.level_of.barn == 1 and s.level_of.track == 1, "升級設施")
	await tap("買馬")
	await tap("800 萬")
	await tap("買下這匹")
	var edit: Array = current_scene.body.get_children().filter(func(c): return c is LineEdit)
	edit[0].text = "小麻糬"
	await tap("就叫這個名字")
	check(s.horses.size() == 2 and s.horse.name == "小麻糬" and _find(current_scene, "銀河旅人") != null, "自己取名，兩匹馬可以切換")
	await tap("馬匹資料")
	await tap("交給助手")
	check(s.horse.auto, "交給助手")
	await tap("讓牠引退")
	await tap("確定")
	await tap("留在牧場")
	check(s.studs.size() == 1 and s.horses.size() == 1, "引退留在牧場")
	await tap("馬房")
	await tap("牧場與配種")
	await tap("小麻糬")
	if s.studs[0].female:
		current_scene.dad_i = 0
	else:
		current_scene.mum_i = 0
	current_scene.farm()
	await _wait()
	await tap("配種（")
	check(s.foals.size() == 1, "配種")
	await tap("整理牧場的馬")
	check(await tap("讓給別的牧場") and s.studs.is_empty(), "讓出繁殖馬")
	s.foals.clear()
	s.money = -500
	current_scene.route()
	await _wait()
	await tap("賣出")
	check(s.horses.is_empty() and s.past.size() == 2, "資金不足時賣馬")
	s.money = 50
	current_scene.route()
	await _wait()
	check(await tap("重新開始"), "買不起馬時結束營業")
	check(_find(current_scene, "買下這匹") != null, "重新開局")
	for x in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + x)
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)
