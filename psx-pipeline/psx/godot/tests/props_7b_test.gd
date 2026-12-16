extends SceneTree
## Batch 7b props test (psx-pipeline): cardboard boxes, the keg, the bucket, the pot and the bowl (the manifest GLBs).
## Headless: godot --headless --path <project> -s res://tests/props_7b_test.gd
## Checks, against the agreed numbers (inventory C9, C10, C12, C14; impact preset; container / crush presets):
## - a box crushes under a full crate placed on it (lasting) and stacks lower; a light box on top does not crush it;
## - a hard throw dents a box, a gentle one does not; the variant label offset is per instance, the board unshifted;
## - the keg: full 14.5 kg (pushed), empty 4.5 kg (carried); it rolls when tipped (rolls, not slides); clang hook;
## - the bucket fills under a running tap (PsxBuildingTap + PsxWaterStream) to its capacity, the disc rises, the mass
##   follows (and it stays carryable by the bail); it keeps its water at 55 deg and spills past 60 (particles, the
##   level drops); props ride inside when it is carried (and the bucket hangs from the bail and swings); they fall
##   out on a hard tip; buckets nest at psx_nest_offset and ride along;
## - the pot breaks at >= 15 J (pristine) but not at 13 J, into curved shards and a soil clump with its plant lying in
##   it; the bowl breaks at >= 6 J but not at 4.5 J and spills its water; the bowl spills past 25 deg;
## - the plant swaps with deterioration (green -> wilted -> dead), live;
## - idle costs nothing (resting boxes and containers run no physics process).

const O := Vector3(71.0, 0.0, -83.0)              # away from the world origin
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	w.add_child(cs)
	root.add_child(w)
	w.global_position = at
	return w


