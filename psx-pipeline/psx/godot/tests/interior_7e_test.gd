extends SceneTree
## Batch 7e interior test (psx-pipeline): the shop counter (PsxCounter), the cash register (PsxRegister) and the
## drinks fridge (PsxFixture with a self-closing door, lane stock, breakable glass, strip light). Headless:
##   godot --headless --path <project> -s res://tests/interior_7e_test.gd
## Uses the manifest GLBs (shop_counter, cash_register, drinks_fridge, breaker_box, soda_can_330, bottle,
## bottle_crate). Expected values come from the GLB extras and the presets (fixture.tres, register.tres,
## fluorescent.tres, impact.tres), so the checks follow the assets.
## Checks: the counter chain has no gap (each module's origin on the previous SOCKET_end; the bounds abut) and the
## corner turns the run 90 deg left with its boxes 45 deg; the run snaps to the grid and 5 deg; a can rests in a
## basket (its holder knows it) and on a staff-side shelf, the register on the flat worktop; the register drawer
## slides 0.3 m (its boxes too) on the player's E and back, beeps, its 9 compartments, its screens glow while the
## building is powered and go dark when the breaker lever cuts the power, it is liftable (12 kg), the shop hook
## opens the drawer; the fridge door opens to 100 deg outward on E and self-closes after the delay, the 72 lane items
## are frozen and look-only behind the closed door and takeable (E) while it is open, the glass survives 59 J and
## breaks at the tempered break energy (60 J pristine; a thrown crate at 70 J) into tempered cubes and frees the
## stock; the strip light and header glow follow the power, steady pristine, flickering decrepit.

const O := Vector3(-47.0, 0.0, 53.0)            # away from the world origin, on the 0.25 m grid
const EPS := 0.001
var fails := 0
var state: PsxSceneState
var player: PsxPlayer


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(s: float) -> void:
	await _frames(int(ceil(s * 60.0)))


func _press(target: Vector3, from: Vector3, action: String = "pickup") -> Object:
	player.teleport(from, 0.0)
	await physics_frame
	player.cam.look_at(target)
	player._update_aim()
	var hov: Object = player.hovered
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	player._unhandled_input(ev)
	return hov


## Mesh bounds of a module in counter space.
func _bounds(c: PsxCounter, i: int) -> AABB:
	var f := c.fixtures[i]
	return f.transform * f.mesh_bounds()


