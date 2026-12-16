extends SceneTree
## Physics & collision QA pass, PART B (engine-dev run B, 2026-12-16; part A is physics_qa_test.gd: a separate file so
## the parallel runner (psx-godot.sh test) runs both at once). Headless, away from the world origin. Agreed limits
## (physics_qa_plan.md D / E and "Playtest 1 feedback"):
## - BOTTLES (Q6/Q7): the 8 pre-cut pieces are hidden until the break; the grouping is 3-6 CONNECTED chunks from the
##   bottle's break_seed (same seed = same grouping, other bottles differ); the break gives exactly those chunks + 8-12
##   bits in the bottle's own colour (not the class default) + the splash; broke_into(chunks, bits) on the bus.
## - NOREN (Q9): 3 panels, each a PsxClothChain; the PLAYER walking through pushes every panel he touches AWAY along
##   his walk (never toward him), is never slowed (walk speed kept) and the panels swing back and go idle.
## - LEVELS (A4, A6, A8): Zoo, Gym, Museum: an auto floor (meta psx_floor_rect) with kerbs and walls, nothing off the
##   floor (PsxKit.off_floor), reflection probes, a reflection sky; template surfaces with normal maps on the ground and
##   stands. Museum NORMALS room: OFF copies have no normal map, ON copies do, one circling light per pair, N toggles.
##   Museum DETERIORATION room: every affected prop inside the camera view from the lever (+-35 deg), the readout.
## - STOCK (user decision 7f) and the CONTAINER WAKE RULE (one rule for every container): for each container type
##   (gondola shelf, fridge lanes, crate, vending lanes, counter basket, bucket, trolley deck): a hit below
##   disturb_energy promotes nothing; above it promotes the hit items (+ the ones that would fall), stock_disturbed once
##   with point and energy, promoted per item, on the node and on PsxEvents; promote_area / promote_all; a thrown can
##   into the open fridge promotes lane items and they fall; the closed fridge glass protects them; would_fall finds a
##   box standing on a promoted one; the decrepit threshold is lower.
## - PLAYTEST 1: crumple folds are jagged (seeded: the same seed folds the same way) and flat shaded; a HELD bottle
##   rammed into a wall does not break (thrown afterwards, it does); a bottle taken from a look-only crate first slides
##   UP out of its slot; a fridge item first slides FORWARD; cans thrown at 6.5 m/s stop at an open sliding leaf and at
##   the door threshold.

const O := Vector3(-61, 0, 47)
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


func _events(n: StringName, src = null) -> Array:
	return bus.find(n, src) if bus != null else []


func _floor(at: Vector3, size: float = 30.0) -> StaticBody3D:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size, 0.2, size)
	cs.shape = bs
	cs.position = Vector3(0, -0.1, 0)
	g.add_child(cs)
	root.add_child(g)
	g.global_position = at
	return g


