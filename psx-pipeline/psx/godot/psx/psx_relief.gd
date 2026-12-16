@tool
class_name PsxRelief
extends RefCounted
## Material relief for surfaces made in code (user rule 2026-12-16; psx-pipeline:detailing "Material relief"): the
## geometry follows what the texture shows. Mortar, joints, chamfers and recesses are cut INTO a box: its outer faces
## and its bounds stay on the box (the grid, sockets and decals still line up) and the collision stays the plain box
## (walking and physics do not change). The texture and its normal map lie on the cuts: the mesh UVs follow the
## texture so the mortar pixels sit exactly in the cuts.
## - Brick and block layouts are READ FROM THE TEXTURE (`layout_of`): dark rows = mortar courses, dark columns per
##   course = head joints (course height, brick length, bond offset and mortar width in px at 64 px/m).
## - Builders (each returns an ArrayMesh with explicit UVs in texture tiles, normals and tangents, centred like a
##   BoxMesh): `brick_box` (PsxBrickWall), `slab_floor`, `kerb`, `stand`, `ribbed_plate`. The PsxKit wrappers pick
##   the material (PsxKit.surface_material(..., triplanar false)).
## - Values: PsxReliefPreset (res://psx/presets/relief.tres). Per-surface data in res://textures/surfaces/surfaces.json
##   "relief" (kind; stand bolt and ramp rib positions in px).
## The built mesh carries the meta "psx_relief": {cuts: [[local pos, uv], ...] (one per cut cell: mortar, joint,
## groove, recess), faces: [[local pos, uv], ...] (brick / slab face points: centre and 0.5 px inside each corner),
## bricks: n} for tests and tools.

const PX_PER_M := 64.0
const PRESET := "res://psx/presets/relief.tres"
const EPS := 1e-6
static var _layouts: Dictionary = {}
static var _images: Dictionary = {}


static func preset() -> PsxReliefPreset:
	var p := PsxTuning.live(PRESET) as PsxReliefPreset
	return p if p != null else PsxReliefPreset.new()


# ------------------------------------------------------------------------------------------------ mesh builder
## Accumulates planar polygons (positions, normals, tangents, UVs) and the test samples.
class Mesher:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var cuts: Array = []
	var faces: Array = []
	var bricks := 0

	## A planar convex polygon (3+ points) facing n; the winding is made clockwise from the front (Godot).
	func poly(p: Array, uv: Array, n: Vector3) -> void:
		var c := p.size()
		var tg := PsxRelief.tangent_of(p, uv, n)
		var t3: Vector3 = tg[0]
		var w: float = tg[1]
		var base := pos.size()
		var flip: bool = ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).dot(n) > 0.0
		for i in c:
			pos.append(p[i]); nrm.append(n); uvs.append(uv[i])
			tan.append(t3.x); tan.append(t3.y); tan.append(t3.z); tan.append(w)
		for k in range(1, c - 1):
			if flip:
				idx.append(base); idx.append(base + k + 1); idx.append(base + k)
			else:
				idx.append(base); idx.append(base + k); idx.append(base + k + 1)

	func commit(mat: Material) -> ArrayMesh:
		var m := ArrayMesh.new()
		if pos.is_empty():
			return m
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_TANGENT] = tan
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if mat != null:
			m.surface_set_material(0, mat)
		m.set_meta("psx_relief", {"cuts": cuts, "faces": faces, "bricks": bricks})
		return m


## The tangent (dP/du, orthogonal to n) and the binormal sign of a planar polygon (Godot's convention: binormal =
## cross(n, t) x sign points toward decreasing v, as SurfaceTool.generate_tangents gives). Constant UV: any tangent.
static func tangent_of(p: Array, uv: Array, n: Vector3) -> Array:
	var e1: Vector3 = (p[1] as Vector3) - p[0]
	var e2: Vector3 = (p[2] as Vector3) - p[0]
	var d1: Vector2 = (uv[1] as Vector2) - uv[0]
	var d2: Vector2 = (uv[2] as Vector2) - uv[0]
	var det := d1.x * d2.y - d2.x * d1.y
	if absf(det) < 1e-12:
		var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		return [t, 1.0]
	var r := 1.0 / det
	var tu := (e1 * d2.y - e2 * d1.y) * r
	var bv := (e2 * d1.x - e1 * d2.x) * r
	tu = (tu - n * n.dot(tu))
	if tu.length() < 1e-9:
		tu = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)
	tu = tu.normalized()
	return [tu, 1.0 if n.cross(tu).dot(-bv) >= 0.0 else -1.0]


# ------------------------------------------------------------------------------------------------ relief face
## A face: corner o (s = t = 0), unit axes s and t in its plane, outward normal n, size w x h (m), and its UV map
## uv(s, t) = uv0 + du * s + dv * t (texture tiles).
static func make_face(o: Vector3, s: Vector3, t: Vector3, n: Vector3, w: float, h: float, uv0: Vector2, du: Vector2, dv: Vector2) -> Dictionary:
	return {"o": o, "s": s, "t": t, "n": n, "w": w, "h": h, "uv0": uv0, "du": du, "dv": dv}


