@tool
class_name PsxAwning
extends RefCounted
## The awning retract geometry (S5, psx-pipeline step 10a): static helpers for PsxBuildingPiece. An awning is the
## crank bracket (a child mesh with psx_interact "crank": Kit_AwningBracket_L), the canvases (psx_retract:
## Kit_AwningCanvas_*) and the other bracket on one roller line (PsxBuildingPiece.awning_pieces()). `extended`
## (0 = rolled up, 1 = fully out) moves them together:
## - canvas: its origin is the roller axis; the cloth (the tinted surface) is pulled along the roller -> front bar
##   line toward the roller (vertices at fraction t of the way move by (1 - e) x t x D, D = roller -> front bar);
##   the front bar (frame vertices away from the roller) moves by (1 - e) x D; the roller stays. At 0 the cloth is
##   gone onto the roller and the bar sits on it.
## - valance (the canvas's psx_wind child): hangs from the front bar (moved with it) and rolls up with the cloth (its
##   height x e, hidden below 1 %); its wind sway x e (PsxClothWind.amount).
## - bracket: the folding arm (vertices more than ARM_FROM from the wall) turns and shortens about its shoulder so
##   its end stays on the front bar (same D as the canvases); the wall plate and the roller boss stay.
## - boxes: the canvas and bracket boxes shrink toward the roller with the front bar (PsxBuilding.refresh_boxes).
## Pieces at e = 1 share the kit mesh; below 1 each piece has its own ArrayMesh, rebuilt on every change (a canvas has
## 100 vertices: cheap, and only while the crank turns).

## Bracket vertices farther than this from the wall (piece z, metres) belong to the folding arm.
const ARM_FROM := 0.2
## Canvas frame vertices within this distance of the roller axis are the roller (they stay).
const ROLLER_R := 0.1
## The shortest box side left when rolled up (metres).
const MIN_BOX := 0.08

static var _reach: Dictionary = {}         # Mesh -> Vector2 D (y, z)


## Whether a surface material is the awning cloth (the tinted canvas / valance material: extra psx_tint).
static func is_cloth(m: Material) -> bool:
	return m != null and PsxBuilding._extras(m).has("psx_tint")


## D (y, z in the piece's space): from the roller axis (the canvas origin) to the front bar of canvas mesh `m`
## (the middle of its frame vertices away from the roller; without any, the far end of the cloth).
static func reach_of(m: Mesh) -> Vector2:
	if m == null:
		return Vector2.ZERO
	if _reach.has(m):
		return _reach[m]
	var sum := Vector2.ZERO
	var n := 0
	var far := Vector2.ZERO
	for s in m.get_surface_count():
		var vs: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var cloth := is_cloth(m.surface_get_material(s))
		for v in vs:
			var p := Vector2(v.y, v.z)
			if cloth:
				if p.length() > far.length():
					far = p
			elif p.length() > ROLLER_R:
				sum += p
				n += 1
	var d := sum / n if n > 0 else far
	_reach[m] = d
	return d


## Rebuild `out` from `src` with every vertex (and normal / tangent) passed through `fn(v: Vector3, cloth: bool) ->
## [Vector3 v', Basis turn]` (turn: the rotation of normals; identity for pure moves).
static func _rebuild(src: Mesh, out: ArrayMesh, fn: Callable) -> void:
	out.clear_surfaces()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var cloth := is_cloth(src.surface_get_material(s))
		var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ns = arrays[Mesh.ARRAY_NORMAL]
		var ts = arrays[Mesh.ARRAY_TANGENT]
		for i in vs.size():
			var r: Array = fn.call(vs[i], cloth)
			vs[i] = r[0]
			var turn: Basis = r[1]
			if turn != Basis.IDENTITY:
				if ns is PackedVector3Array and i < (ns as PackedVector3Array).size():
					ns[i] = turn * (ns[i] as Vector3)
				if ts is PackedFloat32Array and i * 4 + 3 < (ts as PackedFloat32Array).size():
					var t := turn * Vector3(ts[i * 4], ts[i * 4 + 1], ts[i * 4 + 2])
					ts[i * 4] = t.x
					ts[i * 4 + 1] = t.y
					ts[i * 4 + 2] = t.z
		arrays[Mesh.ARRAY_VERTEX] = vs
		if ns is PackedVector3Array:
			arrays[Mesh.ARRAY_NORMAL] = ns
		if ts is PackedFloat32Array:
			arrays[Mesh.ARRAY_TANGENT] = ts
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays)
		out.surface_set_material(s, src.surface_get_material(s))
		out.surface_set_name(s, src.surface_get_name(s))