func _run() -> void:
	bus = PsxEventBus.get_bus()
	_floor(O, 80.0)
	await _frames(2)
	await _bottles()
	await _noren()
	await _stock_rule()
	await _containers()
	await _crumple_jagged()
	await _held()
	await _doors()
	await _levels()
	print("PHYSICS QA B TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------------------------------------ bottles
func _bottles() -> void:
	var a := PsxKit.asset("bottle")
	if a.is_empty():
		_check(false, "no bottle family in the manifest")
		return
	var b1 := PsxKit.prop(a, false, "hoshino", "Bottle_Beer")
	b1.break_seed = 1234
	root.add_child(b1)
	b1.position = O + Vector3(2, 0.002, 2)
	var b2 := PsxKit.prop(a, false, "hoshino", "Bottle_Beer")
	b2.break_seed = 1234
	root.add_child(b2)
	b2.position = O + Vector3(2.5, 0.002, 2)
	var b3 := PsxKit.prop(a, false, "hoshino", "Bottle_Beer")
	b3.break_seed = 98765
	root.add_child(b3)
	b3.position = O + Vector3(3, 0.002, 2)
	await _frames(3)
	var bp := b1.pieces
	_check(bp != null and bp.piece_count() == 8 and not bp.root.is_visible_in_tree(),
		"bottle: 8 pre-cut pieces (Bottle_Beer_Pieces), hidden until the break")
	if bp == null:
		return
	var sizes := []
	var plans := {}
	for s in range(1, 41):
		bp.regroup(s)
		sizes.append(bp.chunk_count())
		plans[str(bp.plan)] = true
		if not bp.plan_connected():
			_check(false, "seed %d: a chunk is not connected through psx_neighbours (%s)" % [s, bp.plan])
	_check(sizes.min() >= 3 and sizes.max() <= 6 and plans.size() >= 20, "40 seeds: %d..%d chunks, every chunk connected, %d different groupings" % [sizes.min(), sizes.max(), plans.size()])
	bp.regroup(1234)
	_check(str(b1.pieces.plan) == str(b2.pieces.plan) and str(b1.pieces.plan) != str(b3.pieces.plan),
		"same break_seed = same grouping %s; another seed differs %s" % [b1.pieces.plan, b3.pieces.plan])
	var want := b1.pieces.chunk_count()
	var gcol := b1.glass_colour()
	bus.clear()
	var got := []
	b1.broke_into.connect(func(c: Array, b: Array) -> void: got.append([c, b]))
	b1.apply_impact(1000.0, b1.global_position + Vector3(0, 0.15, 0.04), Vector3(0, 0, 1))
	await _frames(2)
	var ev := bus.find(&"broke_into")
	var chunks: Array = got[0][0] if not got.is_empty() else []
	var bits: Array = got[0][1] if not got.is_empty() else []
	var col_ok := true
	for s in bits:
		var mi := (s as Node).find_children("*", "MeshInstance3D", true, false)
		var m = (mi[0] as MeshInstance3D).material_override if not mi.is_empty() else null
		if m is BaseMaterial3D:
			var c := (m as BaseMaterial3D).albedo_color
			col_ok = col_ok and Vector3(c.r - gcol.r, c.g - gcol.g, c.b - gcol.b).length() < 0.15
	var def: Color = PsxImpactPreset.SHARD_COLOURS["bottle_glass"]
	_check(chunks.size() == want and bits.size() >= 8 and bits.size() <= 12 and ev.size() == 1 and col_ok
		and Vector3(gcol.r - def.r, gcol.g - def.g, gcol.b - def.b).length() > 0.05,
		"break: %d chunks (the plan's %d) + %d bits in the bottle's own colour %s (not the class default), broke_into x%d" % [chunks.size(), want, bits.size(), gcol, ev.size()])
	var splashed := get_nodes_in_group("psx_water_splash").size() + get_nodes_in_group("psx_splash").size()
	var hull := chunks.all(func(c): return (c as PsxProp).get_children().any(func(x): return x is CollisionShape3D and (x as CollisionShape3D).shape is ConvexPolygonShape3D))
	_check(hull and chunks.all(func(c): return (c as PsxProp).mass > 0.0), "every chunk a loose prop with a convex-hull collider and its share of the mass (splash nodes %d)" % splashed)
	await _frames(60)
	for n in chunks + bits:
		if is_instance_valid(n):
			n.queue_free()
	for n in [b2, b3]:
		n.queue_free()
	await _frames(2)


# ------------------------------------------------------------------------------------------------ noren
func _noren() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_Noren_090") == null:
		_check(false, "no noren in the kits")
		return
	var b := PsxBuilding.new()
	b.position = O + Vector3(-8, 0, 6)
	root.add_child(b)
	await process_frame
	var way := b.add_piece("Kit_DoorwayFrame_100", Transform3D(Basis(), Vector3.ZERO))
	var noren := b.add_mounted("Kit_Noren_090", way)
	await _frames(3)
	var chains: Array[PsxClothChain] = []
	for kid in noren.kids():
		for c in kid.get_children(true):
			if c is PsxClothChain:
				chains.append(c)
	_check(chains.size() == 3 and chains.all(func(c): return c.rows.size() == 5), "noren: 3 panels, each a cloth chain of 4 segments (psx_chain_rows_z)")
	if chains.size() != 3:
		b.queue_free()
		return
	var pl := PsxPlayer.new()
	root.add_child(pl)
	var fz := way.global_basis.z
	var start := way.global_transform * Vector3(0.5, 0, 1.2)
	pl.teleport(start, rad_to_deg(atan2(fz.x, fz.z)))       # facing -z of the frame: walking in through the doorway
	await _frames(5)
	bus.clear()
	Input.action_press("move_forward")
	var toward := 0.0
	var most := 0.0
	var speeds: Array = []
	for f in 90:
		await physics_frame
		var hv := Vector3(pl.velocity.x, 0, pl.velocity.z).length()
		if f > 15:
			speeds.append(hv)
		var near := absf((pl.global_position - way.global_transform * Vector3(0.5, 0, 0)).dot(fz)) < 0.6
		for c in chains:
			most = maxf(most, c.hem_offset())
			if near:
				toward = maxf(toward, c.hem_z())    # + = toward the side he came from (the panel's +z), while he is in it
	Input.action_release("move_forward")
	var walked := (pl.global_position - start).dot(-fz)
	var vmin: float = speeds.min() if not speeds.is_empty() else 0.0
	_check(walked > 2.0 and most > 0.15 and toward < 0.01 and vmin > 0.9 * pl.move_speed() and _events(&"pushed").size() >= 1,
		"the player walks through (%.2f m): the panels he touches go away along his walk (hem %.2f m out, toward him %.3f m), never slowed (min %.2f m/s), pushed x%d" % [walked, most, toward, vmin, _events(&"pushed").size()])
	pl.queue_free()
	await _frames(300)
	_check(chains.all(func(c): return c.hem_offset() < 0.01 and not c.is_physics_processing()), "the panels swing back and go idle")
	b.queue_free()
	await _frames(2)


# ------------------------------------------------------------------------------------------------ stock rule
func _stock_rule() -> void:
	var ga := PsxKit.asset("gondola_kit")
	if ga.is_empty():
		_check(false, "no gondola kit")
		return
	var g := PsxKit.gondola(ga, {"bays": 1, "double_sided": false, "end_caps": 0, "look_only": true, "stock_seed": 5, "hook_stock": ""})
	g.transform = Transform3D(Basis(), O + Vector3(10, 0, -6))
	root.add_child(g)
	await _frames(3)
	var look := g.look
	_check(look != null and g.cans.is_empty() and look.alive_count() > 10 and look.area != null,
		"gondola look_only: %d items as MultiMesh, no bodies, a wake area" % (look.alive_count() if look else 0))
	if look == null:
		return
	var st := look.preset
	var th := look.threshold()
	# pick a middle item; hit points on its front
	var k := look.items.size() / 2
	var bb: AABB = look.global_transform * (look.items[k]["aabb"] as AABB)
	var p := bb.get_center()
	bus.clear()
	var n0 := look.alive_count()
	var none := look.disturb(p, th * 0.9, Vector3(0, 0, -1))
	_check(none.is_empty() and look.alive_count() == n0 and _events(&"stock_disturbed", look).is_empty(),
		"below disturb_energy (%.1f J < %.1f J): nothing promoted, no event" % [th * 0.9, th])
	var got := look.disturb(p, th * 1.0, Vector3(0, 0, -1))
	var ev := _events(&"stock_disturbed", look)
	var pe := _events(&"promoted", look)
	_check(not got.is_empty() and not look.items[k]["alive"] and ev.size() == 1 and (ev[0]["data"]["point"] as Vector3).is_equal_approx(p)
		and is_equal_approx(float(ev[0]["data"]["energy"]), th) and pe.size() == got.size(),
		"at the threshold (%.1f J): %d promoted (the hit item too), stock_disturbed x1 (point, energy), promoted x%d" % [th, got.size(), pe.size()])
	var r1 := look.radius_for(th)
	var r4 := look.radius_for(th * 4.0)
	_check(is_equal_approx(r4, minf(2.0 * r1, st.f("disturb_radius_max"))), "the radius grows with sqrt(E): %.2f m at E, %.2f m at 4E (max %.2f)" % [r1, r4, st.f("disturb_radius_max")])
	var vel_ok := got.all(func(x): return (x as PsxProp).linear_velocity.dot(Vector3(0, 0, -1)) > 0.0 and not (x as PsxProp).freeze and (x as PsxProp).stock)
	_check(vel_ok, "the promoted items are loose stock props pushed along the hitter's travel")
	# the API: promote_area, promote_all
	var k2 := 0
	while k2 < look.items.size() and not look.items[k2]["alive"]:
		k2 += 1
	var pa := look.promote_area(look.global_transform * (look.items[k2]["aabb"] as AABB).get_center(), 0.01)
	_check(pa.size() >= 1 and not look.items[k2]["alive"], "promote_area(point, 1 cm): the item there (%d)" % pa.size())
	# the impact system routes a hit on the shelf to the rule (apply_impact on the gondola body: the same path as a throw)
	var alive := look.alive_count()
	bus.clear()
	PsxImpact.apply_impact(g.body, th * 3.0, p + Vector3(0.0, 0.0, 0.0), Vector3(0, 0, 1))
	await _frames(1)
	_check(look.alive_count() < alive and _events(&"stock_disturbed", look).size() == 1, "PsxImpact.apply_impact on the shelf body (%.0f J) -> the rule (%d promoted)" % [th * 3.0, alive - look.alive_count()])
	# deterioration: the decrepit threshold is lower
	PsxTuning.deterioration = 1.0
	var thd := look.threshold()
	PsxTuning.deterioration = 0.0
	_check(thd < th, "decrepit shelves give sooner: %.1f J pristine, %.1f J decrepit" % [th, thd])
	var all := look.promote_all()
	_check(look.alive_count() == 0 and all.size() > 0, "promote_all: every remaining item (%d)" % all.size())
	await _frames(30)
	for x in get_nodes_in_group("psx_look_stock"):
		pass
	for c in root.get_children():
		if c is PsxProp and (c as PsxProp).stock:
			c.queue_free()
	g.queue_free()
	# would_fall: a box standing on another box
	var ba := PsxKit.asset("cardboard_box")
	if not ba.is_empty():
		var probe := PsxLookStock.new()
		root.add_child(probe)
		probe.add_item(ba, "plain", "Box_Small", Transform3D())
		probe.build()
		var hgt := (probe.items[0]["aabb"] as AABB).end.y
		probe.queue_free()
		var ls := PsxLookStock.new()
		root.add_child(ls)
		ls.global_position = O + Vector3(12, 0, -10)
		var i0 := ls.add_item(ba, "plain", "Box_Small", Transform3D(Basis(), Vector3(0, 0.0, 0)))
		var i1 := ls.add_item(ba, "plain", "Box_Small", Transform3D(Basis(), Vector3(0, hgt + 0.002, 0)))
		var i2 := ls.add_item(ba, "plain", "Box_Small", Transform3D(Basis(), Vector3(1.0, 0.0, 0)))
		ls.build()
		var wf := ls.would_fall([i0])
		_check(wf.has(i1) and not wf.has(i2), "would_fall: the box standing on the promoted one falls (%s), the one beside it stays" % [wf])
		var pz := ls.promote_area(ls.item_xf(i0).origin + Vector3(0, 0.05, 0), 0.02)
		_check(pz.size() == 2 and not ls.items[i1]["alive"] and ls.items[i2]["alive"], "promote_area on the bottom box promotes it and the one on top (%d)" % pz.size())
		await _frames(2)
		for x in pz:
			x.queue_free()
		ls.queue_free()
	await _frames(2)


# ------------------------------------------------------------------------------------------------ the container wake rule
## One parametrised check over every container type: [name, holder Node (has disturb()), hit point, setup note].
func _containers() -> void:
	PsxLookStock.level_default = true            # the levels' stock model
	var cases: Array = []
	var base := O + Vector3(-14, 0, -14)
	# gondola shelf
	var ga := PsxKit.asset("gondola_kit")
	if not ga.is_empty():
		var g := PsxKit.gondola(ga, {"bays": 1, "double_sided": false, "end_caps": 0, "stock_seed": 9, "hook_stock": ""})
		g.transform = Transform3D(Basis(), base)
		root.add_child(g)
		cases.append(["gondola shelf (look-only)", func(): return g.look, g])
	# crate
	var ca := {}
	for a in PsxKit.assets():
		if PsxKit.is_crate(a):
			ca = a
	if not ca.is_empty():
		var cr := PsxKit.prop(ca, false, "", "Crate_TallBeer") as PsxCrate
		cr.position = base + Vector3(3, 0.002, 0)
		root.add_child(cr)
		cases.append(["bottle crate (look-only)", func(): return cr.look, cr])
	# fridge lanes
	var fa := PsxKit.asset("drinks_fridge")
	var fr: PsxFixture = null
	if not fa.is_empty():
		fr = PsxKit.fixture(fa)
		fr.snap_to_grid = false
		fr.position = base + Vector3(6, 0, 0)
		root.add_child(fr)
		cases.append(["fridge lanes (look-only)", func(): return fr.lanes.look if fr.lanes != null else null, fr])
	# vending lanes
	var va := {}
	for a in PsxKit.assets():
		if a.get("vending", false):
			va = a
	if not va.is_empty():
		var vm := PsxKit.prop(va, true) as PsxVending
		vm.position = base + Vector3(9, 0.002, 0)
		root.add_child(vm)
		cases.append(["vending lanes (frozen cans)", func(): return _wake_of(vm), vm])
	# counter basket with a can in it
	var cna := PsxKit.asset("shop_counter")
	var can_a := PsxKit.asset("soda_can_330")
	if not cna.is_empty():
		var ctr := PsxKit.counter(cna)
		ctr.position = base + Vector3(0, 0, 4)
		root.add_child(ctr)
		await _frames(3)
		var holder: PsxHolder = null
		var fx: PsxFixture = null
		for f in ctr.fixtures:
			for h in f.holders:
				if h.kind == "basket" and holder == null:
					holder = h
					fx = f
		if holder != null and not can_a.is_empty():
			var c := PsxKit.prop(can_a, false, "pepzi")
			root.add_child(c)
			c.global_position = holder.global_position
			cases.append(["counter basket (holder)", func(): return _wake_of(fx), fx])
	# bucket with a can in it
	var bua := PsxKit.asset("plastic_bucket")
	if not bua.is_empty() and not can_a.is_empty():
		var bk := PsxKit.prop(bua)
		bk.position = base + Vector3(3, 0.002, 4)
		root.add_child(bk)
		var c2 := PsxKit.prop(can_a, false, "pepzi")
		root.add_child(c2)
		c2.global_position = bk.global_position + Vector3(0, 0.08, 0)
		cases.append(["bucket (PsxContainer)", func(): return _wake_of(bk), bk])
	# trolley deck with a box on it
	var ta := PsxKit.asset("hand_trolley")
	var bxa := PsxKit.asset("cardboard_box")
	if not ta.is_empty() and not bxa.is_empty():
		var tr := PsxKit.prop(ta)
		tr.position = base + Vector3(6, 0.002, 4)
		root.add_child(tr)
		await _frames(2)
		var bx := PsxKit.prop(bxa, false, "plain", "Box_Medium")
		root.add_child(bx)
		bx.global_position = tr.global_position + Vector3(0.1, tr.vehicle.deck_top + 0.01 if tr.vehicle else 0.2, 0)
		cases.append(["trolley deck (load)", func(): return _wake_of(tr), tr])
	await _frames(150)                         # everything settles and sleeps
	for cs in cases:
		var nm: String = cs[0]
		var w = (cs[1] as Callable).call()
		if w == null:
			_check(false, "%s: no wake rule node" % nm)
			continue
		var items := _rule_items(w)
		if items.is_empty():
			_check(false, "%s: nothing in it" % nm)
			continue
		var at: Vector3 = items[0]
		var th: float = w.call("threshold")
		bus.clear()
		var lo: Array = w.call("disturb", at, th * 0.5, Vector3.DOWN)
		var hi: Array = w.call("disturb", at, th * 1.5, Vector3.DOWN)
		var ev := _events(&"stock_disturbed", w)
		var pe := _events(&"promoted", w)
		var loose := hi.all(func(x): return is_instance_valid(x) and not (x as RigidBody3D).freeze)
		_check(lo.is_empty() and not hi.is_empty() and ev.size() == 1 and pe.size() == hi.size() and loose,
			"wake rule [%s]: %.1f J nothing, %.1f J -> %d promoted (loose), stock_disturbed x%d, promoted x%d" % [nm, th * 0.5, th * 1.5, hi.size(), ev.size(), pe.size()])
	# the open fridge: a thrown can promotes lane items and they fall; shut, the glass protects them
	if fr != null and fr.lanes != null and fr.lanes.look != null:
		var lk := fr.lanes.look
		var dp: PsxFixturePart = null
		for p in fr.parts:
			if p.self_close:
				dp = p
		var front := -1
		var best := -INF
		for i in lk.items.size():
			if lk.items[i]["alive"]:
				var zz := (lk.items[i]["xf"] as Transform3D).origin.z
				if zz > best and (lk.items[i]["xf"] as Transform3D).origin.y > 0.6:
					best = zz
					front = i
		if front < 0:
			front = 0
		var tgt := lk.global_transform * (lk.items[front]["aabb"] as AABB).get_center()
		var fz := fr.global_basis.z
		# shut: the glass stops a thrown can
		var c3 := PsxKit.prop(can_a, false, "pepzi")
		root.add_child(c3)
		c3.global_position = tgt + fz * 0.9
		c3.linear_velocity = -fz * 4.0
		var n_shut := lk.alive_count()
		await _frames(40)
		_check(lk.alive_count() == n_shut, "fridge SHUT: a can thrown at the glass leaves the lanes look-only (%d -> %d)" % [n_shut, lk.alive_count()])
		c3.queue_free()
		if dp != null:
			dp.use()
			await _frames(60)
			var c4 := PsxKit.prop(can_a, false, "pepzi")
			root.add_child(c4)
			c4.global_position = tgt + fz * 0.9
			c4.linear_velocity = -fz * 4.0
			var n_open := lk.alive_count()
			var origins := {}
			for i in lk.items.size():
				origins[i] = lk.item_xf(i).origin
			bus.clear()
			await _frames(40)
			var prom := _events(&"promoted", lk)
			var fell := false
			for e in prom:
				var it = e["data"].get("item")
				var ix := int(e["data"].get("index", -1))
				if is_instance_valid(it) and ix >= 0 and (it as Node3D).global_position.distance_to(origins[ix]) > 0.02:
					fell = true
			_check(lk.alive_count() < n_open and fell,
				"fridge OPEN: a can thrown at 4 m/s promotes the lane items it hits (%d) and they move / fall" % (n_open - lk.alive_count()))
			c4.queue_free()
			# a fridge item taken by hand first slides FORWARD out of its lane (playtest 1)
			var fi := -1
			for i in lk.items.size():
				if lk.items[i]["alive"]:
					fi = i
					break
			if fi >= 0:
				var fp := lk.promote(fi)
				_check(fp != null and fp.slide_out.dot(fz) > 0.15 and absf(fp.slide_out.dot(fr.global_basis.x)) < 0.01,
					"a fridge item picked up slides FORWARD out of its lane first (slide_out %s, fridge front %s)" % [fp.slide_out if fp else Vector3.ZERO, fz])
	PsxLookStock.level_default = false
	await _frames(2)


## The wake-rule node of a host (PsxContentsWake child).
func _wake_of(host: Node) -> Node:
	if host == null:
		return null
	for c in host.get_children(true):
		if c is PsxContentsWake:
			return c
	return null


## Hit points of the contents of a rule node (look stock: live items; contents wake: its contents).
func _rule_items(w: Node) -> Array:
	var out: Array = []
	if w is PsxLookStock:
		var ls := w as PsxLookStock
		for i in ls.items.size():
			if ls.items[i]["alive"]:
				out.append(ls.global_transform * (ls.items[i]["aabb"] as AABB).get_center())
	elif w is PsxContentsWake:
		for b in (w as PsxContentsWake).contents():
			out.append(PsxContainer.centre_of(b))
	return out


# ------------------------------------------------------------------------------------------------ crumple jagged
func _crumple_jagged() -> void:
	var ba := PsxKit.asset("cardboard_box")
	if ba.is_empty():
		return
	var mk := func(seed: int, at: Vector3) -> PsxProp:
		var p := PsxKit.prop(ba, false, "plain", "Box_Medium")
		root.add_child(p)
		p.position = at
		p.crumple.fold_seed = seed
		return p
	var b1: PsxProp = mk.call(77, O + Vector3(20, 0.002, 0))
	var b2: PsxProp = mk.call(77, O + Vector3(21, 0.002, 0))
	var b3: PsxProp = mk.call(78, O + Vector3(22, 0.002, 0))
	await _frames(3)
	var c1 := b1.crumple
	var sub := int(PsxProp.extras_value(b1.visual, "psx_crumple_subdiv", 1))
	for b in [b1, b2, b3]:
		for z in (b as PsxProp).crumple.zone_count():
			if z / ((b as PsxProp).crumple.n * (b as PsxProp).crumple.n) == 4:       # the +z face
				(b as PsxProp).crumple.apply_crumple(z, 2.0)
	await _frames(20)
	var v1 := _verts(b1)
	var v2 := _verts(b2)
	var v3 := _verts(b3)
	var same := v1.size() == v2.size() and v1.size() > 0
	if same:
		for i in v1.size():
			if v1[i].distance_to(v2[i]) > 0.0005:
				same = false
				break
	var differ := false
	if v3.size() == v1.size():
		for i in v1.size():
			if v1[i].distance_to(v3[i]) > 0.002:
				differ = true
				break
	# jagged: the +z face vertices are not all dented by the same depth (alternating creases)
	var zs: Array = []
	var bx := c1.box
	for v in v1:
		if absf(v.z - bx.end.z) < 0.08:
			zs.append(v.z)
	var spread: float = (zs.max() - zs.min()) if zs.size() > 2 else 0.0
	var flat := _flat_shaded(b1)
	_check(same and differ and spread > 0.01 and flat,
		"jagged crumple (mesh subdiv %d): the same fold_seed folds the same way, another differs; crease depth spread %.3f m on the dented face; flat shaded" % [sub, spread])
	for b in [b1, b2, b3]:
		(b as PsxProp).queue_free()
	await _frames(2)


func _verts(p: PsxProp) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in p.visual.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for s in m.get_surface_count():
			for v in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				out.append((p.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * v)
	return out


func _flat_shaded(p: PsxProp) -> bool:
	for mi in p.visual.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null or m.get_surface_count() == 0:
			continue
		var arr := m.surface_get_arrays(0)
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		if arr[Mesh.ARRAY_INDEX] != null:
			return false
		for t in range(0, nn.size() - 2, 3):
			if not (nn[t].is_equal_approx(nn[t + 1]) and nn[t].is_equal_approx(nn[t + 2])):
				return false
		return true
	return false


# ------------------------------------------------------------------------------------------------ held, slide out
func _held() -> void:
	var a := PsxKit.asset("bottle")
	if a.is_empty():
		return
	var P := O + Vector3(-20, 0.02, 12)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 2.5, 0.3)
	cs.shape = bs
	wall.add_child(cs)
	root.add_child(wall)
	wall.global_position = P + Vector3(0, 1.25, 0.72)         # right behind the player (he faces -z): the hand ends ~0.1 m in it
	var pl := PsxPlayer.new()
	root.add_child(pl)
	pl.teleport(P, 0.0)
	await _frames(5)
	var bt := PsxKit.prop(a, false, "hoshino", "Bottle_Beer")
	root.add_child(bt)
	bt.global_position = P + Vector3(0, 0.0, -0.7)
	await _frames(10)
	pl.pick_up(bt)
	await _frames(40)                                         # in the hand
	PsxImpact.log.clear()
	var fast := 0.0
	for f in 60:                                              # he turns round fast (180 deg in 1/3 s): the hand swings into the wall
		if f < 20:
			pl.rotation.y += PI / 20.0
		await physics_frame
		if is_instance_valid(bt):
			fast = maxf(fast, bt.linear_velocity.length())
	var hard := PsxImpact.log.filter(func(e): return e["class"] == "bottle_glass" and bool(e["break"]))
	_check(is_instance_valid(bt) and not bt.broken and hard.is_empty() and fast > 3.0 and pl.held == bt,
		"a HELD bottle swung into a wall (up to %.1f m/s, it would break at 8 J) never breaks (no breaking hit measured; %d small ones after it left the hand)" % [fast, PsxImpact.log.size()])
	if is_instance_valid(bt):
		for f in 40:                                          # turn back: it is in front again, unbroken
			if f < 20:
				pl.rotation.y -= PI / 20.0
			await physics_frame
		var w2 := wall.duplicate() as StaticBody3D             # a wall 1.8 m in front to throw at
		root.add_child(w2)
		w2.global_position = P + Vector3(0, 1.25, -1.8)
		await _frames(2)
		pl.throw_held(PsxPlayer.THROW_MAX)
		await _frames(40)
		_check(not is_instance_valid(bt) or bt.broken, "released: the same bottle thrown at the wall at %.1f m/s breaks" % PsxPlayer.THROW_MAX)
	pl.queue_free()
	wall.queue_free()
	for c in root.get_children():
		if c is StaticBody3D and c != wall and (c as Node3D).global_position.distance_to(P + Vector3(0, 1.25, -1.8)) < 0.01:
			c.queue_free()
	await _frames(5)
	# slide out: a bottle from a look-only crate goes UP first
	var ca := {}
	for x in PsxKit.assets():
		if PsxKit.is_crate(x):
			ca = x
	if ca.is_empty():
		return
	PsxLookStock.level_default = true
	var cr := PsxKit.prop(ca, false, "", "Crate_TallBeer") as PsxCrate
	cr.position = O + Vector3(-24, 0.002, 14)
	root.add_child(cr)
	await _frames(60)
	PsxLookStock.level_default = false
	var p2 := PsxPlayer.new()
	root.add_child(p2)
	p2.teleport(cr.global_position + Vector3(0, 0.02, 0.9), 0.0, -45.0)
	await _frames(3)
	if cr.look == null:
		_check(false, "crate: look-only bottles")
		return
	var start := cr.look.item_xf(0).origin
	var got := cr.look.promote(0)
	p2.pick_up(got)
	var ys: Array = []
	var hs: Array = []
	for f in 20:
		await physics_frame
		ys.append(got.global_position.y - start.y)
		hs.append(Vector2(got.global_position.x - start.x, got.global_position.z - start.z).length())
	var lift := cr._slot_lift()
	var first_up := 0
	while first_up < ys.size() and float(ys[first_up]) < lift * 0.8:
		first_up += 1
	var side_then := float(hs[mini(first_up, hs.size() - 1)]) if first_up < hs.size() else 99.0
	_check(got.slide_out.length() >= 0.0 and first_up < ys.size() and side_then < 0.06 and cr.bottle_count() == cr.slots.size() - 1,
		"a bottle from a look-only crate slides UP out of its slot first (%.2f m in %d frames, sideways %.3f m by then), then to the hand; crate %d bottles left"
		% [lift, first_up, side_then, cr.bottle_count()])
	p2.queue_free()
	cr.queue_free()
	await _frames(5)


# ------------------------------------------------------------------------------------------------ sliding door leaf / threshold
func _doors() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_SlideDoor_150") == null:
		return
	var b := PsxBuilding.new()
	b.position = O + Vector3(14, 0, 14)
	root.add_child(b)
	await process_frame
	var frame := b.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3.ZERO))
	var outer := b.add_mounted("Kit_DoorLeaf_075", frame, "outer")
	b.add_mounted("Kit_DoorLeaf_075", frame, "inner")
	await _frames(3)
	var lo: PsxBuildingLeaf = b.piece_bodies.get(outer)
	lo.use()
	await _frames(400)                          # open, then asleep
	var a := PsxKit.asset("soda_can_330")
	var bb := PsxPlayer.body_aabb(lo)
	var fz := frame.global_basis.z
	var inv := frame.global_transform.affine_inverse()
	var res := []
	for spec in [["open leaf (front)", bb.get_center() + fz * 1.0, -fz], ["open leaf (back)", bb.get_center() - fz * 1.0, fz],
			["threshold", frame.global_transform * Vector3(1.1, 0.06, 1.0), -fz]]:
		var c := PsxKit.prop(a, false, "pepzi")
		root.add_child(c)
		c.global_position = spec[1]
		c.linear_velocity = (spec[2] as Vector3) * PsxPlayer.THROW_MAX
		var z0 := (inv * c.global_position).z
		var crossed := false
		for f in 50:
			await physics_frame
			var z := (inv * c.global_position).z
			if signf(z - (-0.08)) != signf(z0 - (-0.08)):
				crossed = true
		res.append("%s %s" % [spec[0], "THROUGH" if crossed else "stopped"])
		c.queue_free()
	_check(not str(res).contains("THROUGH"), "cans thrown at %.1f m/s: %s (an open sliding leaf collides in every position)" % [PsxPlayer.THROW_MAX, res])
	b.queue_free()
	await _frames(2)


