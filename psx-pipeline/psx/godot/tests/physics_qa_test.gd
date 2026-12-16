extends SceneTree
## Physics & collision QA pass, part A (engine-dev run A, 2026-12-16): game events, physics doors, crumple zones,
## the bucket bail carry. Headless; away from the world origin. Agreed limits (physics_qa_plan.md D / E):
## - EVENTS: the PsxEvents autoload exists; every event below fires (once, with the right values) on the node and on
##   the bus; API calls give the same result as the physical action (doors, crumple, impacts, containers, tap, power,
##   deterioration, pick-up / drop / throw, vehicle grab, crate bottle, umbrella).
## - DOORS (Q13): store-room leaves swing on a HingeJoint3D to their limit (100 deg) with a limited-torque motor and
##   stop there (pushed beyond: the joint holds, never clips through the frame / wall: no collision with the building's
##   static body); closed they latch (frozen): the player walking into a latched door is stopped and the door does not
##   move; a door swinging into the standing player stalls (blocked) and never shoves him (< 2 cm); a heavy prop in the
##   way stalls it (blocked, by = the prop); sliding leaves on a SliderJoint3D; the fridge door shuts on its spring and
##   latches; the breaker lid; opened / closed / latched / blocked events; set_open(1) == use().
## - CRUMPLE (Q1-Q3): zones a live setting (3 -> 2 -> 3 per side); a full crate on 3 stacked empty boxes collapses
##   them (the top one flattened, the crate rests lower), no bounce (the crate never rises > 15 mm after landing: a gated stage snap settles it a little) and no
##   interpenetration (< 1 cm); hits add up; a thrown box and apply_impact give the same stage; the keg dents only
##   (<= keg_max_stage, never flattened); a can stood on flattens (event, hull < 45 % tall); crumpled / flattened events.
## - BAIL (Q4, Q14): a full bucket picked up hangs on joints: the grip stays at the hand body (< 3 cm), the bail on its
##   pivot (< 1 cm), the body below the pivot; walking and stopping swings it (< 60 deg: no spill) and keeps it
##   attached; the player does not move while lifting it (< 1 mm); dropped, the joints go and the bail lies on the rim.

const O := Vector3(-44, 0, 38)
var fails := 0
var bus: PsxEventBus


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _floor(at: Vector3, size: Vector3 = Vector3(60, 0.2, 60)) -> StaticBody3D:
	var fl := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	fl.add_child(cs)
	root.add_child(fl)
	fl.position = at + Vector3(0, -size.y / 2.0, 0)
	return fl