static func _p(f: Dictionary, s: float, t: float, d: float) -> Vector3:
	return (f["o"] as Vector3) + (f["s"] as Vector3) * s + (f["t"] as Vector3) * t + (f["n"] as Vector3) * d


static func face_uv(f: Dictionary, s: float, t: float) -> Vector2:
	return (f["uv0"] as Vector2) + (f["du"] as Vector2) * s + (f["dv"] as Vector2) * t


## One face of rectangular relief: `regions` = [{r: Rect2 (s, t), d: depth (<= 0, along -n), kind: "face" | "cut" |
## "bolt", off: Vector2 (uv offset, optional), flat: Vector2 (one uv for the whole region, optional)}], later ones
## over earlier ones; the rest of the face is `base` ({d, kind, flat}). Cells of one region merge along rows; walls
## join cells of different depth (the deeper cell's texture: its mortar pixels). The face border has no walls: the
## neighbouring faces of the box close it.
static func face(m: Mesher, f: Dictionary, regions: Array, base: Dictionary) -> void:
	var w: float = f["w"]
	var h: float = f["h"]
	if w <= EPS or h <= EPS:
		return
	var infos: Array = [base]
	var rects: Array = [Rect2(0, 0, w, h)]
	var xs := PackedFloat64Array([0.0, w])
	var ys := PackedFloat64Array([0.0, h])
	for r in regions:
		var rc: Rect2 = (r["r"] as Rect2).intersection(Rect2(0, 0, w, h))
		if rc.size.x <= EPS or rc.size.y <= EPS:
			continue
		infos.append(r)
		rects.append(rc)
		xs.append(rc.position.x); xs.append(rc.end.x)
		ys.append(rc.position.y); ys.append(rc.end.y)
	xs = _uniq(xs)
	ys = _uniq(ys)
	var nx := xs.size() - 1
	var ny := ys.size() - 1
	var grid := PackedInt32Array()
	grid.resize(nx * ny)
	grid.fill(0)
	for ri in range(1, rects.size()):
		var rc: Rect2 = rects[ri]
		var i0 := _find(xs, rc.position.x)
		var i1 := _find(xs, rc.end.x)
		var j0 := _find(ys, rc.position.y)
		var j1 := _find(ys, rc.end.y)
		for j in range(j0, j1):
			for i in range(i0, i1):
				grid[j * nx + i] = ri
		var info: Dictionary = infos[ri]
		if String(info.get("kind", "")) == "face":
			_face_samples(m, f, rc, info)
	var dep := PackedFloat64Array()
	for info in infos:
		dep.append(float(info.get("d", 0.0)))
	# cells, merged along rows
	for j in ny:
		var i := 0
		while i < nx:
			var id := grid[j * nx + i]
			var k := i
			while k + 1 < nx and grid[j * nx + k + 1] == id:
				k += 1
			var s0 := xs[i]; var s1 := xs[k + 1]; var t0 := ys[j]; var t1 := ys[j + 1]
			var d := dep[id]
			var info: Dictionary = infos[id]
			m.poly([_p(f, s0, t0, d), _p(f, s1, t0, d), _p(f, s1, t1, d), _p(f, s0, t1, d)],
				[_uv(f, info, s0, t0), _uv(f, info, s1, t0), _uv(f, info, s1, t1), _uv(f, info, s0, t1)], f["n"])
			if String(info.get("kind", "")) == "cut":
				var sm := (s0 + s1) / 2.0; var tm := (t0 + t1) / 2.0
				m.cuts.append([_p(f, sm, tm, d), _uv(f, info, sm, tm)])
			i = k + 1
	# walls across s (at xs[i + 1], between columns i and i + 1), merged along t
	for i in range(nx - 1):
		var j := 0
		while j < ny:
			var a := grid[j * nx + i]
			var b := grid[j * nx + i + 1]
			if is_equal_approx(dep[a], dep[b]):
				j += 1
				continue
			var k := j
			while k + 1 < ny and grid[(k + 1) * nx + i] == a and grid[(k + 1) * nx + i + 1] == b:
				k += 1
			_wall(m, f, true, xs[i + 1], ys[j], ys[k + 1], a, b, infos, dep, minf(xs[i + 1] - xs[i], xs[i + 2] - xs[i + 1]))
			j = k + 1
	# walls across t (at ys[j + 1], between rows j and j + 1), merged along s
	for j in range(ny - 1):
		var i := 0
		while i < nx:
			var a := grid[j * nx + i]
			var b := grid[(j + 1) * nx + i]
			if is_equal_approx(dep[a], dep[b]):
				i += 1
				continue
			var k := i
			while k + 1 < nx and grid[j * nx + k + 1] == a and grid[(j + 1) * nx + k + 1] == b:
				k += 1
			_wall(m, f, false, ys[j + 1], xs[i], xs[k + 1], a, b, infos, dep, minf(ys[j + 1] - ys[j], ys[j + 2] - ys[j + 1]))
			i = k + 1


