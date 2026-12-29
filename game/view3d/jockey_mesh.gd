class_name JockeyMesh
extends RefCounted
## 程式產生的佔位騎師。原點在鞍上，朝 +Z。以混合形狀切換姿勢。

## 順序即混合形狀索引（CRUISE 為基底）
const SHAPES := ["push", "pull", "stand", "whip", "tuck"]
## 每個姿勢：臀、肩、頭、左手、右手、膝、腳（膝腳左右對稱）
const POSES := {
	"cruise": [Vector3(0, .40, -.33), Vector3(0, .58, .13), Vector3(0, .70, .34), Vector3(.07, .26, .52), Vector3(-.07, .26, .52), Vector3(.235, .14, .10), Vector3(.27, -.12, -.18)],
	"push": [Vector3(0, .37, -.30), Vector3(0, .52, .25), Vector3(0, .61, .47), Vector3(.07, .33, .76), Vector3(-.07, .33, .76), Vector3(.235, .13, .12), Vector3(.27, -.12, -.20)],
	"pull": [Vector3(0, .42, -.42), Vector3(0, .76, -.12), Vector3(0, .97, -.02), Vector3(.08, .40, .30), Vector3(-.08, .40, .30), Vector3(.235, .16, .10), Vector3(.27, -.14, .05)],
	"stand": [Vector3(0, .50, -.20), Vector3(0, .98, -.06), Vector3(0, 1.22, .02), Vector3(.08, .42, .34), Vector3(-.36, 1.42, .02), Vector3(.24, .16, .08), Vector3(.28, -.24, -.02)],
	"whip": [Vector3(0, .38, -.31), Vector3(0, .55, .20), Vector3(0, .64, .42), Vector3(.07, .31, .68), Vector3(-.38, .62, -.18), Vector3(.235, .14, .11), Vector3(.27, -.12, -.19)],
	"tuck": [Vector3(0, .10, -.18), Vector3(0, .30, .16), Vector3(0, .22, .34), Vector3(.14, .02, .30), Vector3(-.14, .02, .30), Vector3(.16, .06, .16), Vector3(.14, -.10, -.10)],
}
static var _mesh: ArrayMesh

var v := PackedVector3Array()
var nr := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var ix := PackedInt32Array()

static func get_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	_mesh = ArrayMesh.new()
	_mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var base := JockeyMesh.new()
	base._pose(POSES["cruise"])
	var shapes: Array[Array] = []
	for s in SHAPES:
		_mesh.add_blend_shape(s)
		var p := JockeyMesh.new()
		p._pose(POSES[s])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.v
		a[Mesh.ARRAY_NORMAL] = p.nr
		shapes.append(a)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = base.v
	arr[Mesh.ARRAY_NORMAL] = base.nr
	arr[Mesh.ARRAY_COLOR] = base.col
	arr[Mesh.ARRAY_TEX_UV] = base.uv
	arr[Mesh.ARRAY_INDEX] = base.ix
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes)
	_mesh.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2.4))
	return _mesh

func _pose(p: Array) -> void:
	var hip: Vector3 = p[0]
	var sh: Vector3 = p[1]
	var head: Vector3 = p[2]
	for s in [1.0, -1.0]:
		var m := Vector3(s, 1, 1)
		var h := hip + Vector3(.08 * s, -.01, 0)
		var kn: Vector3 = p[5] * m
		var ft: Vector3 = p[6] * m
		_tube(h, kn, .085, .062, 13)
		_tube(kn, kn.lerp(ft, .3), .060, .056, 13)
		_tube(kn.lerp(ft, .25), ft, .056, .042, 15)
		_tube(ft, ft + Vector3(0, -.03, .15), .040, .032, 15)
		var a := sh + Vector3(.15 * s, -.01, 0)
		var hd: Vector3 = p[3] if s > 0 else p[4]
		var el := a.lerp(hd, .5) + Vector3(.10 * s, -.05, -.05)
		_tube(a, el, .058, .045, 11)
		_tube(el, hd, .045, .034, 11)
		_tube(hd, hd + Vector3(-.01 * s, -.01, .05), .036, .032, 14)
		if s < 0:      # 鞭子
			_tube(hd, hd + (Vector3(0, .1, -.5) if hd.y < .5 else Vector3(-.12, .25, -.42)), .009, .006, 17)
	_tube(hip, sh, .120, .115, 10, 1.45, 12)
	_tube(sh, sh.lerp(head, .6), .055, .05, 14)
	var fw := Vector3(0, -.1, 1).normalized()
	_tube(head - fw * .012, head + fw * .022, .088, .080, 14)
	var up := Vector3(0, 1, .1).normalized()
	_tube(head + up * .038 - fw * .055, head + up * .040 + fw * .030, .106, .100, 12, 1.0, 10)
	_tube(head + up * .022 + fw * .10, head + up * .018 + fw * .155, .055, .040, 12, 1.5)
	_tube(head + fw * .066 - Vector3(.045, 0, 0), head + fw * .066 + Vector3(.045, 0, 0), .034, .034, 18, 1.0, 6)

func _tube(a: Vector3, b: Vector3, ra: float, rb: float, part: int, wx := 1.0, seg := 8) -> void:
	var d := b - a
	var L := maxf(d.length(), .001)
	d /= L
	var x := Vector3.RIGHT - d * d.x
	if x.length() < .15:
		x = Vector3.BACK - d * d.z
	x = x.normalized()
	var y := d.cross(x)
	var rings := [[-ra, ra * .02, -1.0, 0.0], [-ra * .6, ra * .8, -.6, .8], [0.0, ra, 0.0, 1.0], [L, rb, 0.0, 1.0], [L + rb * .6, rb * .8, .6, .8], [L + rb, rb * .02, 1.0, 0.0]]
	var b0 := v.size()
	for r in rings.size():
		var g: Array = rings[r]
		for q in seg + 1:
			var an := TAU * q / seg
			v.append(a + d * g[0] + (x * cos(an) * wx + y * sin(an)) * g[1])
			nr.append(((x * cos(an) / wx + y * sin(an)).normalized() * g[3] + d * g[2]).normalized())
			col.append(Color(part / 255.0, 0, 0, 0))
			uv.append(Vector2(float(q) / seg, float(r) / (rings.size() - 1)))
	for r in rings.size() - 1:
		for q in seg:
			var i := b0 + r * (seg + 1) + q
			var j := i + seg + 1
			ix.append_array([i, j, i + 1, i + 1, j, j + 1])