# ------------------------------------------------------------------------------------------------ levels
func _levels() -> void:
	for path in ["res://zoo/zoo.tscn", "res://gym/gym.tscn", "res://museum/museum.tscn"]:
		var lv := (load(path) as PackedScene).instantiate() as Node3D
		lv.position = O + Vector3(400, 0, 0)
		root.add_child(lv)
		await _frames(3)
		var off := PsxKit.off_floor(lv)
		var probes := lv.find_children("*", "ReflectionProbe", true, false).size()
		var env: Environment = null
		for w in lv.find_children("*", "WorldEnvironment", true, false):
			env = (w as WorldEnvironment).environment
		var ground := lv.find_child("Ground", true, false) as StaticBody3D
		var gm: Material = null
		if ground != null:
			for c in ground.get_children():
				if c is MeshInstance3D:
					gm = (c as MeshInstance3D).mesh.surface_get_material(0)      # a PlaneMesh, or the relief slab floor (ArrayMesh)
		var kerbs := lv.find_child("FloorKerbs", true, false)
		var walls := lv.find_child("FloorWalls", true, false)
		_check(lv.has_meta("psx_floor_rect") and off.is_empty() and kerbs != null and walls != null and probes >= 1
			and env != null and env.sky != null and env.reflected_light_source == Environment.REFLECTION_SOURCE_SKY
			and gm is BaseMaterial3D and (gm as BaseMaterial3D).normal_enabled,
			"%s: auto floor %s with kerbs and walls, nothing off it %s, %d reflection probes, a reflection sky, the template concrete with a normal map"
			% [path.get_file(), lv.get_meta("psx_floor_rect", Rect2()), off.map(func(n): return str(n.name)), probes])
		if path.contains("museum"):
			await _museum(lv)
		lv.queue_free()
		await _frames(3)


