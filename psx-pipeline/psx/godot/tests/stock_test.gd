extends SceneTree
## psx-pipeline 1.18: shelf stock (PsxStock, PsxStockPreset, PsxStoreArea) and hover prices.
## Checks: a frozen shelf can stays frozen under a 0.3 m/s touch and wakes at 1 m/s; a woken can knocks its
## neighbour (cascade); the player walking into the shelf wakes stock (and walking past it does not); a held can
## pushed into stock wakes it; a PsxStoreArea's preset overrides the default (5 m/s: a 1 m/s hit does not wake);
## vending lane cans stay frozen when hit; frozen stock is idle (no contacts, no physics process); hover prices
## ("<title>  $x.xx") for a shelf can, a knocked-off can and a vending button, none for a broken-glass can or a
## loose prop; no PsxPixelText price labels on the shelving or inside the machine.
## 1.19 store layout (PsxStoreLayout, store_layout.tres): 5 cans across a bay, evenly spaced (equal gaps within
## 1 mm, centred on the bay); 1 family bag per bay level, centred (standing or leaning); facings_by_item
## overrides facings; a PsxStoreArea with its own layout (facings 3, fill 1.0) rules a gondola inside it (also
## when the area is added after the gondola: restock), a gondola outside uses the default.
## 1.19 (0.60 m bays, fill): fill_fraction 0.5: ceil(fit / 2) rows per facing spread
## from the front place to the back place of a full fill (gaps > 2 cm), stock_depth n forces n rows (spread);
## leaning family bags ceil(fit / 2) rows, packed against the back panel; peg hooks ceil(fit / 2) bags spread from
## the bar to the tip; no stock overlaps the shelving or other stock.
## Run: godot --headless --path <project> -s res://tests/stock_test.gd

var fails := 0
const O := Vector3(30, 0, -20)            # away from the world origin


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", msg])


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var g := StaticBody3D.new(); var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
	b.size = size; cs.shape = b; g.add_child(cs); g.position = pos; root.add_child(g)
	return g


## A gondola wall unit of cans facing +z at pos (built in place: placed before add_child).
func _shelf(pos: Vector3, seed: int, stock_name: String = "soda_can_330") -> PsxGondola:
	var g := PsxKit.gondola(PsxKit.asset("gondola_kit"), {"bays": 1, "double_sided": false, "stock_seed": seed, "shelf_stock": PackedStringArray([stock_name])})
	g.position = pos
	root.add_child(g)
	return g


## The front cans of the highest shelf, sorted along x.
func _top_row(g: PsxGondola) -> Array:
	var top := -INF; var fz := -INF
	for c in g.cans:
		top = maxf(top, (c as Node3D).global_position.y)
	for c in g.cans:
		if absf((c as Node3D).global_position.y - top) < 0.01:
			fz = maxf(fz, (c as Node3D).global_position.z)
	var row: Array = []
	for c in g.cans:
		if absf((c as Node3D).global_position.y - top) < 0.01 and absf((c as Node3D).global_position.z - fz) < 0.01:
			row.append(c)
	row.sort_custom(func(a, b): return (a as Node3D).global_position.x < (b as Node3D).global_position.x)
	return row


## A loose can floating (no gravity) in front of target, moving toward it (-z) at speed.
func _throw_at(target: Node3D, speed: float) -> PsxProp:
	var p := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "funta")
	p.position = target.global_position + Vector3(0, 0.03, 0.2)
	root.add_child(p)
	p.gravity_scale = 0.0
	p.linear_velocity = Vector3(0, 0, -speed)
	return p


func _woken(g: PsxGondola) -> int:
	var n := 0
	for c in g.cans:
		if is_instance_valid(c) and not (c as PsxProp).freeze:
			n += 1
	return n