func _box_body(size: Vector3, at: Vector3, mass: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	rb.add_child(cs)
	rb.mass = mass
	root.add_child(rb)
	rb.global_position = at
	return rb


func _events(n: StringName, src = null) -> Array[Dictionary]:
	return bus.find(n, src)


func _run() -> void:
	bus = root.get_node_or_null(^"PsxEvents") as PsxEventBus
	_check(bus != null and ProjectSettings.has_setting("autoload/PsxEvents"), "PsxEvents autoload: %s" % bus)
	if bus == null:
		bus = PsxEventBus.get_bus()
	_floor(O)
	await _frames(2)
	await _doors()
	await _fixture_doors()
	await _crumple()
	await _bail()
	await _events_api()
	print("PHYSICS QA TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ doors (job 2)
func _doors() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_HingeDoor_125") == null:
		print("SKIP doors: building_storeroom is not in the manifest")
		return
	var b := PsxBuilding.new()
	b.name = "QaDoors"
	b.position = O + Vector3(0, 0, -10)
	root.add_child(b)
	await process_frame
	var door := b.add_piece("Kit_HingeDoor_125")
	var ll := b.add_mounted("Kit_PlankLeaf_0625", door, "left")
	var lr := b.add_mounted("Kit_PlankLeaf_0625", door, "right")
	await _frames(3)
	var bl: PsxBuildingLeaf = b.piece_bodies.get(ll)
	var br: PsxBuildingLeaf = b.piece_bodies.get(lr)
	_check(bl != null and br != null and br.door != null and br.is_latched() and br.freeze and br.top_level
		and br.get_collision_exceptions().has(b.body),
		"store-room leaves: physics doors (PsxJointDoor), latched (frozen), no collision with the building body")
	# unlock: padlock off (frame unlocked) and the hasp bar flipped
	door.locked = false
	lr.set_bar(170.0)
	await physics_frame
	_check(br.can_open(), "unlocked: padlock off, bar flipped (hint '%s')" % br.hint())
	bus.clear()
	br.use()
	var t := 0.0
	while br.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	await _frames(10)
	var op := _events(&"opened", br)
	var ul := _events(&"unlatched", br)
	_check(absf(br.get_value() - 100.0) < 0.5 and absf(lr.swing - br.get_value()) < 0.01 and op.size() == 1 and ul.size() == 1 and not br.is_latched(),
		"E: the motor swings it to %.2f deg (limit 100) in %.2f s; the piece follows (%.2f); opened x%d, unlatched x%d" % [br.get_value(), t, lr.swing, op.size(), ul.size()])
	# pushed past the stop: the joint holds (no clip through the frame / wall)
	br.apply_torque_impulse(br.door.axis * 300.0)
	var mx := 0.0
	for f in 60:
		await physics_frame
		mx = maxf(mx, br.get_value())
	_check(mx < 101.5, "pushed hard past the stop: the hinge limit holds (max %.2f deg)" % mx)
	# API = physical: set_open(1) on the other leaf ends where use() did
	bl.set_open(1.0)
	t = 0.0
	while bl.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	await _frames(5)
	_check(absf(bl.get_value() - br.door.open_value) < 0.6, "API set_open(1.0) on the left leaf: %.2f deg = the E result (%.0f)" % [bl.get_value(), br.door.open_value])
	# close: closed + latched once
	bus.clear()
	br.close()
	bl.close()
	t = 0.0
	while (not br.is_latched() or not bl.is_latched()) and t < 4.0:
		await physics_frame
		t += 1.0 / 60.0
	_check(br.is_latched() and bl.is_latched() and br.freeze and _events(&"closed", br).size() == 1 and _events(&"latched", br).size() == 1 and lr.swing == 0.0,
		"close: both latch at 0 in %.2f s (closed x%d, latched x%d)" % [t, _events(&"closed", br).size(), _events(&"latched", br).size()])
	# the player walks into the latched door: stopped, the door does not move
	var player := PsxPlayer.new()
	root.add_child(player)
	player.teleport(b.global_transform * Vector3(0.625, 0, 1.2), 0.0)
	await _frames(10)
	var bx0 := br.global_transform
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	var pz := (b.global_transform.affine_inverse() * player.global_position).z
	_check(pz > 0.15 and br.is_latched() and br.global_transform.origin.distance_to(bx0.origin) < 0.001,
		"the player walks into the latched door: stopped at z %.2f, the door did not move" % pz)
	# the door swings into the standing player: it stalls (blocked) and never shoves him
	player.teleport(b.global_transform * Vector3(0.95, 0, 0.55), 0.0)
	await _frames(20)
	var p0 := player.global_position
	bus.clear()
	br.open()
	for f in 120:
		await physics_frame
	var shove := Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length()
	var blk := _events(&"blocked", br)
	_check(blk.size() >= 1 and br.get_value() < 95.0 and shove < 0.02,
		"swinging into the player: blocked x%d at %.1f deg (by %s), the player moved %.3f m" % [blk.size(), br.get_value(), blk[0]["data"].get("by") if blk.size() > 0 else "-", shove])
	player.teleport(O + Vector3(20, 0, 20))
	br.close_now()
	await _frames(5)
	# a heavy prop in the way stalls it
	var heavy := _box_body(Vector3(0.4, 0.6, 0.4), b.global_transform * Vector3(1.0, 0.31, 0.45), 120.0)
	await _frames(30)
	bus.clear()
	br.open()
	for f in 120:
		await physics_frame
	blk = _events(&"blocked", br)
	_check(blk.size() >= 1 and blk[0]["data"].get("by") == heavy and br.get_value() < 90.0,
		"a 120 kg box in the swing: the door stalls at %.1f deg, blocked by %s" % [br.get_value(), blk[0]["data"].get("by") if blk.size() > 0 else "-"])
	heavy.queue_free()
	br.close_now()
	player.queue_free()
	# sliding leaves (shop front): a SliderJoint3D, latched when closed
	if k.get("pieces", {}).get("Kit_SlideDoor_150") != null:
		var frame := b.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(4, 0, 0)))
		var outer := b.add_mounted("Kit_DoorLeaf_075", frame, "outer")
		await _frames(3)
		var lo: PsxBuildingLeaf = b.piece_bodies.get(outer)
		bus.clear()
		lo.use()
		t = 0.0
		while lo.moving() and t < 3.0:
			await physics_frame
			t += 1.0 / 60.0
		var j := lo.door.joint
		_check(j is SliderJoint3D and absf(lo.get_value() - 0.75) < 0.003 and _events(&"opened", lo).size() == 1,
			"sliding leaf: SliderJoint3D, slides to %.3f m (0.75) in %.2f s, opened x%d" % [lo.get_value(), t, _events(&"opened", lo).size()])
		lo.use()
		t = 0.0
		while not lo.is_latched() and t < 3.0:
			await physics_frame
			t += 1.0 / 60.0
		_check(lo.is_latched() and _events(&"latched", lo).size() == 1, "sliding leaf: back and latched in %.2f s" % t)
	b.queue_free()
	await _frames(2)


