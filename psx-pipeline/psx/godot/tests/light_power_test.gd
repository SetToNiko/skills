extends SceneTree
## Light fittings and building power test (psx-pipeline step 6: fluorescent_fitting, breaker_box + WallSwitch). Headless:
##   godot --headless --path <project> -s res://tests/light_power_test.gd [-- --synthetic]
## Uses the manifest GLBs (fluorescent_fitting, breaker_box) when they exist, else (or with --synthetic) the synthetic
## module set of tests/fixture_test_kit.gd that follows the contracts in their plan.json. Expected values come from the
## presets (fluorescent.tres, fixture.tres), the pack palette, the material library and the GLB extras, so the same
## checks run on the real GLBs without changes.
## Checks: a fitting's light at SOCKET_light and the tube glow (own material per tube, library neon energy); pristine
## steady cool white (tube_white, no flicker process); decrepit: one dead tube on some fittings (glow 0, light x0.5),
## the others both tubes, the flicker runs (waver + bursts); the wall switch (player E) switches the 4 fittings of its
## building and not a fitting elsewhere; the lid opens to 110 deg outward (player E) and uncovers the lever; the dial
## spins at dial_speed only while powered; the lever (player E) cuts the power of the sign lights, the fittings and the
## switch (E does nothing) and restores it; break_power (step 9 hook); the fixtures have no RigidBody3D but their parts;
## the Zoo sample scene's fittings, switch and breaker are wired to its building.

const Kit := preload("res://tests/fixture_test_kit.gd")
const O := Vector3(41.0, 0.0, -27.0)            # away from the world origin, on the 0.25 m grid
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


func _fx(a_name: String, scene: PackedScene, parent: Node, pos: Vector3, yaw: float = 0.0, root_node: String = "", seed: int = 0, snap: bool = true) -> PsxFixture:
	var f := PsxFixture.new()
	f.asset = a_name
	f.asset_scene = scene
	f.root_node = root_node
	f.seed = seed
	f.snap_to_grid = snap
	f.name = "%s_%d" % [a_name if root_node == "" else root_node, parent.get_child_count()]
	f.position = pos
	f.rotation_degrees.y = yaw
	parent.add_child(f)
	return f