## A wall at `at` (s when across_s, else t) from u0 to u1 along the other axis, between cell a (lower side) and b.
static func _wall(m: Mesher, f: Dictionary, across_s: bool, at: float, u0: float, u1: float, a: int, b: int, infos: Array, dep: PackedFloat64Array, cell: float) -> void:
	var da := dep[a]; var db := dep[b]
	var deeper_b := db < da
	var deep := b if deeper_b else a
	var sgn := 1.0 if deeper_b else -1.0               # the deeper cell lies on the + side when it is b
	var eps := minf(0.002, cell * 0.4) * sgn
	var info: Dictionary = infos[deep]
	var axis: Vector3 = (f["s"] if across_s else f["t"]) as Vector3
	var n := axis * sgn                                 # the wall faces the deeper cell (the groove)
	var p: Array = []
	var uv: Array = []
	for e in [[u0, da], [u1, da], [u1, db], [u0, db]]:
		var s: float = at if across_s else e[0]
		var t: float = e[0] if across_s else at
		p.append(_p(f, s, t, e[1]))
		uv.append(_uv(f, info, s + (eps if across_s else 0.0), t + (0.0 if across_s else eps)))
	m.poly(p, uv, n)


static func _uv(f: Dictionary, info: Dictionary, s: float, t: float) -> Vector2:
	if info.has("flat"):
		return info["flat"]
	return face_uv(f, s, t) + (info.get("off", Vector2.ZERO) as Vector2)


## Test samples of a brick / slab face: its centre and 0.5 px inside each corner (local position, uv).
static func _face_samples(m: Mesher, f: Dictionary, rc: Rect2, info: Dictionary) -> void:
	m.bricks += 1
	var d := float(info.get("d", 0.0))
	var px := 0.5 / PX_PER_M
	var pts := [rc.get_center()]
	if rc.size.x > 2.0 * px and rc.size.y > 2.0 * px:
		pts += [rc.position + Vector2(px, px), Vector2(rc.end.x - px, rc.position.y + px), rc.end - Vector2(px, px), Vector2(rc.position.x + px, rc.end.y - px)]
	for q in pts:
		m.faces.append([_p(f, q.x, q.y, d), _uv(f, info, q.x, q.y)])


static func _uniq(a: PackedFloat64Array) -> PackedFloat64Array:
	a.sort()
	var out := PackedFloat64Array()
	for v in a:
		if out.is_empty() or v - out[out.size() - 1] > EPS:
			out.append(v)
	return out


static func _find(a: PackedFloat64Array, v: float) -> int:
	var i := a.bsearch(v)
	if i > 0 and absf(a[i - 1] - v) <= EPS * 2.0:
		return i - 1
	return mini(i, a.size() - 1)


# ------------------------------------------------------------------------------------------------ texture layout
## The image of a texture (cached; headless runs read the PNG file when the texture has no CPU copy).
static func image_of(path: String) -> Image:
	if _images.has(path):
		return _images[path]
	var img: Image = null
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			img = tex.get_image()
	if (img == null or img.is_empty()) and FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGB8)
	_images[path] = img
	return img


## The brick / block / slab layout painted in a texture (cached per path), in px: {size: Vector2 (px), mortar_rows:
## [[y0, y1]] (dark rows), courses: [{y0, y1 (brick rows [y0, y1)), joints: [[x0, x1]] (dark columns of the course),
## above / below: the mortar band widths}], mortar_px (the first mortar band), course_px, brick_px (the first course's
## longest brick), offset_px (head-joint shift from one course to the next), mortar_uv (the centre of a mortar pixel),
## threshold (luminance 0..1 below which a pixel is mortar)}. {} if the texture shows no courses.
static func layout_of(path: String) -> Dictionary:
	if _layouts.has(path):
		return _layouts[path]
	var lay := detect_layout(image_of(path))
	_layouts[path] = lay
	return lay


