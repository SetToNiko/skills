extends SceneTree
## Player QA test (physics QA pass job 1, 2026-12-16; plan qa/physics_qa_plan.md Q11, Q12, Q14; preset
## res://psx/presets/player.tres). Headless: godot --headless --path <project> -s res://tests/player_qa_test.gd
## Checks against the agreed values:
## - reach 2.2 m from the eye: a can on the floor 1.5 m in front of the feet is aimed and taken; one 2.0 m away is not;
## - floor aim assist (radius 0.25 m): aiming at the floor 0.20 m beside a can offers it (highlighted, E takes it);
##   0.32 m beside it nothing; a frozen prop or a vehicle near the aim point is never offered;
## - sprint: Shift walks at 3.0 x 1.8 = 5.4 m/s; no sprint carrying the 12 kg register or a full bucket (> 8 kg) or
##   pushing the trolley; the full bucket (10.5 kg) slows the walk to 3.0 x 0.675 = 2.03 m/s (curve: 1.0 up to 4 kg,
##   linear to 0.6 at 12 kg);
## - crouch: Ctrl -> eye 0.95 m within 0.15 s (eased), capsule 1.1 m, speed 1.5 m/s, the reach ray starts at the lowered
##   eye; under an overhang 1.25 m high Ctrl does not stand him up; walked out, he stands (eye 1.6, capsule 1.75);
## - Q14: every holdable prop of the manifest is picked up and held 1.5 s, every vehicle grabbed from three places
##   (the bike from the side that shoved the player up to 1.44 m before the fix), heavy props walked into and then left:
##   the standing player never moves (< 1 mm); a prop dropped inside the player keeps its exception while it overlaps
##   him (he is not shoved out), one dropped in front keeps it 0.5 s.
## Runs away from the world origin.

const O := Vector3(-63.0, 0.0, 47.0)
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


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	w.add_child(cs)
	root.add_child(w)
	w.global_position = at
	return w


func _key(action: String, pressed: bool = true) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	player._unhandled_input(ev)


func _aim(at: Vector3) -> void:
	player.cam.look_at(at)
	player._update_aim()