func _wait(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await physics_frame


func _press_at(target: Node3D, from: Vector3, want: Object) -> String:
	player.teleport(from, 0.0)
	await physics_frame
	player.cam.look_at(target.global_position)
	player._update_aim()
	var h := player.hint.text
	if player.hovered != want:
		return "aim missed (%s)" % player.hovered
	var ev := InputEventAction.new()
	ev.action = "pickup"
	ev.pressed = true
	player._unhandled_input(ev)
	return h


func _aim_centre(p: PsxFixturePart) -> Node3D:
	# a marker at the centre of the part's (first) box: what the player aims at
	var cs: CollisionShape3D = null
	for c in p.get_children():
		if c is CollisionShape3D:
			cs = c
			break
	var m := Node3D.new()
	p.add_child(m)
	m.transform = cs.transform if cs != null else Transform3D()
	return m


func _run() -> void:
	state = PsxSceneState.new()
	root.add_child(state)
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new(); var gbs := BoxShape3D.new(); gbs.size = Vector3(80, 0.2, 80)
	gcs.shape = gbs; gcs.position = O + Vector3(0, -0.1, 0); ground.add_child(gcs)
	root.add_child(ground)
	var synth := "--synthetic" in OS.get_cmdline_user_args()
	var real_fit := not PsxKit.asset("fluorescent_fitting").is_empty() and not synth
	var real_brk := not PsxKit.asset("breaker_box").is_empty() and not synth
	var fit_scene: PackedScene = null if real_fit else Kit.fitting()
	var brk_scene: PackedScene = null if real_brk else Kit.breaker()
	print("fitting: %s" % ("the manifest GLB" if real_fit else "SYNTHETIC (contract of fluorescent_fitting plan.json; no GLB yet)"))
	print("breaker: %s" % ("the manifest GLB" if real_brk else "SYNTHETIC (contract of breaker_box plan.json; no GLB yet)"))
	var lp := PsxTuning.live(PsxFixture.LIGHT_PRESET_PATH) as PsxFluorescentPreset
	var fp := PsxTuning.live(PsxFixture.PRESET_PATH) as PsxFixturePreset
	_check(lp != null and fp != null and lp.steady() and absf(lp.burst_depth_decrepit - 0.9) < EPS and lp.dead_tube_chance == 0.0,
		"presets: fluorescent.tres (PsxFluorescentPreset, pristine steady, decrepit depth %.2f, dead chance %.2f / %.2f), fixture.tres" % [lp.burst_depth_decrepit, lp.dead_tube_chance, lp.dead_tube_chance_decrepit] if lp != null else "presets: fluorescent.tres missing")

	# the building: 2 walls (4 m) + a sign middle at 3 m with its light
	var b := PsxBuilding.new()
	b.name = "PowerBuilding"
	b.position = O
	root.add_child(b)
	b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(0, 0, 0)))
	b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(2, 0, 0)))
	var sign := b.add_piece("Kit_SignMid_200", Transform3D(Basis(), Vector3(1, 3, 0)))
	var fits: Array[PsxFixture] = []
	for p in [Vector3(1.125, 3.0, -0.94), Vector3(2.875, 3.0, -0.94), Vector3(1.125, 3.0, -2.19), Vector3(2.875, 3.0, -2.19)]:
		fits.append(_fx("fluorescent_fitting", fit_scene, b, p, 0.0, "", 11 + fits.size()))
	var sw := _fx("breaker_box", brk_scene, b, Vector3(0.6, 1.2, -0.2), 180.0, "WallSwitch", 0, false)
	var brk := _fx("breaker_box", brk_scene, root, O + Vector3(2.5, 1.0, 0.0))        # NOT a child: near the building
	var far := _fx("fluorescent_fitting", fit_scene, root, O + Vector3(20.625, 3.0, 0.06), 0.0, "", 5)
	player = PsxPlayer.new()
	root.add_child(player)
	await _wait(0.2)

	# 1. fittings: light at the socket, tube glow, power source
	var f0 := fits[0]
	var sock: Node3D = null
	for n in f0.visual.find_children("*", "Node3D", true, false):
		if String(n.name).to_lower().begins_with("socket_light"):
			sock = n
	_check(f0.lights.size() == 1 and sock != null and f0.lights[0].global_position.distance_to(sock.global_position) < EPS and f0.lights[0] is OmniLight3D
		and not f0.lights[0].shadow_enabled,
		"fitting: 1 OmniLight3D (no shadow) at SOCKET_light %s" % (sock.global_position - f0.global_position if sock else Vector3.INF))
	var mats := {}
	var n_tubes := 0
	for f in fits + [far]:
		for t in f.tubes:
			n_tubes += 1
			for m in t["materials"]:
				mats[m] = true
	_check(f0.tubes.size() == 2 and mats.size() == n_tubes and int(f0.tubes[0]["index"]) == 0 and int(f0.tubes[1]["index"]) == 1,
		"tubes: psx_tube 0 and 1, each with its own glow material (%d materials for %d tubes)" % [mats.size(), n_tubes])
	var src_ok := true
	for f in fits:
		src_ok = src_ok and f.power_source() == b
	_check(src_ok and brk.power_source() == b and sw.power_source() == b and far.power_source() == null,
		"power source: the 4 fittings and the wall switch (children) and the breaker box (outside, within %.2f m) -> %s; the far fitting -> none" % [fp.building_reach, b.name])

	# 2. pristine: steady cool white, library neon glow, no flicker process
	var neon := PsxMaterialLibrary.lib().value("neon", "emission") if PsxMaterialLibrary.has_type("neon") else -1.0
	var tw := PsxTuning.snap(lp.light_colour)
	var e0 := f0.lights[0].light_energy
	await _wait(0.3)
	var glow := f0.tube_glow()
	_check(f0.lit() and f0.lights[0].visible and absf(f0.lights[0].light_energy - lp.light_energy) < EPS and absf(e0 - f0.lights[0].light_energy) < EPS
		and f0.lights[0].light_color.is_equal_approx(tw) and absf(f0.lights[0].omni_range - lp.light_range) < EPS,
		"pristine: lit, steady energy %.3f (preset %.2f), range %.1f, colour %s (tube_white snapped %s)" % [f0.lights[0].light_energy, lp.light_energy, f0.lights[0].omni_range, f0.lights[0].light_color, tw])
	var want_g := _lib_glow(f0)
	_check(glow.size() == 2 and absf(glow[0] - want_g) < EPS and absf(glow[1] - want_g) < EPS and glow[0] > 0.0 and f0.dead_tube == -1,
		"pristine tube glow %s = GLB energy x library neon live / pristine = %.3f (neon %.2f), no dead tube" % [glow, want_g, neon])
	_check(not f0.flickers[0].is_processing() and not f0.is_processing() and not f0.is_physics_processing(),
		"idle: a pristine fitting runs no process (steady flicker off)")

	# 3. decrepit: dead tubes on some fittings (one roll per fitting), the flicker runs
	var row: Array[PsxFixture] = []
	for i in 16:
		row.append(_fx("fluorescent_fitting", fit_scene, root, O + Vector3(-20.0 + i * 1.5 + 0.625, 3.0, 8.06), 0.0, "", 101 + i))
	await _wait(0.1)
	state.deterioration = 1.0
	await _wait(0.1)
	var dead := 0
	var dead_ok := true
	var base_ok := true
	var want_e := lp.f("light_energy")
	for f in row:
		var g := f.tube_glow()
		var fl := f.flickers[0]
		if f.dead_tube >= 0:
			dead += 1
			var other := 1 - f.dead_tube
			dead_ok = dead_ok and g[f.dead_tube] == 0.0 and g[other] > 0.0 and fl.glow_materials.size() == 1
			base_ok = base_ok and absf(fl._base_energy - want_e * lp.f("dead_tube_energy")) < EPS
		else:
			dead_ok = dead_ok and g[0] > 0.0 and g[1] > 0.0 and fl.glow_materials.size() == 2
			base_ok = base_ok and absf(fl._base_energy - want_e) < EPS
	_check(dead > 0 and dead < row.size() and dead_ok,
		"decrepit: %d of %d fittings have ONE dead tube (glow 0, the other glows; chance %.2f), the rest both tubes" % [dead, row.size(), lp.f("dead_tube_chance")])
	_check(base_ok, "decrepit: light energy %.3f, with a dead tube x%.2f = %.3f" % [want_e, lp.f("dead_tube_energy"), want_e * lp.f("dead_tube_energy")])
	var lo := INF; var hi := -INF; var dips := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await process_frame
		for f in row:
			var fac := f.flickers[0].factor
			lo = minf(lo, fac); hi = maxf(hi, fac)
			if fac < 0.5:
				dips += 1
	_check(row[0].flickers[0].is_processing() and hi - lo > 0.1 and lo < 0.5,
		"decrepit flicker runs: brightness factor %.2f .. %.2f over 4 s on 16 fittings (waver + bursts, %d dip frames below 0.5)" % [lo, hi, dips])
	var live_f: PsxFixture = null
	for f in row:
		if f.dead_tube < 0:
			live_f = f
	if live_f != null and neon >= 0.0:
		var nd := _lib_glow(live_f)
		var gm: BaseMaterial3D = live_f.tubes[0]["materials"][0]
		_check(nd < _lib_glow(live_f, true) and absf(gm.emission_energy_multiplier - nd * live_f.flickers[0].factor) < EPS,
			"decrepit tube glow = library %.3f (below pristine %.3f) x flicker %.3f = %.3f (got %.3f)" % [nd, _lib_glow(live_f, true), live_f.flickers[0].factor, nd * live_f.flickers[0].factor, gm.emission_energy_multiplier])
	state.deterioration = 0.0
	await _wait(0.1)
	var none_dead := true
	for f in row:
		none_dead = none_dead and f.dead_tube == -1 and not f.flickers[0].is_processing() and absf(f.lights[0].light_energy - lp.light_energy) < EPS
	_check(none_dead, "back to pristine: no dead tube, steady, energy %.2f" % lp.light_energy)
	for f in row:
		f.queue_free()

	# 4. the wall switch (player E): the 4 fittings of the building go dark, the far one stays lit
	var swp := sw.parts[0] if not sw.parts.is_empty() else null
	_check(swp != null and swp.is_switch() and sw.group_name() == "lights" and sw.group_members().size() == 4 and sw.boxes().is_empty(),
		"wall switch: a toggle part with psx_switch_group 'lights', 4 members (same building, room ''), its box in the part body")
	if swp != null:
		var target := _aim_centre(swp)
		var h := await _press_at(target, b.global_transform * Vector3(0.6, 0, -1.0), swp)
		await _wait(0.1)
		var dark := fits.all(func(f): return not f.lit() and not f.lights[0].visible and f.tube_glow().values().max() == 0.0 and not f.flickers[0].is_processing())
		_check(h == "E lights off" and dark and far.lit() and far.lights[0].visible and not sw.switch_on,
			"E on the switch (hint '%s'): the 4 fittings dark (light hidden, glow 0, flicker off); the far fitting stays lit" % h)
		var rocker := swp.turner
		_check(rocker != null and absf(swp.angle - swp.lo) < 0.5, "the rocker turned to %.1f deg" % swp.angle)
		h = await _press_at(target, b.global_transform * Vector3(0.6, 0, -1.0), swp)
		await _wait(0.1)
		_check(fits.all(func(f): return f.lit() and f.lights[0].visible and f.tube_glow().values().min() > 0.0) and sw.switch_on,
			"E again (hint '%s'): the 4 fittings lit again" % h)

	# 5. the breaker box: lid, dial, lever
	var lid := brk.part("BreakerLid")
	var lever: PsxFixturePart = null
	for p in brk.parts:
		if p.is_power_main():
			lever = p
	_check(lid != null and lever != null and brk.spinners.size() == 1 and brk.boxes().size() >= 1 and lever.inside and lever.covered(),
		"breaker: lid (hinge), lever (psx_power_main) covered by the closed lid, 1 dial, %d static box(es)" % brk.boxes().size())
	var rb := brk.find_children("*", "RigidBody3D", true, false).filter(func(x): return not x is PsxFixturePart)
	_check(rb.is_empty() and brk.find_children("*", "PsxFixturePart", true, false).size() == 2, "breaker: no RigidBody3D but its 2 part bodies (frozen kinematic)")
	var imp := brk.boxes().filter(func(c): return String(c.get_meta("psx_impact_class", "")) == "breaker_box").size()
	_check(imp >= 1, "step 9 hook: %d static box(es) with meta psx_impact_class breaker_box" % imp)
	if lid != null and lever != null:
		var from := Vector3(brk.global_position.x + 0.25, O.y, brk.global_position.z + 1.0)     # on the ground in front of it
		var lt := _aim_centre(lid)
		var h := await _press_at(lt, from, lid)
		await _wait(0.5 + 110.0 / fp.f("hinge_speed"))
		var c := brk.global_transform.affine_inverse() * (lid.node.global_transform * lid.node.get_aabb().get_center())
		_check(h == "E open" and absf(lid.angle - 110.0) < 0.01 and lid.state and c.z > 0.15 + 0.1 and not lever.covered(),
			"E on the lid (hint '%s'): open %.2f deg (want 110), its centre %.3f m out of the wall (box front 0.15), the lever uncovered" % [h, lid.angle, c.z])
		# dial while powered
		var dial: Node3D = brk.spinners[0]["node"]
		var a0 := float(brk.spinners[0]["angle"])
		var tt := Time.get_ticks_msec()
		await _wait(0.5)
		var da := fposmod(float(brk.spinners[0]["angle"]) - a0, 360.0)
		var want_da := fp.f("dial_speed") * (Time.get_ticks_msec() - tt) / 1000.0
		_check(brk.is_processing() and absf(da - want_da) < want_da * 0.25,
			"dial spins while powered: %.1f deg in 0.5 s (dial_speed %.0f deg/s)" % [da, fp.f("dial_speed")])
		# lever off
		var ltg := _aim_centre(lever)
		h = await _press_at(ltg, from, lever)
		await _wait(0.1 + 60.0 / fp.f("toggle_speed"))
		var sign_dark := sign == null or sign.lights().all(func(l): return not l.visible)
		_check(h == "E power off" and not b.powered and sign_dark and fits.all(func(f): return not f.lit() and not f.lights[0].visible and f.tube_glow().values().max() == 0.0)
			and far.lit() and absf(lever.angle - lever.lo) < 0.01,
			"E on the lever (hint '%s'): building unpowered, %s sign lights dark, the 4 fittings dark, the far fitting lit, lever at %.1f deg" % [h, sign.lights().size() if sign else 0, lever.angle])
		var a1 := float(brk.spinners[0]["angle"])
		var b1 := dial.transform.basis
		await _wait(0.4)
		_check(not brk.is_processing() and float(brk.spinners[0]["angle"]) == a1 and dial.transform.basis.is_equal_approx(b1),
			"dial stops without power (no process)")
		if swp != null:
			var stg := _aim_centre(swp)
			var hs := await _press_at(stg, b.global_transform * Vector3(0.6, 0, -1.0), swp)
			await _wait(0.1)
			_check(hs == "no power" and sw.switch_on and fits.all(func(f): return not f.lit() and not f.lights[0].visible),
				"E on the switch without power (hint '%s'): nothing switches" % hs)
		h = await _press_at(ltg, from, lever)
		await _wait(0.1 + 60.0 / fp.f("toggle_speed"))
		var sign_lit := sign == null or sign.lights().all(func(l): return l.visible)
		_check(h == "E power on" and b.powered and sign_lit and fits.all(func(f): return f.lit() and f.lights[0].visible and f.tube_glow().values().min() > 0.0)
			and absf(lever.angle - lever.hi) < 0.01 and brk.is_processing(),
			"E on the lever again (hint '%s'): power restored, sign lights lit, the 4 fittings lit, lever %.1f deg, dial spins" % [h, lever.angle])
		# close the lid: the lever is covered again
		h = await _press_at(lt, from, lid)
		await _wait(0.2 + 110.0 / fp.f("hinge_speed"))
		_check(absf(lid.angle) < 0.01 and lever.covered(), "E on the lid again: closed (%.2f deg), the lever covered" % lid.angle)
		# step 9 hook: break_power
		brk.break_power()
		await _wait(0.1)
		brk.toggle_power()
		_check(not b.powered and brk.broken and not fits[0].lit() and lever.hint() == "broken",
			"break_power (step 9 hook): power off for good, the lever does nothing")
		brk.broken = false
		brk.set_power(true)

	# 6. the Zoo sample scene: fittings, switch and breaker wired to its building
	var path := "res://zoo/multi_shopfront.tscn"
	var sb := (load(path) as PackedScene).instantiate() as PsxBuilding
	sb.position = O + Vector3(0, 0, 30)
	root.add_child(sb)
	await _wait(0.1)
	var zf: Array = sb.find_children("*", "PsxFixture", true, false)
	var zfit := zf.filter(func(f): return f.asset == "fluorescent_fitting")
	var zsw := zf.filter(func(f): return f.root_node == "WallSwitch")
	var zbr := zf.filter(func(f): return f.asset == "breaker_box" and f.root_node == "")
	_check(zfit.size() == 4 and zsw.size() == 1 and zbr.size() == 1, "sample scene: 4 fittings, 1 wall switch, 1 breaker box")
	if real_fit and real_brk and zsw.size() == 1:
		_check(zfit.all(func(f): return f.power_source() == sb and f.lit()) and (zsw[0] as PsxFixture).group_members().size() == 4
			and (zbr[0] as PsxFixture).power_source() == sb,
			"sample scene: the fittings, the switch (4 members) and the breaker use the shop's power")
	else:
		print("SKIP sample scene wiring: fluorescent_fitting / breaker_box not in the manifest yet")
	_finish()


## The expected tube glow of a fitting (its first tube material): the GLB emission energy (material info
## glb_emission) x live / pack pristine of the glowing types (PsxMaterialLibrary rule); `pristine`: with the library's
## pristine setting instead of the live (blended) value. Computed from the library values, independent of PsxFixture.
func _lib_glow(f: PsxFixture, pristine: bool = false) -> float:
	var info := PsxMaterialLibrary.info_of(f.tubes[0]["materials"][0])
	var sum := 0.0
	var n := 0
	for t in info.get("types", []):
		var pr := PsxMaterialLibrary.baked(String(t), "emission")
		if pr > 0.0:
			var live := float(PsxMaterialLibrary.lib().get("%s/emission" % t)) if pristine else PsxMaterialLibrary.lib().value(String(t), "emission")
			sum += float(info.get("glb_emission", 1.0)) * live / pr
			n += 1
	return sum / n if n > 0 else float(info.get("glb_emission", 1.0))


func _finish() -> void:
	print("LIGHT POWER TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