static func detect_layout(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	var w := img.get_width()
	var h := img.get_height()
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			lum[y * w + x] = (c.r + c.g + c.b) / 3.0
	var rows := PackedFloat32Array()
	for y in h:
		var sum := 0.0
		for x in w:
			sum += lum[y * w + x]
		rows.append(sum / w)
	var sorted := rows.duplicate()
	sorted.sort()
	var lo := sorted[0]
	var med := sorted[sorted.size() / 2]
	if med - lo < 0.03:
		return {}
	var thr := lo + 0.35 * (med - lo)
	var bands := _bands(rows, thr)
	if bands.is_empty() or bands.size() >= h:
		return {}
	var courses: Array = []
	for bi in bands.size():
		var b0: Array = bands[bi]
		var b1: Array = bands[(bi + 1) % bands.size()]
		var y0: int = b0[1]
		var y1: int = int(b1[0]) + (h if bi + 1 >= bands.size() else 0)
		if y1 <= y0:
			continue
		var cols := PackedFloat32Array()
		for x in w:
			var sum := 0.0
			for y in range(y0, y1):
				sum += lum[(y % h) * w + x]
			cols.append(sum / (y1 - y0))
		var joints := _bands(cols, thr)
		courses.append({"y0": y0, "y1": y1, "joints": joints, "above": int(b0[1]) - int(b0[0]), "below": int(b1[1]) - int(b1[0])})
	if courses.is_empty():
		return {}
	var lay := {"size": Vector2(w, h), "mortar_rows": bands, "courses": courses, "threshold": thr}
	var mb: Array = bands[0]
	lay["mortar_px"] = float(int(mb[1]) - int(mb[0]))
	lay["course_px"] = float(int(courses[0]["y1"]) - int(courses[0]["y0"]))
	lay["mortar_uv"] = Vector2(w / 2.0 + 0.5 if (courses[0]["joints"] as Array).is_empty() else _first_brick_mid(courses[0], w), (float(mb[0]) + float(mb[1])) / 2.0) / Vector2(w, h)
	lay["brick_px"] = _longest_brick(courses[0], w)
	lay["offset_px"] = 0.0
	if courses.size() > 1 and not (courses[0]["joints"] as Array).is_empty() and not (courses[1]["joints"] as Array).is_empty():
		var j0: Array = courses[0]["joints"][0]
		var j1: Array = courses[1]["joints"][0]
		var pitch: float = lay["brick_px"] + float(int(j0[1]) - int(j0[0]))
		lay["offset_px"] = fposmod(float(j1[0]) - float(j0[0]), pitch)
	return lay


## Runs of values below thr in a cyclic profile: [[start, end)] (end may pass the length when a run wraps).
static func _bands(v: PackedFloat32Array, thr: float) -> Array:
	var n := v.size()
	var out: Array = []
	var start := -1
	for i in n:
		if v[i] < thr:
			if start < 0:
				start = i
		elif start >= 0:
			out.append([start, i])
			start = -1
	if start >= 0:
		if not out.is_empty() and int(out[0][0]) == 0:
			out[0] = [start, int(out[0][1]) + n]     # wraps around: one band
			out.push_front(out.pop_back())
		else:
			out.append([start, n])
	return out


static func _bricks_of(course: Dictionary, w: int) -> Array:
	var j: Array = course["joints"]
	var out: Array = []
	if j.is_empty():
		return [[0.0, float(w), true]]                  # no head joints: one endless brick
	for k in j.size():
		var x0 := float(j[k][1])
		var x1 := float(j[(k + 1) % j.size()][0]) + (w if k + 1 >= j.size() else 0)
		if x1 > x0:
			out.append([x0, x1, false])
	return out


static func _longest_brick(course: Dictionary, w: int) -> float:
	var best := 0.0
	for b in _bricks_of(course, w):
		best = maxf(best, float(b[1]) - float(b[0]))
	return best


static func _first_brick_mid(course: Dictionary, w: int) -> float:
	var b: Array = _bricks_of(course, w)[0]
	return fposmod((float(b[0]) + float(b[1])) / 2.0, w)


# ------------------------------------------------------------------------------------------------ regions
## The bricks of a texture layout over a face, where the face's UV map puts them (bond "texture": continuous UVs).
## The face map must be axis-aligned (du only in u, dv only in v). joint_px >= 0 narrows every joint to that width
## in px (centred in the painted joint); < 0 keeps the painted width. depth: Callable() -> depth of the next brick.
static func layout_regions(f: Dictionary, lay: Dictionary, depth: Callable, joint_px: float = -1.0) -> Array:
	var out: Array = []
	var sz: Vector2 = lay["size"]
	var du: Vector2 = f["du"]
	var dv: Vector2 = f["dv"]
	var c0 := face_uv(f, 0, 0) * sz
	var c1 := face_uv(f, f["w"], f["h"]) * sz
	var pxr := Rect2(Vector2(minf(c0.x, c1.x), minf(c0.y, c1.y)), (c1 - c0).abs())
	var ty0 := int(floor(pxr.position.y / sz.y)) - 1
	var ty1 := int(ceil(pxr.end.y / sz.y)) + 1
	var tx0 := int(floor(pxr.position.x / sz.x)) - 1
	var tx1 := int(ceil(pxr.end.x / sz.x)) + 1
	for ty in range(ty0, ty1):
		for c in lay["courses"]:
			var ea := 0.0 if joint_px < 0.0 else maxf(0.0, (float(c["above"]) - joint_px) / 2.0)
			var eb := 0.0 if joint_px < 0.0 else maxf(0.0, (float(c["below"]) - joint_px) / 2.0)
			var py0 := float(c["y0"]) - ea + ty * sz.y
			var py1 := float(c["y1"]) + eb + ty * sz.y
			if py1 < pxr.position.y or py0 > pxr.end.y:
				continue
			var t0 := (py0 / sz.y - (f["uv0"] as Vector2).y) / dv.y
			var t1 := (py1 / sz.y - (f["uv0"] as Vector2).y) / dv.y
			var bricks := _bricks_of(c, int(sz.x))
			var jw := float(((c["joints"] as Array)[0] as Array)[1]) - float(((c["joints"] as Array)[0] as Array)[0]) if not (c["joints"] as Array).is_empty() else 0.0
			var ej := 0.0 if joint_px < 0.0 else maxf(0.0, (jw - joint_px) / 2.0)
			for tx in range(tx0, tx1):
				for b in bricks:
					var endless: bool = b[2]
					var px0 := float(b[0]) - (0.0 if endless else ej) + tx * sz.x
					var px1 := float(b[1]) + (0.0 if endless else ej) + tx * sz.x
					if px1 < pxr.position.x or px0 > pxr.end.x:
						continue
					var s0 := (px0 / sz.x - (f["uv0"] as Vector2).x) / du.x
					var s1 := (px1 / sz.x - (f["uv0"] as Vector2).x) / du.x
					var r := Rect2(minf(s0, s1), minf(t0, t1), absf(s1 - s0), absf(t1 - t0))
					if _sliver(f, r, sz):
						continue
					out.append({"r": r, "d": float(depth.call()), "kind": "face"})
	return out


## A brick / slab cut down by the face edge to less than one texture pixel: left out (the edge stays a joint).
static func _sliver(f: Dictionary, r: Rect2, sz: Vector2) -> bool:
	var rc := r.intersection(Rect2(0, 0, f["w"], f["h"]))
	return rc.size.x < 1.0 / (absf((f["du"] as Vector2).x) * sz.x) - EPS or rc.size.y < 1.0 / (absf((f["dv"] as Vector2).y) * sz.y) - EPS


## Bricks of a synthesized bond (RUNNING: every other course shifted by offset_px; STACK: no shift) over a wall face
## (t up from the bottom course), each brick textured with a whole brick of the texture (seeded pick) so its edges
## stay brick pixels and the mortar cells take one mortar pixel. params: course_px, brick_px, mortar_px, offset_px.
static func bond_regions(f: Dictionary, lay: Dictionary, params: Dictionary, stack: bool, rng: RandomNumberGenerator, depth: Callable) -> Array:
	var out: Array = []
	var sz: Vector2 = lay["size"]
	var ppm := absf((f["du"] as Vector2).x) * sz.x     # px per metre along s
	var cpx := float(params.get("course_px", lay["course_px"]))
	var bpx := float(params.get("brick_px", lay["brick_px"]))
	var mpx := float(params.get("mortar_px", lay["mortar_px"]))
	var opx := 0.0 if stack else float(params.get("offset_px", lay["offset_px"]))
	var ch := cpx / ppm
	var bl := bpx / ppm
	var pitch_t := (cpx + mpx) / ppm
	var pitch_s := (bpx + mpx) / ppm
	var w: float = f["w"]
	var h: float = f["h"]
	# source bricks: every brick of the texture, per course
	var src: Array = []
	for c in lay["courses"]:
		var list: Array = []
		for b in _bricks_of(c, int(sz.x)):
			list.append([float(b[0]), float(b[1]), float(c["y0"]), float(c["y1"])])
		src.append(list)
	var k := 0
	while k * pitch_t < h:
		var t0 := k * pitch_t
		var shift := fposmod(k * opx / ppm, pitch_s)
		var s := -shift
		var srcs: Array = src[k % src.size()]
		while s < w:
			var pick: Array = srcs[rng.randi_range(0, srcs.size() - 1)]
			var r := Rect2(s, t0, bl, ch)
			if _sliver(f, r, sz):
				s += pitch_s
				continue
			var du: Vector2 = f["du"]
			var dv: Vector2 = f["dv"]
			var corner := Vector2(pick[0] if du.x > 0.0 else pick[1], pick[3] if dv.y < 0.0 else pick[2]) / sz
			out.append({"r": r, "d": float(depth.call()), "kind": "face", "off": corner - face_uv(f, s, t0)})
			s += pitch_s
		k += 1
	return out


# ------------------------------------------------------------------------------------------------ builders
## A brick / block wall box (size x, y, z; centred), mortar cut into the two big faces (normal to the thinnest
## horizontal axis). bond: "texture" (the joints as painted), "running", "stack" (synthesized from the painted course
## height, brick length and mortar width; `params` overrides them). Courses start at the bottom edge (a brick bottom),
## the first head joint of the bottom course at the left end of the front face.
static func brick_box(size: Vector3, tex_path: String, tile: Vector2, rng: RandomNumberGenerator, bond: String = "texture", params: Dictionary = {}, pr: PsxReliefPreset = null) -> Mesher:
	if pr == null:
		pr = preset()
	var m := Mesher.new()
	var lay := layout_of(tex_path)
	var thin_x := size.x < size.z
	var faces := _box_faces(size, tile)
	var depth_m := pr.f("mortar_depth")
	var var_m := pr.f("brick_variation")
	var jw := pr.f("joint_width")
	var brick_depth := func() -> float: return -var_m + rng.randf_range(-var_m, var_m)
	for f in faces:
		var n: Vector3 = f["n"]
		var big := (thin_x and absf(n.x) > 0.5) or (not thin_x and absf(n.z) > 0.5)
		if not big or lay.is_empty():
			face(m, f, [], {"d": 0.0, "kind": "plain"})
			continue
		_anchor_courses(f, lay)
		var regions: Array
		if bond == "texture":
			regions = layout_regions(f, lay, brick_depth, jw * PX_PER_M if jw > 0.0 else -1.0)
			face(m, f, regions, {"d": -depth_m, "kind": "cut"})
		else:
			var p := params.duplicate()
			if jw > 0.0:
				p["mortar_px"] = jw * PX_PER_M
			regions = bond_regions(f, lay, p, bond == "stack", rng, brick_depth)
			face(m, f, regions, {"d": -depth_m, "kind": "cut", "flat": lay["mortar_uv"]})
	return m


## Set a wall face's UV origin so t = 0 (the box bottom) is the top edge of a mortar row (the bottom course starts
## there) and s = 0 the end of the first head joint of that course.
static func _anchor_courses(f: Dictionary, lay: Dictionary) -> void:
	var sz: Vector2 = lay["size"]
	var band: Array = lay["mortar_rows"][0]
	var v0 := float(band[0]) / sz.y
	var u0 := 0.0
	for c in lay["courses"]:
		if int(c["y1"]) % int(sz.y) == int(band[0]) % int(sz.y) and not (c["joints"] as Array).is_empty():
			u0 = float(c["joints"][0][1]) / sz.x
	f["uv0"] = Vector2(u0, v0)          # v decreases upward (dv.y < 0): the course above the band runs up from t = 0


## The six faces of a centred box with their UV maps (texture tiles; side faces: u to the right as seen from outside,
## v down from the top edge; top / bottom: u along +x, v along +z).
static func _box_faces(size: Vector3, tile: Vector2) -> Array:
	var half := size / 2.0
	var out: Array = []
	for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var s := Vector3.UP.cross(n)
		var hs := absf(s.x) * half.x + absf(s.z) * half.z
		var hn := absf(n.x) * half.x + absf(n.z) * half.z
		out.append(make_face(n * hn - s * hs - Vector3.UP * half.y, s, Vector3.UP, n, hs * 2.0, size.y,
			Vector2(0.0, size.y / tile.y), Vector2(1.0 / tile.x, 0.0), Vector2(0.0, -1.0 / tile.y)))
	out.append(make_face(Vector3(-half.x, half.y, -half.z), Vector3.RIGHT, Vector3.BACK, Vector3.UP, size.x, size.z,
		Vector2.ZERO, Vector2(1.0 / tile.x, 0.0), Vector2(0.0, 1.0 / tile.y)))
	out.append(make_face(Vector3(-half.x, -half.y, -half.z), Vector3.RIGHT, Vector3.BACK, Vector3.DOWN, size.x, size.z,
		Vector2.ZERO, Vector2(1.0 / tile.x, 0.0), Vector2(0.0, 1.0 / tile.y)))
	return out


## A floor of 1 m slabs over rect (x, z in the parent's space; the mesh is centred on the rect centre, top at y = 0,
## `thickness` deep with side faces): the joints of the texture (tpl_floor_concrete_64: column 0, row 63) cut
## floor_joint_width wide and floor_joint_depth deep, each slab top up to 2 x slab_variation low (seeded). UVs are the
## parent-space (x, z) / tile, the same as the world triplanar map of a floor at the level origin.
static func slab_floor(rect: Rect2, tex_path: String, tile: Vector2, rng: RandomNumberGenerator, thickness: float = 0.2, pr: PsxReliefPreset = null) -> Mesher:
	if pr == null:
		pr = preset()
	var m := Mesher.new()
	var hx := rect.size.x / 2.0
	var hz := rect.size.y / 2.0
	var top := make_face(Vector3(-hx, 0, -hz), Vector3.RIGHT, Vector3.BACK, Vector3.UP, rect.size.x, rect.size.y,
		rect.position / tile, Vector2(1.0 / tile.x, 0.0), Vector2(0.0, 1.0 / tile.y))
	var lay := layout_of(tex_path)
	var var_s := pr.f("slab_variation")
	if lay.is_empty():
		face(m, top, [], {"d": 0.0, "kind": "plain"})
	else:
		var regions := layout_regions(top, lay, func() -> float: return -rng.randf_range(0.0, 2.0 * var_s), pr.f("floor_joint_width") * PX_PER_M)
		face(m, top, regions, {"d": -pr.f("floor_joint_depth"), "kind": "cut"})
	var sides := _box_faces(Vector3(rect.size.x, thickness, rect.size.y), tile)
	for i in 4:
		var f: Dictionary = sides[i]
		f["o"] = (f["o"] as Vector3) + Vector3(0, -thickness / 2.0, 0)
		face(m, f, [], {"d": 0.0, "kind": "plain"})
	return m


## A kerb (size; centred; the long side along x or z, whichever is longer): the two long top edges chamfered by
## kerb_chamfer (at most a third of the width or height). Kerb texture (tpl_kerb_concrete_64x16: 1 x 0.25 m, row 0
## the top arris): u along the kerb, v down from the chamfer's top edge on the sides, from both top edges to the
## middle on the top.
static func kerb(size: Vector3, tile: Vector2, pr: PsxReliefPreset = null) -> Mesher:
	if pr == null:
		pr = preset()
	var m := Mesher.new()
	var along_x := size.x >= size.z
	var L := size.x if along_x else size.z
	var W := size.z if along_x else size.x
	var H := size.y
	var A := Vector3.RIGHT if along_x else Vector3.BACK          # along
	var C := Vector3.BACK if along_x else Vector3.RIGHT           # across
	var c := minf(pr.f("kerb_chamfer"), minf(W, H) / 3.0)
	var hw := W / 2.0; var hh := H / 2.0; var hl := L / 2.0
	# profile (across, y) and the v of each point (texture rows down from the top arris)
	var prof: Array = [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh - c), Vector2(hw - c, hh), Vector2(-hw + c, hh), Vector2(-hw, hh - c)]
	var vs: Array = [H / tile.y, H / tile.y, c / tile.y, 0.0, 0.0, c / tile.y]
	var P := func(a: float, q: Vector2) -> Vector3: return A * a + C * q.x + Vector3.UP * q.y
	for i in prof.size():
		var q0: Vector2 = prof[i]
		var q1: Vector2 = prof[(i + 1) % prof.size()]
		var e := q1 - q0
		var n2 := Vector2(e.y, -e.x).normalized()           # outward for the counter-clockwise profile
		var n := (C * n2.x + Vector3.UP * n2.y).normalized()
		if i == 3:
			# the top: two strips, v from each top edge (0) to the middle
			var mid := Vector2(0.0, hh)
			var vm := (hw - c) / tile.y
			for part in [[q0, mid, 0.0, vm], [mid, q1, vm, 0.0]]:
				var a0: Vector2 = part[0]; var a1: Vector2 = part[1]
				m.poly([P.call(-hl, a0), P.call(hl, a0), P.call(hl, a1), P.call(-hl, a1)],
					[Vector2(0, part[2]), Vector2(L / tile.x, part[2]), Vector2(L / tile.x, part[3]), Vector2(0, part[3])], n)
			continue
		var v0: float = vs[i]; var v1: float = vs[(i + 1) % prof.size()]
		if i == 0:
			v0 = 0.95; v1 = 0.95                            # the bottom: the bottom rows
		m.poly([P.call(-hl, q0), P.call(hl, q0), P.call(hl, q1), P.call(-hl, q1)],
			[Vector2(0, v0), Vector2(L / tile.x, v0), Vector2(L / tile.x, v1), Vector2(0, v1)], n)
	# the end caps
	for sgn in [-1.0, 1.0]:
		var pts: Array = []
		var uv: Array = []
		for i in prof.size():
			var q: Vector2 = prof[i]
			pts.append(P.call(hl * sgn, q))
			uv.append(Vector2((q.x + hw) / tile.x, minf((hh - q.y) / tile.y, 0.95)))
		m.poly(pts, uv, A * sgn)
	return m