func _horiz(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _run() -> void:
	PsxTuning.deterioration = 0.0
	_box(O + Vector3(0, -0.1, 0), Vector3(200, 0.2, 200))
	player = PsxPlayer.new()
	root.add_child(player)
	player.teleport(O + Vector3(0, 0.02, 0))
	await _frames(5)
	var st := player.settings()
	_check(is_equal_approx(st.f("reach"), 2.2) and is_equal_approx(st.f("assist_radius"), 0.25) and is_equal_approx(st.f("sprint_factor"), 1.8)
		and is_equal_approx(st.f("crouch_eye"), 0.95) and is_equal_approx(st.f("crouch_height"), 1.1) and is_equal_approx(st.f("release_delay_s"), 0.5),
		"player preset player.tres: reach 2.2, assist 0.25, sprint x1.8, crouch eye 0.95 / capsule 1.1, release 0.5 s")
	await _reach()
	await _assist()
	await _speeds()
	await _crouch()
	await _q14_hold()
	await _q14_vehicles()
	await _q14_heavy()
	await _q14_release()
	print("PLAYER QA TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _can(at: Vector3) -> PsxProp:
	var c := PsxKit.prop(PsxKit.asset("soda_can_330"))
	root.add_child(c)
	c.global_position = at
	return c


# ------------------------------------------------------------------ reach
func _reach() -> void:
	var p0 := O + Vector3(10, 0.02, 0)
	player.teleport(p0)
	var near := _can(p0 + Vector3(0, 0.0, -1.5))
	var far := _can(p0 + Vector3(1.5, 0.0, -2.0))
	await _frames(40)
	_aim(PsxPlayer.body_aabb(near).get_center())
	var d := player.ray.global_position.distance_to(PsxPlayer.body_aabb(near).get_center())
	_check(player.hovered == near and not player.assisted, "reach: a can on the floor 1.5 m in front (%.2f m from the eye) is aimed" % d)
	_key("pickup")
	await _frames(20)
	_check(player.held == near, "E takes it from the floor")
	player._drop()
	await _frames(40)
	player.teleport(p0 + Vector3(1.5, 0, 0))
	await _frames(2)
	_aim(PsxPlayer.body_aabb(far).get_center())
	var d2 := player.ray.global_position.distance_to(PsxPlayer.body_aabb(far).get_center())
	_check(player.hovered == null, "out of reach: a can 2.0 m in front (%.2f m from the eye) is not offered" % d2)
	near.queue_free()
	far.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ aim assist
func _assist() -> void:
	var p0 := O + Vector3(-10, 0.02, 0)
	player.teleport(p0)
	var can := _can(p0 + Vector3(0, 0.0, -1.2))
	await _frames(40)
	var box := PsxPlayer.body_aabb(can)
	var r := box.size.x / 2.0
	var c := box.get_center()
	var floor_y := O.y
	var at20 := Vector3(c.x + r + 0.20, floor_y, c.z)
	var at32 := Vector3(c.x + r + 0.32, floor_y, c.z)
	_aim(at20)
	_check(player.hovered == can and player.assisted, "assist: aiming at the floor 0.20 m beside the can offers it (highlighted)")
	var lit := false
	for mi in can.find_children("*", "MeshInstance3D", true, false):
		lit = lit or (mi as MeshInstance3D).material_overlay != null
	_check(lit, "assist: the offered can has the yellow border")
	_aim(at32)
	_check(player.hovered == null, "assist: 0.32 m beside it (beyond 0.25 m) nothing is offered")
	# frozen props and vehicles are never offered
	can.freeze = true
	_aim(at20)
	_check(player.hovered == null, "assist: a frozen prop is not offered")
	can.freeze = false
	await _frames(10)
	_aim(at20)
	_key("pickup")
	await _frames(20)
	_check(player.held == can, "assist: E takes the offered can")
	player._drop()
	await _frames(40)
	can.queue_free()
	var bike := PsxKit.prop(PsxKit.asset("city_bicycle"))
	root.add_child(bike)
	bike.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), p0 + Vector3(1.5, 0.0, -1.4))
	await _frames(90)
	var bb := PsxPlayer.body_aabb(bike)
	player.teleport(p0)
	await _frames(2)
	_aim(Vector3(bb.end.x + 0.1, floor_y, bb.get_center().z))
	_check(player.hovered == null or player.hovered != bike or not player.assisted, "assist: a vehicle near the aim point is not offered")
	bike.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ speeds
func _walk_speed(frames: int = 45) -> float:
	Input.action_press("move_forward")
	await _frames(frames)
	var p := player.global_position
	await _frames(30)
	Input.action_release("move_forward")
	var v := _horiz(player.global_position - p) / 0.5
	await _frames(10)
	return v


func _hold(p: RigidBody3D) -> bool:
	player.cam.rotation.x = 0.0           # look level: E is a pick-up, not a part's press (the register drawer)
	player.assisted = false
	player.hovered = p
	player._pickup_or_drop()
	return player.held == p


