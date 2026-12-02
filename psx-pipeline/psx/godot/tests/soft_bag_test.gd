extends SceneTree
## psx-pipeline 1.16, soft preset "bag": a solid middle with soft seals and corners (shader), held by the top seal.
## Checks: held tilt <= 15 deg, the top seal stays at the hand, the dent springs back, a held bag stops at a wall,
## shelf stock never overlaps the shelving (fit or lean), and no SoftBody3D runs anywhere.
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
	root.add_child(gon)
	if gon.cans.is_empty():
		gon.build()
	for f in 10: await physics_frame
	var space := root.get_world_3d().direct_space_state
	var bags := 0; var leaning := 0; var overlaps := 0; var busy := 0
	for c in gon.cans:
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
	_check(busy == 0, "gondola: %d resting bags run physics_process" % busy)
	_check(root.find_children("*", "SoftBody3D", true, false).is_empty(), "no SoftBody3D in the scene")
	print("SOFT BAG TEST: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()