## A metal stand, plinth or table (size; centred): every edge chamfered by stand_chamfer (at most a quarter of the
## thinnest side), and on each face except the bottom the bolts painted in the texture (bolts_px, repeating per tile)
## as square heads flush with the face in a square recess bolt_height deep. UV per face as _box_faces (side faces: u
## from the left edge, v down from the top edge: the painted bolts sit where the heads are).
static func stand(size: Vector3, tile: Vector2, tex_size: Vector2, bolts_px: Array, pr: PsxReliefPreset = null) -> Mesher:
	if pr == null:
		pr = preset()
	var m := Mesher.new()
	var c := minf(pr.f("stand_chamfer"), minf(size.x, minf(size.y, size.z)) / 4.0)
	var head := pr.f("bolt_head")
	var rec := maxf(pr.f("bolt_recess"), head + 0.002)
	var bh := pr.f("bolt_height")
	var half := size / 2.0
	var faces := _box_faces(size, tile)
	for f in faces:
		var regions: Array = []
		var n: Vector3 = f["n"]
		if n.y > -0.5 and bh > 0.0:
			regions = _bolt_regions(f, tex_size, bolts_px, head, rec, bh, c)
		var g := (f as Dictionary).duplicate()
		g["o"] = (f["o"] as Vector3) + (f["s"] as Vector3) * c + (f["t"] as Vector3) * c
		g["w"] = float(f["w"]) - 2.0 * c
		g["h"] = float(f["h"]) - 2.0 * c
		g["uv0"] = face_uv(f, c, c)
		for r in regions:
			r["r"] = Rect2((r["r"] as Rect2).position - Vector2(c, c), (r["r"] as Rect2).size)
		face(m, g, regions, {"d": 0.0, "kind": "plain"})
	if c <= 0.0:
		return m
	# the 12 edge chamfers and the 8 corner triangles (textured like the side face next to them)
	for a in 3:
		for b in range(a + 1, 3):
			var k := 3 - a - b
			for sa in [-1.0, 1.0]:
				for sb in [-1.0, 1.0]:
					var pa := Vector3.ZERO; pa[a] = half[a] * sa; pa[b] = (half[b] - c) * sb
					var pb := Vector3.ZERO; pb[a] = (half[a] - c) * sa; pb[b] = half[b] * sb
					var n := Vector3.ZERO; n[a] = sa; n[b] = sb
					n = n.normalized()
					var p0 := pa; p0[k] = -half[k] + c
					var p1 := pa; p1[k] = half[k] - c
					var p2 := pb; p2[k] = half[k] - c
					var p3 := pb; p3[k] = -half[k] + c
					var pts := [p0, p1, p2, p3]
					m.poly(pts, _stand_uvs(pts, n, half, tile), n)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				var pts: Array = []
				for ax in 3:
					var p := (half - Vector3(c, c, c)) * s
					p[ax] = half[ax] * s[ax]
					pts.append(p)
				var n := s.normalized()
				m.poly(pts, _stand_uvs(pts, n, half, tile), n)
	return m


