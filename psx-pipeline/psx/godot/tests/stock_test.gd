extends SceneTree
## psx-pipeline 1.18: shelf stock (PsxStock, PsxStockPreset, PsxStoreArea) and hover prices.
## Checks: a frozen shelf can stays frozen under a 0.3 m/s touch and wakes at 1 m/s; a woken can knocks its
## neighbour (cascade); the player walking into the shelf wakes stock (and walking past it does not); a held can
## pushed into stock wakes it; a PsxStoreArea's preset overrides the default (5 m/s: a 1 m/s hit does not wake);
## vending lane cans stay frozen when hit; frozen stock is idle (no contacts, no physics process); hover prices
## ("<title>  $x.xx") for a shelf can, a knocked-off can and a vending button, none for a broken-glass can or a
## loose prop; no PsxPixelText price labels on the shelving or inside the machine.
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
	var top := -INF
	for c in g.cans:
		top = maxf(top, (c as Node3D).global_position.y)
	var row: Array = []
	for c in g.cans:
		if absf((c as Node3D).global_position.y - top) < 0.01:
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
	_check(row.size() >= 8, "shelf: %d cans in the top row, %d stocked items, all tagged: %s" % [row.size(), g.cans.size(), g.cans.all(func(c): return (c as PsxProp).stock and (c as PsxProp).freeze)])
	var busy := 0
	for c in g.cans:
		if (c as Node).is_physics_processing():
			busy += 1
	_check(busy == 0, "frozen stock idle: %d items run physics_process" % busy)
	var slow_t: PsxProp = row[1]; var fast_t: PsxProp = row[row.size() - 2]
	var p1 := _throw_at(slow_t, 0.3)
	var p2 := _throw_at(fast_t, 1.0)
	await _frames(40)
	_check(slow_t.freeze and p1.global_position.z < slow_t.global_position.z + 0.1, "0.3 m/s touch: shelf can stays frozen (freeze %s; the thrown can reached it: %.3f m apart)" % [slow_t.freeze, p1.global_position.z - slow_t.global_position.z])
	_check(not fast_t.freeze, "1 m/s hit: shelf can wakes (freeze %s)" % fast_t.freeze)
	p1.queue_free(); p2.queue_free()
	# a knocked-off (woken) can keeps its price
	_check(fast_t.price_text() == _want(fast_t), "woken can keeps its price: '%s'" % fast_t.price_text())

	# 2. cascade: a woken can pushed along the row knocks its neighbour
	var a: PsxProp = row[3]; var b: PsxProp = row[4]
	PsxStock.wake(a, Vector3(1.0, 0, 0))
	var woke_b := false
	for f in 60:
		await physics_frame
		if not b.freeze:
			woke_b = true
			break
	_check(not a.freeze and woke_b, "cascade: a woken can at 1 m/s wakes its neighbour (neighbour freeze %s)" % b.freeze)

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