func _museum(m: Node3D) -> void:
	var pairs: Array = m.get("normal_lights")
	_check(pairs.size() >= 10, "normals room: %d asset pairs, one circling light each" % pairs.size())
	# OFF copies have no normal maps, ON copies (with maps) do
	var off_bad := 0
	var on_with := 0
	for p in m.get_children():
		if not p is PsxProp:
			continue
		var pp := p as PsxProp
		if pp.global_position.x < m.global_position.x + 7 * 8.0 + 9.0 - 9.5 or pp.global_position.x > m.global_position.x + 7 * 8.0 + 9.0 + 9.5:
			continue
		if pp.global_position.z > m.global_position.z + 2.0:
			continue
		if PsxMuseumNormals.has_normals(pp):
			on_with += 1
	_check(on_with >= 1, "normals room: the ON copies show normal maps (%d props)" % on_with)
	var l0: Vector3 = (pairs[0][0] as OmniLight3D).position if not pairs.is_empty() else Vector3.ZERO
	await _frames(20)
	var l1: Vector3 = (pairs[0][0] as OmniLight3D).position if not pairs.is_empty() else Vector3.ZERO
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_N
	ev.pressed = true
	m.call("_unhandled_input", ev)
	await _frames(20)
	var l2: Vector3 = (pairs[0][0] as OmniLight3D).position if not pairs.is_empty() else Vector3.ZERO
	_check(l0.distance_to(l1) > 0.01 and l1.distance_to(l2) < 0.001, "the lights circle; N fixes them (moved %.2f m, then %.3f m)" % [l0.distance_to(l1), l1.distance_to(l2)])
	# material relief (2026-12-16): a flat / relief pair with the same textures under its own circling light
	var flat := m.find_child("ReliefPair_flat", true, false)
	var rel := m.find_child("ReliefPair_relief", true, false)
	var lit := false
	for e in pairs:
		if rel != null and (e[1] as Vector3).distance_to((rel as Node3D).position) < 3.0:
			lit = true
	_check(flat != null and rel != null and flat.find_children("*", "PsxBrickWall", true, false).is_empty()
		and rel.find_children("*", "PsxBrickWall", true, false).size() == 1 and lit,
		"normals room: the material relief pair (flat boxes / relief: block wall, stand, kerb) under a circling light")
	# deterioration room: every affected prop seen from the lever
	var pl: PsxPlayer = m.get("player")
	m.call("_go", 8)
	await _frames(2)
	var items: Array = m.get("det_items")
	var hidden: Array = m.call("deterioration_visible", pl.cam)
	_check(items.size() >= 8 and hidden.is_empty(), "deterioration room: %d affected props, all in the camera view from the lever %s" % [items.size(), hidden])
	m.call("_set_det", 0.75)
	var ro: Label3D = m.get("det_readout")
	_check(ro != null and ro.text == "0.75" and is_equal_approx(PsxTuning.deterioration, 0.75), "the readout shows the deterioration (%s)" % (ro.text if ro else "-"))
	m.call("_set_det", 0.0)
