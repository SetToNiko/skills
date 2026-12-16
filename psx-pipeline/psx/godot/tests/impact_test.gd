extends SceneTree
## Impact system test (psx-pipeline S1, batch 7a). Headless:
##   godot --headless --path <project> -s res://tests/impact_test.gd [-- --synthetic]
## The building pieces, the vending machine and the breaker box are the manifest GLBs; the thrown crate and the bottle
## are the manifest bottle_crate / bottle GLBs when they exist, else (or with --synthetic) the synthetic modules of
## tests/impact_test_kit.gd. Expected numbers come from the impact preset (res://psx/presets/impact.tres).
## Checks: the energy along the normal (head-on 1/2 m v^2, a 60 deg glancing hit a quarter of it); every class
## threshold, pristine and decrepit, against the agreed numbers; B (1000 J) breaks every class; a thrown crate at 36 J
## breaks a float_pane (shop window) but not a tempered door leaf; each pane breaks on its own; the shards land on the
## side the hit came from; restore_glass; the vending glass (B on a button, 36 J thrown: intact, 50 J: broken), the
## padlock (B pops it, a 36 J crate does not, restore_padlocks) and the breaker box (B: power off, sparks only when
## decrepit, restore_power) on the new path.

const Kit := preload("res://tests/impact_test_kit.gd")
const O := Vector3(53.0, 0.0, -61.0)              # away from the world origin, on the 0.25 m grid
const AGREED := {"float_pane": [20.0, 12.0], "tempered": [60.0, 36.0], "vending_acrylic": [40.0, 24.0], "padlock": [150.0, 150.0],
	"breaker_box": [80.0, 80.0], "bottle_glass": [8.0, 5.0], "terracotta": [15.0, 10.0], "ceramic": [6.0, 4.0]}
var fails := 0
var synthetic := false
var player: PsxPlayer
var state: PsxSceneState


class Target extends StaticBody3D:
	var got: Array = []
	func take_impact(h: Dictionary) -> bool:
		got.append(h)
		return bool(h.get("break", false))


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _crate_prop() -> PsxCrate:
	var c: PsxCrate
	if synthetic:
		c = PsxCrate.new()
		c.asset_scene = Kit.crate()
		c.bottle_scene = Kit.bottle()
	else:
		c = PsxKit.prop(PsxKit.asset("bottle_crate")) as PsxCrate
	c.form = "Crate_TallBeer"
	c.fill = 0
	return c


## Throw an empty crate head-on at `target` (global) from `dist` m along `normal` with `joules` of kinetic energy
## (no damping, no gravity). Returns the crate.
func _throw(target: Vector3, normal: Vector3, joules: float, dist := 0.6) -> PsxCrate:
	player.teleport(O + Vector3(15, 0, 15))          # out of the way
	var c := _crate_prop()
	root.add_child(c)
	c.global_position = target + normal * dist - Vector3(0, 0.165, 0)
	c.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	c.linear_damp = 0.0
	c.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	c.angular_damp = 0.0
	c.gravity_scale = 0.0
	await physics_frame
	c.linear_velocity = -normal * sqrt(2.0 * joules / c.mass)
	return c


## The player's B at `target` from `feet` (global).
func _b_at(target: Vector3, feet: Vector3) -> Object:
	player.teleport(feet)
	await physics_frame
	player.cam.look_at(target)
	player._update_aim()
	player.ray.force_raycast_update()
	var c := player.ray.get_collider()
	var ev := InputEventAction.new()
	ev.action = "break"
	ev.pressed = true
	player._unhandled_input(ev)
	await physics_frame
	return c


func _log_for(what: Object, from: int) -> Array:
	var out: Array = []
	for i in range(from, PsxImpact.log.size()):
		if PsxImpact.log[i]["collider"] == str(what):
			out.append(PsxImpact.log[i])
	return out