func _run() -> void:
	state = PsxSceneState.new()
	root.add_child(state)
	PsxTuning.deterioration = 0.0
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new(); var gbs := BoxShape3D.new(); gbs.size = Vector3(60, 0.2, 60)
	gcs.shape = gbs; gcs.position = O + Vector3(0, -0.1, 0); ground.add_child(gcs)
	root.add_child(ground)
	for n in ["shop_counter", "cash_register", "drinks_fridge", "breaker_box", "soda_can_330", "bottle"]:
		if PsxKit.asset(n).is_empty():
			_check(false, "manifest asset %s (export + sync first)" % n)
	if fails > 0:
		print("INTERIOR 7E TEST: FAIL (%d)" % fails)
		quit(1)
		return
	player = PsxPlayer.new()
	root.add_child(player)
	player.teleport(O + Vector3(0, 0, 20))
	await _counter()
	await _register()
	await _fridge()
	print("INTERIOR 7E TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ counter
var counter: PsxCounter


func _counter() -> void:
	var a := PsxKit.asset("shop_counter")
	counter = PsxKit.counter(a, PackedStringArray(["Straight_100", "Basket_150", "Corner45", "Straight_100"]))
	counter.position = O
	root.add_child(counter)
	await _frames(2)
	var c := counter
	_check(c.fixtures.size() == 4 and PsxKit.is_counter(a) and PsxKit.is_fixture(a),
		"counter: kit 'counter' is a fixture kit, 4 modules built (%s)" % ", ".join(c.fixtures.map(func(f): return f.root_node)))
	# chain: each module stands exactly on the previous SOCKET_end
	var worst := 0.0
	var worst_b := 0.0
	for i in range(1, c.fixtures.size()):
		var want := c.chain_xf(i - 1)
		var got := c.fixtures[i].transform
		worst = maxf(worst, want.origin.distance_to(got.origin))
		for k in 3:
			worst_b = maxf(worst_b, (want.basis[k] - got.basis[k]).length())
	_check(worst < 1e-5 and worst_b < 1e-5, "counter chain: each module's origin on the previous SOCKET_end (worst %.6f m, basis %.6f)" % [worst, worst_b])
	# no gap: straight modules abut in x, the corner abuts the run after it in x and z
	var b0 := _bounds(c, 0); var b1 := _bounds(c, 1); var b2 := _bounds(c, 2); var b3 := _bounds(c, 3)
	var g01 := b1.position.x - b0.end.x
	var g12 := b2.position.x - b1.end.x
	# after the corner the run goes -z: the same x span as the corner (customer face x 3.1, staff side 2.5), abutting in z
	var g23x := maxf(absf(b3.position.x - b2.position.x), absf(b3.end.x - b2.end.x))
	var g23z := b2.position.z - b3.end.z
	_check(absf(g01) < EPS and absf(g12) < EPS and g23x < EPS and absf(g23z) < EPS,
		"counter: no gap (straight->basket %.4f, basket->corner %.4f, corner->run z %.4f m, same x span within %.4f m)" % [g01, g12, g23z, g23x])
	# the run after the corner: 0.1 m off the 0.25 grid (why it chains instead of snapping), turned 90 deg left
	var o3 := c.fixtures[3].transform.origin
	var r3 := c.fixtures[3].transform.basis.x
	_check(o3.is_equal_approx(Vector3(3.1, 0, -0.6)) and r3.is_equal_approx(Vector3(0, 0, -1)),
		"counter corner: the next module stands at %s (x 3.1 = 0.1 off the grid), its run turned 90 deg left (+x -> %s)" % [o3, r3])
	# corner boxes: rot_z 45 -> turned 45 deg about the vertical
	var ang := -1.0
	var nbox := 0
	for cs in c.fixtures[2].boxes():
		nbox += 1
		if String(cs.name).ends_with("_worktop"):
			var bx := cs.transform.basis.x
			ang = rad_to_deg(atan2(-bx.z, bx.x))
	_check(absf(ang - 45.0) < 0.01 and nbox == 6, "counter corner: %d boxes, the worktop box turned %.2f deg (rot_z 45)" % [nbox, ang])
	# collision per shelf and per basket
	var shelves := 0
	var baskets := 0
	for cs in c.boxes():
		var nm := String(cs.name)
		if nm.contains("shelf_") or nm.contains("row_"):
			shelves += 1
		if nm.contains("Counter_Basket_") and nm.contains("_bottom"):
			baskets += 1
	_check(shelves >= 9 and baskets == 12 and c.holders().size() == 12 and c.find_children("*", "RigidBody3D", true, false).is_empty(),
		"counter: static (no RigidBody3D), %d shelf / row boxes, %d basket bottoms, %d basket holders" % [shelves, baskets, c.holders().size()])
	# snap: the first module's pivot on the grid, 5 deg steps
	var probe := PsxKit.counter(a, PackedStringArray(["Straight_100", "Corner45", "Straight_150"]))
	root.add_child(probe)
	probe.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(37.0)), O + Vector3(6.13, 0.1, 0.07))
	await physics_frame
	var yaw := rad_to_deg(probe.transform.basis.get_euler().y)
	var po := probe.position
	var on_grid := absf(po.x / 0.25 - roundf(po.x / 0.25)) < 1e-4 and absf(po.z / 0.25 - roundf(po.z / 0.25)) < 1e-4
	var w := 0.0
	for i in range(1, probe.fixtures.size()):
		w = maxf(w, (probe.global_transform * probe.chain_xf(i - 1)).origin.distance_to(probe.fixtures[i].global_position))
	_check(on_grid and absf(yaw - 35.0) < 0.01 and absf(po.y - 0.1) < 1e-5 and w < 1e-5,
		"counter snap: 37 deg -> %.2f, pivot %s on the 0.25 grid (height free), the turned chain still exact (%.6f m)" % [yaw, po, w])
	probe.queue_free()
	# a can rests in a basket and on a shelf; the register on the worktop
	var cans := PsxKit.asset("soda_can_330")
	var basket := c.fixtures[1].holders[5]                # Counter_Basket_1_1
	var bk_node := c.fixtures[1].visual.find_child("Counter_Basket_1_1", true, false) as Node3D
	var bk_floor := (bk_node.global_transform * Vector3(0, 0.016, 0)).y
	var can1 := PsxKit.prop(cans, false, "funta")
	root.add_child(can1)
	can1.global_position = basket.global_position + Vector3(0, 0.02, 0)
	var shelf_pt := c.global_transform * (c.fixtures[0].transform * Vector3(0.5, 0.40, -0.35))
	var can2 := PsxKit.prop(cans, false, "pepzi")
	root.add_child(can2)
	can2.global_position = shelf_pt
	var reg := PsxKit.prop(PsxKit.asset("cash_register"))
	root.add_child(reg)
	reg.global_position = c.global_transform * Vector3(1.75, c.worktop_y() + 0.03, -0.3)
	await _wait(2.0)
	var shelf_top := c.global_position.y + 0.36
	_check(absf(can1.global_position.y - bk_floor) < 0.006 and basket.contents().has(can1) and can1.sleeping,
		"counter basket: a can rests in Counter_Basket_1_1 at y %.4f (basket floor %.4f), its holder holds it (%d), asleep" % [can1.global_position.y, bk_floor, basket.contents().size()])
	_check(absf(can2.global_position.y - shelf_top) < 0.006 and can2.sleeping,
		"counter shelf: a can rests on the staff-side shelf_1 at y %.4f (shelf top %.4f), asleep" % [can2.global_position.y, shelf_top])
	var wt := c.global_position.y + c.worktop_y()
	_check(absf(reg.global_position.y - wt) < 0.006 and reg.sleeping,
		"counter worktop: the register rests flat on it at y %.4f (worktop %.4f), asleep" % [reg.global_position.y, wt])
	for n in [can1, can2, reg]:
		n.queue_free()


