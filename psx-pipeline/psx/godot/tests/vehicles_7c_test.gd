extends SceneTree
## Batch 7c vehicles test (psx-pipeline): grab-and-push with the hand trolley and the bicycle (the manifest GLBs).
## Headless: godot --headless --path <project> -s res://tests/vehicles_7c_test.gd
## Checks, against the agreed numbers (inventory C11, C17; preset res://psx/presets/vehicle.tres):
## - trolley: the player grabs it (E) and pushes it 3 m straight (it stays on the line), then turns 90 deg: it follows,
##   the FIXED castors steer (no side slip), the SWIVEL castors turn to trail, the wheels spin; released at speed it
##   rolls on and slows by rolling resistance; it stands on its wheels (deck top 0.15 m, body clear of the floor);
## - a full crate rides on the deck by friction when pushed straight, and falls off on a sharp turn at speed; the load
##   is measured (capacity 150 kg): 140 kg is pushed (the deck sinks under 5 mm rolling, 25 mm starting), above 150 it does not move;
## - folding: empty and not grabbed E on the handle folds it to 90 deg; loaded or grabbed it does not; folded, E tips it
##   up onto its end (it stands), E lays it down again;
## - bicycle: parked on the kickstand with the 5 deg lean, on the floor; grabbed it stays upright (assisted balance),
##   the wheels roll, the fork steers with the turn and stops at +-45; released without the stand it falls over; the
##   kickstand holds it; the basket carries a prop along; the bell rings while holding; the frame tint is linear-correct;
## - idle costs nothing (no vehicle process at rest; the trolley sleeps).

const O := Vector3(-57.0, 0.0, 91.0)              # away from the world origin
var fails := 0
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
	_wall(O + Vector3(0, -0.1, 0), Vector3(80, 0.2, 80))
	player = PsxPlayer.new()
	root.add_child(player)
	player.teleport(O + Vector3(0, 0.05, 30))
	await _frames(2)
	if PsxKit.asset("hand_trolley").is_empty():
		_check(false, "manifest: hand_trolley missing")
	else:
		await _trolley_push()
		await _trolley_load()
		await _trolley_overload()
		await _trolley_fold()
	if PsxKit.asset("city_bicycle").is_empty():
		_check(false, "manifest: city_bicycle missing")
	else:
		await _bike_parked()
		await _bike_push()
		await _bike_basket()
		_bike_tint()
	print("VEHICLES 7C TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ helpers
func _vehicle(asset: String, at: Vector3, yaw_deg: float) -> PsxProp:
	var p := PsxKit.prop(PsxKit.asset(asset))
	p.name = "%s_%d" % [asset, randi() % 10000]
	root.add_child(p)
	p.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at)
	return p


## Put the player where his hands are on the grip, looking along the vehicle's +X.
func _stand_behind(v: PsxVehicle) -> void:
	var f := v._forward()
	var yaw := atan2(-f.x, -f.z)                   # the player looks along -z
	player.teleport(Vector3.ZERO, rad_to_deg(yaw))
	var off := v.grip_target(player) - player.global_position
	var at := v.grip_point() - Vector3(off.x, 0, off.z)
	at.y = v.prop.global_position.y + 0.02
	player.teleport(at, rad_to_deg(yaw))


func _yaw_of(p: Node3D) -> float:
	var f := p.global_basis.x
	return rad_to_deg(atan2(-f.z, f.x))


## Walk forward for n frames, turning the player by turn_deg spread over the frames.
func _walk(n: int, turn_deg: float = 0.0, turn_frames: int = -1) -> void:
	if turn_frames < 0:
		turn_frames = n
	Input.action_press("move_forward")
	for i in n:
		if i < turn_frames:
			player.rotation.y += deg_to_rad(turn_deg) / turn_frames
		await physics_frame
	Input.action_release("move_forward")


func _crate(at: Vector3, yaw_deg: float) -> PsxProp:
	var a := PsxKit.asset("bottle_crate")
	var c := PsxKit.prop(a)
	c.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at)    # before add_child (bottles)
	root.add_child(c)
	return c