func _run() -> void:
	PsxTuning.deterioration = 0.0
	var floor_b := _wall(O + Vector3(0, -0.1, 0), Vector3(60, 0.2, 60))
	floor_b.name = "Floor"
	await _frames(2)
	if PsxKit.asset("cardboard_box").is_empty():
		_check(false, "manifest: cardboard_box missing")
	else:
		await _boxes()
	if not PsxKit.asset("beer_keg").is_empty():
		await _keg()
	else:
		_check(false, "manifest: beer_keg missing")
	if not PsxKit.asset("plastic_bucket").is_empty():
		await _bucket_tap()
		await _ride_along()
		await _nesting()
	else:
		_check(false, "manifest: plastic_bucket missing")
	if not PsxKit.asset("pot_and_bowl").is_empty():
		await _pot()
		await _bowl()
		await _plant()
	else:
		_check(false, "manifest: pot_and_bowl missing")
	print("PROPS 7B TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ boxes
func _box(form: String, variant: String, at: Vector3) -> PsxProp:
	var b := PsxKit.prop(PsxKit.asset("cardboard_box"), false, variant, form)
	root.add_child(b)
	b.position = at
	return b


func _boxes() -> void:
	# physics QA job 3: boxes crumple (PsxCrumple, zones) instead of the old PsxCrush squash
	var cst := PsxTuning.live(PsxCrumple.DEFAULT_PRESET) as PsxCrumplePreset
	var box := _box("Box_Large", "kooka", O + Vector3(0, 0.002, 0))
	await _frames(40)
	var c := box.crumple
	var h0 := PsxPlayer.body_aabb(box).size.y
	_check(c != null and box.crush == null and box.form == "Box_Large" and is_equal_approx(box.mass, 1.0) and not box.full and absf(h0 - 0.4) < 0.002,
		"box: PsxCrumple on Box_Large (no PsxCrush), empty 1.0 kg (psx_full false: %s kg), collision height %.3f m" % [box.mass, h0])
	# per-instance label: the label surface shifts to the variant's cell, the board keeps its UVs
	var mi: MeshInstance3D = box.visual.find_children("*", "MeshInstance3D", true, false)[0]
	var offs: Array = []
	for si in mi.mesh.get_surface_count():
		var sm := mi.get_active_material(si) as ShaderMaterial
		offs.append(sm.get_shader_parameter("offset_on") if sm else null)
	var want_o = PsxProp.variant_offset(PsxProp.family_meta(box.visual), "kooka")
	_check(offs == [false, true] and mi.get_instance_shader_parameter("cell_offset") == want_o,
		"box label variant 'kooka': offset %s on the label surface only (offset_on board / label %s)" % [mi.get_instance_shader_parameter("cell_offset"), offs])
	# a light box on top: no crumple
	var light := _box("Box_Small", "plain", O + Vector3(0, 0.42, 0))
	await _frames(60)
	_check(c.max_stage_now() == 0, "a 0.4 kg box on top: no crumple (stage %d)" % c.max_stage_now())
	light.queue_free()
	await _frames(5)
	# a full crate placed on it: crumpled for good, stacks lower
	var crate_a := {}
	for a in PsxKit.assets():
		if PsxKit.is_crate(a):
			crate_a = a
	if crate_a.is_empty():
		_check(false, "no bottle crate in the manifest for the load test")
		return
	var crate := PsxKit.prop(crate_a, false, "", "Crate_TallBeer") as PsxCrate
	crate.position = O + Vector3(0, 0.41, 0)
	root.add_child(crate)
	await _frames(150)
	var top := crate.global_position.y - O.y
	var h1 := PsxPlayer.body_aabb(box).size.y
	_check(crate.mass > 20.0 and c.max_stage_now() >= 3 and h1 < 0.4 * 0.6 and top < 0.4 - 0.1 and mi.mesh != box.crumple._meshes[0]["src"],
		"a full crate (%.1f kg) on the box: stage %d (flattened %s), the mesh deformed, collision %.3f m, the crate stands at %.3f m (was 0.400: stacks lower)" % [crate.mass, c.max_stage_now(), c.is_flattened(), h1, top])
	var dmg := c.damage.duplicate()
	for bb in crate.bottles():
		bb.queue_free()
	crate.queue_free()
	await _frames(60)
	_check(c.damage == dmg and absf(PsxPlayer.body_aabb(box).size.y - h1) < 0.003, "the crumple lasts after the crate is gone (height %.3f m)" % PsxPlayer.body_aabb(box).size.y)
	await _frames(90)
	_check(box.sleeping and not c.is_physics_processing(), "a resting box runs no crumple process (sleeping %s, process %s)" % [box.sleeping, c.is_physics_processing()])
	box.queue_free()
	# a hard throw crumples the face that hit the wall, a gentle one does not
	var wall := _wall(O + Vector3(5.0, 0.5, 0), Vector3(0.2, 1.0, 2.0))
	var res: Array = []
	for v in [2.0, PsxPlayer.THROW_MAX]:
		var sb := _box("Box_Small", "hoshino", O + Vector3(4.3, 0.2, 0))
		await _frames(2)
		sb.linear_velocity = Vector3(v, 0, 0)
		await _frames(40)
		var best := 0.0
		var bz := -1
		for z in sb.crumple.zone_count():
			if sb.crumple.get_stage(z) > best:
				best = sb.crumple.get_stage(z)
				bz = z
		var n := sb.crumple.n
		res.append([v, 0.5 * sb.mass * v * v, best, bz / (n * n) if bz >= 0 else -1])
		sb.queue_free()
		await _frames(2)
	_check(res[0][2] == 0.0 and res[1][2] >= 1.0 and res[1][3] == 0,
		"throws at the wall: %.1f m/s (%.1f J) no crumple; %.1f m/s (%.1f J, charged throw) stage %.2f on face %d (+x: the face that hit the wall; stage 1 from %.0f J/m^2)" % [res[0][0], res[0][1], res[1][0], res[1][1], res[1][2], res[1][3], cst.of("box", "impact_t1")])
	wall.queue_free()


# ------------------------------------------------------------------ keg
func _keg() -> void:
	var a := PsxKit.asset("beer_keg")
	var full := PsxKit.prop(a)
	root.add_child(full)
	full.position = O + Vector3(8, 0.002, 0)
	var empty := PsxKit.prop(a)
	empty.fill_state = 0
	root.add_child(empty)
	empty.position = O + Vector3(8, 0.002, 2)
	var clangs: Array = []
	empty.struck.connect(func(e: float, _o: Object) -> void: clangs.append(e))
	await _frames(20)
	_check(is_equal_approx(full.mass, 14.5) and is_equal_approx(empty.mass, 4.5) and not PsxPlayer.carryable(full) and PsxPlayer.carryable(empty)
		and full.surface == "metal" and full.collision_info.get("shape") == "cylinder",
		"keg: full %.1f kg (pushed), empty %.1f kg (carried), surface %s, cylinder collision" % [full.mass, empty.mass, full.surface])
	# tip it over
	full.sleeping = false
	full.angular_velocity = Vector3(8.0, 0, 0)          # a shove at the top (it needs ~3.3 rad/s to go over its edge)
	full.linear_velocity = Vector3(0, 0, 0.6)
	await _frames(120)
	var axis := full.global_basis.y.normalized()
	_check(absf(axis.dot(Vector3.UP)) < 0.15, "tipped: the keg lies on its side (axis . up %.2f)" % axis.dot(Vector3.UP))
	# the empty keg dropped from 0.5 m: a metal clang (the hook for the sound; a NEW contact: the impact measure keys
	# contacts by collider and shape, so a keg tipping over while it already touches the floor reports none)
	empty.global_position = O + Vector3(8, 0.5, 2)
	empty.sleeping = false
	await _frames(40)
	_check(not clangs.is_empty() and clangs.max() > 15.0, "clang hook: struck(energy) when the empty keg lands from 0.5 m (%d hits, max %.1f J; 4.5 kg x 9.8 x 0.5 = 22 J)" % [clangs.size(), clangs.max() if not clangs.is_empty() else 0.0])
	# push it across its axis: it rolls (angular speed about the axis x radius ~ its speed)
	var across := axis.cross(Vector3.UP).normalized()
	var p0 := full.global_position
	full.sleeping = false
	full.linear_velocity = across * 1.0
	await _frames(20)
	var v := full.linear_velocity.length()
	var w := absf(full.angular_velocity.dot(full.global_basis.y.normalized()))
	await _frames(40)
	var moved := (full.global_position - p0).length()
	_check(v > 0.3 and w * 0.12 > 0.8 * v and moved > 0.4, "the keg rolls: %.2f m/s with %.2f rad/s about its axis (x r 0.12 = %.2f m/s), %.2f m in 1 s" % [v, w, w * 0.12, moved])
	full.queue_free()
	empty.queue_free()


# ------------------------------------------------------------------ bucket and tap
func _bucket_tap() -> void:
	var cst := PsxTuning.live(PsxContainer.DEFAULT_PRESET) as PsxContainerPreset
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_Tap") == null:
		_check(false, "no Kit_Tap (building_services) for the tap test")
		return
	var b := PsxBuilding.new()
	b.name = "TapWall"
	b.position = O + Vector3(-6, 0, -6)
	root.add_child(b)
	await process_frame
	b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3.ZERO))
	var tp := b.add_piece("Kit_Tap", Transform3D(Basis(), Vector3(0.75, 0.6, 0)))
	tp.grid_offset = Vector3(0, 0.1, 0)
	await _frames(2)
	var tb: PsxBuildingTap = b.piece_bodies.get(tp)
	var spout := tb.stream.global_position
	var bucket := PsxKit.prop(PsxKit.asset("plastic_bucket"))
	root.add_child(bucket)
	bucket.position = Vector3(spout.x, O.y + 0.002, spout.z)
	await _frames(40)
	var c := bucket.container
	_check(c != null and is_equal_approx(c.capacity_l, 10.0) and is_equal_approx(c.spill_deg, 60.0) and c.nests and is_equal_approx(c.nest_offset, 0.14)
		and is_equal_approx(bucket.mass, 0.5) and bucket.bail != null and bucket.collision_info.get("count") == 5 and c.surface != null and not c.surface.visible,
		"bucket: container %.0f L, spill %.0f deg, nests at %.2f m, empty %.2f kg, 5 collision parts (open top), bail, the water disc hidden" % [c.capacity_l if c else 0.0, c.spill_deg if c else 0.0, c.nest_offset if c else 0.0, bucket.mass])
	var y_disc0 := c.surface.global_position.y
	tb.use()
	await _frames(PsxWaterStream.RECAST + 32)
	var flow := (b.settings()).f("water_flow")
	var w1 := c.water_l
	await _frames(60)
	var rate := (c.water_l - w1) / 1.0
	_check(tb.is_running() and tb.hit().get("collider") == bucket and absf(rate - flow) < 0.02 and c.surface.visible,
		"the tap runs into the bucket (stream hits %s): %.3f L/s (water_flow %.2f), the disc shows" % [tb.hit().get("collider"), rate, flow])
	# fill to capacity (a faster flow for the test; the same path)
	var bp := b.settings()
	var old := bp.water_flow
	bp.water_flow = 3.0
	for i in 400:
		await physics_frame
		if c.water_l >= c.capacity_l:
			break
	bp.water_flow = old
	await _frames(30)
	var lvl := c.level_y()
	_check(is_equal_approx(c.water_l, c.capacity_l) and absf(bucket.mass - (0.5 + 10.0 * cst.f("water_density"))) < 0.001 and PsxPlayer.carryable(bucket)
		and c.surface.global_position.y > y_disc0 + 0.1 and lvl < c.rim_y and absf(c.surface.global_position.y - (bucket.global_position.y + lvl)) < 0.005,
		"filled to capacity %.1f L: mass %.2f kg (empty 0.5 + water), carryable by the bail (carry_max %.0f kg); the disc rose %.3f -> %.3f m (rim %.3f), scale %.2f" % [c.water_l, bucket.mass, cst.f("carry_max"),
		y_disc0 - O.y, c.surface.global_position.y - O.y, c.rim_y, c.surface.scale.x])
	tb.use()
	await _frames(40)
	_check(not tb.is_running() and is_equal_approx(c.water_l, c.capacity_l), "tap off: the water stays (%.2f L)" % c.water_l)
	# tipping: water stays at 55 deg, pours past 60
	bucket.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	bucket.freeze = true
	var base := bucket.global_transform
	var tilt_to := func(deg: float) -> void:
		bucket.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(deg)), base.origin + Vector3(0, 0.3, 0))
		c._wake()
	tilt_to.call(55.0)
	await _frames(40)
	var w55 := c.water_l
	tilt_to.call(65.0)
	var spilled := [0.0]
	c.spilled.connect(func(l: float) -> void: spilled[0] += l)
	await _frames(30)
	var pouring := c.pour.emitting
	var w65 := c.water_l
	tilt_to.call(150.0)
	await _frames(240)
	_check(is_equal_approx(w55, 10.0) and w65 < 10.0 - 0.3 and pouring and c.water_l < 0.01 and absf(spilled[0] - 10.0) < 0.01 and not c.surface.visible
		and absf(bucket.mass - 0.5) < 0.01,
		"tilt 55 deg: %.2f L stays; 65 deg: pours (%.2f L left after 0.5 s, particles %s, colour %s); upside down: empty (%.2f L spilled), mass %.2f kg" % [w55, w65, pouring,
		(c.pour.mesh.material as StandardMaterial3D).albedo_color if c.pour.mesh else null, spilled[0], bucket.mass])
	await _frames(60)
	bucket.queue_free()
	b.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ ride along, bail