func _fixture_doors() -> void:
	if PsxKit.asset("drinks_fridge").is_empty():
		print("SKIP fridge: not in the manifest")
		return
	var fr := PsxKit.fixture(PsxKit.asset("drinks_fridge"))
	fr.position = O + Vector3(6, 0, -14)
	root.add_child(fr)
	await _frames(5)
	var dp: PsxFixturePart = null
	for p in fr.parts:
		if p.self_close:
			dp = p
	if dp == null:
		_check(false, "fridge: no self-closing door part")
		return
	_check(dp.door != null and dp.door.spring and dp.is_latched() and dp.top_level, "fridge door: a physics door with a spring, latched")
	bus.clear()
	dp.use()
	var t := 0.0
	while not (_events(&"opened", dp).size() > 0) and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	var hold := fr.settings().f("self_close_delay")
	var t2 := 0.0
	while not dp.is_latched() and t2 < hold + 6.0:
		await physics_frame
		t2 += 1.0 / 60.0
	_check(_events(&"opened", dp).size() == 1 and dp.is_latched() and _events(&"latched", dp).size() == 1 and t2 > hold - 0.2 and t2 < hold + 5.0 and not fr.lanes_open(),
		"fridge: opened in %.2f s, the spring shut and latched it %.1f s later (hold %.1f s), lanes look-only again" % [t, t2, hold])
	fr.queue_free()
	if PsxKit.asset("breaker_box").is_empty():
		return
	var brk := PsxKit.fixture(PsxKit.asset("breaker_box"))
	brk.position = O + Vector3(9, 1.2, -14)
	root.add_child(brk)
	await _frames(5)
	var lid := brk.part("BreakerLid")
	bus.clear()
	lid.use()
	t = 0.0
	while lid.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	_check(lid.door != null and absf(lid.get_value() - 110.0) < 0.5 and _events(&"opened", lid).size() == 1 and lid.state,
		"breaker lid: a physics door, opens to %.1f deg (110), opened x%d" % [lid.get_value(), _events(&"opened", lid).size()])
	lid.use()
	t = 0.0
	while not lid.is_latched() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	_check(lid.is_latched() and not lid.state and _events(&"latched", lid).size() == 1, "breaker lid: closes and latches in %.2f s" % t)
	brk.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ crumple (job 3)
var _box_n := 0


func _box(form: String, at: Vector3) -> PsxProp:
	var b := PsxKit.prop(PsxKit.asset("cardboard_box"), false, "kooka", form)
	root.add_child(b)
	b.position = at
	_box_n += 1
	if b.crumple != null:
		b.crumple.fold_seed = 4100 + _box_n      # the folds are random per box: a test is repeatable
	return b


func _crate_asset() -> Dictionary:
	for a in PsxKit.assets():
		if PsxKit.is_crate(a):
			return a
	return {}