## A canvas mesh at extension `e` (0..1) into `out`.
static func retract_canvas(src: Mesh, e: float, out: ArrayMesh) -> void:
	var d := reach_of(src)
	var dd := maxf(d.length_squared(), 1e-6)
	var k := 1.0 - clampf(e, 0.0, 1.0)
	_rebuild(src, out, func(v: Vector3, cloth: bool) -> Array:
		var p := Vector2(v.y, v.z)
		var t := 0.0
		if cloth:
			t = clampf(p.dot(d) / dd, 0.0, 1.0)      # the cloth: its share of the way from the roller
		elif p.length() > ROLLER_R:
			t = 1.0                                  # the front bar
		var m := d * (k * t)
		return [Vector3(v.x, v.y - m.x, v.z - m.y), Basis.IDENTITY])


## A bracket mesh at extension `e` into `out`; `d` = the canvases' roller -> front bar vector (same axes).
static func retract_bracket(src: Mesh, e: float, d: Vector2, out: ArrayMesh) -> void:
	var arm := arm_of(src, d)
	if arm.is_empty():
		_rebuild(src, out, func(v: Vector3, _c: bool) -> Array: return [v, Basis.IDENTITY])
		return
	var a: Vector2 = arm["shoulder"]
	var f: Vector2 = arm["front"]
	var u := f - a
	var u2 := (f - d * (1.0 - clampf(e, 0.0, 1.0))) - a
	if u2.length() < 0.03:
		u2 = u.normalized() * 0.03
	var ang := u.angle_to(u2)                        # in the (y, z) plane: a turn about the piece's x axis
	var turn := Basis(Vector3(1, 0, 0), ang)         # (y, z) plane: a positive angle turns +y toward +z = about +x
	var uu := maxf(u.length_squared(), 1e-6)
	_rebuild(src, out, func(v: Vector3, _c: bool) -> Array:
		if v.z <= ARM_FROM:
			return [v, Basis.IDENTITY]
		var w := Vector2(v.y, v.z) - a
		var along := w.dot(u) / uu
		var perp := (w - u * along).rotated(ang)
		var p := a + u2 * along + perp
		return [Vector3(v.x, p.x, p.y), turn])


## The folding arm of a bracket mesh: {"front": the middle of its far end (y, z), "shoulder": where its line meets
## the wall (z = 0.04)}; {} if the mesh has no arm.
static func arm_of(src: Mesh, d: Vector2 = Vector2.ZERO) -> Dictionary:
	var zmax := -INF
	var pts: Array[Vector2] = []
	for s in src.get_surface_count():
		for v in (src.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if v.z > ARM_FROM:
				pts.append(Vector2(v.y, v.z))
				zmax = maxf(zmax, v.z)
	if pts.size() < 2:
		return {}
	var f := Vector2.ZERO
	var fn := 0
	var c := Vector2.ZERO
	for p in pts:
		c += p
		if p.y >= zmax * 0.9:
			f += p
			fn += 1
	c /= pts.size()
	f = f / fn if fn > 0 else pts[0]
	var a := Vector2(f.x, 0.04)
	if absf(c.y - f.y) > 0.01:
		a = f + (c - f) * ((0.04 - f.y) / (c.y - f.y))
	return {"front": f, "shoulder": a}


## A box ({"size", "center", "xf", "name"} in the piece's space) at extension `e`: its far low corner (front, bottom)
## moves with the front bar by (1 - e) x d; at least MIN_BOX on each side.
static func retract_box(b: Dictionary, e: float, d: Vector2) -> Dictionary:
	var size: Vector3 = b["size"]
	var c: Vector3 = b["center"]
	var lo := c - size / 2.0
	var hi := c + size / 2.0
	var k := 1.0 - clampf(e, 0.0, 1.0)
	var ylo := minf(lo.y - d.x * k, hi.y - MIN_BOX)
	var zhi := maxf(hi.z - d.y * k, lo.z + MIN_BOX)
	ylo = maxf(ylo, lo.y)
	zhi = minf(zhi, hi.z)
	var n_lo := Vector3(lo.x, ylo, lo.z)
	var n_hi := Vector3(hi.x, hi.y, zhi)
	var out := b.duplicate()
	out["size"] = n_hi - n_lo
	out["center"] = (n_hi + n_lo) / 2.0
	out["xf"] = Transform3D(Basis(), out["center"])
	return out