# ------------------------------------------------------------------ trolley
func _trolley_push() -> void:
	var t := _vehicle("hand_trolley", O + Vector3(0, 0.02, 0), 90.0)      # +X (push dir) along -z
	var v := t.vehicle
	await _frames(60)
	var deck := v.deck_top
	_check(absf(t.global_position.y - O.y) < 0.005 and absf(deck - 0.15) < 0.002 and v.tilt_deg() < 0.5,
		"trolley stands on its 4 wheels: origin y %.4f, deck top %.3f m, tilt %.2f deg" % [t.global_position.y - O.y, deck, v.tilt_deg()])
	_check(t.closed_parts().is_empty() and t.parts_with_role("caster").is_empty() and t.mass == 12.0 and not PsxPlayer.carryable(t),
		"trolley: no loose parts (wheels and castors belong to the vehicle), mass %.1f kg, not carried" % t.mass)
	_stand_behind(v)
	await _frames(2)
	var ok := player.grab_vehicle(v)
	_check(ok and v.grabber == player, "E grabs the trolley's grip (SOCKET_grip)")
	var p0 := t.global_position
	var yaw0 := _yaw_of(t)
	var roll0 := v.rolled_of(0)
	var frames := 0
	var max_side := 0.0
	var dir := -Vector3.BACK                      # -z
	Input.action_press("move_forward")
	while (t.global_position - p0).dot(dir) < 3.0 and frames < 600:
		await physics_frame
		frames += 1
		max_side = maxf(max_side, absf((t.global_position - p0).x))
	Input.action_release("move_forward")
	var dist := (t.global_position - p0).dot(dir)
	_check(dist >= 3.0 and max_side < 0.1 and absf(wrapf(_yaw_of(t) - yaw0, -180, 180)) < 3.0,
		"pushed 3 m straight in %.2f s: side drift %.3f m, heading change %.2f deg" % [frames / 60.0, max_side, wrapf(_yaw_of(t) - yaw0, -180, 180)])
	var rolled := v.rolled_of(0) - roll0
	_check(absf(rolled - dist) < 0.15, "the castor wheels spin: rolled %.2f m (%.0f rad) for %.2f m pushed" % [rolled, rolled / 0.05, dist])
	# turn 90 deg left while walking
	var fixed: Array[Node3D] = []
	var swivel: Array[Node3D] = []
	for c in v.castors:
		(fixed if String(PsxProp.extra(c, "psx_castor", "")) == "fixed" else swivel).append(c)
	var max_slip := 0.0
	var max_swivel := 0.0
	var slip_at := -1
	var max_swing := 0.0
	var turn_skid := 0.0
	var player_side := 0.0
	Input.action_press("move_forward")
	for i in 150:
		if i < 60:
			player.rotation.y += deg_to_rad(90.0) / 60.0
		await physics_frame
		player_side = maxf(player_side, Vector2(player.velocity.x - player._push_v.x, player.velocity.z - player._push_v.z).length())
		var ds := PhysicsServer3D.body_get_direct_state(t.get_rid())
		for c in fixed:
			var wheel := c.get_child(0) as Node3D
			var ground := wheel.global_position + Vector3.DOWN * 0.05       # where the wheel touches
			var pv := ds.get_velocity_at_local_position(ground - t.global_position)
			var axle := (wheel.global_basis.z).normalized()
			if i < 90:
				turn_skid = maxf(turn_skid, absf(pv.dot(axle)))
			elif absf(pv.dot(axle)) > max_slip:
				max_slip = absf(pv.dot(axle))
				slip_at = i
		for c in swivel:
			max_swivel = maxf(max_swivel, absf(PsxVehicle.swivel_of(c)))
			var sg := c.global_position + Vector3.DOWN * 0.13
			var sv := ds.get_velocity_at_local_position(sg - t.global_position)
			max_swing = maxf(max_swing, absf(sv.dot(t.global_basis.z.normalized())))
	Input.action_release("move_forward")
	var dyaw := wrapf(_yaw_of(t) - yaw0, -180, 180)
	_check(absf(dyaw - 90.0) < 10.0, "turned with the player: trolley heading %.1f deg (player 90)" % dyaw)
	# Q14 (physics QA 2026-12-16): the trolley never moves the player, so in this sharp turn (90 deg in 1 s at push
	# speed) the hands hold the handle within hand_slack and the fixed castors skid for a moment (before: the player
	# was pulled 1.5 m sideways with the handle). Once walking straight again they roll without slip.
	_check(player_side < 0.01, "Q14: the player walks only by his own input, nothing else moves him (off by at most %.4f m/s)" % player_side)
	_check(max_slip < 0.25 and turn_skid < 1.5,
		"the fixed castors steer: after the turn their side slip at most %.3f m/s (frame %d); skid in the sharp turn %.2f m/s (< 1.5), the swivel end swings sideways at up to %.2f m/s" % [max_slip, slip_at, turn_skid, max_swing])
	# Q14: the hands hold the handle end (no player pull), so it swings less and the swivels trail less (11 deg; 20+
	# before)
	_check(max_swivel > deg_to_rad(8.0), "the swivel castors trail: swivel up to %.0f deg" % rad_to_deg(max_swivel))
	# let go at speed: it rolls on and slows by rolling resistance
	Input.action_press("move_forward")
	await _frames(40)
	var vrel := t.linear_velocity.length()
	player.let_go()
	Input.action_release("move_forward")
	_check(v.grabber == null and player.grabbed == null, "E again lets go")
	var pr := t.global_position
	await _frames(30)
	var v2 := t.linear_velocity.length()
	var decel := (vrel - v2) / 0.5
	var crr := v.settings().f("rolling_resistance") * 9.8
	_check(vrel > 1.5 and t.global_position.distance_to(pr) > 0.5 and decel > crr * 0.5 and decel < crr * 2.5,
		"released at %.2f m/s it rolls on (%.2f m in 0.5 s), slowing %.2f m/s^2 (rolling resistance %.2f)" % [vrel, t.global_position.distance_to(pr), decel, crr])
	var waited := 0
	while not t.sleeping and waited < 1200:
		await physics_frame
		waited += 1
	_check(t.sleeping and not v.is_physics_processing(), "idle: the trolley rolled to a stop and sleeps after %.1f s, no vehicle process" % (waited / 60.0))
	t.queue_free()
	await _frames(2)


