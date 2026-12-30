class_name Smooth
extends Node
## 順暢度保險：畫面跟不上時逐級降低 3D 解析度，文字不受影響。設定在 Prefs 的 quality：0 自動、1 高、2 省電。
## 以玩家的手機（POCO X8 Pro Max，天璣 9500s、120 Hz）為準：預設最高畫質、120 幀；跟不上 120 幀時先退回 60 幀，不動解析度。

const LEVELS := [[1.0, Viewport.MSAA_4X], [0.8, Viewport.MSAA_2X], [0.66, Viewport.MSAA_DISABLED], [0.55, Viewport.MSAA_DISABLED]]
const LOW := 38.0          ## 平均低於這個幀數就降一級
const FAST := 96.0         ## 120 幀模式平均低於這個數字就退回 60 幀
const SPAN := 2.5          ## 每次觀察幾秒
static var slow := false   ## 這次開啟後跟不上 120 幀
static var auto := -1      ## 自動模式目前的等級，整個遊戲共用
var view: Viewport
var _t := 0.0
var _n := 0
var _rest := 3.0           ## 剛載入時不算
var _bad := 0

func _ready() -> void:
	view = get_viewport()
	apply()

static func level() -> int:
	match Prefs.num("quality", 0):
		1: return 0
		2: return 2
	if auto < 0:
		auto = clampi(Prefs.num("auto_level", 0), 0, LEVELS.size() - 1)
	return auto

## 目標幀數。Prefs 的 fps：0 自動（用 120，手機可能先回報較低的更新率，實測跟不上再退）、1 固定 60
static func target(hz := DisplayServer.screen_get_refresh_rate()) -> int:
	return 120 if (hz > 100.0 or OS.has_feature("mobile")) and not slow and Prefs.num("fps", 0) == 0 and Prefs.num("quality", 0) != 2 else 60

func apply() -> void:
	Engine.max_fps = target()
	var q: Array = LEVELS[level()]
	view.scaling_3d_scale = q[0]
	view.msaa_3d = q[1]

func pause() -> void:      ## 載入新比賽時呼叫
	_rest = 3.0
	_t = 0.0
	_n = 0

func _process(dt: float) -> void:
	if OS.has_feature("mobile"):
		watch(dt)

## 連續兩次觀察都太慢才降級，避免偶發的停頓造成誤判
func watch(dt: float) -> void:
	if dt > 0.4 or (Prefs.num("quality", 0) != 0 and Engine.max_fps <= 60):
		return
	if _rest > 0.0:
		_rest -= dt
		return
	_t += dt
	_n += 1
	if _t < SPAN:
		return
	var fast := Engine.max_fps > 60
	_bad = _bad + 1 if _n / _t < (FAST if fast else LOW) else 0
	_t = 0.0
	_n = 0
	if _bad >= 2 and fast:
		_bad = 0
		slow = true
		apply()
	elif _bad >= 2 and level() < LEVELS.size() - 1:
		_bad = 0
		auto += 1
		Prefs.put_num("auto_level", auto)
		apply()
