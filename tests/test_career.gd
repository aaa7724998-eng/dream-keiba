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
	Stable.path = "user://career_test.save"
	for x in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + x)
	change_scene_to_file("res://game/stable/stable.tscn")
	await _wait()
	await tap("開始經營馬房")
	await tap("200 萬")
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
	check(Stable.current.week == 2, "訓練後過一週")
	await tap("下一週")
	await tap("出賽")
	await tap("看看對手")
	await tap("搶前")
	await tap("貼內省距離")
	await tap("石田勝")
	check(Stable.current.tactic.position == 1 and Stable.current.tactic.route == 1 and Stable.current.jockey == "石田勝", "戰術和騎師有記住")
	var week := Stable.current.week
	await tap("出賽！")
	for i in 20:
		await process_frame
	var v = current_scene
	check(v.scene_file_path.ends_with("race_3d.tscn") and v.career and v.mine >= 0 and v.rec.setup.entries[v.mine].name == "銀河旅人", "進入轉播，跟拍自己的馬")
	check(FileAccess.file_exists(Stable.path) and Stable.load_file().week == week + 1 and not Stable.load_file().report.is_empty(), "播放前已結算並存檔")
	v.set_process(false)
	while v.seg < v.director.program.size() - 1:
		v._process(0.1)
	v._process(0.1)
	check(v.b_out.visible, "比賽結束後出現離開按鈕")
	await tap("看賽後報告")
	check(current_scene.head_l.text == "賽後報告" and current_scene.body.get_child_count() >= 6, "賽後報告")
	await tap("回馬房")
	check(Stable.current.report.is_empty() and _find(current_scene, "馬匹資料") != null, "回到馬房")
	await tap("馬房")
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
	s.money = -500
	current_scene.route()
	await _wait()
	await tap("賣出")
	check(s.horse == null and s.past.size() == 1, "資金不足時賣馬")
	check(await tap("重新開始"), "買不起馬時結束營業")
	await tap("800 萬")
	await tap("買下這匹")
	current_scene.s.set_name("小麻糬")
	Training.retire(current_scene.s.horse, "年齡到了，光榮引退")
	current_scene.route()
	await _wait()
	check(await tap("謝謝你"), "引退")
	check(current_scene.s.horse == null and _find(current_scene, "買下這匹") != null, "引退後挑新的馬")
	for x in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Stable.path + x)
	print("全部通過" if bad == 0 else "%d 項失敗" % bad)
	quit(1 if bad else 0)