func _trolley_load() -> void:
	var t := _vehicle("hand_trolley", O + Vector3(4, 0.02, 0), 90.0)
	var v := t.vehicle
	await _frames(30)
	var crate := _crate(t.global_transform * Vector3(0.1, v.deck_top + 0.01, 0), 90.0)
	await _frames(90)
	var load := v.load_kg()
	_check(absf(load - crate.mass) < 0.01 and crate.mass > PsxPlayer.CARRY_MAX, "load on the deck %.1f kg = the full crate (%.1f kg)" % [load, crate.mass])
	_stand_behind(v)
	await _frames(2)
	player.grab_vehicle(v)
	var rel0 := t.global_transform.affine_inverse() * crate.global_position
	await _walk(150)
	var rel1 := t.global_transform.affine_inverse() * crate.global_position
	_check(rel0.distance_to(rel1) < 0.05 and t.global_position.distance_to(O + Vector3(4, 0, 0)) > 2.5,
		"the crate rides on the deck by friction pushed straight: moved %.3f m on the deck" % rel0.distance_to(rel1))
	# sharp turn at speed: 90 deg in 0.25 s while walking
	Input.action_press("move_forward")
	await _frames(20)
	var speed := t.linear_velocity.length()
	for i in 15:
		player.rotation.y += deg_to_rad(90.0) / 15.0
		await physics_frame
	await _frames(60)
	Input.action_release("move_forward")
	await _frames(60)
	var rel2 := t.global_transform.affine_inverse() * crate.global_position
	var off := absf(rel2.x) > v.deck_half.x or absf(rel2.z) > v.deck_half.y or rel2.y < v.deck_top - 0.05
	_check(off, "a sharp turn at %.2f m/s throws the crate off the deck (crate at %s on the trolley)" % [speed, rel2])
	player.let_go()
	t.queue_free()
	crate.queue_free()
	await _frames(2)