func _speeds() -> void:
	var p0 := O + Vector3(0, 0.02, 15)
	player.teleport(p0)
	await _frames(5)
	var walk := await _walk_speed()
	player.teleport(p0)
	Input.action_press("sprint")
	var run := await _walk_speed()
	Input.action_release("sprint")
	_check(absf(walk - 3.0) < 0.05 and absf(run - 5.4) < 0.08, "walk %.2f m/s, Shift sprint %.2f m/s (x1.8 = 5.4)" % [walk, run])
	# carrying the 12 kg register: no sprint, slowed
	var reg := PsxKit.prop(PsxKit.asset("cash_register"))
	root.add_child(reg)
	reg.global_position = p0 + Vector3(0, 0.0, -0.8)
	player.teleport(p0)
	await _frames(20)
	var ok := _hold(reg)
	await _frames(30)
	Input.action_press("sprint")
	var v_reg := await _walk_speed()
	Input.action_release("sprint")
	var want_reg := 3.0 * player.carry_factor()
	_check(ok and not player.can_sprint() and absf(v_reg - want_reg) < 0.06 and absf(player.carry_factor() - 0.6) < 0.01,
		"carrying the register (%.1f kg): no sprint, walks %.2f m/s (x%.2f)" % [reg.mass, v_reg, player.carry_factor()])
	player._drop()
	await _frames(30)
	reg.queue_free()
	# a full bucket: 10.5 kg, slowed to 2.03 m/s, no sprint
	var bucket := PsxKit.prop(PsxKit.asset("plastic_bucket"))
	root.add_child(bucket)
	bucket.global_position = p0 + Vector3(6, 0.0, -0.8)
	await _frames(10)
	if bucket.container != null:
		bucket.container.add_water(bucket.container.capacity_l)
	player.teleport(p0 + Vector3(6, 0, 0))
	await _frames(20)
	ok = _hold(bucket)
	await _frames(40)
	Input.action_press("sprint")
	var v_b := await _walk_speed()
	Input.action_release("sprint")
	_check(ok and absf(bucket.mass - 10.5) < 0.2 and not player.can_sprint() and absf(v_b - 3.0 * player.carry_factor()) < 0.06
		and absf(player.carry_factor() - 0.675) < 0.01,
		"carrying the full bucket (%.2f kg): no sprint, walks %.2f m/s (x%.3f)" % [bucket.mass, v_b, player.carry_factor()])
	player._drop()
	await _frames(30)
	bucket.queue_free()
	# pushing the trolley: no sprint (push speed)
	var tr := PsxKit.prop(PsxKit.asset("hand_trolley"))
	root.add_child(tr)
	tr.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), p0 + Vector3(9, 0.0, -1.0))
	await _frames(60)
	player.teleport(Vector3.ZERO)
	var off := tr.vehicle.grip_target(player) - player.global_position
	var at := tr.vehicle.grip_point() - Vector3(off.x, 0, off.z)
	player.teleport(Vector3(at.x, O.y + 0.02, at.z))
	await _frames(2)
	ok = player.grab_vehicle(tr.vehicle)
	Input.action_press("sprint")
	var v_t := await _walk_speed(90)
	Input.action_release("sprint")
	_check(ok and not player.can_sprint() and v_t <= tr.vehicle.settings().f("push_speed") + 0.05,
		"pushing the trolley: no sprint (%.2f m/s, push speed %.1f)" % [v_t, tr.vehicle.settings().f("push_speed")])
	player.let_go()
	player.teleport(p0 + Vector3(-4, 0, 0))
	await _frames(30)
	tr.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ crouch
