extends SceneTree
## Soft preset "cap" (PsxSoftCap, psx-pipeline:soft-body; agreed with the user 2026-12-04; first asset cap_dad).
## Checks against the agreed numbers: the dent (<= dent_max, springs back, none on pickup), the wobble (<= 1 cm,
## settles), the squash (none at 0.1 kg, follows the mass up to full at 2 kg, the crown collision top follows it,
## a 2 kg box sinks with the crown, the player standing on it counts as full weight, springs back), the crush (only
## above 6.5 m/s, adds up to crush_max, pops out on pickup), the hold (upright, logo to the camera), idle caps cost
## nothing, the decrepit values, and no SoftBody3D anywhere. Away from the world origin.
## Run: godot --headless --path <project> -s res://tests/soft_cap_test.gd

const ASSET := "cap_dad"
const O := Vector3(14.0, 0.0, -9.0)      # away from the world origin
var fails := 0
var cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", msg])


func _box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var g := StaticBody3D.new(); var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
	b.size = size; cs.shape = b; g.add_child(cs); root.add_child(g); g.global_position = pos
	return g


func _weight(kg: float, pos: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new(); var cs := CollisionShape3D.new(); var b := BoxShape3D.new()
	b.size = Vector3(0.15, 0.1, 0.15); cs.shape = b; rb.add_child(cs); rb.mass = kg
	root.add_child(rb); rb.global_position = pos
	return rb


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _cap(pos: Vector3) -> PsxSoftCap:
	var cap := PsxKit.prop(PsxKit.asset(ASSET)) as PsxSoftCap
	root.add_child(cap)
	cap.global_position = pos
	return cap


## The lowest point of a box weight (its bottom face, tilted or not).
func _low(rb: RigidBody3D) -> float:
	var low := INF
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				low = minf(low, (rb.global_transform * Vector3(0.075 * x, 0.05 * y, 0.075 * z)).y)
	return low


## Hold as PsxPlayer does: velocity towards the hold target, no gravity.
func _hold(cap: PsxSoftCap, hand: Vector3) -> void:
	cap.linear_velocity = ((cap.hold_target(hand) - cap.global_position) * 15.0).limit_length(6.0)


func _run() -> void:
	cam = Camera3D.new(); root.add_child(cam); cam.global_position = O + Vector3(0, 1.6, 3.0); cam.current = true
	_box(Vector3(40, 0.2, 40), O + Vector3(0, -0.1, 0))
	var a := PsxKit.asset(ASSET)
	if a.is_empty():
		_check(false, "manifest has %s" % ASSET)
		_end(); return
	_check(PsxKit.soft_preset(a) == "cap" and not bool(a.get("soft", false)), "manifest: soft_preset 'cap', soft false (soft_preset %s, soft %s)" % [a.get("soft_preset"), a.get("soft")])
	var cap := _cap(O + Vector3(0, 0.02, 0))
	var p: PsxSoftCapPreset = cap.preset
	_check(cap is PsxSoftCap and p == PsxTuning.live(PsxSoftCap.DEFAULT_PRESET), "PsxKit.prop builds a PsxSoftCap with the live soft_cap.tres")
	var brim := cap.get_node_or_null("Collision_brim") as CollisionShape3D
	_check(brim != null and brim.shape is BoxShape3D, "brim collision box from psx_collision_brim")
	_check(cap._hull != null and cap._crown_shape.shape == cap._hull, "crown collision is a convex hull (%d points)" % cap._hull_base.size())
	await _frames(60)
	var low := INF
	for v in (cap._mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		low = minf(low, (cap._mi.global_transform * v).y)
	_check(low > -0.006 and low < 0.02, "rests on the floor: lowest vertex y %.4f" % low)
	await _frames(60)
	_check(not cap.is_physics_processing(), "a resting cap is idle (physics process off)")
	var H := cap.crown_height()

	# -- squash: follows the mass on the crown, the crown collision top follows, the box sinks with it
	for kg in [0.05, 1.0, 2.0, 3.0]:
		var w := _weight(kg, O + Vector3(0, 0.2, 0.0))
		await _frames(100)
		var want := clampf((kg - p.f("squash_start_kg")) / (p.f("squash_full_kg") - p.f("squash_start_kg")), 0.0, 1.0) * p.f("squash_full")
		var ctop := cap.crown_collision_top()
		var exp_top := H - cap.squash * H
		_check(absf(cap.squash - want) < 0.03, "%.2f kg on the crown: squash %.3f (want %.3f)" % [kg, cap.squash, want])
		_check(absf(ctop - exp_top) < 0.004, "%.2f kg: crown collision top %.4f m (crown %.4f - squash) = %.4f" % [kg, ctop, H, exp_top])
		if kg == 2.0:
			var sink := (H + cap.global_position.y) - _low(w)
			_check(sink > 0.8 * p.f("squash_full") * H, "2 kg box sinks with the crown: %.3f m below the unsquashed top (full squash %.3f m)" % [sink, p.f("squash_full") * H])
			_check(_low(w) - cap.global_position.y < ctop + 0.006, "2 kg box rests on the squashed crown: bottom %.4f, crown top %.4f" % [_low(w) - cap.global_position.y, ctop])
		# lift it off (as the player does) and the crown springs back in squash_spring_s
		w.gravity_scale = 0.0
		w.linear_velocity = Vector3(0, 2.0, 0)
		await _frames(int(p.f("squash_spring_s") * 60.0) + 18)
		_check(cap.squash < 0.02 and absf(cap.crown_collision_top() - H) < 0.003, "%.2f kg lifted off: squash %.3f after %.2f s (spring %.2f s + hold)" % [kg, cap.squash, p.f("squash_spring_s") + 0.3, p.f("squash_spring_s")])
		w.queue_free()
		await _frames(30)

	# -- the player standing on the cap counts as full weight
	var pl := PsxPlayer.new()
	root.add_child(pl)
	pl.teleport(cap.global_position + Vector3(0, 0.5, 0.02))
	var max_sq := 0.0
	for f in 90:
		await physics_frame
		max_sq = maxf(max_sq, cap.squash)
	_check(max_sq > p.f("squash_full") - 0.03, "the player standing on it: squash %.3f (full %.2f)" % [max_sq, p.f("squash_full")])
	pl.queue_free()
	cam.current = true
	await _frames(60)
	_check(cap.squash < 0.02, "player stepped off: squash %.3f" % cap.squash)
	cap.global_transform = Transform3D(Basis.IDENTITY, O + Vector3(0, 0.02, 0))
	cap.linear_velocity = Vector3.ZERO; cap.angular_velocity = Vector3.ZERO
	await _frames(30)

	# -- dent: a 1 m drop dents (<= dent_max) and springs back, no crush (drops never crush)
	for hgt in [1.0, 1.5]:
		cap.global_transform = Transform3D(Basis.IDENTITY, O + Vector3(0, hgt, 0))
		cap.linear_velocity = Vector3.ZERO; cap.angular_velocity = Vector3.ZERO
		var max_dent := 0.0; var last := 0
		for f in 90:
			await physics_frame
			if cap.dent_amount() > max_dent:
				max_dent = cap.dent_amount(); last = f
		_check(max_dent > 0.03 and max_dent <= p.f("dent_max") + 0.001, "%.1f m drop: dent %.3f (<= %.2f)" % [hgt, max_dent, p.f("dent_max")])
		_check(cap.dent_amount() < 0.005, "dent springs back: %.4f %.2f s after the hit" % [cap.dent_amount(), (90 - last) / 60.0])
		_check(cap.crush_amount() == 0.0, "%.1f m drop (%.1f m/s): no crush" % [hgt, sqrt(2.0 * 9.8 * hgt)])
	await _frames(30)

	# -- held: no dent on pickup, upright, logo to the camera, the crown wobbles <= wobble_max and settles
	cap.freeze = false; cap.gravity_scale = 0.0; cap.on_pickup()
	var hand := cap.global_position + Vector3(0, 1.2, 0)
	var dent_hold := 0.0; var wob := 0.0
	for f in 150:
		if f >= 40 and f < 80:
			hand.x += 2.0 / 60.0
		elif f >= 80 and f < 100:
			hand.x -= 2.0 / 60.0
		_hold(cap, hand)
		await physics_frame
		dent_hold = maxf(dent_hold, cap.dent_amount())
		wob = maxf(wob, cap.wobble())
	_check(dent_hold < 0.001, "pickup and hold: no dent (%.4f)" % dent_hold)
	_check(wob > 0.002 and wob <= p.f("wobble_max_m") + 0.0001, "held and moved: crown top sways %.4f m (<= %.3f)" % [wob, p.f("wobble_max_m")])
	var settle := -1
	for f in 120:
		_hold(cap, hand)
		await physics_frame
		if cap.wobble() < 0.0005 and settle < 0:
			settle = f
	# the hand stopped at frame 100; settle counted from there (50 frames already passed)
	_check(settle >= 0 and (settle + 50) / 60.0 <= p.f("wobble_settle_s") + 0.5, "wobble settles: %.2f s after the hand stopped (settle %.2f s)" % [(settle + 50) / 60.0, p.f("wobble_settle_s")])
	var up_err := rad_to_deg(cap.global_basis.y.angle_to(Vector3.UP))
	var to_cam := cam.global_position - cap.global_position; to_cam.y = 0.0
	var logo := cap._mi.global_basis.z; logo.y = 0.0
	_check(up_err < 5.0, "held upright: %.1f deg from vertical" % up_err)
	_check(logo.normalized().dot(to_cam.normalized()) > 0.95, "held: logo towards the camera (dot %.3f)" % logo.normalized().dot(to_cam.normalized()))
	cap.on_drop(); cap.gravity_scale = 1.0

	# -- crush: only above crush_min_speed, adds up to crush_max, pops out on pickup
	var wall_x := O.x + 3.0
	_box(Vector3(0.2, 2.0, 2.0), Vector3(wall_x + 0.1, 1.0, O.z))
	var hits := [[6.0, false], [9.0, true], [9.0, true], [14.0, true], [14.0, true], [14.0, true]]
	var prev := 0.0
	for h in hits:
		var spd: float = h[0]
		cap.global_transform = Transform3D(Basis.IDENTITY, Vector3(wall_x - 0.5, 0.4, O.z))
		cap.angular_velocity = Vector3.ZERO
		cap.launch(Vector3(spd, 0, 0))
		await _frames(40)
		var c := cap.crush_amount()
		if not h[1]:
			_check(c == 0.0, "hit at %.1f m/s (< %.1f): no crush (%.3f)" % [spd, p.f("crush_min_speed"), c])
		else:
			_check(c > prev and c <= p.f("crush_max") + 0.0001 or (prev >= p.f("crush_max") - 0.0001 and c <= p.f("crush_max") + 0.0001),
				"hit at %.1f m/s: crush %.3f (was %.3f, max %.2f)" % [spd, c, prev, p.f("crush_max")])
		prev = c
	_check(absf(prev - p.f("crush_max")) < 0.001, "crush adds up to crush_max: %.3f" % prev)
	await _frames(60)
	_check(cap.crush_amount() == prev, "crush lasts while resting: %.3f" % cap.crush_amount())
	cap.freeze = false; cap.gravity_scale = 0.0; cap.on_pickup()
	var popped := -1
	for f in 40:
		_hold(cap, cap.global_position)
		await physics_frame
		if cap.crush_amount() == 0.0 and popped < 0:
			popped = f + 1
	_check(popped > 0 and popped / 60.0 <= p.f("crush_pop_s") + 0.04, "crush pops out on pickup in %.2f s (preset %.2f s)" % [popped / 60.0, p.f("crush_pop_s")])
	cap.on_drop(); cap.gravity_scale = 1.0

	# -- decrepit values (deterioration 1)
	PsxTuning.deterioration = 1.0
	_check(is_equal_approx(p.f("dent_max"), 0.2) and is_equal_approx(p.f("squash_full"), 0.3) and is_equal_approx(p.f("crush_max"), 0.35) \
		and is_equal_approx(p.f("wobble_settle_s"), 0.75), "decrepit: dent 0.20, squash 0.30, crush 0.35, settle 0.75 s")
	PsxTuning.deterioration = 0.0

	# -- no SoftBody3D anywhere
	_check(root.find_children("*", "SoftBody3D", true, false).is_empty(), "no SoftBody3D in the scene")
	cap.queue_free()
	await _gym()
	_end()


## Gym station 10: the two demo buttons work (squash under the dropped 2 kg box, crush from the launcher).
func _gym() -> void:
	var gym := (load("res://gym/gym.tscn") as PackedScene).instantiate()
	root.add_child(gym)
	await _frames(30)
	var o: Vector3 = gym.STATIONS[9][1]
	_check(String(gym.STATIONS[9][0]).contains("SOFT CAP"), "Gym station 10 is the soft cap station")
	var near := func(pos: Vector3) -> PsxSoftCap:
		for c in gym.get_children():
			if c is PsxSoftCap and (c as Node3D).global_position.distance_to(pos) < 0.5:
				return c
		return null
	var squash_cap: PsxSoftCap = near.call(o + Vector3(-1.4, 0, -1.6))
	var crush_cap: PsxSoftCap = near.call(o + Vector3(1.2, 0, -1.6))
	_check(squash_cap != null and crush_cap != null, "Gym station 10 has the squash cap and the crush cap")
	for b in gym.get_children():
		if b is PsxButton and (b as PsxButton).label.begins_with("Drop"):
			(b as PsxButton).press()
	await _frames(120)
	_check(squash_cap != null and squash_cap.squash > 0.35, "Gym: the dropped 2 kg box squashes the cap (%.3f)" % (squash_cap.squash if squash_cap else -1.0))
	for b in gym.get_children():
		if b is PsxButton and (b as PsxButton).label.begins_with("Launch"):
			(b as PsxButton).press()
	await _frames(60)
	_check(crush_cap != null and crush_cap.crush_amount() > 0.05, "Gym: the launcher crushes the cap against the wall (%.3f)" % (crush_cap.crush_amount() if crush_cap else -1.0))
	gym.queue_free()
	await _frames(2)


func _end() -> void:
	print("SOFT CAP TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