func _ride_along() -> void:
	var cst := PsxTuning.live(PsxContainer.DEFAULT_PRESET) as PsxContainerPreset
	var at := O + Vector3(-3, 0, 4)
	var bucket := PsxKit.prop(PsxKit.asset("plastic_bucket"))
	root.add_child(bucket)
	bucket.position = at + Vector3(0, 0.002, 0)
	var can_a := PsxKit.asset("soda_can_330")
	var cans: Array[PsxProp] = []
	for i in 2:
		var cn := PsxKit.prop(can_a, false, PsxKit.variant_at(can_a, i)) if not can_a.is_empty() else PsxKit.prop(PsxKit.asset("cardboard_box"), false, "plain", "Box_Small")
		root.add_child(cn)
		cn.position = at + Vector3(-0.05 + i * 0.09, 0.03, 0)
		cans.append(cn)
	await _frames(120)
	var c := bucket.container
	var inside := cans.filter(func(x): return c.inner.has_point(bucket.global_transform.affine_inverse() * PsxContainer.centre_of(x))).size()
	_check(inside == 2 and c.captured.is_empty() and not c.is_physics_processing(), "two cans resting inside the bucket (%d in its inner volume), not captured at rest (%d), no process (%s, bucket sleeping %s)" % [inside, c.captured.size(), c.is_physics_processing(), bucket.sleeping])
	# carry it like the player: pick up, gravity off, the grip to a moving hand
	var rel0: Array = cans.map(func(x): return bucket.global_transform.affine_inverse() * x.global_position)
	bucket.freeze = false
	bucket.gravity_scale = 0.0
	bucket.on_pickup()
	bucket.angular_damp = 8.0
	var hand0: Vector3 = bucket.bail.grip_world()
	var max_swing := 0.0
	var max_grip_err := 0.0
	for f in 150:
		var t := float(f) / 60.0
		var hand := hand0 + Vector3(0, minf(0.8, t * 1.6), 0) + Vector3(minf(1.2, t * 1.5) if f < 80 else 1.2, 0, 0)
		_carry(bucket, hand)
		await physics_frame
		max_swing = maxf(max_swing, bucket.bail.swing_deg())
		if f > 100:
			max_grip_err = maxf(max_grip_err, bucket.bail.grip_world().distance_to(hand))
	var drift := 0.0
	for i in cans.size():
		drift = maxf(drift, (bucket.global_transform.affine_inverse() * cans[i].global_position).distance_to(rel0[i]))
	_check(c.contents().size() == 2 and cans.all(func(x): return x.carrier == c and x.freeze) and drift < 0.02,
		"carried 1.2 m across and 0.8 m up: both cans ride inside (captured %d, frozen, drift %.4f m)" % [c.contents().size(), drift])
	_check(max_swing > 3.0 and max_swing < 60.0 and max_grip_err < 0.08 and absf(bucket.mass - (0.5 + cans[0].mass + cans[1].mass)) < 0.001,
		"it hangs by the bail and swings behind the hand (max swing %.1f deg, grip to hand %.3f m after it settles), mass with the cans %.2f kg" % [max_swing, max_grip_err, bucket.mass])
	# a hard tip throws them out
	bucket.on_drop()
	bucket.gravity_scale = 1.0
	bucket.angular_velocity = Vector3(0, 0, 9.0)
	await _frames(60)
	_check(c.contents().is_empty() and cans.all(func(x): return x.carrier == null and not x.freeze),
		"a hard tip (past %.0f deg): the cans fall out (contents %d)" % [c.spill_deg, c.contents().size()])
	for x in cans:
		x.queue_free()
	bucket.queue_free()
	await _frames(2)
	_check(cst.f("ride_max_accel") > 0.0, "ride-along preset: capture below %.2f m/s, jolt limit %.0f m/s^2" % [cst.f("ride_capture_speed"), cst.f("ride_max_accel")])


