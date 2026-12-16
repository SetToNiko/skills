extends SceneTree
## The "multi" level (step 10b, res://levels/multi/multi.tscn), headless:
##   godot --headless --path <project> -s res://tests/multi_level_test.gd
## Run it with a window (no --headless) to also measure the rendered frame time and draw calls.
## Checks: the level loads away from the world origin; counts of pieces, fixtures and props per the plan
## (environment/xl/multi/job/plan.json, jobs.10b_assembly); the counter's staff gap (>= 0.8 m) and the aisles
## (>= 1.0 m); the state (deterioration 0.4, power on, store room padlocked, shop door unlocked with 営業中 to the
## street); every crate stack still stands and no body falls through the floor after 10 s; the player spawns on the
## pavement and walks in over the step through the open door half; the breaker lever cuts the sign lights and the 4
## fittings (and restores them); the tap fills the bucket under it; the frame time.

const O := Vector3(37.0, 0.0, -23.0)
const LEVEL := "res://levels/multi/multi.tscn"
var fails := 0
var passes := 0
var lv: Node3D


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		passes += 1
		print("PASS ", msg)
	else:
		fails += 1
		print("FAIL ", msg)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## The world AABB of the meshes under a node (visible ones).
static func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var bb := mi.global_transform * mi.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


## The world AABB of a static body's boxes (gondola, counter module).
static func _box_bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if cs.shape is BoxShape3D and not cs.disabled:
			var bb := cs.global_transform * AABB(-(cs.shape as BoxShape3D).size / 2.0, (cs.shape as BoxShape3D).size)
			out = bb if first else out.merge(bb)
			first = false
	return out


