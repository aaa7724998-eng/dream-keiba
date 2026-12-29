class_name RaceSetup
extends RefCounted
## 一場比賽的全部輸入。相同的設定與種子必定得到相同結果。

enum Weather { CLEAR, CLOUDY, RAIN, HEAVY_RAIN, FOG, WIND, SNOW }
const WEATHER_NAMES := ["晴", "陰", "小雨", "大雨", "霧", "強風", "雪"]

var course: Course
var distance := 1600.0
var race_seed := 1
var entries: Array[RaceEntry] = []
var weather := Weather.CLEAR
var hour := 14.0         ## 開賽時刻 0 到 24，只影響光線
var wetness := 0.0       ## 場地濕度 0 到 1
var rail_wear := 0.0     ## 內側損耗 0 到 1
var crowd := 0.3         ## 觀眾密度 0 到 1
var wind := 0.0          ## 最後直線的順風(+)或逆風(-)，m/s

static func random(rng: RandomNumberGenerator, course_i := -1) -> RaceSetup:
	var r := RaceSetup.new()
	r.course = Course.load_index(course_i if course_i >= 0 else rng.randi() % Course.LIST.size())
	r.distance = r.course.dists[rng.randi() % r.course.dists.size()]
	r.race_seed = rng.randi()
	r.hour = r.course.pick_hour(r.race_seed)
	r.set_weather([0, 0, 0, 1, 1, 2, 3, 4, 5, 6][rng.randi() % 10], rng)
	r.rail_wear = rng.randf()
	r.crowd = [0.1, 0.3, 0.3, 0.65, 0.95][rng.randi() % 5]
	for _i in rng.randi_range(10, 18 if r.course.width > 20.0 else 16):
		r.entries.append(RaceEntry.random(rng))
	return r

func set_weather(w: int, rng: RandomNumberGenerator) -> void:
	weather = w as Weather
	wetness = 0.0
	wind = 0.0
	match weather:
		Weather.RAIN: wetness = rng.randf_range(0.25, 0.55)
		Weather.HEAVY_RAIN: wetness = rng.randf_range(0.65, 1.0)
		Weather.SNOW: wetness = rng.randf_range(0.4, 0.8)
		Weather.WIND: wind = rng.randf_range(5.0, 10.0) * (1.0 if rng.randf() < 0.5 else -1.0)