func _crumple() -> void:
	if PsxKit.asset("cardboard_box").is_empty():
		print("SKIP crumple: no cardboard_box")
		return
	var st := PsxTuning.live(PsxCrumple.DEFAULT_PRESET) as PsxCrumplePreset
	var base := O + Vector3(-8, 0, 0)
	# zones: a live setting
	var z0 := _box("Box_Medium", base + Vector3(-3, 0.002, 3))
	await _frames(5)
	var c0 := z0.crumple
	var n3 := c0.zone_count() if c0 else 0
	st.zones = 2
	st.emit_changed()
	var n2 := c0.zone_count() if c0 else 0
	st.zones = 3
	st.emit_changed()
	_check(c0 != null and c0.profile == "box" and z0.crush == null and n3 == 54 and n2 == 24 and c0.zone_count() == 54,
		"box: PsxCrumple (box profile) replaces PsxCrush; zones 3 x 3 x 6 = %d, live setting 2 -> %d, 3 -> %d" % [n3, n2, c0.zone_count() if c0 else 0])
	# API: apply_crumple raises a zone; events for each whole stage
	bus.clear()
	var zt := c0.zone_at(Vector3(0, 0.15, 0.15), Vector3(0, 0, 1))
	c0.apply_crumple(zt, 2.0)
	var ce := _events(&"crumpled", z0)
	_check(c0.get_stage(zt) == 2 and ce.size() == 2 and int(ce[1]["data"]["zone"]) == zt and int(ce[1]["data"]["stage"]) == 2,
		"apply_crumple(zone %d, 2): stage %d, crumpled x%d (stages 1, 2) with the zone" % [zt, c0.get_stage(zt), ce.size()])
	z0.queue_free()
	# the stack: 3 empty large boxes + a full crate dropped on them
	var bxs: Array[PsxProp] = []
	for i in 3:
		bxs.append(_box("Box_Large", base + Vector3(0, 0.002 + 0.401 * i, 0)))
	await _frames(60)
	var ca := _crate_asset()
	if ca.is_empty():
		_check(false, "no crate for the stack")
		return
	bus.clear()
	var crate := PsxKit.prop(ca, false, "", "Crate_TallBeer") as PsxCrate
	crate.position = base + Vector3(0, 1.25, 0)
	root.add_child(crate)
	var prev := 1e9
	var low := 1e9
	var rise := 0.0
	var landed := false
	var pen := 0.0
	var pen_peak := 0.0
	for f in 300:
		await physics_frame
		var y := crate.global_position.y
		if landed:
			rise = maxf(rise, y - low)
		if f > 10 and absf(y - prev) < 0.0005:
			landed = true
		low = minf(low, y)
		prev = y
		var pn := base.y - PsxPlayer.body_aabb(bxs[0]).position.y
		pen_peak = maxf(pen_peak, pn)
		if f >= 270:
			pen = maxf(pen, pn)                          # at rest (the plan: no interpenetration at rest)
	var top := bxs[2].crumple
	_check(top.is_flattened() and _events(&"flattened", bxs[2]).size() == 1 and crate.global_position.y - base.y < 0.6,
		"a full crate (%.1f kg) on 3 empty boxes: the top box pancaked (flattened x%d), stages %s, the crate rests at %.3f m (was 1.2)"
		% [crate.mass, _events(&"flattened", bxs[2]).size(), bxs.map(func(x): return x.crumple.max_stage_now()), crate.global_position.y - base.y])
	# gated crumple (playtest 1): a stage snap may settle the load a little; no bounce = no rise over 1.5 cm
	_check(rise < 0.015 and pen < 0.01 and pen_peak < 0.04, "no bounce (the crate rose %.4f m after landing), no interpenetration at rest (the bottom box %.4f m into the floor; %.4f m for a moment as the stack snapped)" % [rise, pen, pen_peak])
	var hb := PsxPlayer.body_aabb(bxs[2]).size.y
	_check(hb < 0.4 * 0.35, "the collision follows: the top box's hull is %.3f m tall (0.40 before)" % hb)
	for bb in crate.bottles():
		bb.queue_free()
	crate.queue_free()
	for x in bxs:
		x.queue_free()
	await _frames(5)
	# a thrown box vs apply_impact: the same stage on the same zone
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new()
	var ws := BoxShape3D.new()
	ws.size = Vector3(0.2, 1.0, 2.0)
	wcs.shape = ws
	wall.add_child(wcs)
	root.add_child(wall)
	wall.position = base + Vector3(5.0, 0.5, 4.0)
	var sb := _box("Box_Small", base + Vector3(4.3, 0.2, 4.0))
	await _frames(2)
	PsxImpact.log.clear()
	sb.linear_velocity = Vector3(PsxPlayer.THROW_MAX, 0, 0)
	await _frames(40)
	var hit_e := 0.0
	for e in PsxImpact.log:
		hit_e = maxf(hit_e, float(e["energy"]))
	var zs := -1
	var best := 0.0
	for z in sb.crumple.zone_count():
		if sb.crumple.get_stage(z) > best:
			best = sb.crumple.get_stage(z)
			zs = z
	var sb2 := _box("Box_Small", base + Vector3(2.0, 0.002, 6.0))
	await _frames(20)
	# the centre of the zone the throw hit, on the fresh box (body space)
	var cb := sb2.crumple
	var fz := zs / (cb.n * cb.n)
	var ax := PsxCrumple._face_axes(fz)
	var face := cb.box.get_center()
	var kf: int = fz / 2
	face[kf] = cb.box.end[kf] if fz % 2 == 0 else cb.box.position[kf]
	face[ax.x] = cb.box.position[ax.x] + ((zs % (cb.n * cb.n)) % cb.n + 0.5) / cb.n * cb.box.size[ax.x]
	face[ax.y] = cb.box.position[ax.y] + ((zs % (cb.n * cb.n)) / cb.n + 0.5) / cb.n * cb.box.size[ax.y]
	var fn: Vector3 = PsxCrumple.FACES[fz]
	sb2.crumple.apply_impact(hit_e, sb2.global_transform * face, sb2.global_basis * fn, sb2.crumple.contact_area(wall, Vector3(1, 0, 0)))
	var zs2 := sb2.crumple.zone_at(face, fn)
	_check(zs >= 0 and best >= 1.0 and zs2 == zs and sb2.crumple.get_stage(zs2) == int(best),
		"a charged throw at a wall (%.1f J): zone %d stage %d; apply_impact(%.1f J) on a fresh box: zone %d stage %d (same)" % [hit_e, zs, best, hit_e, zs2, sb2.crumple.get_stage(zs2) if zs2 >= 0 else -1])
	# gated (playtest 1): the same hit again does not pass the next threshold; one over it moves ONE stage
	var s1 := sb2.crumple.get_stage(zs2)
	var area := sb2.crumple.contact_area(wall, Vector3(1, 0, 0))
	sb2.crumple.apply_impact(hit_e, sb2.global_transform * face, sb2.global_basis * fn, area)
	var s_same := sb2.crumple.get_stage(zs2)
	var e3 := sb2.crumple.threshold(3, "impact") * area * 1.05
	sb2.crumple.apply_impact(e3, sb2.global_transform * face, sb2.global_basis * fn, area)
	var s_big := sb2.crumple.get_stage(zs2)
	var d0 := sb2.crumple.damage[zs2]
	await _frames(int(ceil(2.0 * st.f("snap_s") * 60.0)) + 2)        # 2 stages shown (0 -> 2), one per snap_s
	_check(s_same == s1 and s_big == s1 + 1 and d0 < float(s_big) and is_equal_approx(sb2.crumple.damage[zs2], float(s_big)),
		"gated: the same %.1f J hit again stays at stage %d; a %.1f J hit (over stage 3's threshold) moves ONE stage to %d, shown %.2f -> snapped %.2f in %.2f s" % [hit_e, s_same, e3, s_big, d0, sb2.crumple.damage[zs2], st.f("snap_s")])
	sb.queue_free()
	sb2.queue_free()
	wall.queue_free()
	# the keg: dents only (about 10x the box thresholds, never pancakes)
	if not PsxKit.asset("beer_keg").is_empty():
		var keg := PsxKit.prop(PsxKit.asset("beer_keg"))
		keg.fill_state = 0
		root.add_child(keg)
		keg.position = base + Vector3(-3, 0.002, -3)
		await _frames(20)
		bus.clear()
		for i in 6:
			keg.crumple.apply_impact(1000.0, keg.global_transform * Vector3(-0.108, 0.2, 0), keg.global_basis * Vector3(-1, 0, 0))
		var ks := st.of("keg", "load_t1") / st.of("box", "load_t1")
		_check(keg.crumple.profile == "keg" and keg.crumple.zone_count() == 10 and keg.crumple.max_stage_now() <= int(st.of("keg", "max_stage")) and not keg.crumple.is_flattened()
			and _events(&"flattened", keg).is_empty() and ks >= 9.0,
			"keg (cyl_angle_z: 3 rings x 3 sectors + axial = %d zones): six 1000 J hits -> stage %d (max %d), not flattened; thresholds %.0fx the box" % [keg.crumple.zone_count(), keg.crumple.max_stage_now(), int(st.of("keg", "max_stage")), ks])
		keg.queue_free()
	# a can stood on flattens
	if not PsxKit.asset("soda_can_330").is_empty():
		var can := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "pepzi")
		root.add_child(can)
		can.position = base + Vector3(-5, 0.002, -3)
		await _frames(20)
		var h0 := PsxPlayer.body_aabb(can).size.y
		var foot := Node3D.new()
		root.add_child(foot)
		foot.global_position = can.global_position + Vector3(0, 0.12, 0)
		bus.clear()
		for f in 90:
			can.stood_on(foot)
			await physics_frame
		var h1 := PsxPlayer.body_aabb(can).size.y
		_check(can.crumple.profile == "can" and can.crumple.is_flattened() and _events(&"flattened", can).size() == 1 and h1 < h0 * 0.45,
			"a can stood on (75 kg): flattened x%d, collision %.3f -> %.3f m tall" % [_events(&"flattened", can).size(), h0, h1])
		foot.queue_free()
		can.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ bail (job 4)
