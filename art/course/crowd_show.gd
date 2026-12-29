class_name CrowdShow
extends Node3D
## 直接取代玩法端的 CrowdView：build()、update()、count 用法相同。人物由 CourseVisual 內的 CrowdVisual 繪製。

var crowd: Object                 ## game/broadcast/crowd.gd 的 Crowd
var count := 0
var _course: CourseVisual
var _mood := -1
var _energy := -1.0

## colors：{馬的索引: 主色}；second 為副色，不給時用白色
func build(c: Object, course: CourseVisual, colors: Dictionary, second := {}) -> void:
	crowd = c; _course = course; _mood = -1; course.set_crowd(c.stand)
	var total: int = [0, 4, 26, 70][c.grade]; var list := []
	if total > 0:
		for f in c.fans: list.append({number = f.horse + 1, name = c.rec.setup.entries[f.horse].name, count = int(ceil(total * f.share)), a = colors.get(f.horse, Color.WHITE), b = second.get(f.horse, Color.WHITE)})
	course.set_banners(list); count = course.crowd.people() + course.paddock.crowd.people(); update(0.0, -1.0)
## 觀眾的時鐘由 CourseVisual.update() 推進，這裡只換情緒
func update(_dt: float, t: float) -> void:
	var m: int = crowd.mood(t); var e := snappedf(crowd.excitement(t), .1)
	if m == _mood and e == _energy: return
	var first := _mood < 0; _mood = m; _energy = e; _course.crowd.set_mood(m, first, e)