## Carry like the player: the joint carry (a bucket's bail, physics QA job 4) or the old velocity drive.
func _carry(b: PsxProp, hand: Vector3) -> void:
	if b.carry_by_joint(hand, 1.0 / 60.0) < 0.0:
		b.linear_velocity = ((b.hold_target(hand) - b.global_position) * 15.0).limit_length(6.0)


# ------------------------------------------------------------------ nesting
func _nesting() -> void:
	var at := O + Vector3(-3, 0, 8)
	var outer := PsxKit.prop(PsxKit.asset("plastic_bucket"))
	root.add_child(outer)
	outer.position = at + Vector3(0, 0.002, 0)
	await _frames(30)
	var inner := PsxKit.prop(PsxKit.asset("plastic_bucket"))
	root.add_child(inner)
	inner.position = at + Vector3(0.02, 0.45, 0.01)
	await _frames(150)
	var dy := inner.global_position.y - outer.global_position.y
	_check(inner.carrier == outer.container and outer.container.nested() == inner and absf(dy - 0.14) < 0.005
		and Vector2(inner.global_position.x - outer.global_position.x, inner.global_position.z - outer.global_position.z).length() < 0.005,
		"a bucket dropped onto another nests: %.3f m above its base (psx_nest_offset 0.14), on its axis" % dy)
	# moved together
	outer.freeze = false
	outer.gravity_scale = 0.0
	outer.on_pickup()
	var h0: Vector3 = outer.bail.grip_world()
	for f in 60:
		_carry(outer, h0 + Vector3(1.0, 0.5, 0) * float(f + 1) / 60.0)
		await physics_frame
	var dy2 := inner.global_position.y - outer.global_position.y
	_check(absf(dy2 - 0.14) < 0.01 and inner.carrier == outer.container, "carried, the nested bucket rides along (%.3f m above)" % dy2)
	outer.on_drop()
	outer.gravity_scale = 1.0
	await _frames(120)
	_check(inner.carrier == outer.container, "set down: still nested (%s)" % inner.carrier)
	# taken out: E (on_pickup) releases it
	inner.freeze = false
	inner.on_pickup()
	_check(inner.carrier == null and outer.container.nested() == null, "picked up: the inner bucket comes out")
	inner.queue_free()
	outer.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ pot, bowl, plant