func _trolley_overload() -> void:
	var t := _vehicle("hand_trolley", O + Vector3(8, 0.02, 0), 90.0)
	var v := t.vehicle
	await _frames(30)
	var heavy := RigidBody3D.new()
	heavy.mass = 140.0                            # under the capacity first
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.4, 0.5)
	cs.shape = bs
	heavy.add_child(cs)
	heavy.position = t.global_transform * Vector3(0.2, v.deck_top + 0.205, 0)       # forward: clear of the player
	root.add_child(heavy)
	await _frames(60)
	_stand_behind(v)
	await _frames(2)
	player.grab_vehicle(v)
	var p0 := t.global_position
	var sink := 0.0
	var steady := 0.0
	Input.action_press("move_forward")
	for i in 90:
		await physics_frame
		sink = minf(sink, t.global_position.y - O.y)
		if i == 30:
			steady = t.global_position.y - O.y
	Input.action_release("move_forward")
	_check(not v.overloaded() and t.global_position.distance_to(p0) > 0.5 and sink > -0.025 and steady > -0.005,
		"a %.0f kg load (under %.0f kg) is pushed: moved %.2f m, the deck sinks %.1f mm rolling (at most %.1f mm starting)" % [v.load_kg(), v.capacity_kg, t.global_position.distance_to(p0), -steady * 1000.0, -sink * 1000.0])
	player.let_go()
	for i in 600:                                   # it rolls on: wait until it stopped
		if t.linear_velocity.length() < 0.01 and i > 30:
			break
		await physics_frame
	heavy.mass = 160.0
	heavy.sleeping = false
	await _frames(30)
	_stand_behind(v)
	await _frames(2)
	player.grab_vehicle(v)
	p0 = t.global_position
	await _walk(60)
	_check(v.overloaded() and t.global_position.distance_to(p0) < 0.1 and v.hint_at(v.grip_point(), true).contains("overloaded"),
		"over capacity (%.0f / %.0f kg) the hands cannot move it (moved %.3f m)" % [v.load_kg(), v.capacity_kg, t.global_position.distance_to(p0)])
	player.let_go()
	t.queue_free()
	heavy.queue_free()
	await _frames(2)


func _trolley_fold() -> void:
	var t := _vehicle("hand_trolley", O + Vector3(12, 0.02, 0), 90.0)
	var v := t.vehicle
	await _frames(30)
	var low := v.handle.global_transform * Vector3(0, 0.2, 0)
	var top := v.handle.global_transform * Vector3(0, 0.8, 0)
	_check(v.action_at(low, false) == "fold" and v.action_at(top, false) == "grab", "E on the handle: lower part folds, the grip grabs")
	# loaded: no fold
	var box := _crate(t.global_transform * Vector3(0.1, v.deck_top + 0.01, 0), 90.0)
	await _frames(60)
	_check(v.use_at(player, low) == "" and v.fold_deg == 0.0, "loaded (%.1f kg): the handle does not fold" % v.load_kg())
	box.queue_free()
	await _frames(5)
	# grabbed: no fold
	_stand_behind(v)
	player.grab_vehicle(v)
	_check(not v.fold(true), "grabbed: the handle does not fold")
	player.let_go()
	await _frames(2)
	var tm := Time.get_ticks_msec()
	_check(v.use_at(player, low) == "fold", "empty and not grabbed: E folds the handle")
	await _frames(45)
	var top_y := v.grips[0].global_position.y - t.global_position.y
	_check(is_equal_approx(v.fold_deg, 90.0) and top_y < 0.25 and v.is_folded(),
		"handle folded flat: %.0f deg, grip %.3f m above the floor (on the deck)" % [v.fold_deg, top_y])
	_check(not v.can_grab(), "folded: no grab")
	# tip up onto its end, stand, lay down
	var mid := t.global_transform * Vector3(0.2, v.deck_top, 0)
	_check(v.use_at(player, mid) == "stand", "folded: E on the deck tips it up")
	await _frames(int(v.settings().f("stand_time") * 60.0) + 120)
	var up := t.global_basis.x.normalized().dot(Vector3.DOWN)
	_check(v.is_stood() and up > 0.98 and t.global_position.y > O.y - 0.01 and not v.tipping,
		"stands on its +X end: +X . down %.3f, still standing after 2 s" % up)
	_check(v.use_at(player, t.global_position + Vector3.UP * 0.5) == "lay", "stood: E lays it down")
	await _frames(int(v.settings().f("stand_time") * 60.0) + 60)
	_check(not v.is_stood() and v.tilt_deg() < 2.0 and absf(t.global_position.y - O.y) < 0.02,
		"lying on its wheels again: tilt %.2f deg, y %.3f" % [v.tilt_deg(), t.global_position.y - O.y])
	_check(v.use_at(player, v.handle.global_transform * Vector3(0, 0.1, 0), true) == "unfold", "Q on the folded trolley raises the handle")
	await _frames(45)
	_check(v.fold_deg == 0.0 and v.can_grab(), "handle up again (%.0f deg), grabbable" % v.fold_deg)
	# the level pose: placed standing at once
	var s := _vehicle("hand_trolley", O + Vector3(14, 0.02, 0), 0.0)
	await _frames(5)
	s.vehicle.set_stood(true, true)
	await _frames(120)
	_check(s.vehicle.is_stood() and s.vehicle.is_folded(), "set_stood(true, true): a trolley placed standing on its end")
	t.queue_free()
	s.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ bicycle