# ------------------------------------------------------------------ register
var building: PsxBuilding
var breaker: PsxFixture


func _lever() -> PsxFixturePart:
	for p in breaker.parts:
		if p.is_power_main():
			return p
	return null


func _register() -> void:
	# a building with a breaker box: the register stands in it on a counter
	building = PsxBuilding.new()
	building.name = "InteriorBuilding"
	building.position = O + Vector3(0, 0, -10)
	root.add_child(building)
	building.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(0, 0, 0)))
	building.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(2, 0, 0)))
	building.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(4, 0, 0)))
	breaker = PsxKit.fixture(PsxKit.asset("breaker_box"))
	breaker.position = Vector3(5.0, 1.5, -0.2)
	breaker.rotation_degrees.y = 180.0
	building.add_child(breaker)
	var c := PsxKit.counter(PsxKit.asset("shop_counter"), PackedStringArray(["Straight_150"]))
	c.position = Vector3(1.0, 0.0, -2.0)
	building.add_child(c)
	var reg := PsxKit.prop(PsxKit.asset("cash_register"))
	root.add_child(reg)
	reg.global_position = building.global_transform * Vector3(1.75, c.worktop_y() + 0.01, -2.3)
	await _wait(1.0)
	var r := reg.register
	_check(r != null and reg.container == null and r.drawer != null and absf(reg.mass - 12.0) < EPS and PsxPlayer.carryable(reg) and reg.closed_parts().is_empty(),
		"register: PsxRegister on the prop (no PsxContainer), drawer %s, mass %.1f kg (psx_mass), liftable (carry_max %.1f), no Q-open part" % [r.drawer.name if r != null and r.drawer != null else "none", reg.mass, reg.carry_max()])
	var coins := r.compartments.filter(func(h): return h.kind == "coin").size()
	var notes := r.compartments.filter(func(h): return h.kind == "note").size()
	_check(coins == 5 and notes == 4, "register: 9 compartments are holders in the drawer (%d coin cups, %d note slots)" % [coins, notes])
	# drawer: the player's E on the drawer front
	var beeps := [0]
	r.beeped.connect(func(): beeps[0] += 1)
	var d0 := r.drawer.global_position
	var box0: Vector3 = (r._drawer_boxes[0][0] as CollisionShape3D).global_position
	var front := (r._drawer_boxes[1][0] as CollisionShape3D).global_position     # Drawer_front
	var feet := front + reg.global_basis.z * 0.9
	feet.y = building.global_position.y
	var hov = await _press(front, feet)
	var hint := player.hint.text
	await _wait(0.6)
	var moved := r.drawer.global_position - d0
	var bmoved: Vector3 = (r._drawer_boxes[0][0] as CollisionShape3D).global_position - box0
	var out := reg.global_basis.z.normalized()
	_check(hov == reg and r.drawer_open and absf(moved.length() - 0.3) < EPS and moved.normalized().dot(out) > 0.999 and absf(bmoved.length() - 0.3) < EPS and player.held == null,
		"register drawer: E on it (hint '%s') slides it out %.4f m toward the operator (its boxes %.4f m), the register stays on the counter" % [hint, moved.length(), bmoved.length()])
	r.toggle()
	await _wait(0.6)
	_check(not r.drawer_open and r.drawer.global_position.distance_to(d0) < EPS and beeps[0] == 2,
		"register drawer: shut again (%.4f m from rest), %d beeps (hook)" % [r.drawer.global_position.distance_to(d0), beeps[0]])
	# screens: powered glow, dark when the breaker cuts the power
	var lit := r.glow()
	var lever := _lever()
	_check(r.building == building and building.powered and lit > 0.5 and not r.glows.is_empty(),
		"register screens: glow %.2f while %s is powered (own material copy, library neon)" % [lit, r.building.name if r.building != null else "no building"])
	lever.use()
	await _wait(0.3)
	var dark := r.glow()
	_check(not building.powered and dark == 0.0, "register screens: the breaker lever cuts the power -> glow %.2f (dark)" % dark)
	lever.use()
	await _wait(0.3)
	_check(building.powered and absf(r.glow() - lit) < EPS, "register screens: power back -> glow %.2f" % r.glow())
	# shop hook
	var sold := [-1]
	r.sale_made.connect(func(c_: int): sold[0] = c_)
	r.sale(120)
	await _wait(0.6)
	_check(sold[0] == 120 and r.price == 120 and r.drawer_open, "register shop hook: sale(120) shows the price (hook) and opens the drawer")
	r.set_open(false, true)
	# liftable: E elsewhere lifts it
	var top := reg.global_transform * Vector3(-0.1, 0.17, -0.1)
	hov = await _press(top, reg.global_position + reg.global_basis.z * 0.9 + Vector3(0, -reg.global_position.y + building.global_position.y, 0))
	var held_it := player.held == reg
	_check(hov == reg and held_it, "register: E on the body lifts it (12 kg <= carry_max)")
	if held_it:
		player._drop()
	await _wait(0.4)                            # the player's drop timer still holds the register
	reg.queue_free()
	player.teleport(O + Vector3(0, 0, 20))