func _pot_and_bowl(at: Vector3) -> Array:
	var p := PsxKit.prop(PsxKit.asset("pot_and_bowl"))
	root.add_child(p)
	p.position = at
	await _frames(2)
	var pot: PsxProp = null
	var bowl: PsxProp = null
	for b in p.bodies():
		if b.body_name == "Pot":
			pot = b
		elif b.body_name == "Bowl":
			bowl = b
	return [pot, bowl]


func _drop_at(b: PsxProp, at: Vector3, joules: float) -> void:
	b.global_transform = Transform3D(Basis(), at + Vector3(0, 0.03, 0))      # upright, 3 cm above the floor
	b.linear_velocity = Vector3(0, -sqrt(2.0 * joules / b.mass), 0)
	b.angular_velocity = Vector3.ZERO


func _pot() -> void:
	var st := PsxImpact.settings()
	var r := await _pot_and_bowl(O + Vector3(10, 0.002, 8))
	var pot: PsxProp = r[0]
	var bowl: PsxProp = r[1]
	_check(pot != null and bowl != null and pot.impact_class == "terracotta" and bowl.impact_class == "ceramic" and is_equal_approx(pot.mass, 3.0)
		and is_equal_approx(bowl.mass, 0.8) and bowl.container != null and pot.det_nodes.size() == 3,
		"pot_and_bowl: Pot terracotta 3 kg with 3 plant states, Bowl ceramic 0.8 kg container (%s L, spill %s deg)" % [bowl.container.capacity_l if bowl and bowl.container else -1.0, bowl.container.spill_deg if bowl and bowl.container else -1.0])
	bowl.queue_free()
	await _frames(20)
	# 13 J: survives (the fall from 3 cm adds about 1 J)
	_drop_at(pot, O + Vector3(10, 0, 8), 12.0)
	await _frames(30)
	_check(not pot.broken and is_instance_valid(pot), "pot hit at ~13 J: intact (breaks at %.0f J)" % st.break_energy("terracotta"))
	PsxImpact.log.clear()
	_drop_at(pot, O + Vector3(10, 0, 8), 16.0)
	await _frames(10)
	var hit = PsxImpact.log.filter(func(h): return h["class"] == "terracotta").back() if not PsxImpact.log.is_empty() else {}
	var curved := get_nodes_in_group("psx_shards").filter(func(s): return s.get_meta("psx_curved", false))
	var soil := get_nodes_in_group("psx_soil_clumps")
	_check(not is_instance_valid(pot) or pot.broken, "pot hit at %.1f J: broken" % (hit.get("energy", 0.0) if hit is Dictionary else 0.0))
	_check(curved.size() == int(st.f("terracotta_shards")), "%d large curved shards (terracotta_shards %d)" % [curved.size(), int(st.f("terracotta_shards"))])
	var ok_soil := soil.size() == 1
	var plant: Node3D = (soil[0] as PsxProp).det_shown() if ok_soil else null
	await _frames(60)
	var lying := rad_to_deg(acos(clampf((soil[0] as Node3D).global_basis.y.normalized().dot(Vector3.UP), -1, 1))) if ok_soil else 0.0
	_check(ok_soil and plant != null and plant.name == "Plant_Green" and lying > 45.0 and is_equal_approx((soil[0] as PsxProp).mass, st.f("terracotta_soil_mass")),
		"a soil clump (%.1f kg) with its plant (%s) lying in it (%.0f deg from upright)" % [(soil[0] as PsxProp).mass if ok_soil else 0.0, plant.name if plant else "none", lying])
	for s in get_nodes_in_group("psx_shards") + soil:
		s.queue_free()
	await _frames(2)