## UVs of chamfer points: projected onto the side face (x or z) nearest the chamfer normal, as _box_faces maps it.
static func _stand_uvs(pts: Array, n: Vector3, half: Vector3, tile: Vector2) -> Array:
	var side := Vector3(signf(n.x), 0, 0) if absf(n.x) >= absf(n.z) else Vector3(0, 0, signf(n.z))
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var s := Vector3.UP.cross(side)
	var hs := absf(s.x) * half.x + absf(s.z) * half.z
	var out: Array = []
	for p in pts:
		out.append(Vector2(((p as Vector3).dot(s) + hs) / tile.x, (half.y - (p as Vector3).y) / tile.y))
	return out


## The bolt recesses and heads of one face from the bolt pixels (repeating every tile): only bolts whose recess lies
## inside the face clear of the chamfers.
static func _bolt_regions(f: Dictionary, tex_size: Vector2, bolts_px: Array, head: float, rec: float, bh: float, c: float) -> Array:
	var out: Array = []
	var du: Vector2 = f["du"]
	var dv: Vector2 = f["dv"]
	var uv0: Vector2 = f["uv0"]
	var w: float = f["w"]
	var h: float = f["h"]
	var a := face_uv(f, 0, 0)
	var b := face_uv(f, w, h)
	for tx in range(int(floor(minf(a.x, b.x))) - 1, int(ceil(maxf(a.x, b.x))) + 1):
		for ty in range(int(floor(minf(a.y, b.y))) - 1, int(ceil(maxf(a.y, b.y))) + 1):
			for bp in bolts_px:
				var uv := Vector2(float(bp[0]) / tex_size.x + tx, float(bp[1]) / tex_size.y + ty)
				var s := (uv.x - uv0.x) / du.x
				var t := (uv.y - uv0.y) / dv.y
				var rr := Rect2(s - rec / 2.0, t - rec / 2.0, rec, rec)
				if rr.position.x < c + 0.002 or rr.position.y < c + 0.002 or rr.end.x > w - c - 0.002 or rr.end.y > h - c - 0.002:
					continue
				out.append({"r": rr, "d": -bh, "kind": "cut"})
				out.append({"r": Rect2(s - head / 2.0, t - head / 2.0, head, head), "d": 0.0, "kind": "bolt"})
	return out