# ------------------------------------------------------------------ fridge
func _fridge() -> void:
	var fr := PsxKit.fixture(PsxKit.asset("drinks_fridge"))
	fr.position = Vector3(5.0, 0.0, -2.0)
	building.add_child(fr)
	await _frames(3)
	var door := fr.door()
	var st := fr.settings()
	var lanes := fr.lanes
	_check(door != null and door.self_close and door.panes.has("Fridge_Door_Glass") and fr.boxes().size() == 12,
		"fridge: static fixture with %d boxes (walls, floor, ceiling, plinth, header, 5 shelves), self-closing door with its glass box" % fr.boxes().size())
	var fb := fr.footprint_box()
	_check(fb.size.is_equal_approx(Vector3(0.75, fb.size.y, 0.75)) and fb.position.x == 0.0 and absf(fb.end.z) < EPS,
		"fridge: footprint %s from psx_footprint_rect (0.75 x 0.75 incl. the hinge swing room)" % fb)
	# stock: 72 frozen real props, look-only behind the closed door
	var items := lanes.in_lanes()
	var fams := {}
	var vars := {}
	for p in items:
		fams[p.form if p.form != "" else "soda_can_330"] = true
		vars[p.variant] = true
	var frozen := items.all(func(p): return p.freeze and not p.interactive)
	_check(items.size() == 72 and frozen and fams.size() == 4 and vars.size() >= 6 and not fr.lanes_open(),
		"fridge stock: %d lane items, frozen and look-only behind the closed door, families %s, %d variants mixed" % [items.size(), fams.keys(), vars.size()])
	var shelf_ok := true
	for i in lanes.items.size():
		var s: Dictionary = lanes.sockets[i]
		var it = lanes.items[i]
		if it == null or (it as Node3D).position.distance_to((s["xf"] as Transform3D).origin) > 0.002:
			shelf_ok = false
	_check(shelf_ok and lanes.shelf_items(0).size() == 15 and lanes.shelf_items(4).size() == 12,
		"fridge stock: each item at its SOCKET_lane (base), shelf 0: %d cans, shelf 4: %d large bottles" % [lanes.shelf_items(0).size(), lanes.shelf_items(4).size()])
	# the door: E opens it to 100 deg outward
	var glass := door.pane_box("Fridge_Door_Glass")
	var g0 := glass.global_position
	var aim := glass.global_position
	var feet := aim + fr.global_basis.z * 1.0
	feet.y = building.global_position.y
	var hov = await _press(aim, feet)
	var t_open := 0.0
	await physics_frame
	while door.moving() and t_open < 3.0:          # physics door (QA job 2): the motor eases into the stop
		await physics_frame
		t_open += 1.0 / 60.0
	var gout := (glass.global_position - g0).dot(fr.global_basis.z)
	_check(hov == door and door.state and absf(door.angle - 100.0) < 0.3 and gout > 0.2,
		"fridge door: E opens it to %.2f deg in %.2f s, the glass swings %.2f m outward" % [door.angle, t_open, gout])
	var takeable := lanes.in_lanes().all(func(p): return p.interactive)
	_check(fr.lanes_open() and takeable, "fridge stock: takeable while the door is open")
	# take one (E) while it is open
	var target := lanes.shelf_items(1)[2]                  # front row, middle lane
	var tf := target.global_position + Vector3(0, 0.06, 0)
	hov = await _press(tf, tf + fr.global_basis.z * 0.9 + Vector3(0, -tf.y + building.global_position.y, 0))
	var took := player.held == target and not target.freeze
	_check(hov == target and took, "fridge stock: E takes a %s from shelf 1 (unfrozen, in the hand)" % target.variant)
	if took:
		player._drop()
	player.teleport(O + Vector3(0, 0, 20))
	# self-close: the hinge spring (QA job 2) pulls it shut self_close_delay after it got open, then it latches
	await _wait(st.f("self_close_delay") - 0.5)
	var still := door.angle
	var t_close := st.f("self_close_delay") - 0.5
	while not door.is_latched() and t_close < 15.0:
		await physics_frame
		t_close += 1.0 / 60.0
	_check(still > 45.0 and absf(door.angle) < 0.01 and not door.state and door.is_latched() and t_close < st.f("self_close_delay") + 4.0,
		"fridge door: the spring shuts and latches it %.1f s after opening (hold %.1f s): %.1f deg 0.5 s before the hold ends, %.2f after" % [t_close, st.f("self_close_delay"), still, door.angle])
	_check(not fr.lanes_open() and lanes.in_lanes().all(func(p): return not p.interactive) and lanes.in_lanes().size() == 71,
		"fridge stock: look-only again behind the shut door (%d left)" % lanes.in_lanes().size())
	# light and power: steady pristine, dark without power, flickers decrepit
	var li := fr.lights[0]
	var fl := fr.flickers[0]
	_check(fr.light_kinds[0] == "strip" and li.visible and absf(li.light_energy - st.f("strip_energy")) < EPS and not fl.is_processing() and fr.glows.size() == 1 and fr.glows[0].emission_energy_multiplier > 0.5,
		"fridge light: strip light %.2f / %.1f m at the strip, steady pristine (no flicker process), header glow %.2f (psx_flicker_preset %s)" % [li.light_energy, li.omni_range, fr.glows[0].emission_energy_multiplier, fl.preset.resource_path.get_file()])
	_check(fr.group_name() == "", "fridge light: not in the wall switch's light group")
	_lever().use()
	await _wait(0.3)
	_check(not li.visible and fr.glows[0].emission_energy_multiplier == 0.0, "fridge power: the breaker cuts it -> strip light off, header and strip glow 0")
	_lever().use()
	await _wait(0.3)
	state.deterioration = 1.0
	await _wait(0.2)
	var lo := INF; var hi := -INF
	for k in 360:
		await physics_frame
		lo = minf(lo, fl.factor); hi = maxf(hi, fl.factor)
	_check(li.visible and fl.is_processing() and hi - lo > 0.3,
		"fridge light: decrepit flicker (fluorescent preset): brightness factor %.2f .. %.2f over 6 s" % [lo, hi])
	state.deterioration = 0.0
	await _wait(0.2)
	# glass: survives 59 J, breaks at the tempered break energy (pristine 60 J)
	var be := PsxImpact.settings().break_energy("tempered")
	var h := {"collider": door, "shape": glass, "point": glass.global_position, "normal": fr.global_basis.z, "dir": -fr.global_basis.z, "energy": be - 1.0}
	PsxImpact.hit(h)
	await _frames(2)
	_check(absf(be - 60.0) < EPS and fr.broken_panes.is_empty() and not glass.disabled and not bool(h.get("break", true)),
		"fridge glass: tempered break energy %.0f J pristine; a %.0f J hit does not break it" % [be, be - 1.0])
	var crate := PsxKit.prop(PsxKit.asset("bottle_crate")) as PsxCrate
	crate.form = "Crate_TallBeer"
	crate.fill = 0
	root.add_child(crate)
	var dist := 0.6
	crate.global_position = glass.global_position + fr.global_basis.z * dist - Vector3(0, 0.165, 0)
	crate.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	crate.linear_damp = 0.0
	crate.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	crate.angular_damp = 0.0
	crate.gravity_scale = 0.0
	await physics_frame
	PsxImpact.log.clear()
	crate.linear_velocity = -fr.global_basis.z * sqrt(2.0 * 70.0 / crate.mass)
	await _wait(0.6)
	var measured := 0.0
	for e in PsxImpact.log:
		if String(e["class"]) == "tempered":
			measured = maxf(measured, float(e["energy"]))
	var cubes := fr.shard_nodes.size()
	_check(fr.broken_panes.size() == 1 and glass.disabled and not (door.node.find_child("Fridge_Door_Glass", true, false) as Node3D).visible and cubes >= 20 and measured >= be,
		"fridge glass: a crate thrown at %.1f J (measured) breaks it: pane hidden, box off, %d tempered cubes" % [measured, cubes])
	_check(fr.lanes_open() and lanes.in_lanes().all(func(p): return p.interactive) and not door.state,
		"fridge stock: takeable through the broken glass with the door shut")
	crate.queue_free()
	fr.restore_glass()
	await _frames(2)
	_check(fr.broken_panes.is_empty() and not glass.disabled and fr.shard_nodes.is_empty() and not fr.lanes_open(),
		"fridge glass: restore_glass() puts the pane back, the stock is look-only again")
	# B anywhere on the door goes to the glass
	var hb := {"collider": door, "shape": door.get_child(0), "point": door.get_child(0).global_position, "normal": fr.global_basis.z, "dir": -fr.global_basis.z,
		"energy": PsxImpact.settings().synthetic_energy, "synthetic": true}
	PsxImpact.hit(hb)
	await _frames(2)
	_check(fr.broken_panes.size() == 1, "fridge glass: B on the door frame breaks the glass (synthetic hit to the nearest pane)")
	fr.restore_glass()
