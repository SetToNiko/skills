extends SceneTree
## Bottles and crates test (psx-pipeline batch 7a: bottle family, bottle_crate family, impact system S1). Headless:
##   godot --headless --path <project> -s res://tests/bottle_crate_test.gd [-- --synthetic]
## Uses the manifest GLBs (bottle_crate + the bottle family) when they exist, else (or with --synthetic) the synthetic
## modules of tests/impact_test_kit.gd that follow the contracts. Expected numbers come from the GLB extras and the
## impact preset (res://psx/presets/impact.tres), so the same checks run on the real GLBs.
## Checks: forms and hover names; mass = empty + bottles (full / empty / n, take one out); carry limit; a full crate's
## bottles are frozen kinematic children that move with it; a stack of 5 full tall crates stays (interlock) and topples
## when pushed hard; a hit on a frozen bottle (above its break energy) does not break it; tipping past 45 deg spills
## every bottle; a full bottle dropped hard shatters with a splash and a neck piece, an empty one only shatters, a
## gentle drop survives; the player takes one bottle out (E).

const Kit := preload("res://tests/impact_test_kit.gd")
const O := Vector3(-37.0, 0.0, 44.0)            # away from the world origin
var fails := 0
var synthetic := false
var floor_body: StaticBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _crate(form: String, fill: int = -1, full := true, variant := "") -> PsxCrate:
	var c: PsxCrate
	if synthetic:
		c = PsxCrate.new()
		c.asset_scene = Kit.crate()
		c.bottle_scene = Kit.bottle()
		c.prop_mass = 1.0
	else:
		c = PsxKit.prop(PsxKit.asset("bottle_crate"), false, variant) as PsxCrate
	c.form = form
	c.variant = variant
	c.fill = fill
	c.bottles_full = full
	return c


func _bottle(form: String, variant := "") -> PsxProp:
	var b: PsxProp
	if synthetic:
		b = PsxProp.new()
		b.asset_scene = Kit.bottle()
	else:
		var src := PsxCrate.bottle_source(form)
		b = PsxKit.prop(src["asset"], false, variant)
		form = String(src["form"])
	b.form = form
	b.variant = variant
	return b


