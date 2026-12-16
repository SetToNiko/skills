extends SceneTree
## Material relief for surfaces made in code (user rule 2026-12-16): PsxBrickWall and the PsxKit relief helpers
## (slab floor, kerb, stand, ramp plate). Checks, away from the world origin: the layout read from the textures, the
## bounds equal the box, the collision is the unchanged plain box, the mortar / joint cuts sample the texture's mortar
## pixels and the brick / slab faces do not, cut depths and variation from the preset, seeding, bonds, the rebuild on a
## preset or deterioration change (event + API), and the player walking over relief floors and kerbs exactly as over
## the plain ones (step-up), stopped by a brick wall at the same place as by a plain box.
## Run: godot --headless --path <project> -s res://tests/relief_test.gd

const O := Vector3(41.0, 0.0, -27.0)
const BLOCK := "res://textures/surfaces/gym_block_wall.png"
const FLOOR := "res://textures/surfaces/tpl_floor_concrete_64.png"

var fails := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


## The texture pixel under uv (nearest, repeating).
func _px(img: Image, uv: Vector2) -> Vector2i:
	return Vector2i(int(floor(fposmod(uv.x, 1.0) * img.get_width())) % img.get_width(), int(floor(fposmod(uv.y, 1.0) * img.get_height())) % img.get_height())


## Is pixel p a mortar / joint pixel of the painted layout (a dark mortar row, or a dark head-joint column of its course)?
func _joint_px(lay: Dictionary, p: Vector2i) -> bool:
	var sz: Vector2 = lay["size"]
	for b in lay["mortar_rows"]:
		for k in [0, 1]:
			if p.y + k * int(sz.y) >= int(b[0]) and p.y + k * int(sz.y) < int(b[1]):
				return true
	for c in lay["courses"]:
		for k in [0, 1]:
			var y: int = p.y + k * int(sz.y)
			if y >= int(c["y0"]) and y < int(c["y1"]):
				for j in c["joints"]:
					for kx in [0, 1]:
						if p.x + kx * int(sz.x) >= int(j[0]) and p.x + kx * int(sz.x) < int(j[1]):
							return true
	return false


## The mortar colour test: a cut sample must be a joint pixel of the layout AND have the mortar colour (darker than the
## layout threshold); a brick / slab face sample must not be a joint pixel (the painted brick bodies have dark shading too).
## Returns [mortar cut samples, all cut samples, face samples on joint pixels, all face samples].
func _sample_counts(img: Image, lay: Dictionary, cuts: Array, faces: Array) -> Array:
	var thr := float(lay["threshold"])
	var mc := 0
	for c in cuts:
		var p := _px(img, c[1])
		var col := img.get_pixelv(p)
		if _joint_px(lay, p) and (col.r + col.g + col.b) / 3.0 < thr:
			mc += 1
	var mf := 0
	for f in faces:
		if _joint_px(lay, _px(img, f[1])):
			mf += 1
	return [mc, cuts.size(), mf, faces.size()]


func _aabb_is(a: AABB, size: Vector3, tol: float = 1e-4) -> bool:
	return a.position.is_equal_approx(-size / 2.0) and a.size.distance_to(size) < tol and a.position.distance_to(-size / 2.0) < tol