func _crouch() -> void:
	var p0 := O + Vector3(0, 0.02, -15)
	player.teleport(p0)
	await _frames(5)
	_key("crouch")
	var eyes: Array[float] = []
	for i in 12:
		await physics_frame
		eyes.append(player.cam.position.y)
	var t_low := -1
	for i in eyes.size():
		if absf(eyes[i] - 0.95) < 0.001 and t_low < 0:
			t_low = i + 1
	var eased := eyes[2] < 1.55 and eyes[2] > 1.0
	_check(player.crouched and absf(player._cap.height - 1.1) < 0.001 and t_low > 0 and t_low <= 10 and eased,
		"Ctrl crouches: capsule %.2f m, eye %.3f m after %d frames (0.15 s ease; frame 3 at %.2f m)" % [player._cap.height, eyes[-1], t_low, eyes[2]])
	var ray_y := player.ray.global_position.y - player.global_position.y
	_check(absf(ray_y - 0.95) < 0.01 and absf(player.ray.target_position.length() - 2.2) < 0.001,
		"crouched: the reach ray starts at the lowered eye (%.2f m) and reaches 2.2 m" % ray_y)
	var v := await _walk_speed()
	Input.action_press("sprint")
	var v2 := await _walk_speed()
	Input.action_release("sprint")
	_check(absf(v - 1.5) < 0.05 and absf(v2 - 1.5) < 0.05, "crouched walk %.2f m/s (x0.5), Shift does not sprint crouched (%.2f)" % [v, v2])
	# under an overhang 1.25 m high: no standing up
	var under := player.global_position
	_box(under + Vector3(0, 1.3, 0), Vector3(2.0, 0.1, 2.0))   # bottom at 1.25 m above the feet
	await _frames(2)
	_key("crouch")
	await _frames(30)
	_check(player.crouched and not player.can_stand() and absf(player._cap.height - 1.1) < 0.001,
		"under a 1.25 m overhang Ctrl does not stand him up (still crouched, capsule %.2f)" % player._cap.height)
	player.teleport(under + Vector3(2.5, 0, 0))
	await _frames(20)
	_check(not player.crouched and absf(player._cap.height - 1.75) < 0.001 and absf(player.cam.position.y - 1.6) < 0.001,
		"walked out from under it he stands up (capsule %.2f, eye %.2f)" % [player._cap.height, player.cam.position.y])


# ------------------------------------------------------------------ Q14
## Manifest assets that are props (not kits, fixtures, vending machines).
func _prop_assets() -> Array:
	var out: Array = []
	for a in PsxKit.assets():
		if str(a.get("kit", "")) in ["", "<null>"] and not PsxKit.is_fixture(a) and not a.get("vending", false):
			out.append(a)
	return out


func _still_while(frames: int) -> float:
	var p := player.global_position
	var mx := 0.0
	for i in frames:
		await physics_frame
		mx = maxf(mx, player.global_position.distance_to(p))
	return mx


func _q14_hold() -> void:
	var x := 0.0
	for a in _prop_assets():
		var nm := String(a["name"])
		var p := PsxKit.prop(a)
		if p.vehicle != null:
			p.free()
			continue
		var base := O + Vector3(-30 + x, 0.02, 30)
		x += 4.0
		player.teleport(base)
		root.add_child(p)
		p.global_position = base + Vector3(0, 0.05, -0.9)
		await _frames(45)
		if not is_instance_valid(p):
			continue
		if p.container != null and nm == "plastic_bucket":
			p.container.add_water(p.container.capacity_l)         # the full bucket swings on its bail
		var carry := PsxPlayer.carryable(p)
		if not carry:
			p.queue_free()
			await _frames(2)
			continue
		player.teleport(base)
		await _frames(2)
		var took := _hold(p) or (p.has_method("pick_target") and player.held != null)
		if not took:
			_check(false, "Q14 %s: picked up" % nm)
			p.queue_free()
			await _frames(2)
			continue
		var subject := player.held           # the hose coil hands over its nozzle (its 32 segments ride along)
		nm += "" if subject == p else "/" + String(subject.name)
		var moved := await _still_while(90)
		# turn on the spot while holding (a swinging bucket, a long umbrella)
		var p1 := player.global_position
		for i in 30:
			player.rotation.y += deg_to_rad(6.0)
			await physics_frame
		var moved2 := player.global_position.distance_to(p1)
		_check(moved < 0.001 and moved2 < 0.001, "Q14 %s (%.2f kg) held 1.5 s and turned 180 deg: the player moved %.4f / %.4f m" % [nm, subject.mass, moved, moved2])
		player._drop()
		var moved3 := await _still_while(60)
		_check(moved3 < 0.001, "Q14 %s dropped at his feet: the player moved %.4f m" % [nm, moved3])
		if is_instance_valid(p):
			p.queue_free()
		await _frames(2)