func _run() -> void:
	if not ResourceLoader.exists(LEVEL):
		_check(false, "level %s exists" % LEVEL)
		_end()
		return
	lv = (load(LEVEL) as PackedScene).instantiate() as Node3D
	lv.position = O
	root.add_child(lv)
	await lv.dressed
	await _frames(2)                     # the crates fill their bottles at the end of the frame they were placed in
	var shop: PsxBuilding = lv.shop
	_check(shop != null and lv.player != null and lv.ready_done, "the level loads (at %s, away from the origin), the building, the player and the dressing are there" % O)

	# ----------------------------------------------------------------- counts per the plan
	var pieces := shop.pieces()
	var names := {}
	for p in pieces:
		names[p.piece] = names.get(p.piece, 0) + 1
	var walls_g := int(names.get("Kit_WallG_200", 0)) + int(names.get("Kit_WallG_100", 0)) + int(names.get("Kit_WallG_050", 0)) + int(names.get("Kit_WallG_025", 0))
	_check(pieces.size() >= 390 and shop.decals().size() >= 39 and int(names.get("Kit_Floor_100", 0)) == 43 and int(names.get("Kit_Ceiling_100", 0)) == 44
		and int(names.get("Kit_Roof_200", 0)) == 12 and int(names.get("Kit_Window_125", 0)) == 3 and int(names.get("Kit_WindowCard", 0)) == 3
		and int(names.get("Kit_DoorwayFrame_100", 0)) == 1 and int(names.get("Kit_Noren_090", 0)) == 1 and int(names.get("Kit_Skirting_200", 0)) >= 6,
		"building: %d pieces (%d decals): floor tiles %d (shop 42 + stub), ceiling tiles %d (shop 42 + niche 2), roof %d, ground walls %d, 3 windows + cards, doorway + noren, skirting %d runs" % [
			pieces.size(), shop.decals().size(), names.get("Kit_Floor_100", 0), names.get("Kit_Ceiling_100", 0), names.get("Kit_Roof_200", 0), walls_g,
			int(names.get("Kit_Skirting_200", 0)) + int(names.get("Kit_Skirting_100", 0)) + int(names.get("Kit_Skirting_050", 0)) + int(names.get("Kit_Skirting_025", 0))])
	var asph := int(names.get("Kit_Asphalt_200", 0)) + int(names.get("Kit_Asphalt_050", 0))
	_check(asph == 77 and int(names.get("Kit_Drain_050", 0)) == 1 and int(names.get("Kit_GroundDecal_line_edge", 0)) == 14
		and int(names.get("Kit_GroundDecal_line_dash", 0)) == 14 and int(names.get("Kit_GroundDecal_manhole", 0)) == 1,
		"street: %d asphalt tiles (pavement + road 28 m, side alleys), the drain, 14 edge-line + 14 dash decals, a manhole, %d wear decals" % [asph,
			int(names.get("Kit_GroundDecal_crack", 0)) + int(names.get("Kit_GroundDecal_oil", 0)) + int(names.get("Kit_GroundDecal_patch", 0))])
	var fits: Array[PsxFixture] = []
	for c in shop.get_children():
		if c is PsxFixture and String(c.name).begins_with("Shop_Fluorescent"):
			fits.append(c)
	var counter := shop.get_node_or_null("Shop_Counter") as PsxCounter
	var fridge := shop.get_node_or_null("Shop_Fridge") as PsxFixture
	_check(fits.size() == 4 and counter != null and counter.fixtures.size() == 3 and fridge != null and shop.get_node_or_null("Shop_WallSwitch") != null
		and shop.get_node_or_null("Svc_BreakerBox") != null and shop.get_node_or_null("MultiPole") != null and shop.find_children("*", "PsxCable", true, false).size() == 3,
		"interior fixtures: 4 fittings, the L-counter (%d modules), the fridge, the wall switch; services breaker box; pole + 3 cables" % (counter.fixtures.size() if counter else 0))
	var stock := 0
	var forms := {}
	var look_only := true
	for g in lv.gondolas:
		stock += g.stock_count()
		look_only = look_only and g.look != null and g.cans.is_empty()
		for it in g.cans:
			if is_instance_valid(it) and it.form != "":
				forms[it.form] = true
		if g.look != null:
			for it in g.look.items:
				if String(it["form"]) != "":
					forms[String(it["form"])] = true
	_check(lv.gondolas.size() == 3 and lv.gondolas[0].bays == 3 and lv.gondolas[0].double_sided and lv.gondolas[2].bays == 4 and not lv.gondolas[2].double_sided
		and stock > 500 and forms.has("Bottle_Large") and forms.has("Bottle_Beer") and forms.has("Bottle_Small") and look_only, "gondolas: 2 double-sided islands of 3 bays + a 4-bay wall run, %d LOOK-ONLY stock items (PsxLookStock, no bodies), bottles of every size %s" % [stock, forms.keys()])
	var low_ok := true
	for g in lv.gondolas:
		if g.look != null:
			for it in g.look.items:
				if String(it["form"]) == "Bottle_Large":
					low_ok = low_ok and (it["xf"] as Transform3D).origin.y < 0.2
	_check(low_ok, "liquor-shop stocking: the 1.8 L bottles stand on the base decks (lowest level)")
	var crates := 0
	var full := true
	for st in lv.crate_stacks:
		for c in st:
			crates += 1
			full = full and (c as PsxCrate).bottle_count() == (c as PsxCrate).slots.size() and (c as PsxCrate).slots.size() > 0 and (c as PsxCrate).look != null
	_check(lv.crate_stacks.size() == 4 and crates == 14 and full, "4 crate stacks per the photo (3 + 4 + 2 + 5 = %d crates), all FULL, bottles look-only" % crates)
	var hose := lv.get_node_or_null("HoseCoil")
	var umbrellas := lv.find_children("Umbrella*", "", false, false).size()
	var bucket_n: PsxProp = lv.buckets[1] if lv.buckets.size() > 1 else null
	_check(lv.get_node_or_null("Sack") != null and lv.get_node_or_null("Box_Large") != null and lv.get_node_or_null("Box_Medium") != null and lv.get_node_or_null("Box_Small") != null
		and lv.get_node_or_null("Keg_Full") != null and lv.get_node_or_null("Keg_Empty") != null and lv.get_node_or_null("Trolley") != null
		and lv.get_node_or_null("Doormat") != null and lv.get_node_or_null("Bicycle") != null and lv.get_node_or_null("Grate") != null
		and lv.get_node_or_null("PotAndBowl") != null and lv.buckets.size() == 2 and bucket_n != null and bucket_n.container != null and bucket_n.container.nested
		and hose != null and umbrellas == 2 and lv.register != null and lv.vending != null and lv.vending.skin == "kooka_kola_jp",
		"exterior props: sack, 3 boxes, full + empty keg, trolley, doormat, bike, grate, pot + bowl, 2 buckets (one nested: %s), hose coil, %d umbrellas, the register, vending skin %s" % [
			bucket_n.container.nested if bucket_n and bucket_n.container else "?", umbrellas, lv.vending.skin if lv.vending else "?"])
	_check(lv.get_node_or_null("Closet_Crate_0") != null and lv.get_node_or_null("Closet_Crate_1") != null and lv.get_node_or_null("Closet_Keg") != null
		and lv.find_children("Closet_Box_*", "", false, false).size() == 3,
		"closet: 2 spare crates, a full keg, 3 boxes on the wall shelf")

	# ----------------------------------------------------------------- layout: staff gap, aisles, door clear
	var back_z := O.z - 5.8
	var cb := _box_bounds(counter) if counter else AABB()
	var staff_gap := cb.position.z - back_z
	_check(staff_gap >= 0.8, "counter: the staff gap at the open end of the L is %.2f m (>= 0.8; 7e had 0.55)" % staff_gap)
	var i0 := _box_bounds(lv.gondolas[0]); var i1 := _box_bounds(lv.gondolas[1]); var wr := _box_bounds(lv.gondolas[2])
	var aisles := {"between the islands": i0.position.z - i1.end.z, "behind island 2": i1.position.z - back_z,
		"islands to the wall run": i0.position.x - wr.end.x, "islands to the counter": cb.position.x - maxf(i0.end.x, i1.end.x)}
	var amin := 99.0
	for k in aisles:
		amin = minf(amin, float(aisles[k]))
	_check(amin >= 0.99, "aisles >= 1.0 m: %s" % ", ".join(aisles.keys().map(func(k): return "%s %.2f" % [k, aisles[k]])))
	var door_clear := true
	for st in lv.crate_stacks:
		for c in st:
			var x := (c as Node3D).global_position.x - O.x
			door_clear = door_clear and (x + 0.23 < 1.75 or x - 0.23 > 3.25)
	_check(door_clear, "the shop door (x 1.75..3.25) and its step are clear of crates")

	# ----------------------------------------------------------------- state
	var slide := shop.get_node_or_null("Kit_SlideDoor_150") as PsxBuildingPiece
	var sign := shop.get_node_or_null("Door_OpenSign") as PsxBuildingPiece
	var leaf_l := shop.get_node_or_null("StoreRoom_Leaf_left") as PsxBuildingPiece
	_check(is_equal_approx(lv.state.deterioration, 0.4) and is_equal_approx(PsxTuning.deterioration, 0.4) and shop.powered and slide != null and not slide.locked
		and sign != null and not sign.flipped() and leaf_l != null and leaf_l.padlocked(),
		"state: deterioration %.1f, power on, shop door unlocked (営業中 to the street), store room padlocked" % lv.state.deterioration)
	var lights_on := shop.sign_lights().filter(func(l): return l.visible).size()
	_check(lights_on >= 2 and fits.all(func(f): return f.lit()), "lit at dusk: %d sign lights, the 4 fittings" % lights_on)

	# ----------------------------------------------------------------- 10 s: stacks stand, nothing falls through
	var start := {}
	for st in lv.crate_stacks:
		for c in st:
			start[c] = (c as Node3D).global_position
	await _frames(600)
	var drift := 0.0
	var tilt := 0.0
	var spilt := 0
	for st in lv.crate_stacks:
		for c in st:
			var cr := c as PsxCrate
			drift = maxf(drift, cr.global_position.distance_to(start[c]))
			tilt = maxf(tilt, cr.tilt_deg())
			spilt += cr.slots.size() - cr.bottle_count()
	_check(drift < 0.03 and tilt < 3.0 and spilt == 0, "after 10 s every crate stack stands: drift %.4f m, tilt %.2f deg, %d bottles spilt" % [drift, tilt, spilt])
	var low := INF
	var low_name := ""
	var n_bodies := 0
	for b in lv.find_children("*", "RigidBody3D", true, false):
		n_bodies += 1
		var y := (b as Node3D).global_position.y - O.y
		if y < low:
			low = y
			low_name = String(b.name)
	_check(low > -0.3, "after 10 s no body fell through the floor: %d bodies, the lowest %s at y %.3f (the grate sits in the drain at -0.03)" % [n_bodies, low_name, low])

	# ----------------------------------------------------------------- frame time
	var t_phys := 0.0
	var t_proc := 0.0
	var dc := 0.0
	var u0 := Time.get_ticks_usec()
	for i in 120:
		await process_frame
		t_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		t_proc += Performance.get_monitor(Performance.TIME_PROCESS)
		dc = maxf(dc, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var wall_ms := (Time.get_ticks_usec() - u0) / 120000.0
	print("PERF multi (%s): %.2f ms per frame (%.0f fps), physics tick %.2f ms, process %.2f ms, draw calls %d, bodies %d" % [
		DisplayServer.get_name(), wall_ms, 1000.0 / wall_ms, t_phys / 120.0 * 1000.0, t_proc / 120.0 * 1000.0, dc, n_bodies])
	_check(t_phys / 120.0 * 1000.0 < 16.7, "frame time budget: physics tick %.2f ms < 16.7 ms (60 Hz)" % (t_phys / 120.0 * 1000.0))

	# ----------------------------------------------------------------- the player: pavement -> step -> open door half -> shop
	var p: PsxPlayer = lv.player
	var sp := p.global_position - O
	_check(sp.z > 0.25 and sp.z < 4.0 and absf(sp.y) < 0.05, "the player spawns on the pavement in front of the door: %s" % sp)
	var outer := shop.get_node_or_null("Kit_DoorLeaf_075") as PsxBuildingPiece
	var lo: PsxBuildingLeaf = shop.piece_bodies.get(outer) if outer else null
	if lo != null:
		lo.use()
		while lo.moving():
			await physics_frame
	p.teleport(O + Vector3(2.12, 0, 1.4), 0.0)
	await _frames(10)
	var y0 := p.global_position.y - O.y
	var at := Vector3.ZERO
	Input.action_press("move_forward")
	for f in 240:
		await physics_frame
		at = p.global_position - O
		if at.z < -1.2:
			break
	Input.action_release("move_forward")
	_check(lo != null and absf(y0) < 0.02 and at.z < -1.0 and absf(at.y - 0.1) < 0.02,
		"the player walks from the pavement (y %.3f) over the step through the open door half into the shop: z %.2f, on the floor y %.3f" % [y0, at.z, at.y])

	# ----------------------------------------------------------------- the breaker cuts the sign and the fittings
	var brk := shop.get_node_or_null("Svc_BreakerBox") as PsxFixture
	var lid: PsxFixturePart = null
	var lever: PsxFixturePart = null
	if brk != null:
		for part in brk.parts:
			if part.is_power_main():
				lever = part
			elif lid == null:
				lid = part
	if lid != null and lever != null:
		lid.use()
		await _frames(60)
		lever.use()
		await _frames(60)
		var sign_dark := shop.sign_lights().all(func(l): return not l.visible)
		var fit_dark := fits.all(func(f): return not f.lit())
		_check(not shop.powered and sign_dark and fit_dark, "breaker lever off: building unpowered, %d sign lights dark, the 4 fittings dark" % shop.sign_lights().size())
		lever.use()
		await _frames(60)
		_check(shop.powered and fits.all(func(f): return f.lit()) and shop.sign_lights().filter(func(l): return l.visible).size() >= 2,
			"breaker lever on again: power, sign lights and fittings back")
		lid.use()
	else:
		_check(false, "breaker box with a lid and a power-main lever")

	# ----------------------------------------------------------------- the tap fills the bucket under it
	var taps := shop.taps()
	if taps.is_empty() or lv.buckets.is_empty():
		_check(false, "a tap and a bucket")
	else:
		var tap: PsxBuildingTap = taps[0]
		var before := 0.0
		for bk in lv.buckets:
			before += (bk as PsxProp).container.water_l
		tap.use()
		await _frames(240)
		var after := 0.0
		for bk in lv.buckets:
			after += (bk as PsxProp).container.water_l
		var flow := (PsxTuning.live(PsxBuilding.PRESET_PATH) as PsxBuildingPreset).f("water_flow")
		_check(tap.is_running() and after - before > flow * 4.0 * 0.6,
			"the tap (E) runs into the nested buckets under it: %.2f L in 4 s (flow %.2f L/s at deterioration 0.4)" % [after - before, flow])
		tap.use()
	_end()


func _end() -> void:
	print("MULTI LEVEL TEST: %s (%d passed, %d failed)" % ["PASS" if fails == 0 else "FAIL", passes, fails])
	quit(1 if fails > 0 else 0)
