extends SceneTree
## psx-pipeline 1.16, soft preset "bag": a solid middle with soft seals and corners (shader), held by the top seal.
## Checks: held tilt <= 15 deg, the top seal stays at the hand, the dent springs back, a held bag stops at a wall,
## shelf stock never overlaps the shelving (fit or lean), and no SoftBody3D runs anywhere.
## 1.19 (0.60 m bays, fill): leaning family bags stand in rows like books (no stock item overlaps another, the
## front row stays behind the shelf front), each peg row has the kit's 2 hooks, each hook holds
## ceil(fit * layout.fill_fraction) bags (the spread and the row counts: stock_test.gd).
## Run: godot --headless --path <project> -s res://tests/soft_bag_test.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", msg])


func _box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var g := StaticBody3D.new(); var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
	b.size = size; cs.shape = b; g.add_child(cs); root.add_child(g); g.global_position = pos
	return g


func _run() -> void:
	var cam := Camera3D.new(); root.add_child(cam); cam.global_position = Vector3(3, 1.6, 4.0); cam.current = true
	_box(Vector3(40, 0.2, 40), Vector3(0, -0.1, 0))
	_box(Vector3(0.2, 3, 3), Vector3(5.6, 1.5, 2.0))                 # a wall at x 5.5
	for nm in ["chip_bag_small", "chip_bag_family"]:
		var bag := PsxKit.prop(PsxKit.asset(nm), false, "notsits") as PsxSoftBag
		root.add_child(bag); bag.global_position = Vector3(3.0, 0.0, 2.0)     # away from the origin
		for f in 20: await physics_frame
		# hold, as PsxPlayer does: the top seal to the hand, the hand moving sideways at 1.5 m/s
		bag.freeze = false; bag.gravity_scale = 0.0; bag.on_pickup()
		var hand := Vector3(3.0, 1.3, 2.0)
		var max_tilt := 0.0
		for f in 120:
			if f >= 30 and f < 90:
				hand.x += 1.5 / 60.0
			bag.linear_velocity = ((bag.hold_target(hand) - bag.global_position) * 15.0).limit_length(6.0)
			await physics_frame
			if f > 10:
				max_tilt = maxf(max_tilt, bag.hang_tilt())
		var seal := bag.global_transform * bag._pin_local
		var tmax := bag.preset.f("hold_sway_max_deg")
		_check(max_tilt <= deg_to_rad(tmax + 2.0) and max_tilt > deg_to_rad(3.0), "%s held: max sway %.1f deg (<= preset %.0f + 2)" % [nm, rad_to_deg(max_tilt), tmax])
		_check(seal.distance_to(hand) < 0.05, "%s held: top seal %.3f m from the hand" % [nm, seal.distance_to(hand)])
		# push it into the wall: the hand goes 0.4 m past the wall face, the bag must stay outside
		var deepest := 0.0
		for f in 60:
			hand.x = minf(hand.x + 0.02, 5.9)
			bag.linear_velocity = ((bag.hold_target(hand) - bag.global_position) * 15.0).limit_length(6.0)
			await physics_frame
			var half := float(bag.collision_info.get("size", [0.1])[0]) / 2.0
			deepest = maxf(deepest, bag.global_position.x + half - 5.5)
		_check(deepest < 0.03, "%s pushed into a wall: %.3f m into it" % [nm, maxf(deepest, 0.0)])
		# drop from 1 m: it dents on landing and springs back
		bag.on_drop(); bag.gravity_scale = 1.0
		bag.global_position = Vector3(3.0, 1.0, 2.0); bag.linear_velocity = Vector3.ZERO
		var max_dent := 0.0; var dent_frame := -1
		for f in 120:
			await physics_frame
			if bag._dent > max_dent:
				max_dent = bag._dent; dent_frame = f
		_check(max_dent > 0.02 and max_dent <= bag.preset.f("dent_max"), "%s dropped 1 m: dent %.3f (<= preset %.2f)" % [nm, max_dent, bag.preset.f("dent_max")])
		_check(bag._dent < 0.005, "%s dent springs back: %.4f after %d frames" % [nm, bag._dent, 120 - dent_frame])
		var low := INF
		for v in (bag._mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			low = minf(low, (bag._mi.global_transform * v).y)
		_check(low > -0.006, "%s on the floor: lowest corner y %.3f (Jolt penetration slop 4 mm)" % [nm, low])
		bag.queue_free()
		for f in 3: await physics_frame
	# shelving: fit or lean per level, nothing overlaps the shelves, the resting bags are idle
	var gon := PsxKit.gondola(PsxKit.asset("gondola_kit"), {"bays": 2, "double_sided": true, "end_caps": 2, "peg_bays": PackedInt32Array([1]), "stock_seed": 11})
	gon.position = Vector3(12, 0, -8)          # away from the world origin; before add_child (kinematic stock)
	root.add_child(gon)
	if gon.cans.is_empty():
		gon.build()
	for f in 10: await physics_frame
	var space := root.get_world_3d().direct_space_state
	var bags := 0; var leaning := 0; var overlaps := 0; var busy := 0; var stock_hits := 0
	for c in gon.cans:
		# stocked items against each other (shrunk by 4 mm, like the shelving check)
		for sh in (c as Node).get_children():
			if sh is CollisionShape3D:
				var q2 := PhysicsShapeQueryParameters3D.new()
				q2.shape = (sh as CollisionShape3D).shape
				q2.transform = (sh as CollisionShape3D).global_transform
				q2.margin = -0.004
				for hit in space.intersect_shape(q2, 8):
					if hit["collider"] is PsxProp and hit["collider"] != c:
						stock_hits += 1
						if stock_hits <= 4:
							print("  stock overlap: %s at %s with %s at %s" % [(c as Node).name, (c as Node3D).global_position.snapped(Vector3.ONE * 0.001), (hit["collider"] as Node).name, (hit["collider"] as Node3D).global_position.snapped(Vector3.ONE * 0.001)])
		if c is PsxSoftBag:
			bags += 1
			if (c as Node3D).global_basis.y.angle_to(Vector3.UP) > deg_to_rad(1.0):
				leaning += 1
			if (c as Node).is_physics_processing():
				busy += 1
		for sh in (c as Node).get_children():
			if sh is CollisionShape3D:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = (sh as CollisionShape3D).shape
				q.transform = (sh as CollisionShape3D).global_transform
				q.margin = -0.004
				q.collide_with_areas = false
				if (c as Node).has_meta("psx_on_hook"):
					continue
				var base := (c as Node3D).global_position.y
				for hit in space.intersect_shape(q, 8):
					var o = hit["collider"]
					if o == c or o is PsxProp or not (o is CollisionObject3D):
						continue
					# the shelf an item stands on is fine (its box encloses the front lip); count the level
					# above and anything upright (back panel, uprights)
					var co := o as CollisionObject3D
					var owner_node := co.shape_owner_get_owner(co.shape_find_owner(hit["shape"])) as Node3D
					if owner_node != null and owner_node.global_position.y < base + 0.03:
						continue
					overlaps += 1
					if overlaps <= 6:
						print("  overlap: %s (tilt %.0f deg, base %s) with %s at %s" % [(c as Node).name, rad_to_deg((c as Node3D).global_basis.y.angle_to(Vector3.UP)), (c as Node3D).global_position.snapped(Vector3.ONE * 0.001), owner_node.name if owner_node else "?", owner_node.global_position.snapped(Vector3.ONE * 0.001) if owner_node else Vector3.ZERO])
	var family := 0
	for c in gon.cans:
		if c is PsxSoftBag and float((c as PsxSoftBag).collision_info.get("size", [0])[0]) > 0.2:
			family += 1
	_check(bags > 0 and family > 0, "gondola: %d items, %d bags (%d family, %d leaning)" % [gon.cans.size(), bags, family, leaning])
	# the lean rule (mesh-based, at most 45 deg): the family bag fits the 27 cm gaps, not a 20 cm gap
	var fam: PackedVector3Array = gon._verts.get("chip_bag_family", PackedVector3Array())
	var a27 := PsxGondola._lean_angle(fam, 0.27); var a20 := PsxGondola._lean_angle(fam, 0.20)
	_check(not fam.is_empty() and a27 > 0.0 and a27 <= PsxGondola.LEAN_MAX and a20 < 0.0, "lean rule: 27 cm gap -> %.0f deg, 20 cm gap -> no lean" % rad_to_deg(a27))
	_check(overlaps == 0, "gondola: %d stocked items overlap the shelving" % overlaps)
	_check(stock_hits == 0, "gondola: %d stocked item pairs overlap each other" % (stock_hits / 2))
	# leaning rows (books): per column (side, x, level) the number of rows; the front row's mesh stays behind
	# the shelf front (2 cm for the lip); bay shelves only (the end caps face along x)
	var bay_w := float(gon._a("bay_width", 1.0))
	var shelf_front := -(float(gon._a("shelf_back_y", -0.04)) - float(gon._a("shelf_depth", 0.40)))
	var cols := {}; var past_front := 0
	for c in gon.cans:
		var n3 := c as Node3D
		if not (c is PsxSoftBag) or n3.global_basis.y.angle_to(Vector3.UP) < deg_to_rad(1.0):
			continue
		var lp := gon.to_local(n3.global_position)
		if lp.x < 0.0 or lp.x > gon.bays * bay_w:
			continue
		var key := "%d|%.2f|%.2f" % [signi(int(signf(lp.z))), lp.x, lp.y]
		cols[key] = int(cols.get(key, 0)) + 1
		var mi := (c as PsxSoftBag)._mi
		for v in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if absf(gon.to_local(mi.global_transform * v).z) > shelf_front - 0.02:
				past_front += 1
				break
	var max_rows := 0
	for k in cols:
		max_rows = maxi(max_rows, int(cols[k]))
	_check(cols.is_empty() or (max_rows >= 1 and past_front == 0), "leaning rows: %d columns, up to %d rows deep, %d bags past the shelf front" % [cols.size(), max_rows, past_front])
	# peg hooks: 2 hooks per peg row (the kit's psx_pegbar_hooks_x), each with ceil(fit * layout.fill_fraction) bags
	var hooks := {}
	for c in gon.cans:
		if (c as Node).has_meta("psx_on_hook"):
			var lp := gon.to_local((c as Node3D).global_position)
			var key := "%d|%.2f" % [signi(int(signf(lp.z))), lp.x]
			hooks[key] = int(hooks.get(key, 0)) + 1
	var small := gon._size_of(PsxKit.asset(gon.hook_stock))
	var t := maxf(small.y, PsxGondola._thickness(gon._verts[gon.hook_stock]))
	var fit := int(floor((gon.hook_length() - 0.01 - (t / 2.0 + 0.005)) / (t + PsxGondola.HOOK_GAP))) + 1
	var want := gon.rows_of(fit, 0)
	var full := hooks.values().all(func(n): return int(n) == want)
	var sides := {}
	for k in hooks:
		sides[String(k).split("|")[0]] = int(sides.get(String(k).split("|")[0], 0)) + 1
	_check(hooks.size() == 4 and sides.values().all(func(n): return int(n) == 2) and full and want >= 2,
		"peg hooks: %d hooks (2 sides x %s), %s bags each (want %d of %d that fit: %.3f m hook, %.3f m bags)" % [hooks.size(), str(sides.values()), str(hooks.values()), want, fit, gon.hook_length(), t])
	_check(busy == 0, "gondola: %d resting bags run physics_process" % busy)
	_check(root.find_children("*", "SoftBody3D", true, false).is_empty(), "no SoftBody3D in the scene")
	print("SOFT BAG TEST: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()
