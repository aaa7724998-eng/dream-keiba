class_name NameCall
extends RefCounted
## 播報員喊玩家自己取的名字：查出讀音與重音，再由手機即時合成。
## 合成程式在 addons/name_voice，聲音模型由播報員的錄音訓練而成，見 tools/voice/name/。

const DIR := "res://assets/voice/"
const MARK := "@"                       ## 片段編號帶這個記號代表即時合成
const RATE := 22050
const SMALL := "ァィゥェォャュョヮ"
const SPECIAL := "ンーッ"
const LEVEL := [-21.5, -20.0, -20.0, -20.0]
const LONG := {"ア": "アカサタナハマヤラワガザダバパャァヮ", "イ": "イキシチニヒミリギジヂビピィ", "ウ": "ウクスツヌフムユルグズヅブプュゥヴ", "エ": "エケセテネヘメレゲゼデベペェ", "オ": "オコソトノホモヨロヲゴゾドボポョォ"}

const TRAD := "黑灣臺櫻澤國勝氣戰廣廳龍變櫛驛榮聲實寶壽齊靈燒邊發萬與亂傳來兒圓團圖壓夢學寫對專將尋從德惡應戀戲擊數斷晝曉條樂櫂歡歸殘殼氷淺溫滿濱瀧瀨爐爭獨獸畫當盡眞碎禮稱穩竊粹經絲總綠繪續繼聽膽臟舊莊蔥藏藝處號蟲裝覺觀讓豐貳賣轉輕遙遲醉醫釀鐵鑛關雙雜靜顏顯飄餘驅驗髮鬥鬪鹽麥黃點齡劍彈奧步每海"      ## 繁體字換成辭典用的日本漢字
const JAPAN := "黒湾台桜沢国勝気戦広庁竜変櫛駅栄声実宝寿斉霊焼辺発万与乱伝来児円団図圧夢学写対専将尋従徳悪応恋戯撃数断昼暁条楽櫂歓帰残殻氷浅温満浜滝瀬炉争独獣画当尽真砕礼称穏窃粋経糸総緑絵続継聴胆臓旧荘葱蔵芸処号虫装覚観譲豊弐売転軽遥遅酔医醸鉄鉱関双雑静顔顕飄余駆験髪闘闘塩麦黄点齢剣弾奥歩毎海"
const EXTRA := {"珍珠奶茶": "タピオカミルクティー", "珍珠": "チンジュ", "奶茶": "ミルクティー"}

static var spoken := {}                 ## 名字 -> [讀音, 重音]，玩家設定過的
static var _guess := {}
static var _words := PackedStringArray()
static var _kana := {}
static var _core: RefCounted
static var _tried := false
static var _clips := {}
static var _lock := Mutex.new()

static func ready() -> bool:
	_lock.lock()
	if not _tried:
		_tried = true
		if ClassDB.class_exists("NameVoice") and FileAccess.file_exists(DIR + "name.nv"):
			var v: RefCounted = ClassDB.instantiate("NameVoice")
			if v.call("open", FileAccess.get_file_as_bytes(DIR + "name.nv")):
				_core = v
		_kana = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kana.json"))
	_lock.unlock()
	return _core != null

# ---- 讀音與重音 ----

static func katakana(s: String) -> String:
	var o := ""
	for c in s.strip_edges():
		var u := c.unicode_at(0)
		o += String.chr(u + 96) if u >= 0x3041 and u <= 0x3096 else c
	return o

## 拆成拍：キャ 算一拍，ン、ー、ッ 各一拍
static func moras(s: String) -> PackedStringArray:
	var o := PackedStringArray()
	for c in s:
		if SMALL.contains(c) and not o.is_empty() and o[-1].length() == 1 and not SPECIAL.contains(o[-1]):
			o[-1] += c
		else:
			o.append(c)
	return o