func _run() -> void:
	synthetic = OS.get_cmdline_user_args().has("--synthetic") or PsxKit.asset("bottle_crate").is_empty() \
		or PsxCrate.bottle_source("Bottle_Beer").is_empty()
	print("impact_test: crate and bottle %s" % ("synthetic" if synthetic else "real GLB"))
	var st := PsxImpact.settings()
	state = PsxSceneState.new()
	root.add_child(state)
	var floor_body := StaticBody3D.new()
	var fcs := CollisionShape3D.new(); var fb := BoxShape3D.new(); fb.size = Vector3(40, 0.2, 40); fcs.shape = fb
	fcs.position = Vector3(0, -0.1, 0); floor_body.add_child(fcs); floor_body.position = O
	root.add_child(floor_body)
	player = PsxPlayer.new()
	root.add_child(player)
	player.teleport(O + Vector3(15, 0, 15))
	await _frames(2)

	# ---------------------------------------------------------------- 1. energy along the normal
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new(); var wb := BoxShape3D.new(); wb.size = Vector3(6, 3, 0.2); wcs.shape = wb
	wall.add_child(wcs); wall.position = O + Vector3(-8, 1.6, -8)
	root.add_child(wall)
	var at := wall.global_position + Vector3(-1.0, 0, 0.1)
	PsxImpact.log.clear(); var l0 := 0
	var c1 := await _throw(at, Vector3(0, 0, 1), 0.0, 0.5)
	c1.linear_velocity = Vector3(0, 0, -5.0)
	await _frames(30)
	var head: Array = _log_for(wall, l0)
	var want_head := 0.5 * c1.mass * 25.0
	var e_head: float = head[0]["energy"] if not head.is_empty() else 0.0
	_check(head.size() >= 1 and absf(e_head - want_head) < want_head * 0.03,
		"head-on 5 m/s, %.2f kg: %.2f J measured (1/2 m v^2 = %.2f)" % [c1.mass, e_head, want_head])
	c1.queue_free()
	PsxImpact.log.clear(); l0 = 0
	var c2 := await _throw(at + Vector3(2.0, 0, 0), Vector3(0, 0, 1), 0.0, 0.5)
	var ang := deg_to_rad(60.0)
	c2.linear_velocity = Vector3(-5.0 * sin(ang), 0, -5.0 * cos(ang))
	await _frames(30)
	var gl: Array = _log_for(wall, l0)
	var e_gl: float = gl[0]["energy"] if not gl.is_empty() else 0.0
	_check(gl.size() >= 1 and absf(e_gl - want_head * 0.25) < want_head * 0.25 * 0.05,
		"glancing 60 deg from the normal: %.2f J (head-on x cos^2 = %.2f)" % [e_gl, want_head * 0.25])
	c2.queue_free()
	wall.queue_free()

	# ---------------------------------------------------------------- 2. class thresholds, pristine and decrepit
	var tg := Target.new()
	var tcs := CollisionShape3D.new(); var tb := BoxShape3D.new(); tb.size = Vector3(0.5, 0.5, 0.01); tcs.shape = tb
	tg.add_child(tcs); tg.position = O + Vector3(-12, 1, 0)
	root.add_child(tg)
	var bad: Array[String] = []
	for det in [0.0, 1.0]:
		state.deterioration = det
		PsxTuning.deterioration = det
		for cls in AGREED:
			var want: float = AGREED[cls][0 if det == 0.0 else 1]
			var be := st.break_energy(cls)
			if absf(be - want) > 0.001 or st.damage_energy(cls) != 0.0:
				bad.append("%s %.0f: break %.1f (want %.1f), damage %.1f" % [cls, det, be, want, st.damage_energy(cls)])
			tcs.set_meta("psx_impact_class", cls)
			var lo := {"collider": tg, "shape": tcs, "point": tg.global_position, "normal": Vector3.BACK, "energy": be * 0.97}
			var hi := {"collider": tg, "shape": tcs, "point": tg.global_position, "normal": Vector3.BACK, "energy": be * 1.03}
			PsxImpact.hit(lo); PsxImpact.hit(hi)
			if lo["break"] or not hi["break"] or lo["class"] != cls:
				bad.append("%s det %.0f: 97 %% breaks %s, 103 %% breaks %s" % [cls, det, lo["break"], hi["break"]])
			if st.f("synthetic_energy") < be:
				bad.append("B %.0f J below %s %.0f" % [st.f("synthetic_energy"), cls, be])
	state.deterioration = 0.0
	PsxTuning.deterioration = 0.0
	_check(bad.is_empty(), "%d classes, pristine and decrepit: thresholds as agreed, 97 %% holds, 103 %% breaks, B %.0f J above all %s"
		% [AGREED.size(), st.f("synthetic_energy"), bad])
	tg.queue_free()

	# ---------------------------------------------------------------- 3. the building: panes
	var have_kit := PsxBuilding.load_kit("").get("pieces", {}).get("Kit_ShopWindow_150") != null
	if not have_kit:
		_check(false, "building_openings is not in the manifest")
	else:
		var b := PsxBuilding.new()
		b.name = "ImpactBuilding"
		b.position = O
		root.add_child(b)
		await process_frame
		var win := b.add_piece("Kit_ShopWindow_150", Transform3D(Basis(), Vector3(0, 0, 0)))
		var tr := b.add_piece("Kit_Transom_150", Transform3D(Basis(), Vector3(0, 2, 0)))
		var door := b.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(2.5, 0, 0)))
		var leaf := b.add_mounted("Kit_DoorLeaf_075", door, "outer")
		await _frames(3)
		var wg: CollisionShape3D = b.glass_of(win)[0]
		var tg2: CollisionShape3D = b.glass_of(tr)[0]
		var lg: CollisionShape3D = b.glass_of(leaf)[0]
		var wkid := String(wg.get_meta("psx_kid", ""))
		_check(String(wg.get_meta("psx_impact_class")) == "float_pane" and String(lg.get_meta("psx_impact_class")) == "tempered" and wkid != ""
			and String(lg.get_meta("psx_kid", "")) != "",
			"panes: shop window float_pane (%s), door leaf tempered, both tagged with their child mesh" % wkid)
		# a thrown crate at 36 J: the shop window breaks
		var out := (wg.global_basis * Vector3.BACK).normalized()
		if out.dot(Vector3.BACK) < 0.0:
			out = -out
		PsxImpact.log.clear(); l0 = 0
		var th := await _throw(wg.global_position, out, 36.0)
		await _frames(20)
		var lw: Array = _log_for(b.body, l0)
		var ew: float = lw[0]["energy"] if not lw.is_empty() else 0.0
		_check(win.is_kid_broken(wkid) and wg.disabled and not win.kid(wkid).visible and absf(ew - 36.0) < 2.0,
			"a crate thrown at 36 J (measured %.1f J) breaks the shop window (float_pane %.0f J): pane hidden, box off" % [ew, st.break_energy("float_pane")])
		_check(not tr.is_kid_broken(String(tg2.get_meta("psx_kid"))) and not tg2.disabled, "each pane on its own: the transom above is intact")
		th.queue_free()
		await _frames(90)
		var pane_z := (b.global_transform.affine_inverse() * wg.global_position).z
		var front := 0
		var landed := 0
		for s in b.shards:
			if s is RigidBody3D:
				var lp := b.global_transform.affine_inverse() * (s as Node3D).global_position
				if lp.z > pane_z:
					front += 1
				if lp.y < 0.3:
					landed += 1
		var ns := b.shards.size()
		_check(ns >= 3 and front >= int(ceil(ns * st.f("shard_back_fraction") * 0.75)) and landed >= ns * 0.8
			and b.shards.all(func(s): return (s as RigidBody3D).collision_layer == PsxImpact.SHARD_LAYER and s.is_in_group("psx_glass_shards") and String(s.get_meta("psx_surface")) == "glass"),
			"%d shards (%.0f per m^2), %d on the side the hit came from (street), %d on the floor; layer 3, group psx_glass_shards, surface glass" % [ns, st.f("float_pane_shards"), front, landed])
		# the same crate at 36 J does not break a tempered door leaf
		var lout := (lg.global_basis * Vector3.BACK).normalized()
		if lout.dot(Vector3.BACK) < 0.0:
			lout = -lout
		PsxImpact.log.clear(); l0 = 0
		var th2 := await _throw(lg.global_position + Vector3(0, -0.3, 0), lout, 36.0)
		await _frames(20)
		var ll: Array = _log_for(b.piece_bodies[leaf], l0)
		var lkid := String(lg.get_meta("psx_kid"))
		_check(not leaf.is_kid_broken(lkid) and not lg.disabled and not ll.is_empty() and absf(float(ll[0]["energy"]) - 36.0) < 2.0,
			"the same 36 J crate (%.1f J) does not break the door leaf (tempered %.0f J)" % [float(ll[0]["energy"]) if not ll.is_empty() else 0.0, st.break_energy("tempered")])
		th2.queue_free()
		# B breaks the leaf (1000 J)
		var tgt := lg.global_position + Vector3(0, -0.3, 0)
		var hit_obj := await _b_at(tgt, tgt + lout * 0.8 + Vector3(0, -1.0, 0))
		_check(leaf.is_kid_broken(lkid) and hit_obj == b.piece_bodies[leaf] and b.shards.size() > ns,
			"B on the door leaf (aimed %s): the tempered pane breaks (%d shards in all)" % [hit_obj, b.shards.size()])
		# restore
		b.restore_glass()
		await _frames(3)
		_check(not win.is_kid_broken(wkid) and win.kid(wkid).visible and not wg.disabled and not leaf.is_kid_broken(lkid) and not lg.disabled
			and b.shards.is_empty() and get_nodes_in_group("psx_glass_shards").filter(func(s): return not s.is_queued_for_deletion()).size() == 0,
			"restore_glass: panes and boxes back, shards gone")
		# a hand throw at full charge (PsxPlayer.THROW_MAX) of an empty crate breaks the shop window; a click does not
		var hc := _crate_prop()
		root.add_child(hc)
		await _frames(2)
		var e_max := 0.5 * hc.mass * PsxPlayer.THROW_MAX * PsxPlayer.THROW_MAX
		var e_click := 0.5 * hc.mass * PsxPlayer.THROW * PsxPlayer.THROW
		var stand := wg.global_position + out * 1.3
		player.teleport(Vector3(stand.x, O.y, stand.z))
		await physics_frame
		player.cam.look_at(wg.global_position + Vector3(0, 0.1, 0))
		hc.global_position = player.hold_point.global_position
		player.hovered = hc
		player._pickup_or_drop()
		await _frames(20)
		player.cam.look_at(wg.global_position + Vector3(0, 0.1, 0))
		player.throw_held(PsxPlayer.THROW_MAX)
		await _frames(40)
		_check(e_max >= 36.0 and e_click < st.break_energy("float_pane") and win.is_kid_broken(wkid),
			"hand throw of an empty crate (%.2f kg): click %.1f m/s = %.1f J, full charge %.1f m/s = %.1f J breaks the shop window"
			% [hc.mass, PsxPlayer.THROW, e_click, PsxPlayer.THROW_MAX, e_max])
		hc.queue_free()
		b.restore_glass()
		await _frames(3)
		# B breaks the transom too (float_pane)
		var tt := tg2.global_position
		await _b_at(tt, tt + out * 0.6 + Vector3(0, -1.6 + 0.3, 0))
		_check(tr.is_kid_broken(String(tg2.get_meta("psx_kid"))), "B on the transom breaks it")
		b.restore_glass()

	# ---------------------------------------------------------------- 4. vending glass on the new path
	var va := {}
	for x in PsxKit.assets():
		if x.get("vending", false):
			va = x
	if va.is_empty():
		_check(false, "no vending machine in the manifest")
	else:
		var vm := PsxKit.prop(va, true, "") as PsxVending
		vm.position = O + Vector3(8, 0, 0)
		root.add_child(vm)
		await _frames(3)
		var g0: CollisionShape3D = vm._glass_shapes[0]
		_check(String(g0.get_meta("psx_impact_class")) == "vending_acrylic", "vending glass boxes: class vending_acrylic")
		var btn: CollisionShape3D = vm._button_of.keys()[0]
		var hit_v := await _b_at(btn.global_position, btn.global_position + vm.global_basis.z * 0.7 + Vector3(0, -1.6, 0))
		var free_cans := 0
		for r in vm.lanes.size():
			for cc in (vm.lanes[r] as Array).size():
				for can in vm.lane_cans(r, cc):
					if (can as PsxProp).interactive:
						free_cans += 1
		_check(hit_v == vm and not vm.glass_intact and free_cans > 0 and vm._shard_nodes.size() > 0,
			"B on a vending button: the glass breaks (%d shards), %d cans free" % [vm._shard_nodes.size(), free_cans])
		vm.restore_glass()
		await _frames(2)
		var gout := vm.global_basis.z
		var tv := await _throw(g0.global_position, gout, 36.0)
		await _frames(20)
		_check(vm.glass_intact, "a 36 J crate on the vending glass (%.0f J): intact" % st.break_energy("vending_acrylic"))
		tv.queue_free()
		await _frames(30)
		PsxImpact.log.clear(); l0 = 0
		var tv2 := await _throw(g0.global_position, gout, 50.0)
		await _frames(20)
		_check(not vm.glass_intact, "a 50 J crate breaks the vending glass")
		tv2.queue_free()
		vm.restore_glass()
		_check(vm.glass_intact and vm._shard_nodes.is_empty(), "vending restore_glass")
		vm.queue_free()

	# ---------------------------------------------------------------- 5. padlock on the new path
	if PsxBuilding.load_kit("").get("pieces", {}).get("Kit_HingeDoor_125") == null:
		_check(false, "building_storeroom is not in the manifest")
	else:
		var sb := PsxBuilding.new()
		sb.name = "ImpactStore"
		sb.position = O + Vector3(0, 0, 8)
		root.add_child(sb)
		await process_frame
		var hd := sb.add_piece("Kit_HingeDoor_125")
		var lleft := sb.add_mounted("Kit_PlankLeaf_0625", hd, "left")
		sb.add_mounted("Kit_PlankLeaf_0625", hd, "right")
		await _frames(3)
		var pad_mesh := lleft.kid("Kit_Padlock")
		var pg := pad_mesh.global_position
		var tp := await _throw(pg + Vector3(0, 0.1, 0), Vector3.BACK, 36.0, 0.5)
		await _frames(20)
		_check(hd.padlocked() and hd.loose_padlock == null, "a 36 J crate on the padlock (%.0f J): it stays" % st.break_energy("padlock"))
		tp.queue_free()
		await _frames(10)
		var hp := await _b_at(pg, pg + Vector3(0, -1.6, 0.8))
		_check(hp is PsxBuildingPadlock and not hd.padlocked() and hd.loose_padlock != null and not hd.locked and not pad_mesh.visible,
			"B on the padlock (%s): a synthetic 1000 J hit pops it off, door unlocked" % [hp])
		sb.restore_padlocks()
		await _frames(2)
		_check(hd.padlocked() and hd.loose_padlock == null, "restore_padlocks: padlock back")

	# ---------------------------------------------------------------- 6. breaker box on the new path
	var ba := PsxKit.asset("breaker_box")
	if ba.is_empty():
		_check(false, "no breaker_box in the manifest")
	else:
		var brk := PsxKit.fixture(ba)
		brk.position = O + Vector3(12, 1.0, 0)
		root.add_child(brk)
		await _frames(3)
		var centre := brk.global_transform * Vector3(0.25, 0.25, 0.15)
		var sp0 := get_nodes_in_group("psx_sparks").size()
		await _b_at(centre, centre + Vector3(0, -1.5, 0.8))
		await _frames(2)
		_check(brk.broken and not brk.powered() and get_nodes_in_group("psx_sparks").size() == sp0,
			"B on the breaker box: power off for good, no sparks while pristine (spark_amount %.0f)" % st.f("spark_amount"))
		brk.restore_power()
		_check(not brk.broken and brk.powered(), "restore_power")
		state.deterioration = 1.0
		PsxTuning.deterioration = 1.0
		await _b_at(centre, centre + Vector3(0, -1.5, 0.8))
		_check(brk.broken and get_nodes_in_group("psx_sparks").size() > sp0, "decrepit: B breaks it with a spark burst")
		state.deterioration = 0.0
		PsxTuning.deterioration = 0.0

	# ---------------------------------------------------------------- 7. B on a loose bottle
	var bt: PsxProp
	if synthetic:
		bt = PsxProp.new()
		bt.asset_scene = Kit.bottle()
		bt.form = "Bottle_Beer"
	else:
		var src := PsxCrate.bottle_source("Bottle_Beer")
		bt = PsxKit.prop(src["asset"])
		bt.form = String(src["form"])
	bt.position = O + Vector3(-4, 0.0, 4)
	root.add_child(bt)
	await _frames(30)
	var top := bt.global_position + Vector3(0, 0.15, 0)
	top = bt.global_position + Vector3(0, bt._local_box().end.y - 0.01, 0)
	var hb := await _b_at(top, Vector3(top.x, O.y, top.z + 0.45))
	await _frames(2)
	_check(not is_instance_valid(bt) or bt.broken, "B on a loose bottle (bottle_glass): it shatters (aimed %s)" % [hb])

	print("IMPACT TEST: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()