func _bail() -> void:
	if PsxKit.asset("plastic_bucket").is_empty():
		print("SKIP bail: no plastic_bucket")
		return
	var at := O + Vector3(10, 0, 8)
	var b := PsxKit.prop(PsxKit.asset("plastic_bucket"))
	root.add_child(b)
	b.position = at + Vector3(0, 0.002, 0)
	await _frames(20)
	b.container.add_water(b.container.capacity_l)
	await _frames(5)
	_check(b.bail != null and b.bail.jointed and absf(b.bail.rest_deg - 61.0) < 0.01 and absf(b.bail.hi_deg - 61.0) < 0.01,
		"bucket: bail psx_joint hinge_child (limits %.0f..%.0f, rest %.0f), grip socket %s" % [b.bail.lo_deg, b.bail.hi_deg, b.bail.rest_deg, b.bail.grip_local])
	var p := PsxPlayer.new()
	root.add_child(p)
	p.teleport(at + Vector3(0, 0, 1.0), 0.0)
	await _frames(10)
	var p0 := p.global_position
	bus.clear()
	var ok := p.pick_up(b)
	var gap := 0.0
	var sep := 0.0
	var moved := 0.0
	for f in 90:
		await physics_frame
		moved = maxf(moved, Vector2(p.global_position.x - p0.x, p.global_position.z - p0.z).length())
		if f > 30 and b.bail.hand_body != null:
			gap = maxf(gap, b.bail.grip_world().distance_to(b.bail.hand_body.global_position))
			sep = maxf(sep, b.bail.bail_body.global_position.distance_to(b.bail.pivot_world()))
	var below := b.bail.pivot_world().y - PsxContainer.centre_of(b).y
	_check(ok and p.held == b and b.bail.hinge is HingeJoint3D and b.bail.pin is PinJoint3D and gap < 0.03 and sep < 0.01 and below > 0.05 and moved < 0.001
		and _events(&"picked_up", b).size() == 1,
		"full bucket (%.1f kg) picked up: hinge + pin joints, grip at the hand %.3f m, bail on its pivot %.4f m, body %.2f m below the pivot, the player moved %.4f m, picked_up x%d"
		% [b.mass, gap, sep, below, moved, _events(&"picked_up", b).size()])
	Input.action_press("move_forward")
	var sw := 0.0
	gap = 0.0
	sep = 0.0
	for f in 60:
		await physics_frame
		sw = maxf(sw, b.bail.swing_deg())
		sep = maxf(sep, b.bail.bail_body.global_position.distance_to(b.bail.pivot_world()))
		gap = maxf(gap, b.bail.grip_world().distance_to(b.bail.hand_body.global_position))
	Input.action_release("move_forward")
	for f in 60:
		await physics_frame
		sw = maxf(sw, b.bail.swing_deg())
		sep = maxf(sep, b.bail.bail_body.global_position.distance_to(b.bail.pivot_world()))
		gap = maxf(gap, b.bail.grip_world().distance_to(b.bail.hand_body.global_position))
	var lim := b.container.settings().f("hang_damping")
	_check(p.held == b and sw > 3.0 and sw < float(PsxProp.extras_value(b.visual, "psx_spill_deg", 60.0)) and sep < 0.02 and gap < 0.05 and b.container.water_l > b.container.capacity_l - 0.05,
		"walk 1 s and stop: it swings %.1f deg (natural, < the 60 deg spill angle, damping %.1f), stays attached (pivot %.4f m, grip %.3f m), water %.2f L kept"
		% [sw, lim, sep, gap, b.container.water_l])
	bus.clear()
	p.drop()
	await _frames(40)
	_check(b.bail.bail_body == null and b.bail.hand_body == null and absf(rad_to_deg(b.bail.part.transform.basis.get_euler().x) - b.bail.rest_deg) < 1.0
		and _events(&"dropped", b).size() == 1,
		"dropped: the joints and bodies are gone, the bail lies on the rim (%.1f deg), dropped x%d" % [rad_to_deg(b.bail.part.transform.basis.get_euler().x), _events(&"dropped", b).size()])
	p.queue_free()
	b.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ events + API of the existing behaviours (job 1)