func _run() -> void:
	var cam := Camera3D.new(); root.add_child(cam); cam.global_position = O + Vector3(0, 1.6, 4); cam.current = true
	_box(Vector3(60, 0.2, 60), O + Vector3(0, -0.1, 0))
	var preset := PsxTuning.live(PsxStock.DEFAULT_PRESET) as PsxStockPreset
	_check(preset != null and is_equal_approx(preset.f("wake_speed_prop"), 0.5) and is_equal_approx(preset.f("wake_speed_cascade"), 0.5) and is_equal_approx(preset.f("wake_speed_player"), 0.5),
		"stock_physics.tres loads: wake speeds prop/cascade/player %.2f / %.2f / %.2f m/s" % [preset.f("wake_speed_prop") if preset else -1.0, preset.f("wake_speed_cascade") if preset else -1.0, preset.f("wake_speed_player") if preset else -1.0])
	var state := PsxSceneState.new(); root.add_child(state); state.deterioration = 1.0
	_check(preset != null and is_equal_approx(preset.f("wake_speed_prop"), preset.wake_speed_prop), "stock preset is not blended by deterioration")
	state.deterioration = 0.0

	# 1. wake by a prop: 0.3 m/s stays frozen, 1 m/s wakes
	var g := _shelf(O, 5)
	await _frames(10)
	var row := _top_row(g)
	_check(row.size() == 5, "shelf (0.60 m bay): %d cans in the top row, %d stocked items, all tagged: %s" % [row.size(), g.cans.size(), g.cans.all(func(c): return (c as PsxProp).stock and (c as PsxProp).freeze)])
	var busy := 0
	for c in g.cans:
		if (c as Node).is_physics_processing():
			busy += 1
	_check(busy == 0, "frozen stock idle: %d items run physics_process" % busy)
	_check(g.layout == PsxTuning.live(PsxGondola.DEFAULT_LAYOUT) and g.layout.facings == 5 and is_equal_approx(g.layout.fill_fraction, 0.5) and int(g.layout.facings_by_item.get("chip_bag_family", 0)) == 1,
		"outside every store area: the default store_layout.tres (facings 5, chip_bag_family 1, fill 0.5)")
	_check_even(g, row, 5)
	# fill (fill_fraction 0.5): per facing, ceil(fit / 2) rows spread over the depth; the fit (and the front and
	# back places) from the same shelf at fill_fraction 1 (a store area with its own layout; same seed: the
	# same items and brands)
	var full_area := _layout_area(O + Vector3(0.3, 1.5, 4), 5, 1.0)
	var can_d := g._size_of(PsxKit.asset("soda_can_330")).y
	var back_z := -float(g._a("shelf_back_y", -0.04))          # the back line, gondola local (front = +z)
	var gf := PsxKit.gondola(PsxKit.asset("gondola_kit"), {"bays": 1, "double_sided": false, "stock_seed": 5, "shelf_stock": PackedStringArray(["soda_can_330"])})
	gf.position = O + Vector3(0, 0, 4)
	root.add_child(gf)
	var half_cols := _columns(g); var full_cols := _columns(gf)
	var bad_count := 0; var bad_front := 0; var bad_back := 0; var min_gap := INF; var worst := 0.0
	var counts := {}
	for k in full_cols:
		var fz: Array = full_cols[k]; var hz: Array = half_cols.get(k, [])
		counts["%d->%d" % [fz.size(), hz.size()]] = true
		if hz.size() != int(ceil(fz.size() / 2.0)):
			bad_count += 1
			continue
		if absf(float(hz[0]) - float(fz[0])) > 0.001:
			bad_front += 1
		if absf(float(hz[-1]) - float(fz[-1])) > 0.001 or float(hz[-1]) - can_d / 2.0 - back_z >= can_d or float(hz[-1]) - can_d / 2.0 - back_z < -0.001:
			bad_back += 1
		worst = maxf(worst, float(hz[-1]) - can_d / 2.0 - back_z)
		for i in range(1, hz.size()):
			min_gap = minf(min_gap, float(hz[i - 1]) - float(hz[i]) - can_d)
	_check(full_cols.size() > 0 and bad_count == 0 and str(counts.keys()).contains("5->3"), "rows per facing = ceil(fit / 2): %s (fit -> stocked), %d facings wrong" % [str(counts.keys()), bad_count])
	_check(bad_front == 0 and bad_back == 0, "spread: front row at the front place, back row at the full fill's back place (gap to the back panel %.3f m < one can %.3f m); %d / %d facings wrong" % [worst, can_d, bad_front, bad_back])
	_check(min_gap > 0.02, "spread: smallest gap between can rows %.3f m (> 0.02 m)" % min_gap)
	gf.queue_free(); full_area.queue_free()
	await _layouts()
	var g1 := PsxKit.gondola(PsxKit.asset("gondola_kit"), {"bays": 1, "double_sided": false, "stock_seed": 5, "stock_depth": 2, "shelf_stock": PackedStringArray(["soda_can_330"])})
	g1.position = O + Vector3(0, 0, 8)
	root.add_child(g1)
	var c1 := _columns(g1)
	var spread2 := c1.keys().all(func(k): return (c1[k] as Array).size() == 2 and absf(float(c1[k][-1]) - float(full_cols[k][-1])) < 0.001)
	_check(g1.cans.size() == 2 * half_cols.size() and spread2, "stock_depth 2 (override): %d cans = 2 rows x %d facings, the second row at the back: %s" % [g1.cans.size(), half_cols.size(), spread2])
	g1.queue_free()
	await _fill_mixed()
	var slow_t: PsxProp = row[1]; var fast_t: PsxProp = row[row.size() - 2]
	var p1 := _throw_at(slow_t, 0.3)
	var p2 := _throw_at(fast_t, 1.0)
	await _frames(40)
	_check(slow_t.freeze and p1.global_position.z < slow_t.global_position.z + 0.1, "0.3 m/s touch: shelf can stays frozen (freeze %s; the thrown can reached it: %.3f m apart)" % [slow_t.freeze, p1.global_position.z - slow_t.global_position.z])
	_check(not fast_t.freeze, "1 m/s hit: shelf can wakes (freeze %s)" % fast_t.freeze)
	p1.queue_free(); p2.queue_free()
	# a knocked-off (woken) can keeps its price
	_check(fast_t.price_text() == _want(fast_t), "woken can keeps its price: '%s'" % fast_t.price_text())

	# 2. cascade: a woken can pushed along the row (-x) knocks its neighbour
	var a: PsxProp = row[2]; var b: PsxProp = row[1]     # (row[3] was woken by the 1 m/s hit)
	var a_was_frozen := a.freeze and b.freeze
	PsxStock.wake(a, Vector3(-1.0, 0, 0))
	var woke_b := false
	for f in 60:
		await physics_frame
		if not b.freeze:
			woke_b = true
			break
	_check(a_was_frozen and not a.freeze and woke_b, "cascade: a woken can at 1 m/s wakes its neighbour 11 cm away (neighbour freeze %s)" % b.freeze)

	# 3. the player: walking past the shelf (parallel) wakes nothing; walking into it wakes stock
	var g2 := _shelf(O + Vector3(5, 0, 0), 6)
	await _frames(5)
	var player := PsxPlayer.new()
	root.add_child(player)
	await _frames(2)
	# walking parallel at 3 m/s, skimming the shelf lips (the front row is within the bump reach): nothing
	# blocks the walk, so nothing wakes
	player.teleport(O + Vector3(5 - 1.0, 0, 0.48 + 0.31), -90.0)     # facing +x
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	await _frames(5)
	_check(_woken(g2) == 0, "player walking along the shelf front at 3 m/s: %d items woken" % _woken(g2))
	player.teleport(O + Vector3(5, 0, 1.2), 0.0)                     # facing -z, toward the shelf
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	await _frames(5)
	_check(_woken(g2) > 0, "player walking into the shelf at 3 m/s: %d items woken" % _woken(g2))

	# 4. a held can pushed into stock wakes it (as PsxPlayer moves it: velocity toward the hand + touching())
	var g3 := _shelf(O + Vector3(10, 0, 0), 7)
	await _frames(5)
	var r3 := _top_row(g3)
	var t3: PsxProp = r3[r3.size() / 2]
	var held := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "funta")
	held.position = t3.global_position + Vector3(0, 0.03, 0.25)
	root.add_child(held)
	held.gravity_scale = 0.0
	var hand := held.position
	var woke3 := false
	for f in 60:
		hand.z -= 0.6 / 60.0                  # the hand moves in at 0.6 m/s
		held.linear_velocity = ((hand - held.global_position) * 15.0).limit_length(6.0)
		PsxStock.touching(held, held.linear_velocity)
		await physics_frame
		if not t3.freeze:
			woke3 = true
			break
	_check(woke3, "held can pushed into stock at 0.6 m/s: it wakes")
	held.queue_free()

	# 5. a store area's preset wins: wake_speed_prop 5 m/s, a 1 m/s hit does not wake
	var g4 := _shelf(O + Vector3(15, 0, 0), 8)
	var area := PsxStoreArea.new()
	area.size = Vector3(2, 3, 2)
	area.stock_preset = PsxStockPreset.new()
	area.stock_preset.wake_speed_prop = 5.0
	area.position = O + Vector3(15.5, 1.5, 0)
	root.add_child(area)
	await _frames(5)
	var r4 := _top_row(g4)
	var t4: PsxProp = r4[r4.size() / 2]
	_check(PsxStock.preset_for(t4.global_position) == area.stock_preset and PsxStock.preset_for(slow_t.global_position) == preset, "preset_for: inside the area its preset, outside the default")
	var p4 := _throw_at(t4, 1.0)
	await _frames(40)
	_check(t4.freeze, "store area preset 5 m/s: a 1 m/s hit leaves the can frozen")
	p4.queue_free()
	var p5 := _throw_at(r4[1], 6.0)
	await _frames(30)
	_check(not (r4[1] as PsxProp).freeze, "store area preset 5 m/s: a 6 m/s hit wakes the can")
	p5.queue_free()

	# 6. hover prices through the player's aim
	player.teleport(O + Vector3(20, 0, 3), 0.0)
	await _frames(2)
	var g5 := _shelf(O + Vector3(20, 0, 0), 9)
	await _frames(5)
	var r5 := _top_row(g5)
	var t5: PsxProp = r5[r5.size() / 2]
	var line := await _aim(player, t5.global_position + Vector3(0, 0.05, 0), Vector3(0, 0, 1.0))
	_check(line == _want(t5) and t5.price >= 0, "hover shelf can: '%s' (want '%s')" % [line, _want(t5)])
	_check(g5.find_children("*", "Sprite3D", true, false).is_empty(), "no PsxPixelText price labels on the shelving (%d Sprite3D)" % g5.find_children("*", "Sprite3D", true, false).size())
	var loose := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "funta")
	loose.position = O + Vector3(22, 0, 3)
	root.add_child(loose)
	await _frames(20)
	line = await _aim(player, loose.global_position + Vector3(0, 0.05, 0), Vector3(0, 0.3, 0.9))
	_check(player.hovered == loose and line == "", "hover loose prop: no price ('%s', hovered %s)" % [line, player.hovered.name if player.hovered else "none"])

	# 7. the vending machine: button price, lane cans stay frozen when hit, broken-glass cans have no price
	var va := {}
	for x in PsxKit.assets():
		if x.get("vending", false):
			va = x
	if va.is_empty():
		_check(false, "no vending machine in the manifest")
	else:
		var vm := PsxKit.prop(va, true, "") as PsxVending
		vm.position = O + Vector3(26, 0, 0)
		root.add_child(vm)
		await _frames(5)
		_check(vm.find_children("*", "Sprite3D", true, false).size() == 1 and vm._led != null, "vending: only the LED sprite remains (%d Sprite3D)" % vm.find_children("*", "Sprite3D", true, false).size())
		var btn: CollisionShape3D = null
		for cs in vm._button_of:
			btn = cs
			break
		line = await _aim(player, btn.global_position, Vector3(0, 0, 1.2))
		var lane: Array = vm._button_of[btn]
		var vwant := "%s  $%d.%02d" % [vm.title_of(String(vm.lane_brand[lane[0]][lane[1]])), vm.price_of(lane[0], lane[1]) / 100, vm.price_of(lane[0], lane[1]) % 100]
		_check(line == vwant, "hover vending button: '%s' (want '%s')" % [line, vwant])
		vm.break_glass()
		await _frames(5)
		line = await _aim(player, btn.global_position, Vector3(0, 0, 1.2))
		_check(line == vwant, "hover vending button, glass broken: '%s'" % line)
		var lc: PsxProp = vm.lane_cans(0, 1)[0]
		var shot := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "funta")
		shot.position = lc.global_position + Vector3(0, 0.03, 0.25)
		root.add_child(shot)
		shot.gravity_scale = 0.0
		shot.linear_velocity = Vector3(0, 0, -3.0)
		await _frames(40)
		_check(lc.freeze and not lc.stock, "vending lane can hit at 3 m/s (glass broken): stays frozen (freeze %s)" % lc.freeze)
		shot.queue_free()
		await _frames(2)
		line = await _aim(player, lc.global_position + Vector3(0, 0.06, 0), Vector3(0, 0.1, 1.0))
		_check(player.hovered == lc and line == "", "hover broken-glass lane can: no price ('%s', hovered %s)" % [line, player.hovered.name if player.hovered else "none"])
	print("STOCK TEST: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()


## Gondola-local stock places per column (key: side|x|level y for shelf items, side|x|hook for hook bags, kind
## "up", "lean" or "hook"), sorted front to back (the distance from the run's centre line, largest first);
## bay items only (the end caps face along x).
func _columns(g: PsxGondola, kind: String = "up") -> Dictionary:
	var bay_w := float(g._a("bay_width", 1.0))
	var cols := {}
	for c in g.cans:
		var n3 := c as Node3D
		var lp := g.to_local(n3.global_position)
		if lp.x < 0.0 or lp.x > g.bays * bay_w:
			continue
		var k := "hook" if n3.has_meta("psx_on_hook") else ("lean" if n3.global_basis.y.angle_to(Vector3.UP) > deg_to_rad(1.0) else "up")
		if k != kind:
			continue
		var key := "%d|%.3f|%s" % [signi(int(signf(lp.z))), lp.x, "h" if k == "hook" else "%.3f" % lp.y]
		if not cols.has(key):
			cols[key] = []
		cols[key].append(absf(lp.z))
	for key in cols:
		(cols[key] as Array).sort()
		(cols[key] as Array).reverse()
	return cols


## A double-sided island with family bags and a peg bay at fill_fraction 0.5 against the same at 1.0: leaning
## rows ceil(fit / 2) packed at the back, hook bags ceil(fit / 2) spread bar to tip, no overlaps.
func _fill_mixed() -> void:
	var opts := {"bays": 2, "double_sided": true, "end_caps": 2, "peg_bays": PackedInt32Array([1]), "stock_seed": 11}
	var gh := PsxKit.gondola(PsxKit.asset("gondola_kit"), opts)
	gh.position = O + Vector3(-12, 0, 0)
	root.add_child(gh)
	var full_area := _layout_area(O + Vector3(-11.4, 1.5, 6), 5, 1.0, Vector3(4, 3, 2.5))
	var gf := PsxKit.gondola(PsxKit.asset("gondola_kit"), opts)
	gf.position = O + Vector3(-12, 0, 6)
	root.add_child(gf)
	await _frames(5)
	for kind in ["lean", "hook"]:
		var hc := _columns(gh, kind); var fc := _columns(gf, kind)
		var counts := {}; var bad := 0
		for k in fc:
			var fz: Array = fc[k]; var hz: Array = hc.get(k, [])
			counts["%d->%d" % [fz.size(), hz.size()]] = true
			if hz.size() != int(ceil(fz.size() / 2.0)):
				bad += 1
			elif kind == "lean" and absf(float(hz[-1]) - float(fz[-1])) > 0.001:
				bad += 1                                   # packed: the back rows of a full fill
			elif kind == "lean" and hz.size() > 1 and absf(float(hz[0]) - float(fz[fz.size() - hz.size()])) > 0.001:
				bad += 1
			elif kind == "hook" and (absf(float(hz[-1]) - float(fz[-1])) > 0.001 or absf(float(hz[0]) - float(fz[0])) > 0.001):
				bad += 1                                   # spread: the first near the bar, the last at the tip
		if kind == "lean":
			_check(not fc.is_empty() and bad == 0, "leaning family bags: rows %s (fit -> stocked), packed against the back panel; %d columns wrong" % [str(counts.keys()), bad])
		else:
			_check(fc.size() == 4 and bad == 0 and str(counts.keys()) == str(["4->2"]), "peg hooks: bags %s (fit -> stocked) on %d hooks, first at the bar and last at the tip; %d hooks wrong" % [str(counts.keys()), fc.size(), bad])
	# overlaps (shapes shrunk by 4 mm): stock with stock, stock with the shelving (not the level it stands on)
	var space := root.get_world_3d().direct_space_state
	var with_stock := 0; var with_shelf := 0
	for c in gh.cans:
		for sh in (c as Node).get_children():
			if not (sh is CollisionShape3D):
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = (sh as CollisionShape3D).shape
			q.transform = (sh as CollisionShape3D).global_transform
			q.margin = -0.004
			for hit in space.intersect_shape(q, 8):
				var o = hit["collider"]
				if o == c or not (o is CollisionObject3D):
					continue
				if o is PsxProp:
					with_stock += 1
					continue
				if (c as Node).has_meta("psx_on_hook"):
					continue                               # hangs through the hook (inside the hooks' box)
				var co := o as CollisionObject3D
				var own := co.shape_owner_get_owner(co.shape_find_owner(hit["shape"])) as Node3D
				if own != null and own.global_position.y < (c as Node3D).global_position.y + 0.03:
					continue                               # the level it stands on
				with_shelf += 1
	_check(with_stock == 0 and with_shelf == 0, "island at fill 0.5 (%d items, full fill %d): %d stock pairs overlap, %d overlap the shelving" % [gh.cans.size(), gf.cans.size(), with_stock / 2, with_shelf])
	# one family bag per bay level (standing or leaning), centred in the bay; cans 5 across, evenly spaced
	var bad_bag := 0; var bags := 0; var bad_can := 0; var shelves := 0
	var shelf_x := _shelf_xs(gh)
	for k in shelf_x:
		var xs: Array = shelf_x[k]["x"]
		var centre := (int(String(k).split("|")[1]) + 0.5) * float(gh._a("bay_width", 1.0))
		if String(shelf_x[k]["item"]).begins_with("chip_bag_family"):
			bags += 1
			if xs.size() != 1 or absf(float(xs[0]) - centre) > 0.001:
				bad_bag += 1
		elif String(shelf_x[k]["item"]).begins_with("soda_can_330"):
			shelves += 1
			if xs.size() != 5 or not _even(xs, centre):
				bad_can += 1
	_check(bags > 0 and bad_bag == 0, "island: one family bag per bay level, centred (%d levels, %d wrong)" % [bags, bad_bag])
	_check(shelves > 0 and bad_can == 0, "island: 5 cans across per bay level, evenly spaced and centred (%d levels, %d wrong)" % [shelves, bad_can])
	gh.queue_free(); gf.queue_free(); full_area.queue_free()
	await _frames(2)


## A store area with its own layout (facings, fill_fraction) at pos; add it before the gondolas it rules.
func _layout_area(pos: Vector3, facings: int, fill: float, size := Vector3(2, 3, 2), by_item := {"chip_bag_family": 1}) -> PsxStoreArea:
	var area := PsxStoreArea.new()
	area.size = size
	area.layout = PsxStoreLayout.new()
	area.layout.facings = facings
	area.layout.fill_fraction = fill
	area.layout.facings_by_item = by_item
	area.position = pos
	root.add_child(area)
	return area


## Bay levels (key side|bay|level y) -> {"item": the first item's name, "x": the sorted distinct facing x}
## (gondola local, bay items only).
func _shelf_xs(g: PsxGondola) -> Dictionary:
	var bay_w := float(g._a("bay_width", 1.0))
	var out := {}
	for c in g.cans:
		var n3 := c as Node3D
		if n3.has_meta("psx_on_hook"):
			continue
		var lp := g.to_local(n3.global_position)
		if lp.x < 0.0 or lp.x > g.bays * bay_w:
			continue
		var key := "%d|%d|%.2f" % [signi(int(signf(lp.z))), int(floor(lp.x / bay_w)), lp.y]
		if not out.has(key):
			out[key] = {"item": String(n3.name), "x": []}
		var xs: Array = out[key]["x"]
		if not xs.any(func(v): return absf(float(v) - lp.x) < 0.001):
			xs.append(lp.x)
	for k in out:
		(out[k]["x"] as Array).sort()
	return out


## Facing x places evenly spaced (gaps equal within 1 mm) and centred on centre.
func _even(xs: Array, centre: float) -> bool:
	if xs.size() < 2:
		return xs.size() == 1 and absf(float(xs[0]) - centre) < 0.001
	var g0 := float(xs[1]) - float(xs[0])
	for i in range(1, xs.size()):
		if absf(float(xs[i]) - float(xs[i - 1]) - g0) > 0.001:
			return false
	return absf((float(xs[0]) + float(xs[-1])) / 2.0 - centre) < 0.001


func _check_even(g: PsxGondola, row: Array, n: int) -> void:
	var xs: Array = row.map(func(c): return g.to_local((c as Node3D).global_position).x)
	var gaps: Array = []
	for i in range(1, xs.size()):
		gaps.append(snappedf(float(xs[i]) - float(xs[i - 1]), 0.0001))
	_check(xs.size() == n and _even(xs, 0.5 * float(g._a("bay_width", 1.0))), "%d cans across the bay, evenly spaced and centred: centre to centre %s m" % [xs.size(), str(gaps)])


## A store area's own layout: facings 3 and fill 1.0 inside it (built after the area, and an area added after
## its gondola: restock), the default outside; facings_by_item overrides facings.
func _layouts() -> void:
	var p := O + Vector3(0, 0, 14)
	var area := _layout_area(p + Vector3(0.3, 1.5, 0), 3, 1.0)
	var gi := _shelf(p, 5)
	var go := _shelf(p + Vector3(3, 0, 0), 5)                    # outside the area
	var late := _shelf(p + Vector3(6, 0, 0), 5)
	var late_before := _top_row(late).size()
	var area2 := _layout_area(p + Vector3(6.3, 1.5, 0), 3, 1.0)
	var area3 := _layout_area(p + Vector3(9.3, 1.5, 0), 5, 0.5, Vector3(2, 3, 2), {"soda_can_330": 2})
	var gc := _shelf(p + Vector3(9, 0, 0), 5)
	await _frames(3)
	var ri := _top_row(gi); var ro := _top_row(go); var rl := _top_row(late); var rc := _top_row(gc)
	var full := _columns(gi).values().all(func(z): return (z as Array).size() >= 4)
	_check(gi.layout == area.layout and ri.size() == 3 and full, "gondola inside a store area with its own layout: %d cans across, every facing filled to the back (%s)" % [ri.size(), str(_columns(gi).values().map(func(z): return (z as Array).size()).slice(0, 4))])
	_check_even(gi, ri, 3)
	_check(go.layout == PsxTuning.live(PsxGondola.DEFAULT_LAYOUT) and ro.size() == 5, "gondola outside it: the default layout, %d cans across" % ro.size())
	_check(late_before == 5 and late.layout == area2.layout and rl.size() == 3 and late.cans.all(func(c): return is_instance_valid(c)), "store area added after its gondola: restocked from %d to %d cans across" % [late_before, rl.size()])
	_check(rc.size() == 2, "facings_by_item {soda_can_330: 2} overrides facings 5: %d cans across" % rc.size())
	_check_even(gc, rc, 2)
	for n in [gi, go, late, gc, area, area2, area3]:
		n.queue_free()
	await _frames(2)


## "<title>  $x.xx" for a shelf item, built independently of PsxStock.
func _want(c: PsxProp) -> String:
	return "%s  $%d.%02d" % [PsxKit.variant_title(PsxKit.asset("soda_can_330"), c.variant), c.price / 100, c.price % 100]


## Put the player's eye at target + offset (offset: from the target toward the eye), look at the target, and
## return the price line after one aim update.
func _aim(player: PsxPlayer, target: Vector3, offset: Vector3) -> String:
	var eye := target + offset
	player.velocity = Vector3.ZERO
	player.global_position = eye - Vector3(0, PsxPlayer.EYE, 0)
	player.rotation = Vector3.ZERO
	player.cam.rotation = Vector3.ZERO
	await physics_frame
	player.global_position = eye - Vector3(0, PsxPlayer.EYE, 0)     # (it fell for a frame)
	player.cam.look_at(target, Vector3.UP)
	player._update_aim()
	return player.price_label.text