## 唸得出來的讀音
static func valid(kana: String) -> bool:
	ready()
	var m := moras(kana)
	if m.size() < 2 or m.size() > 14 or SPECIAL.contains(m[0]):
		return false
	for q in m:
		if not SPECIAL.contains(q) and not _kana.has(q):
			return false
	return true

static func _find(w: String) -> Array:      # [讀音, 重音, 罕見程度]
	if _words.is_empty():
		_words = FileAccess.get_file_as_bytes(DIR + "name_dict.bin").decompress_dynamic(20000000, FileAccess.COMPRESSION_GZIP).get_string_from_utf8().split("\n")
	var i := _words.bsearch(w)
	if i >= _words.size() or not _words[i].begins_with(w):
		return []
	var r := _words[i].substr(w.length())
	if not (r[0] == ":" or r[0].is_valid_int()):
		return []
	var n := r.length()
	return [r.substr(1, n - 3) if r[0] == ":" else w, r[n - 2].to_int(), (r.unicode_at(n - 1) - 65) * 700 - 2000]

## 查出名字怎麼唸：[讀音, 重音]，重音 n 代表第 n 拍之後音調下降，0 是平的。查不到讀音時回傳空陣列
static func look_up(raw: String) -> Array:
	var t := katakana(raw).replace("・", "").replace(" ", "").replace("　", "")
	if t == "" or t.length() > 20:
		return []
	for k in EXTRA:
		t = t.replace(k, EXTRA[k])
	for i in t.length():
		var x := TRAD.find(t[i])
		if x >= 0:
			t[i] = JAPAN[x]
	if _guess.has(t):
		return _guess[t]
	_lock.lock()
	var n := t.length()
	var best: Array = [[0.0, -1, "", 0]]
	for j in range(1, n + 1):
		best.append([1e12, -1, "", 0])
	for i in n:
		if best[i][0] >= 1e12:
			continue
		for j in range(i + 1, mini(n, i + 10) + 1):
			if j < n and (SMALL + "ー").contains(t[j]):
				continue
			var w := t.substr(i, j - i)
			var kana := _is_kana(w)
			var f := _find(w)
			var c := 6000.0
			if not f.is_empty():
				c += f[2] + (6000.0 if kana and w.length() == 1 else 0.0)
			elif kana:
				c += 9000.0 + 2500.0 * w.length()
				f = [_smooth(w), -1]
			else:
				continue
			if best[i][0] + c < best[j][0]:
				best[j] = [best[i][0] + c, i, f[0], f[1]]
	_lock.unlock()
	if best[n][1] < 0:
		_guess[t] = []
		return []
	var parts := []
	var p := n
	while p > 0:
		parts.push_front(best[p])
		p = best[p][1]
	var all := PackedStringArray()
	var acc := 0
	for k in parts.size():
		var m := moras(parts[k][2])
		var a: int = parts[k][3]
		if a < 0:
			a = _back(m, maxi(1, m.size() - 2))
		var before := all.size()
		all.append_array(m)
		if k == 0:
			acc = a
		elif m.size() < 3:
			acc = _back(all, before)
		elif m.size() < 5 and (a == 0 or a == m.size()):
			acc = before + 1
		else:
			acc = 0 if a == 0 else before + a
	_guess[t] = ["".join(all), 0 if acc >= all.size() else acc]
	return _guess[t]

static func _is_kana(w: String) -> bool:
	for c in w:
		if not ((c >= "ァ" and c <= "ヴ") or c == "ー"):
			return false
	return true

static func _back(m: PackedStringArray, a: int) -> int:      # 重音不會落在 ン、ー、ッ 上
	while a > 1 and SPECIAL.contains(m[a - 1]):
		a -= 1
	return a

static func _smooth(w: String) -> String:      # コウ → コー
	var o := ""
	for c in w:
		o += "ー" if c == "ウ" and o != "" and LONG["オ"].contains(o[-1]) else c
	return o

static func set_reading(n: String, kana: String, acc: int) -> void:
	spoken[n] = [kana, acc]