func _run() -> void:
	synthetic = OS.get_cmdline_user_args().has("--synthetic") or PsxKit.asset("bottle_crate").is_empty() \
		or PsxCrate.bottle_source("Bottle_Beer").is_empty()
	print("bottle_crate_test: %s modules" % ("synthetic" if synthetic else "real GLB"))
	var st := PsxImpact.settings()
	floor_body = StaticBody3D.new()
	var fcs := CollisionShape3D.new(); var fb := BoxShape3D.new(); fb.size = Vector3(30, 0.2, 30); fcs.shape = fb
	fcs.position = Vector3(0, -0.1, 0); floor_body.add_child(fcs); floor_body.position = O
	root.add_child(floor_body)
	var player := PsxPlayer.new()
	root.add_child(player)
	player.teleport(O + Vector3(10, 0, 10))
	await _frames(2)

	# ---------------------------------------------------------------- forms, names, masses
	var b := _bottle("Bottle_Beer", "hoshino")
	b.position = O + Vector3(4, 0, 0)
	root.add_child(b)
	var ex_full = PsxProp.extras_value(b.visual, "psx_mass_full", 0.0)
	var ex_empty = PsxProp.extras_value(b.visual, "psx_mass_empty", 0.0)
	_check(b.form == "Bottle_Beer" and b.visual.get_child_count() == 1 and b.impact_class == "bottle_glass" and b.full
		and is_equal_approx(b.mass, float(ex_full)) and b.hover_name() == "Hoshino Beer" and b.liquid_colour.a > 0.0,
		"bottle form %s (1 of the family's meshes), class %s, full %.2f kg, hover '%s'" % [b.form, b.impact_class, b.mass, b.hover_name()])
	b.set_full(false)
	_check(is_equal_approx(b.mass, float(ex_empty)) and not b.full, "set_full(false): %.2f kg (psx_mass_empty %.2f)" % [b.mass, float(ex_empty)])
	b.queue_free()

	var c := _crate("Crate_TallBeer", -1)
	c.position = O + Vector3(0, 0.0, 0)
	root.add_child(c)
	await _frames(2)
	var me := float(PsxProp.extras_value(c.visual, "psx_mass_empty", 0.0))
	var n := c.slots.size()
	var bm := c.bottles()[0].mass if n > 0 else 0.0
	_check(n == 20 and c.bottles().size() == n and absf(c.mass - (me + n * bm)) < 0.001 and not c.carryable(),
		"full tall crate: %d slots, %d bottles, mass %.2f = %.2f + %d x %.2f, not carryable" % [n, c.bottles().size(), c.mass, me, n, bm])
	_check(c.bottles().all(func(x): return x.freeze and x.freeze_mode == RigidBody3D.FREEZE_MODE_KINEMATIC and x.get_parent() == c and x.interactive),
		"bottles frozen kinematic in their slots, children of the crate, can be aimed at")
	_check(c.hover_name().begins_with(String(PsxProp.extras_value(c.visual, "psx_hover_name", ""))) and c.hover_name().contains("20 bottles"),
		"crate hover '%s'" % c.hover_name())
	var c5 := _crate("Crate_TallBeer", 5)
	c5.position = O + Vector3(1.5, 0, 0)
	root.add_child(c5)
	var c0 := _crate("Crate_TallBeer", 0)
	c0.position = O + Vector3(3.0, 0, 0)
	root.add_child(c0)
	await _frames(2)
	_check(c5.bottles().size() == 5 and absf(c5.mass - (me + 5 * bm)) < 0.001 and c0.bottles().is_empty() and is_equal_approx(c0.mass, me)
		and c0.carryable() and c0.hover_name().contains("empty"),
		"fill 5: %d bottles %.2f kg; fill 0: %.2f kg, carryable" % [c5.bottles().size(), c5.mass, c0.mass])
	var ce := _crate("Crate_TallBeer", -1, false)
	ce.position = O + Vector3(4.5, 0, 0)
	root.add_child(ce)
	await _frames(2)
	var em := ce.bottles()[0].mass if not ce.bottles().is_empty() else 0.0
	_check(is_equal_approx(em, float(ex_empty)) and absf(ce.mass - (me + 20 * em)) < 0.001 and (ce.mass < st.f("crate_carry_max")) == ce.carryable(),
		"crate of empties: %.2f kg (%s)" % [ce.mass, "carryable" if ce.carryable() else "push only"])
	ce.queue_free()

	# the bottles move with the crate (kinematic children)
	await _frames(60)
	var bt: PsxProp = c.bottles()[7]
	var rel0: Vector3 = c.global_transform.affine_inverse() * bt.global_position
	c.apply_central_impulse(Vector3(c.mass * 0.6, 0, 0))
	await _frames(2)
	var moving := c.linear_velocity.length()
	await _frames(90)
	var rel1: Vector3 = c.global_transform.affine_inverse() * bt.global_position
	_check(moving > 0.1 and rel0.distance_to(rel1) < 0.002 and c.bottles().size() == 20,
		"a pushed crate (%.2f m/s) carries its frozen bottles (slot drift after it stops %.4f m)" % [moving, rel0.distance_to(rel1)])

	# take one out (player E)
	var pick: PsxProp = c5.bottles()[0]
	var m_before := c5.mass
	player.teleport(c5.global_position + Vector3(0, 0, 0.6))
	await physics_frame
	player.cam.look_at(pick.global_position + Vector3(0, pick._local_box().end.y - 0.01, 0))
	player._update_aim()
	var aimed := player.hovered
	var ev := InputEventAction.new(); ev.action = "pickup"; ev.pressed = true
	player._unhandled_input(ev)
	_check(aimed == pick and player.held == pick and pick.crate == null and pick.get_parent() != c5 and absf(c5.mass - (m_before - pick.mass)) < 0.001
		and c5.bottles().size() == 4,
		"E takes one bottle out (aimed %s): crate %.2f -> %.2f kg, 4 left" % [aimed.name if aimed else "nothing", m_before, c5.mass])
	player._unhandled_input(ev)          # drop it
	player.teleport(O + Vector3(10, 0, 10))
	await _frames(30)

	# ---------------------------------------------------------------- a frozen bottle does not break
	var fz: PsxProp = c.bottles()[2]
	var shot := RigidBody3D.new()
	var scs := CollisionShape3D.new(); var ssp := SphereShape3D.new(); ssp.radius = 0.03; scs.shape = ssp; shot.add_child(scs)
	shot.mass = 0.5
	shot.gravity_scale = 0.0
	var e_target := st.break_energy("bottle_glass") * 2.0       # well above the bottle's break energy, below the spill energy
	var v := sqrt(2.0 * e_target / 0.5)
	root.add_child(shot)
	shot.global_position = fz.global_position + Vector3(0, 0.6, 0)
	shot.linear_velocity = Vector3(0, -v, 0)
	await _frames(40)
	_check(is_instance_valid(fz) and not fz.broken and fz.freeze and fz.crate == c and c.bottles().size() == 20,
		"a %.0f J hit (bottle breaks at %.0f J) on a frozen bottle: not broken, still frozen in the crate" % [e_target, st.break_energy("bottle_glass")])
	shot.queue_free()

	# ---------------------------------------------------------------- stack of 5
	var stack: Array[PsxCrate] = []
	var pitch := float(PsxProp.extras_value(c.visual, "psx_stack_pitch", 0.32))
	for i in 5:
		var s := _crate("Crate_TallBeer", -1)
		s.position = O + Vector3(-3, 0.002 + i * (pitch + 0.002), 2)
		root.add_child(s)
		stack.append(s)
	await _frames(240)
	var drift := 0.0
	var tilt := 0.0
	for i in 5:
		var s := stack[i]
		drift = maxf(drift, Vector2(s.global_position.x - (O.x - 3), s.global_position.z - (O.z + 2)).length())
		tilt = maxf(tilt, s.tilt_deg())
	var spilt := stack.any(func(s): return s.bottles().size() != 20)
	var top_y := stack[4].global_position.y
	_check(drift < 0.01 and tilt < 2.0 and not spilt and absf(top_y - (O.y + 4 * pitch)) < 0.02,
		"stack of 5 full crates stays: drift %.4f m, tilt %.2f deg, top at %.3f (want %.3f), no spill" % [drift, tilt, top_y - O.y, 4 * pitch])
	# a gentle push of the top crate: the interlock holds it
	stack[4].apply_central_impulse(Vector3(stack[4].mass * 0.3, 0, 0))
	await _frames(90)
	var off := Vector2(stack[4].global_position.x - stack[3].global_position.x, stack[4].global_position.z - stack[3].global_position.z).length()
	_check(off < 0.01 and stack[4].tilt_deg() < 10.0, "a gentle push on the top crate: it stays on (offset %.4f m)" % off)
	# hard push: topples
	stack[4].apply_impulse(Vector3(stack[4].mass * 3.0, 0, 0), Vector3(0, 0.3, 0))
	stack[3].apply_impulse(Vector3(stack[3].mass * 2.0, 0, 0), Vector3(0, 0.3, 0))
	await _frames(180)
	var fallen := 0
	for s in stack:
		if s.tilt_deg() > 45.0 or s.global_position.y < O.y + 3 * pitch - 0.1 and s == stack[4]:
			fallen += 1
	_check(fallen >= 1 and stack[4].bottles().is_empty(), "a hard push topples the stack: %d crates over 45 deg, the top crate spilled (%d left)" % [fallen, stack[4].bottles().size()])

	# every crate form: full ones stack (data-driven clearance from psx_stack_pitch and the slot bottles)
	var fx := 0
	for f in ["Crate_TallBeer", "Crate_TallGreen", "Crate_LowSoda"]:
		var col: Array[PsxCrate] = []
		var fp := 0.0
		for i in 3:
			var s3 := _crate(f, -1)
			root.add_child(s3)
			fp = float(PsxProp.extras_value(s3.visual, "psx_stack_pitch", 0.3))
			s3.global_position = O + Vector3(-6 + fx * 1.0, 0.002 + i * (fp + 0.004), 6)
			col.append(s3)
		await _frames(200)
		var cl := col[0].stack_clearance()
		var d3 := 0.0
		var t3 := 0.0
		for i in 3:
			d3 = maxf(d3, Vector2(col[i].global_position.x - col[0].global_position.x, col[i].global_position.z - col[0].global_position.z).length())
			t3 = maxf(t3, col[i].tilt_deg())
		var spilt3 := col.any(func(x): return x.bottles().size() != x.slots.size())
		var top3 := col[2].global_position.y - O.y
		_check(cl >= 0.0 and d3 < 0.01 and t3 < 2.0 and not spilt3 and absf(top3 - 2.0 * fp) < 0.02,
			"%s: 3 full crates (%d bottles each) stack: clearance %.1f mm (pitch %.3f + base %.3f - bottle top), drift %.4f m, tilt %.2f deg, top at %.3f (want %.3f)"
			% [f, col[0].slots.size(), cl * 1000.0, fp, col[0].base_bottom, d3, t3, top3, 2.0 * fp])
		for x in col:
			for bb in x.bottles():
				bb.queue_free()
			x.queue_free()
		fx += 1
	await _frames(2)

	# variants per mesh: the same name on two meshes ("black") resolves on the crate's own mesh
	if not synthetic:
		var cb := PsxKit.prop(PsxKit.asset("bottle_crate"), true, "black", "Crate_LowSoda") as PsxCrate
		cb.fill = 0
		cb.position = O + Vector3(8, 0, 8)
		root.add_child(cb)
		await _frames(2)
		var want_t = PsxProp.extras_value(cb.visual, "psx_tints", {}).get("black")
		var want_o = PsxProp.extras_value(cb.visual, "psx_label_offsets", {}).get("black")
		var mi: MeshInstance3D = cb.visual.find_children("*", "MeshInstance3D", true, false)[0]
		var tc: Color = mi.get_instance_shader_parameter("tint_color")
		var co: Vector2 = mi.get_instance_shader_parameter("cell_offset")
		var flags: Array = []
		for si in mi.mesh.get_surface_count():
			var sm := mi.get_active_material(si) as ShaderMaterial
			flags.append([sm.get_shader_parameter("tint_on"), sm.get_shader_parameter("offset_on"), sm.shader.code.contains("PSX_CLIP")] if sm else null)
		_check(cb.form == "Crate_LowSoda" and cb.variant == "black" and cb.slots.size() == 24 and want_t != null
			and tc.is_equal_approx(Color(float(want_t[0]), float(want_t[1]), float(want_t[2])).srgb_to_linear()) and tc.r < 0.02 and co.is_equal_approx(Vector2(float(want_o[0]), float(want_o[1])))
			and flags.has([true, false, true]) and flags.has([false, true, true]),
			"variant 'black' on Crate_LowSoda: its own tint %s (the sRGB psx_tints value as linear: black stays dark) and label offset %s; plastic tinted without offset, label offset untinted, both alpha clip %s" % [tc, co, flags])
		cb.queue_free()

	# ---------------------------------------------------------------- tipping spills
	var tc := _crate("Crate_TallBeer", -1)
	tc.position = O + Vector3(3, 0, 4)
	root.add_child(tc)
	await _frames(30)
	var got := [0]
	tc.spilled.connect(func(k): got[0] = k)
	tc.angular_velocity = Vector3(0, 0, -7.0)          # about 7 deg per frame
	tc.linear_velocity = Vector3(0, 1.2, 0)
	var tip_at := -1.0
	for f in 120:
		await physics_frame
		if got[0] > 0 and tip_at < 0.0:
			tip_at = tc.tilt_deg()
	_check(got[0] == 20 and tc.bottles().is_empty() and tip_at >= st.f("crate_spill_tilt") - 1.0 and tip_at < st.f("crate_spill_tilt") + 15.0,
		"tipping spills: %d bottles at %.1f deg (spill tilt %.0f)" % [got[0], tip_at, st.f("crate_spill_tilt")])
	await _frames(60)
	var woke := 0
	for x in tc.get_parent().get_children():
		if x is PsxProp and (x as PsxProp).impact_class == "bottle_glass" and not (x as PsxProp).freeze and (x as PsxProp).crate == null:
			woke += 1
	_check(woke >= 15, "the spilled bottles are loose props now (%d awake)" % woke)

	# ---------------------------------------------------------------- break: full splashes, empty only shatters
	for k in 3:
		await _frames(1)
	var h_safe := st.break_energy("bottle_glass") * 0.6 / (float(ex_full) * 9.8)       # a drop below the break energy
	var bs := _bottle("Bottle_Beer", "hoshino")
	bs.position = O + Vector3(-6, h_safe, -4)
	root.add_child(bs)
	await _frames(120)
	_check(is_instance_valid(bs) and not bs.broken, "a full bottle dropped from %.2f m (%.1f J) survives" % [h_safe, float(ex_full) * 9.8 * h_safe])
	var hf := st.break_energy("bottle_glass") * 1.6 / (float(ex_full) * 9.8)
	var bf := _bottle("Bottle_Beer", "hoshino")
	bf.position = O + Vector3(-6, hf, -6)
	root.add_child(bf)
	var info := {}
	bf.shattered.connect(func(p): info["shards"] = p.shards.size(); info["neck"] = p.neck)
	var splashes0 := get_nodes_in_group("psx_splash").size()
	var splash_seen := 0
	for f in 90:
		await physics_frame
		splash_seen = maxi(splash_seen, get_nodes_in_group("psx_splash").size() - splashes0)
	var neck: PsxProp = info.get("neck")
	_check(info.get("shards", 0) > 0 and splash_seen > 0 and neck != null and is_instance_valid(neck) and neck.mass < float(ex_empty),
		"a full bottle dropped from %.2f m shatters: %d shards (layer %d), a splash, a neck piece %.2f kg" % [hf, info.get("shards", 0), PsxImpact.SHARD_LAYER, neck.mass if neck else 0.0])
	var he := st.break_energy("bottle_glass") * 1.6 / (float(ex_empty) * 9.8)
	var be := _bottle("Bottle_Beer", "hoshino")
	be.fill_state = 0
	be.position = O + Vector3(-7, he, -6)
	root.add_child(be)
	var info2 := {}
	be.shattered.connect(func(p): info2["shards"] = p.shards.size())
	var splashes1 := get_nodes_in_group("psx_splash").size()
	var seen2 := 0
	for f in 90:
		await physics_frame
		seen2 = maxi(seen2, get_nodes_in_group("psx_splash").size() - splashes1)
	_check(info2.get("shards", 0) > 0 and seen2 == 0, "an empty bottle dropped from %.2f m only shatters (%d shards, no splash)" % [he, info2.get("shards", 0)])
	var shard_ok := get_nodes_in_group("psx_glass_shards").all(func(s): return (s as RigidBody3D).collision_layer == PsxImpact.SHARD_LAYER and String(s.get_meta("psx_surface", "")) == "glass")
	_check(shard_ok, "shards: layer 3, group psx_glass_shards, psx_surface glass")

	print("BOTTLE CRATE TEST: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()