func _events_api() -> void:
	var at := O + Vector3(-14, 0, 10)
	# impacts: API = the physical path (bottle glass)
	if not PsxKit.asset("bottle").is_empty():
		var bt := PsxKit.prop(PsxKit.asset("bottle"))
		root.add_child(bt)
		bt.position = at + Vector3(0, 0.002, 0)
		await _frames(10)
		bus.clear()
		var bcls := bt.impact_class
		var be := PsxImpact.settings().break_energy(bcls)
		var small := bt.apply_impact(be * 0.5, bt.global_position + Vector3(0, 0.1, 0), Vector3(0, 0, 1))
		await _frames(2)
		var big := bt.apply_impact(be * 1.2, bt.global_position + Vector3(0, 0.1, 0), Vector3(0, 0, 1))
		await _frames(2)
		var br := _events(&"broke")
		_check(not small and big and (not is_instance_valid(bt) or bt.is_broken()) and br.size() >= 1 and String(br[0]["data"].get("cls", br[0]["data"].get("class", ""))) == "bottle_glass"
			and absf(float(br[0]["data"]["energy"]) - be * 1.2) < 0.01 and _events(&"impacted").size() >= 2,
			"impact API: %.1f J (half the %s break) keeps it, %.1f J breaks it: broke x%d (%s, %.1f J), impacted x%d"
			% [be * 0.5, bcls, be * 1.2, br.size(), br[0]["data"].get("cls", "") if br.size() > 0 else "-", float(br[0]["data"]["energy"]) if br.size() > 0 else 0.0, _events(&"impacted").size()])
	# containers: filled per litre and full
	if not PsxKit.asset("plastic_bucket").is_empty():
		var bk := PsxKit.prop(PsxKit.asset("plastic_bucket"))
		root.add_child(bk)
		bk.position = at + Vector3(2, 0.002, 0)
		await _frames(10)
		bus.clear()
		bk.container.add_water(1.2)
		bk.container.add_water(0.3)
		bk.container.add_water(1.0)
		var fl := _events(&"filled", bk)
		_check(fl.size() == 2 and is_equal_approx(bk.container.fill_level(), 2.5) and is_equal_approx(float(fl[1]["data"]["litres"]), 2.5),
			"container: add_water 1.2 + 0.3 + 1.0 L -> filled x%d (crossing 1 L, then 2 L: %.1f L), fill_level %.1f" % [fl.size(), float(fl[-1]["data"]["litres"]) if fl.size() > 0 else 0.0, bk.container.fill_level()])
		bk.queue_free()
	# power and deterioration
	var bld := PsxBuilding.new()
	bld.name = "QaPower"
	bld.position = at + Vector3(4, 0, 0)
	root.add_child(bld)
	await _frames(2)
	bus.clear()
	bld.set_powered(false)
	var pc := _events(&"power_changed", bld)
	_check(pc.size() == 1 and pc[0]["data"]["on"] == false and not bld.is_powered(), "power: set_powered(false) -> power_changed(on false) on PsxEvents")
	bld.set_powered(true)
	bld.queue_free()
	var w := PsxTuning.watcher()
	await _frames(2)
	bus.clear()
	PsxTuning.deterioration = 0.3
	await _frames(1)
	var dc := _events(&"deterioration_changed")
	_check(dc.size() >= 1 and is_equal_approx(float(dc[-1]["data"]["value"]), 0.3), "deterioration: 0.3 -> deterioration_changed(0.3) on PsxEvents (watcher %s)" % w)
	PsxTuning.deterioration = 0.0
	# pick-up / drop / throw (player API = E)
	if not PsxKit.asset("soda_can_330").is_empty():
		var can := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "pepzi")
		root.add_child(can)
		can.position = at + Vector3(0, 0.002, 3)
		var p := PsxPlayer.new()
		root.add_child(p)
		p.teleport(at + Vector3(0, 0, 4.0), 0.0)
		await _frames(10)
		bus.clear()
		var got := p.pick_up(can)
		await _frames(20)
		p.drop()
		await _frames(30)
		p.pick_up(can)
		await _frames(20)
		p.throw_held(PsxPlayer.THROW)
		await _frames(2)
		var th := _events(&"thrown", can)
		var v: Vector3 = th[0]["data"].get("velocity", Vector3.ZERO) if th.size() > 0 else Vector3.ZERO
		_check(got and _events(&"picked_up", can).size() == 2 and _events(&"dropped", can).size() == 1 and th.size() == 1 and absf(v.length() - PsxPlayer.THROW) < 0.01,
			"player API: pick_up x%d, drop x%d, throw x%d at %.2f m/s (THROW %.1f)" % [_events(&"picked_up", can).size(), _events(&"dropped", can).size(), th.size(), v.length(), PsxPlayer.THROW])
		await _frames(30)
		# vehicle grab
		var tro := PsxKit.asset("hand_trolley")
		if not tro.is_empty():
			var tr := PsxKit.prop(tro)
			root.add_child(tr)
			tr.position = at + Vector3(4, 0.05, 4)
			await _frames(30)
			bus.clear()
			p.teleport(at + Vector3(4, 0, 5.2), 0.0)
			await _frames(5)
			var g := p.grab_vehicle(tr.vehicle)
			await _frames(5)
			p.let_go()
			await _frames(2)
			var gc := _events(&"grabbed_changed", tr)
			_check(g and gc.size() == 2 and gc[0]["data"]["on"] == true and gc[1]["data"]["on"] == false, "vehicle: grab_vehicle / let_go -> grabbed_changed(true, false) on PsxEvents (%d)" % gc.size())
			tr.queue_free()
		p.queue_free()
		can.queue_free()
	# crate: take a bottle
	var ca := _crate_asset()
	if not ca.is_empty():
		var cr := PsxKit.prop(ca, false, "", "Crate_TallBeer") as PsxCrate
		cr.position = at + Vector3(-3, 0.002, 0)
		root.add_child(cr)
		await _frames(20)
		bus.clear()
		var one: PsxProp = cr.bottles()[0] if not cr.bottles().is_empty() else null
		if one != null:
			one.on_pickup()
		var bt2 := _events(&"bottle_taken", cr)
		_check(one != null and bt2.size() == 1 and bt2[0]["data"]["bottle"] == one, "crate: a bottle taken out -> bottle_taken(bottle) on PsxEvents")
		for b in cr.bottles():
			b.queue_free()
		if one != null:
			one.queue_free()
		cr.queue_free()
	# umbrella open / close
	if not PsxKit.asset("umbrella").is_empty():
		var u := PsxKit.prop(PsxKit.asset("umbrella")) as PsxUmbrella
		root.add_child(u)
		u.position = at + Vector3(-5, 0.05, 3)
		await _frames(5)
		bus.clear()
		u.set_open(true)
		u.set_open(false)
		var oc := _events(&"opened_changed", u)
		_check(oc.size() == 2 and oc[0]["data"]["open"] == true and oc[1]["data"]["open"] == false, "umbrella: set_open -> opened_changed(true, false)")
		u.queue_free()
	await _frames(2)
