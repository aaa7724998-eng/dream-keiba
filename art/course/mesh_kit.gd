class_name MeshKit
extends RefCounted
## 建築與植物共用的簡易網格工具。法線一律由頂點順序算出，著色器用 cull_disabled，左右回場地鏡射後仍正確。
var xf := Transform3D.IDENTITY
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _k := PackedVector2Array()

func _put(p: Vector3, n: Vector3, c: Color, uv: Vector2, kind: int) -> void:
	_v.append(xf * p); _n.append((xf.basis * n).normalized()); _c.append(c); _u.append(uv); _k.append(Vector2(kind, 0))
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, kind := 0, uv: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]) -> void:
	var n := (c - a).cross(b - a); _put(a, n, col, uv[0], kind); _put(b, n, col, uv[1], kind); _put(c, n, col, uv[2], kind)
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind := 0, uv: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]) -> void:
	tri(a, b, c, col, kind, [uv[0], uv[1], uv[2]]); tri(a, c, d, col, kind, [uv[0], uv[2], uv[3]])
func box(at: Vector3, size: Vector3, col: Color, kind := 0) -> void:
	var h := size * .5
	for ax in 3:
		var u := Vector3.ZERO; var v := Vector3.ZERO; var w := Vector3.ZERO; u[(ax + 1) % 3] = h[(ax + 1) % 3]; v[(ax + 2) % 3] = h[(ax + 2) % 3]; w[ax] = h[ax]
		quad(at + w - u - v, at + w - u + v, at + w + u + v, at + w + u - v, col, kind); quad(at - w - u - v, at - w + u - v, at - w + u + v, at - w - u + v, col, kind)
func tube(pts: Array, r: float, sides: int, col: Color, kind := 0) -> void:
	var rings := []; var len := 0.0
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized(); var x := d.cross(Vector3.RIGHT if absf(d.y) > .9 else Vector3.UP).normalized(); var y := x.cross(d)
		if i > 0: len += (pts[i] - pts[i - 1]).length()
		var ring := []
		for s in sides: var a := TAU * s / sides; var n := x * cos(a) + y * sin(a); ring.append([pts[i] + n * r, n, Vector2(float(s) / sides, len)])
		rings.append(ring)
	for i in rings.size() - 1:
		for s in sides:
			var a: Array = rings[i][s]; var b: Array = rings[i][(s + 1) % sides]; var c: Array = rings[i + 1][(s + 1) % sides]; var d: Array = rings[i + 1][s]
			for q in [a, b, c, a, c, d]: _put(q[0], q[1], col, q[2], kind)
func disc(at: Vector3, r: float, thick: float, col: Color) -> void:
	for s in 24:
		var a := TAU * s / 24; var b := TAU * (s + 1) / 24; var p := Vector3(cos(a), sin(a), 0) * r; var q := Vector3(cos(b), sin(b), 0) * r; var z := Vector3(0, 0, thick * .5)
		tri(at + z, at + q + z, at + p + z, col); tri(at - z, at + p - z, at + q - z, col); quad(at + p + z, at + q + z, at + q - z, at + p - z, col)
## 樹葉團：頂點往外的平滑法線，越低越暗
func blob(at: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, mid: float, top: float, rough: float, kind := 0) -> void:
	const L := 7; const R := 4; var g := []; var core := Vector3(0, mid * .8, 0)
	for i in R + 1:
		var row := []; var th := PI * i / R
		for j in L:
			var ph := TAU * (j + .5 * (i % 2)) / L; var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)); var p := at + d * r * (1.0 + rng.randf_range(-rough, rough) * float(i > 0 and i < R))
			var k := clampf(.50 + .62 * (p.y - mid * .62) / (top - mid * .62), .40, 1.15); row.append([p, (d * .55 + (p - core).normalized() * .6).normalized(), Color(col.r * k, col.g * k, col.b * k, clampf(p.y / top, .05, 1.))])
		if i == 0 or i == R: for j in L: row[j] = row[0]
		g.append(row)
	for i in R:
		for j in L:
			var j2 := (j + 1) % L; var o := i % 2
			var A: Array = g[i][j]; var B: Array = g[i][j2]; var C: Array = g[i + 1][j]; var D: Array = g[i + 1][j2]
			var T := [[A, B, C], [B, D, C]] if o == 1 else [[A, B, D], [A, D, C]]
			if o == 0: T = [[A, D, C], [A, B, D]] if i > 0 else [[A, D, C]]
			elif i == R - 1: T = [[A, B, C]]
			for t in T:
				# Godot 正面為順時針
				var w: Array = t if (t[1][0] - t[0][0]).cross(t[2][0] - t[0][0]).dot(t[0][0] + t[1][0] + t[2][0] - at * 3.0) < 0.0 else [t[0], t[2], t[1]]
				for q in w: _put(q[0], q[1], q[2], Vector2.ZERO, kind)
func commit() -> ArrayMesh:
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = _v; arr[Mesh.ARRAY_NORMAL] = _n; arr[Mesh.ARRAY_COLOR] = _c; arr[Mesh.ARRAY_TEX_UV] = _u; arr[Mesh.ARRAY_TEX_UV2] = _k
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