func _bowl() -> void:
	var st := PsxImpact.settings()
	var r := await _pot_and_bowl(O + Vector3(14, 0.002, 8))
	var pot: PsxProp = r[0]
	var bowl: PsxProp = r[1]
	pot.queue_free()
	await _frames(20)
	var c := bowl.container
	# spills past 25 deg
	c.add_water(2.0)
	bowl.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	bowl.freeze = true
	var base := bowl.global_transform
	bowl.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20.0)), base.origin + Vector3(0, 0.2, 0))
	c._wake()
	await _frames(30)
	var w20 := c.water_l
	bowl.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(30.0)), base.origin + Vector3(0, 0.2, 0))
	c._wake()
	await _frames(30)
	_check(is_equal_approx(w20, 2.0) and c.water_l < 2.0 - 0.3, "bowl: 20 deg keeps %.2f L, 30 deg spills (%.2f L left)" % [w20, c.water_l])
	bowl.global_transform = base
	bowl.freeze = false
	c.water_l = 0.0
	c.add_water(1.0)
	await _frames(60)
	# 4.5 J: survives; 9 J: breaks and spills
	_drop_at(bowl, base.origin, 4.0)
	await _frames(30)
	_check(not bowl.broken, "bowl (%.1f kg with 1 L) hit at ~4.5 J: intact (breaks at %.0f J)" % [bowl.mass, st.break_energy("ceramic")])
	var spl := [0.0]
	c.spilled.connect(func(l: float) -> void: spl[0] += l)
	_drop_at(bowl, base.origin, 8.0)
	await _frames(10)
	var shards := get_nodes_in_group("psx_shards").filter(func(s): return s.get_meta("psx_surface", "") == "ceramic")
	var splash := get_nodes_in_group("psx_water_splash")
	_check((not is_instance_valid(bowl) or bowl.broken) and shards.size() == int(st.f("ceramic_shards")) and splash.size() >= 1 and absf(spl[0] - 1.0) < 0.001,
		"bowl hit at ~9 J: broken, %d white shards, its water splashes out (%.2f L, %d splash)" % [shards.size(), spl[0], splash.size()])
	for s in shards:
		s.queue_free()
	await _frames(2)


func _plant() -> void:
	var r := await _pot_and_bowl(O + Vector3(18, 0.002, 8))
	var pot: PsxProp = r[0]
	var seen: Array = []
	for d in [0.0, 0.3, 0.5, 0.74, 0.8, 1.0]:
		PsxTuning.deterioration = d
		await process_frame
		var shown := pot.det_shown()
		var vis := pot.det_nodes.filter(func(n): return n.visible).size()
		seen.append("%.2f:%s%s" % [d, shown.name.trim_prefix("Plant_") if shown else "none", "" if vis == 1 else "(x%d)" % vis])
	PsxTuning.deterioration = 0.0
	_check(seen == ["0.00:Green", "0.30:Green", "0.50:Wilted", "0.74:Wilted", "0.80:Dead", "1.00:Dead"],
		"the plant swaps with deterioration, live: %s" % [seen])
	pot.queue_free()
	(r[1] as PsxProp).queue_free()
	await _frames(2)