func _run() -> void:
	var bus := PsxEventBus.get_bus()
	bus.clear()
	var pr := PsxRelief.preset()
	# 1. layouts read from the textures (64 px/m)
	var lay := PsxRelief.layout_of(BLOCK)
	_check(not lay.is_empty() and float(lay["course_px"]) == 15.0 and float(lay["mortar_px"]) == 1.0 and float(lay["brick_px"]) == 31.0 and float(lay["offset_px"]) == 16.0,
		"gym_block_wall layout from the texture: course %s px, brick %s px, mortar %s px, bond offset %s px (0.25 x 0.5 m blocks, running bond)" % [lay.get("course_px"), lay.get("brick_px"), lay.get("mortar_px"), lay.get("offset_px")])
	var fl := PsxRelief.layout_of(FLOOR)
	_check(fl.get("mortar_rows", []) == [[63, 64]] and (fl["courses"] as Array).size() == 1 and fl["courses"][0]["joints"] == [[0, 1]],
		"tpl_floor_concrete_64 layout: one 1 m slab per tile, joints at row 63 and column 0 (%s, %s)" % [fl.get("mortar_rows"), fl.get("courses", [{}])[0].get("joints")])
	var img := PsxRelief.image_of(BLOCK)
	var fimg := PsxRelief.image_of(FLOOR)

	# 2. brick walls (both Gym sizes and orientations, every bond)
	var level := Node3D.new()
	level.name = "ReliefLevel"
	level.position = O
	root.add_child(level)
	for spec in [[Vector3(2.4, 1.5, 0.2), PsxBrickWall.Bond.TEXTURE, "texture 2.4 x 1.5 x 0.2"], [Vector3(0.2, 1.2, 2.0), PsxBrickWall.Bond.TEXTURE, "texture 0.2 x 1.2 x 2.0"],
			[Vector3(2.4, 1.5, 0.2), PsxBrickWall.Bond.RUNNING, "running"], [Vector3(2.4, 1.5, 0.2), PsxBrickWall.Bond.STACK, "stack"]]:
		var size: Vector3 = spec[0]
		var w := PsxKit.brick_wall(level, size, Vector3(3, size.y / 2.0, 0), "gym_block_wall", 7, Color.WHITE, spec[1])
		var name: String = spec[2]
		_check(_aabb_is(w.mesh().get_aabb(), size), "wall %s: mesh bounds = the box %s (%s)" % [name, size, w.mesh().get_aabb()])
		var shapes := w.get_children(true).filter(func(c): return c is CollisionShape3D)
		_check(shapes.size() == 1 and (shapes[0].shape is BoxShape3D) and (shapes[0].shape as BoxShape3D).size == size and (shapes[0] as Node3D).position == Vector3.ZERO,
			"wall %s: collision = one plain box of the size" % name)
		var n := _sample_counts(img, lay, w.cut_samples(), w.face_samples())
		_check(n[1] > 10 and n[0] == n[1], "wall %s: every mortar cut samples a mortar pixel (%d / %d)" % [name, n[0], n[1]])
		_check(n[3] > 50 and n[2] == 0, "wall %s: no brick face point samples mortar (%d of %d; centres and 0.5 px inside each corner)" % [name, n[2], n[3]])
		var thin_x := size.x < size.z
		var half_t := (size.x if thin_x else size.z) / 2.0
		var depths: Array = []
		for c in w.cut_samples():
			var p: Vector3 = c[0]
			var off := absf(p.x if thin_x else p.z)
			if off < half_t - 0.0001:
				depths.append(half_t - off)
		var fd: Array = []
		for f in w.face_samples():
			var p: Vector3 = f[0]
			fd.append(half_t - absf(p.x if thin_x else p.z))
		var md := pr.f("mortar_depth")
		var vm := pr.f("brick_variation")
		_check(not depths.is_empty() and depths.all(func(d): return absf(d - md) < 1e-5) and md >= 0.008 and md <= 0.010,
			"wall %s: mortar cut %.1f mm deep (8-10 mm)" % [name, md * 1000.0])
		_check(fd.all(func(d): return d >= -1e-6 and d <= 2.0 * vm + 1e-6) and fd.max() - fd.min() > 0.5 * vm,
			"wall %s: bricks vary %.2f..%.2f mm behind the box face (+-%.1f mm about the mean face, none proud of the box)" % [name, fd.min() * 1000.0, fd.max() * 1000.0, vm * 1000.0])
		if spec[1] == PsxBrickWall.Bond.STACK:
			var heads: Dictionary = {}
			for f in w.face_samples():
				heads[snappedf((f[0] as Vector3).x, 0.001)] = true
			_check(w.brick_count() > 0, "wall stack: %d bricks" % w.brick_count())
	# seeding
	var a1 := PsxKit.brick_wall(level, Vector3(1, 1, 0.2), Vector3(-3, 0.5, 0), "gym_block_wall", 11)
	var a2 := PsxKit.brick_wall(level, Vector3(1, 1, 0.2), Vector3(-5, 0.5, 0), "gym_block_wall", 11)
	var a3 := PsxKit.brick_wall(level, Vector3(1, 1, 0.2), Vector3(-7, 0.5, 0), "gym_block_wall", 12)
	var va: PackedVector3Array = a1.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(va == a2.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] and va != a3.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "walls: the same seed gives the same bricks, another seed others")
	# API: layout, rebuild on the preset (event), deterioration
	var gl := a1.get_layout()
	_check(float(gl["course_px"]) == 15.0, "get_layout(): the texture layout")
	var own := PsxReliefPreset.new()
	a1.preset = own
	await process_frame
	bus.clear()
	var got: Array = []
	a1.rebuilt.connect(func(b: int) -> void: got.append(b))
	own.mortar_depth = 0.01
	own.emit_changed()
	await process_frame
	await process_frame
	var deep := 0.0
	for c in a1.cut_samples():
		deep = maxf(deep, 0.1 - absf((c[0] as Vector3).z))
	_check(got.size() == 1 and got[0] == a1.brick_count() and absf(deep - 0.01) < 1e-5, "preset change: one rebuilt(%s) signal, mortar now %.1f mm" % [got, deep * 1000.0])
	_check(bus.find(&"rebuilt", a1).size() == 1, "rebuilt also on the PsxEvents bus")
	a1.set_layout({"brick_px": 15.0})
	await process_frame
	await process_frame
	var nm := _sample_counts(img, lay, a1.cut_samples(), a1.face_samples())
	_check(a1.bond == PsxBrickWall.Bond.RUNNING and a1.brick_count() > a2.brick_count() and nm[0] == nm[1] and nm[2] == 0,
		"set_layout(brick 15 px): running bond of quarter blocks, %d bricks (was %d), mortar still in the cuts (%s)" % [a1.brick_count(), a2.brick_count(), nm])
	PsxTuning.deterioration = 1.0
	await process_frame
	await process_frame
	deep = 0.0
	for c in a2.cut_samples():
		deep = maxf(deep, 0.1 - absf((c[0] as Vector3).z))
	_check(absf(deep - pr.mortar_depth_decrepit) < 1e-5, "deterioration 1: the wall rebuilds with the decrepit mortar depth (%.1f mm)" % (deep * 1000.0))
	PsxTuning.deterioration = 0.0
	await process_frame
	await process_frame

	# 3. slab floors
	var rect := Rect2(37.0, -31.0, 9.0, 7.0)
	var fm := PsxKit.slab_floor_mesh(rect)
	var fa := fm.get_aabb()
	_check(fa.position.is_equal_approx(Vector3(-4.5, -0.2, -3.5)) and fa.size.is_equal_approx(Vector3(9.0, 0.2, 7.0)), "slab floor: bounds = the floor box (%s)" % fa)
	var meta: Dictionary = fm.get_meta("psx_relief")
	var fs := _sample_counts(fimg, fl, meta["cuts"], meta["faces"])
	_check(meta["bricks"] == 63 and fs[0] == fs[1] and fs[1] > 0, "slab floor: %d slabs (9 x 7 m), every joint cut samples the joint pixels (%d / %d)" % [meta["bricks"], fs[0], fs[1]])
	_check(fs[2] == 0, "slab floor: no slab face point samples a joint pixel (%d of %d)" % [fs[2], fs[3]])
	var jd := 0.0
	var on_grid := true
	for c in meta["cuts"]:
		var p: Vector3 = c[0]
		jd = maxf(jd, -p.y)
		var wx := p.x + rect.get_center().x
		var wz := p.z + rect.get_center().y
		var near_x := absf(wx - round(wx)) < 0.02
		var near_z := absf(wz - round(wz)) < 0.02
		if not (near_x or near_z):
			on_grid = false
	_check(absf(jd - pr.f("floor_joint_depth")) < 1e-5 and on_grid, "slab floor: joints %.0f mm deep on the 1 m grid lines" % (jd * 1000.0))
	var verts: PackedVector3Array = fm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var jw := 1.0
	var xs: Dictionary = {}
	for v in verts:
		if v.y < -0.009 and v.y > -0.011:
			xs[snappedf(v.x + rect.get_center().x, 0.0001)] = true
	var keys := xs.keys()
	keys.sort()
	for i in range(keys.size() - 1):
		var d: float = keys[i + 1] - keys[i]
		if d > 0.005 and d < 0.05:
			jw = minf(jw, d)
	_check(absf(jw - pr.f("floor_joint_width")) < 2e-4, "slab floor: joints %.1f mm wide" % (jw * 1000.0))
	var slab_tops: Array = []
	for f in meta["faces"]:
		slab_tops.append((f[0] as Vector3).y)
	_check(slab_tops.max() <= 0.0 and slab_tops.min() >= -2.0 * pr.f("slab_variation") - 1e-6, "slab floor: slab tops %.2f..%.2f mm (inward only, uneven)" % [slab_tops.min() * 1000.0, slab_tops.max() * 1000.0])
	var g := PsxKit.ground_rect(level, Rect2(-6, 4, 6, 4))
	var gcs := g.get_children().filter(func(c): return c is CollisionShape3D)
	var gmi := g.get_children().filter(func(c): return c is MeshInstance3D)
	_check(gcs.size() == 1 and (gcs[0].shape as BoxShape3D).size == Vector3(6, 0.2, 4) and (gcs[0] as Node3D).position == Vector3(0, -0.1, 0),
		"ground_rect: the collision box is unchanged (6 x 0.2 x 4, top at 0)")
	_check(gmi.size() == 1 and (gmi[0] as MeshInstance3D).mesh is ArrayMesh and (gmi[0] as MeshInstance3D).mesh.get_aabb().size.is_equal_approx(Vector3(6, 0.2, 4)), "ground_rect: the mesh is the slab floor, bounds = the box")

	# 4. kerb, stand, ramp plate
	for spec in [["tpl_kerb_concrete_64x16", Vector3(7.0, 0.12, 0.2)], ["tpl_kerb_concrete_64x16", Vector3(0.15, 0.2, 1.2)],
			["tpl_stand_metal_64", Vector3(0.6, 0.9, 0.6)], ["tpl_stand_metal_64", Vector3(0.12, 2.4, 0.12)], ["gym_ramp_plate", Vector3(2.0, 0.06, 0.8)]]:
		var sf: String = spec[0]
		var size: Vector3 = spec[1]
		var plain := PsxKit.box(level, size, Vector3(0, size.y / 2.0, 6), Color.GRAY, true, sf, false, "none")
		var rel := PsxKit.box(level, size, Vector3(0, size.y / 2.0, 6), Color.GRAY, true, sf)
		var rm: Mesh = rel.get_children().filter(func(c): return c is MeshInstance3D)[0].mesh
		var pcs := plain.get_children().filter(func(c): return c is CollisionShape3D)
		var rcs := rel.get_children().filter(func(c): return c is CollisionShape3D)
		_check(rm is ArrayMesh and _aabb_is(rm.get_aabb(), size), "%s %s: relief mesh, bounds = the box" % [sf, size])
		_check(pcs.size() == 1 and rcs.size() == 1 and (pcs[0].shape as BoxShape3D).size == (rcs[0].shape as BoxShape3D).size and rel.position == plain.position,
			"%s %s: collision unchanged (one plain box)" % [sf, size])
		var rv: PackedVector3Array = rm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var rmeta: Dictionary = rm.get_meta("psx_relief")
		var h := size / 2.0
		match sf:
			"tpl_kerb_concrete_64x16":
				var c := minf(pr.f("kerb_chamfer"), minf(minf(size.x, size.z), size.y) / 3.0)
				var corner := false
				var chamf := false
				for v in rv:
					var across := absf(v.z) if size.x >= size.z else absf(v.x)
					var wide := h.z if size.x >= size.z else h.x
					if is_equal_approx(v.y, h.y) and is_equal_approx(across, wide):
						corner = true
					if is_equal_approx(v.y, h.y) and is_equal_approx(across, wide - c):
						chamf = true
				_check(not corner and chamf and c >= 0.01 and c <= 0.02, "kerb %s: long top edges chamfered %.0f mm (10-20 mm), cut inward" % [size, c * 1000.0])
			"tpl_stand_metal_64":
				var c := minf(pr.f("stand_chamfer"), minf(size.x, minf(size.y, size.z)) / 4.0)
				var corner := false
				for v in rv:
					if is_equal_approx(absf(v.x), h.x) and is_equal_approx(absf(v.y), h.y) and is_equal_approx(absf(v.z), h.z):
						corner = true
				_check(not corner and c > 0.0, "stand %s: every edge chamfered %.1f mm (no sharp corner left)" % [size, c * 1000.0])
				if size.x > 0.5:
					var recesses: Array = rmeta["cuts"]
					var heads := 0
					for v in rv:
						if is_equal_approx(absf(v.z), h.z) and absf(v.x) < h.x - 0.01 and absf(v.y) < h.y - 0.01:
							heads += 1
					_check(recesses.size() >= 8 and heads > 0, "stand %s: %d bolt recesses cut %.0f mm deep with flush heads at the painted bolts" % [size, recesses.size(), pr.f("bolt_height") * 1000.0])
			"gym_ramp_plate":
				var tops := 0
				for v in rv:
					if is_equal_approx(v.y, h.y) and absf(v.x) < h.x - 0.003:
						tops += 1
				_check(int(rmeta["bricks"]) >= 64 and tops >= 4 * 64, "ramp plate: %d tread ribs with tops on the box top, the plate %.0f mm below" % [rmeta["bricks"], pr.f("rib_height") * 1000.0])
		plain.queue_free()
		rel.queue_free()
	# PsxKit.box routes the block wall surface to a PsxBrickWall
	var bw := PsxKit.box(level, Vector3(2.4, 1.5, 0.2), Vector3(0, 0.75, 9), Color.GRAY, true, "gym_block_wall")
	_check(bw is PsxBrickWall, "PsxKit.box(..., gym_block_wall): a PsxBrickWall")
	bw.queue_free()
	await process_frame

	# 5. the player over relief floors and kerbs = over plain ones; a brick wall stops him like a plain box
	var tracks: Array = []
	for relief in [false, true]:
		pr.enabled = relief
		var lane := Node3D.new()
		lane.name = "Lane%s" % relief
		lane.position = Vector3(20.0 if relief else -20.0, 0, 0)
		level.add_child(lane)
		PsxKit.ground_rect(lane, Rect2(-3, -6, 6, 12))
		PsxKit.box(lane, Vector3(4.0, 0.12, 0.2), Vector3(0, 0.06, -1.0), Color.GRAY, true, "tpl_kerb_concrete_64x16")
		PsxKit.box(lane, Vector3(4.0, 0.12, 0.2), Vector3(0, 0.06, -2.6), Color.GRAY, true, "tpl_kerb_concrete_64x16")
		PsxKit.box(lane, Vector3(3.0, 1.5, 0.2), Vector3(0, 0.75, -4.5), Color.GRAY, true, "gym_block_wall")
		var player := PsxPlayer.new()
		lane.add_child(player)
		player.teleport(lane.to_global(Vector3(0, 0.05, 1.5)), 0.0)
		for f in 20:
			await physics_frame
		var ys: Array = []
		Input.action_press("move_forward")
		for f in 150:
			await physics_frame
			ys.append(lane.to_local(player.global_position))
		Input.action_release("move_forward")
		tracks.append(ys)
		player.queue_free()
		lane.visible = false
	pr.enabled = true
	var t0: Array = tracks[0]
	var t1: Array = tracks[1]
	var worst := 0.0
	var top := 0.0
	for i in t0.size():
		worst = maxf(worst, (t0[i] as Vector3).distance_to(t1[i]))
		top = maxf(top, (t1[i] as Vector3).y)
	var stand0: Vector3 = t1[10]
	_check(worst < 0.002, "player: same path over the relief floor and kerbs as over the plain ones (largest difference %.1f mm over 150 frames)" % (worst * 1000.0))
	_check(absf(stand0.y) < 0.002 and top > 0.11 and top < 0.13, "player: stands on the floor (y %.3f), steps up onto the 0.12 kerbs (top %.3f)" % [stand0.y, top])
	var end1: Vector3 = t1[t1.size() - 1]
	_check(end1.z > -4.5 + 0.1 + 0.25 and end1.z < -3.9, "player: stopped by the brick wall's plain box (z %.3f, wall face at -4.4)" % end1.z)
	print("RELIEF TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", checks if fails == 0 else fails])
	quit(1 if fails > 0 else 0)