## 這個名字用的讀音與重音；空的代表無法喊
static func of(n: String) -> Array:
	var r: Array = spoken[n] if spoken.has(n) else look_up(n)
	return r if not r.is_empty() and valid(r[0]) and ready() else []

# ---- 合成 ----

static func ids(kana: String, acc: int) -> PackedInt32Array:
	ready()
	var m := moras(kana)
	var o := PackedInt32Array([1])
	var toks := []
	for i in m.size():
		var q := m[i]
		var t: Array
		if q == "ー":
			t = [toks[-1][-1]]
		elif q == "ッ":
			t = [30]
		elif q == "ン":
			var nx: String = m[i + 1][0] if i + 1 < m.size() else ""
			t = [26 if nx != "" and "マミムメモバビブベボパピプペポ".contains(nx) else (27 if nx != "" and "タチツテトダヂヅデドナニヌネノ".contains(nx) else (28 if nx != "" and "カキクケコガギグゲゴ".contains(nx) else 29))]
		else:
			t = Array(_kana[q]).map(func(v): return int(v))
		toks.append(t)
	for i in m.size():
		# 無聲子音之間的 i、u 不發聲
		if i + 1 < m.size() and toks[i].size() == 2 and VOICELESS.has(toks[i][0]) and toks[i][1] in [11, 12] and (toks[i + 1].size() == 2 and VOICELESS.has(toks[i + 1][0]) or m[i + 1] == "ッ") and i + 1 != acc and not (i > 0 and toks[i - 1][-1] in [16, 17]):
			toks[i][1] += 5
		for v in toks[i]:
			o.append_array([v, 0])
		if i + 1 == acc and i + 1 < m.size():
			o.append_array([9, 0])
		elif i == 0:
			o.append_array([8, 0])
	o.append(2)
	return o
const VOICELESS := [32, 33, 36, 38, 39, 42, 43, 46, 47, 48, 49, 53, 54, 55]

static func code(n: String) -> String:
	var r := of(n)
	return "" if r.is_empty() else "%s%s/%d" % [MARK, r[0], r[1]]

static func is_code(c: String) -> bool:
	return c.length() > 3 and c[3] == MARK

## 片段編號（誰、語氣、是否拉長、@讀音/重音）→ 聲音
static func clip(c: String) -> AudioStreamWAV:
	if not ready():
		return null
	_lock.lock()
	if not _clips.has(c):
		if _clips.size() > 60:
			_clips.clear()
		var p := c.substr(4).split("/")
		var tone := c[1].to_int()
		_clips[c] = _level(_core.call("speak", ids(p[0], p[1].to_int()), tone, 0.25, 1.18 if c[2] == "1" else 1.0), LEVEL[tone])
	var w: AudioStreamWAV = _clips[c]
	_lock.unlock()
	return w

static func _level(d: PackedByteArray, db: float) -> AudioStreamWAV:      # 去掉頭尾空白，音量與錄音片段一致
	var n := d.size() / 2
	var a := 0
	var b := n
	while a < n and absi(d.decode_s16(a * 2)) < 400:
		a += 1
	while b > a and absi(d.decode_s16(b * 2 - 2)) < 400:
		b -= 1
	a = maxi(0, a - 330)
	b = mini(n, b + 1100)
	var s := 0.0
	var k := 0
	for i in range(a, b, 3):
		var v := d.decode_s16(i * 2) / 32768.0
		if absf(v) > 0.02:
			s += v * v
			k += 1
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	d = d.slice(a * 2, b * 2)
	var g := db_to_linear(db) / sqrt(s / maxi(1, k)) if k > 0 else 1.0
	for i in d.size() / 2:
		d.encode_s16(i * 2, clampi(int(d.decode_s16(i * 2) * g), -32000, 32000))
	w.data = d
	return w

## 先在背景合成好，比賽開始時不用等
static func warm(n: String) -> void:
	WorkerThreadPool.add_task(func():
		var c := code(n)
		if c != "":
			for lv in 4:
				for long in 2:
					clip("0%d%d%s" % [lv, long, c]))