func _bike_parked() -> void:
	var b := _vehicle("city_bicycle", O + Vector3(0, 0.02, 10), 90.0)
	var v := b.vehicle
	await _frames(240)
	var lean := rad_to_deg(v.roll()) * -v._stand_side()
	var want := float(PsxProp.extra(v.root_node, "psx_parked_lean_deg", 5.0))
	_check(v.is_parked() and absf(lean - want) < 0.6 and lean > 4.5 and absf(rad_to_deg(v.roll())) < 6.5,
		"parked on the kickstand: lean %.2f deg toward the stand (modeled 5.1, psx_parked_lean_deg %.1f)" % [lean, want])
	_check(b.global_position.y > O.y - 0.01 and b.linear_velocity.length() < 0.02,
		"the parked bike stands on the floor (y %.4f, %.3f m/s)" % [b.global_position.y - O.y, b.linear_velocity.length()])
	_check(b.closed_parts().is_empty() and b.mass == 18.0 and b.container != null and String(PsxProp.extras_value(b.visual, "psx_vehicle", "")) == "bicycle",
		"bike: no loose parts, mass %.0f kg, basket container, psx_vehicle tag" % b.mass)
	await _frames(120)
	_check(not v.is_physics_processing(), "idle: no vehicle process on the parked bike (sleeping %s)" % b.sleeping)
	b.queue_free()
	await _frames(2)


func _bike_push() -> void:
	var b := _vehicle("city_bicycle", O + Vector3(4, 0.02, 10), 90.0)
	var v := b.vehicle
	await _frames(120)
	_stand_behind(v)
	await _frames(2)
	player.grab_vehicle(v)
	await _frames(30)
	_check(not v.is_parked() and v.stand_deg > 75.0, "grabbing the bars kicks the stand up (%.0f deg)" % v.stand_deg)
	var p0 := b.global_position
	var s0 := v.rolled_of(1)
	var max_roll := 0.0
	Input.action_press("move_forward")
	for i in 90:
		await physics_frame
		max_roll = maxf(max_roll, absf(rad_to_deg(v.roll())))
	Input.action_release("move_forward")
	var dist := b.global_position.distance_to(p0)
	_check(dist > 2.0 and max_roll < 3.0, "held: pushed %.2f m upright (assisted balance, roll at most %.2f deg)" % [dist, max_roll])
	var spun := v.rolled_of(1) - s0
	_check(absf(spun - dist) < 0.15 and absf(v.rolled_of(0) - v.rolled_of(1)) < 0.2, "the wheels roll: rear %.2f m (%.1f turns), front %.2f m, for %.2f m" % [spun, spun / (TAU * 0.33), v.rolled_of(0), dist])
	# steer with the player's turning
	var max_steer := 0.0
	Input.action_press("move_forward")
	for i in 60:
		if i < 20:
			player.rotation.y += deg_to_rad(60.0) / 20.0
		await physics_frame
		max_steer = maxf(max_steer, absf(v.steer_deg))
		max_roll = maxf(max_roll, absf(rad_to_deg(v.roll())))
	Input.action_release("move_forward")
	_check(max_steer > 15.0 and max_steer <= 45.0 and max_roll < 8.0, "the front steers with the turn: up to %.1f deg (roll %.1f)" % [max_steer, max_roll])
	var wf := v.fork.global_basis
	v.set_steer(90.0)
	var hi := v.steer_deg
	var turned := rad_to_deg(wf.y.normalized().angle_to(v.fork.global_basis.y.normalized()))
	v.set_steer(-90.0)
	var lo := v.steer_deg
	_check(is_equal_approx(hi, 45.0) and is_equal_approx(lo, -45.0) and turned < 1.0,
		"steering stops at +45 / -45 (%.0f / %.0f), about the fork's own (head tube) axis" % [hi, lo])
	v.set_steer(0.0)
	# the bell
	var rang := [0]
	v.bell_rung.connect(func() -> void: rang[0] += 1)
	_check(v.action_at(v.bell.global_position, true) == "bell" and v.use_at(player, v.bell.global_position) == "bell" and rang[0] == 1 and v.rings == 1,
		"E on the bell while holding rings it (bell_rung)")
	_check(v.action_at(v.bell.global_position, false) != "bell", "not holding: the bell is not rung (E grabs)")
	# released without the stand: falls over (the player steps away: a bike leans on whatever it touches)
	player.let_go()
	player.teleport(player.global_position + Vector3(0, 0, 3))
	await _frames(240)
	_check(v.tilt_deg() > 60.0 and b.global_position.y > O.y - 0.05, "released without the stand it falls over (tilt %.0f deg)" % v.tilt_deg())
	# grab the fallen bike: the balance lifts it, then stand down + let go: it parks
	_stand_behind(v)
	await _frames(2)
	var got := player.grab_vehicle(v)
	await _frames(150)
	_check(got and v.tilt_deg() < 10.0, "grabbing the fallen bike lifts it upright (tilt %.1f deg)" % v.tilt_deg())
	v.use_at(player, (v.kickstand.global_position + v.kickstand.global_transform * v._foot_local) / 2.0)
	await _frames(30)
	_check(v.is_parked(), "E on the kickstand while holding puts it down")
	player.let_go()
	player.teleport(player.global_position + Vector3(0, 0, 3))
	await _frames(240)
	var lean := rad_to_deg(v.roll()) * -v._stand_side()
	_check(lean > 3.5 and lean < 7.0 and v.tilt_deg() < 8.0, "the kickstand holds it after letting go (lean %.2f deg)" % lean)
	# E on the stand while not holding: up -> it falls
	v.use_at(player, (v.kickstand.global_position + v.kickstand.global_transform * v._foot_local) / 2.0)
	await _frames(240)
	_check(not v.is_parked() and v.tilt_deg() > 60.0, "E on the stand (not holding) raises it: the bike falls (tilt %.0f deg)" % v.tilt_deg())
	b.queue_free()
	await _frames(2)