## A chequer plate (size; centred; ribs on the top face): the plate face rib_height below the box top, the tread ribs
## of the texture (ribs_px: [x0, y0, x1, y1] pixel centres of each painted rib, repeating per tile) as rib_height
## prisms on it, their tops on the box top (u along +x, v along +z, like _box_faces). Ribs that would cross the plate
## edge are left out.
static func ribbed_plate(size: Vector3, tile: Vector2, tex_size: Vector2, ribs_px: Array, rib_width_px: float = 1.0, pr: PsxReliefPreset = null) -> Mesher:
	if pr == null:
		pr = preset()
	var m := Mesher.new()
	var rh := pr.f("rib_height")
	var faces := _box_faces(size, tile)
	var top: Dictionary = faces[4]
	for i in faces.size():
		if i == 4:
			face(m, top, [], {"d": -rh, "kind": "cut"})
		else:
			face(m, faces[i], [], {"d": 0.0, "kind": "plain"})
	if rh <= 0.0:
		return m
	var w: float = top["w"]
	var h: float = top["h"]
	var ppm := tex_size.x / tile.x                         # px per metre
	var hwid := rib_width_px / ppm / 2.0
	for tx in range(0, int(ceil(w / tile.x)) + 1):
		for ty in range(0, int(ceil(h / tile.y)) + 1):
			for r in ribs_px:
				var a := Vector2(float(r[0]) / ppm + tx * tile.x, float(r[1]) / ppm * (tile.y / tile.x) + ty * tile.y)
				var b := Vector2(float(r[2]) / ppm + tx * tile.x, float(r[3]) / ppm * (tile.y / tile.x) + ty * tile.y)
				var d := (b - a).normalized()
				a -= d * hwid
				b += d * hwid
				var q := Vector2(-d.y, d.x) * hwid
				var fp := [a - q, b - q, b + q, a + q]
				var inside := true
				for p in fp:
					if p.x < 0.002 or p.y < 0.002 or p.x > w - 0.002 or p.y > h - 0.002:
						inside = false
				if not inside:
					continue
				var tp: Array = []
				var tuv: Array = []
				for p in fp:
					tp.append(_p(top, p.x, p.y, 0.0))
					tuv.append(face_uv(top, p.x, p.y))
				m.poly(tp, tuv, Vector3.UP)
				for e in 4:
					var p0: Vector2 = fp[e]
					var p1: Vector2 = fp[(e + 1) % 4]
					var ed := p1 - p0
					var n2 := Vector2(ed.y, -ed.x).normalized()
					var mid := (p0 + p1) / 2.0
					if (mid + n2 * 0.001 - (a + b) / 2.0).length() < (mid - (a + b) / 2.0).length():
						n2 = -n2
					var nn := Vector3(n2.x, 0, n2.y)
					m.poly([_p(top, p0.x, p0.y, 0.0), _p(top, p1.x, p1.y, 0.0), _p(top, p1.x, p1.y, -rh), _p(top, p0.x, p0.y, -rh)],
						[face_uv(top, p0.x, p0.y), face_uv(top, p1.x, p1.y), face_uv(top, p1.x, p1.y), face_uv(top, p0.x, p0.y)], nn)
				m.bricks += 1
	return m