func _q14_vehicles() -> void:
	for nm in ["city_bicycle", "hand_trolley"]:
		var cases := [[Vector3(0, 0, 1.0), 0.0], [Vector3(-0.6, 0, 0.9), -30.0], [Vector3(0.8, 0, 0.6), 40.0]]
		var k := 0
		for c in cases:
			var base := O + Vector3(20 + k * 5, 0.0, 30 if nm == "hand_trolley" else 22)
			k += 1
			var p := PsxKit.prop(PsxKit.asset(nm))
			root.add_child(p)
			p.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), base + Vector3(0, 0.02, 0))
			await _frames(120)
			var g := p.vehicle.grip_point()
			player.teleport(Vector3(g.x, O.y + 0.02, g.z) + c[0], c[1])
			await _frames(10)
			var ok := player.grab_vehicle(p.vehicle)
			var moved := await _still_while(120)
			_check(ok and moved < 0.001, "Q14 %s grabbed %s m off, %d deg: the standing player moved %.4f m" % [nm, c[0], c[1], moved])
			player.let_go()
			var moved2 := await _still_while(60)
			_check(moved2 < 0.001, "Q14 %s let go: the player moved %.4f m" % [nm, moved2])
			player.teleport(base + Vector3(0, 0.02, 4))
			p.queue_free()
			await _frames(2)


## Heavy props (not carried) are pushed by walking into them; standing still afterwards, nothing moves the player.
func _q14_heavy() -> void:
	var x := 0.0
	for a in _prop_assets():
		var p := PsxKit.prop(a)
		var nm := String(a["name"])
		var base := O + Vector3(-30 + x, 0.02, -30)
		root.add_child(p)                      # built in the tree: the GLB mass (psx_mass) counts
		p.global_position = base + Vector3(0, 0.05, -0.9)
		if p.vehicle != null or PsxPlayer.carryable(p):
			p.queue_free()
			await _frames(1)
			continue
		x += 4.0
		player.teleport(base + Vector3(0, 0, 0.6))
		await _frames(60)
		Input.action_press("move_forward")
		await _frames(40)
		Input.action_release("move_forward")
		await _frames(2)
		var moved := await _still_while(90)
		_check(moved < 0.001, "Q14 %s (%.1f kg, pushed by walking): standing still after the push the player moved %.4f m" % [nm, p.mass, moved])
		p.queue_free()
		await _frames(2)


## A prop dropped inside the player's capsule keeps its exception while it overlaps him and loses it 0.5 s after.
func _q14_release() -> void:
	var base := O + Vector3(30, 0.02, -10)
	player.teleport(base)
	var box := PsxKit.prop(PsxKit.asset("cardboard_box"), false, "", "Box_Medium")
	root.add_child(box)
	box.global_position = base + Vector3(0, 0.05, -0.9)
	await _frames(30)
	_hold(box)
	await _frames(20)
	box.global_position = player.global_position + Vector3(0, 0.6, 0)      # inside the capsule
	player._drop()
	var moved := await _still_while(60)
	_check(player.shielded(box) and player.overlaps(box) and moved < 0.001,
		"Q14 release: dropped inside the player, it keeps the exception after 1 s while it overlaps (player moved %.4f m)" % moved)
	player.teleport(base + Vector3(2.0, 0, 0))
	await _frames(3)
	_check(not player.shielded(box), "Q14 release: once it no longer overlaps him (more than 0.5 s after the drop) the exception is gone")
	# dropped in front (not overlapping): the exception lasts release_delay_s
	box.global_position = base + Vector3(0, 0.05, -0.9)
	player.teleport(base)
	await _frames(30)
	_hold(box)
	await _frames(20)
	player._drop()
	await _frames(15)
	var mid := player.shielded(box)
	await _frames(20)
	_check(mid and not player.shielded(box), "Q14 release: dropped in front, the exception stays 0.25 s and is gone after 0.58 s")
	box.queue_free()
	await _frames(2)