func _bike_basket() -> void:
	var b := _vehicle("city_bicycle", O + Vector3(8, 0.02, 10), 90.0)
	var v := b.vehicle
	await _frames(120)
	var inner := b.container.inner
	var can := PsxKit.prop(PsxKit.asset("soda_can_330"))
	root.add_child(can)
	can.global_position = b.global_transform * (inner.get_center() + Vector3(0, 0.02, 0))
	await _frames(90)
	_stand_behind(v)
	await _frames(2)
	player.grab_vehicle(v)
	await _walk(120, 40.0, 40)
	var loc := b.global_transform.affine_inverse() * can.global_position
	var basket_box := b.container.inner.grow(0.03)
	_check(basket_box.has_point(loc) and b.container.contents().has(can),
		"the basket carries a can along (pushed and turned 40 deg; in the basket: %s)" % basket_box.has_point(loc))
	_check(absf(b.mass - (18.0 + can.mass)) < 0.01, "the bike's mass includes the basket contents (%.2f kg)" % b.mass)
	player.let_go()
	b.queue_free()
	can.queue_free()
	await _frames(2)


func _bike_tint() -> void:
	var b := PsxKit.prop(PsxKit.asset("city_bicycle"))
	root.add_child(b)
	b.position = O + Vector3(12, 0.02, 10)
	var want := Color(0.55, 0.63, 0.72).srgb_to_linear()
	var tinted := 0
	var bad: Array = []
	for mi in b.visual.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_active_material(i)
			var e = m.get_meta("extras", {})
			var is_t: bool = e is Dictionary and (e as Dictionary).get("psx_tint", false) is bool and bool((e as Dictionary).get("psx_tint", false))
			var lin := PsxProp.tint_linear(m)
			if is_t:
				tinted += 1
				var c := lin
				if absf(c.r - want.r) > 0.002 or absf(c.g - want.g) > 0.002 or absf(c.b - want.b) > 0.002:
					bad.append("%s: %s" % [mi.name, c])
			elif lin != Color.WHITE:
				bad.append("%s untinted surface tinted" % mi.name)
	_check(tinted >= 2 and bad.is_empty(), "frame tint sRGB (0.55, 0.63, 0.72) -> linear multiplier (%.3f, %.3f, %.3f) on %d tinted surfaces %s" % [want.r, want.g, want.b, tinted, bad])
	b.queue_free()
