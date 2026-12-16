class_name PsxBail
extends Node
## Carry by the bail (psx-pipeline batch 7b: the plastic bucket's wire handle; glTF extra psx_interact "bail" on
## the bail mesh, psx_pivot_axis its pivot axis in Blender axes). PsxProp adds it (internal child "Bail").
## While the player holds the prop (on_pickup .. on_drop) it HANGS from the hand by the bail's top (grip: the top
## centre of the bail mesh in its exported, raised pose) and SWINGS: a damped pendulum of length grip -> centre of
## the collision, driven by the hand's acceleration (swing_damping, swing_max_deg in the container preset). The
## player moves the prop with hold_target() (the grip at the hand); this node turns the body to the pendulum angle
## (angular velocity, gravity off while held) and keeps the bail itself pointing up about its pivot axis. A
## container hanging past its spill angle pours. Released: the bail goes back to its rest pose.
## Batch 7d: also a plain hang point without a bail mesh (setup_point: the sack's knot, PsxSoftSack), with the swing
## numbers (swing_damping, swing_max_deg) from another preset (`swing_preset`).
## Physics QA pass job 4 (agreed design Q4): a bail with psx_joint "hinge_child" (the re-exported bucket: psx_bail_pivot,
## psx_axis X, psx_min / psx_max +-61, psx_rest 61, SOCKET_bail_grip with psx_grip "pin") is carried by JOINTS: on
## pick-up the bail becomes its own small body (bail_mass, no collision) on a HingeJoint3D to the bucket at its pivot
## (axis X, limits psx_min..psx_max), and a PinJoint3D ties its grip to a kinematic HAND body that follows the
## player's hand (hand_speed). The bucket hangs under the bail with gravity and swings by itself (hang_damping); the
## player never drives its velocity (PsxProp.carry_by_joint). The bail mesh shows the bail body's angle. Put down: the
## joints and bodies go, the bail falls back onto the rim (psx_rest) over bail_fall_s. Events (here and PsxEvents,
## source = the prop): carried(by) / put_down() on PsxProp; swung(angle) is not emitted (continuous: read swing_deg()).
## API: jointed (bool), grip_world(), pivot_world(), bail_angle(), swing_deg(), carry(hand, delta).

var prop: PsxProp
var part: Node3D
## The grip (body space): where the hand holds the bail.
var grip := Vector3.ZERO
var held := false
## The pendulum: tilt angles of the hanging body about the world z (x: swing along world x) and x (z) axes, rad.
var phi := Vector2.ZERO
var omega := Vector2.ZERO
var _rest := Transform3D.IDENTITY
var _axis := Vector3.FORWARD
var _hand := Vector3.ZERO
var _hand_prev := Vector3.ZERO
var _hand_v := Vector3.ZERO
var _have := 0
var _centre := Vector3.ZERO
## The preset with swing_damping / swing_max_deg (null = the container preset).
var swing_preset: PsxPreset
## Joint carry (psx_joint "hinge_child").
var jointed := false
var pivot := Vector3.ZERO           ## body space
var grip_local := Vector3.ZERO      ## bail-node space
var axis_local := Vector3.RIGHT     ## body space (the hinge axis)
var lo_deg := -61.0
var hi_deg := 61.0
var rest_deg := 61.0
var hand_body: RigidBody3D
var bail_body: RigidBody3D
var hinge: HingeJoint3D
var pin: PinJoint3D
var _hand_at := Vector3.ZERO
var _fall: Tween


func setup(p: PsxProp, bail_node: Node3D) -> void:
	prop = p
	part = bail_node
	_rest = part.transform
	_axis = PsxProp.blender_axis(String(PsxProp.extra(part, "psx_pivot_axis", PsxProp.extra(part, "psx_axis", "Y"))))
	var bb := AABB(Vector3.ZERO, Vector3.ZERO)
	if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
		bb = (part as MeshInstance3D).mesh.get_aabb()
	grip = p.body_xf(part) * Vector3(bb.get_center().x, bb.end.y, bb.get_center().z)
	var e: Dictionary = PsxProp.part_meta(part)
	if String(e.get("psx_joint", "")) == "hinge_child":
		jointed = true
		var bp = e.get("psx_bail_pivot")
		pivot = p.body_xf(part.get_parent()) * (Vector3(float(bp[0]), float(bp[2]), -float(bp[1])) if bp is Array and (bp as Array).size() >= 3 else part.position)
		axis_local = (p.body_xf(part.get_parent()).basis * PsxProp.blender_axis(String(e.get("psx_axis", "X")))).normalized()
		lo_deg = float(e.get("psx_min", -61.0))
		hi_deg = float(e.get("psx_max", 61.0))
		rest_deg = float(e.get("psx_rest", hi_deg))
		grip_local = Vector3(0, bb.end.y, 0)
		for c in part.get_children():
			if c is Node3D and (String(c.name).to_lower().contains("bail_grip") or String(PsxProp.part_meta(c).get("psx_grip", "")) == "pin"):
				grip_local = (c as Node3D).position
		# the grip of the RAISED bail (angle 0): the carry point before the joints take over
		grip = pivot + p.body_xf(part.get_parent()).basis * Basis(_node_axis(), deg_to_rad(-rest_deg)) * _rest.basis * grip_local
	set_physics_process(false)


## Hang from a point (body space) without a bail mesh: the sack's knot. `preset` gives swing_damping / swing_max_deg.
func setup_point(p: PsxProp, point: Vector3, preset: PsxPreset) -> void:
	prop = p
	part = null
	grip = point
	swing_preset = preset
	set_physics_process(false)


func _settings() -> PsxPreset:
	if swing_preset != null:
		return swing_preset
	return prop.container.settings() if prop.container != null else PsxContainerPreset.new()


## Player hook (PsxProp.hold_target): the body origin goes where the grip is at the hand.
func hold_target(hand: Vector3) -> Vector3:
	_hand = hand
	return hand - prop.global_basis * grip


## The pendulum length (m): grip to the collision centre.
func length() -> float:
	return maxf(0.05, grip.distance_to(prop.global_transform.affine_inverse() * PsxContainer.centre_of(prop)))


func on_pickup() -> void:
	held = true
	if jointed:
		_start_joints()
		set_physics_process(true)
		return
	var up := prop.global_basis.y.normalized()
	phi = Vector2(asin(clampf(-up.x, -1.0, 1.0)), asin(clampf(-up.z, -1.0, 1.0)))
	omega = Vector2.ZERO
	_have = 0
	set_physics_process(true)


func on_drop() -> void:
	held = false
	if jointed:
		_stop_joints()
		set_physics_process(false)
		return
	if part != null:
		part.transform = _rest
	set_physics_process(false)


## The swing from straight down (deg).
func swing_deg() -> float:
	return rad_to_deg(phi.length())


func _physics_process(delta: float) -> void:
	if not held or prop == null or not is_instance_valid(prop):
		set_physics_process(false)
		return
	if jointed:
		_joint_step(delta)
		return
	var st := _settings()
	# the hand's acceleration (two frames of hand positions)
	var a := Vector3.ZERO
	var hv := Vector3.ZERO
	if _have >= 1:
		hv = (_hand - _hand_prev) / maxf(delta, 0.0001)
	if _have >= 2:
		a = ((hv - _hand_v) / maxf(delta, 0.0001)).limit_length(60.0)
	_hand_prev = _hand
	_hand_v = hv
	_have = mini(_have + 1, 2)
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var l := length()
	var c := st.f("swing_damping")
	var lim := deg_to_rad(st.f("swing_max_deg"))
	for k in 2:
		var ax := a.x if k == 0 else a.z
		var dd := -(g / l) * sin(phi[k]) - (ax / l) * cos(phi[k]) - c * omega[k]
		omega[k] += dd * delta
		phi[k] = clampf(phi[k] + omega[k] * delta, -lim, lim)
		if absf(phi[k]) >= lim:
			omega[k] = 0.0
	# the body: its up axis from the centre to the grip, its yaw kept
	var up := Vector3(-sin(phi.x), cos(phi.x) * cos(phi.y), -sin(phi.y)).normalized()
	var fwd := prop.global_basis.z
	fwd.y = 0.0
	var yaw := atan2(fwd.x, fwd.z) if fwd.length() > 0.01 else 0.0
	var goal := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	var q := (goal * prop.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var ang := q.get_angle()
	if ang > PI:
		ang -= TAU
	prop.angular_damp = 0.0
	prop.angular_velocity = (q.get_axis() * ang / maxf(delta, 0.0001)).limit_length(25.0) if absf(ang) > 0.0001 else Vector3.ZERO
	# the bail stays pointing up about its pivot axis
	if part == null:
		return
	var pb := prop.global_basis * prop.body_xf(part.get_parent()).basis
	var axis_w := (pb * _axis).normalized()
	var up_l := pb * Vector3.UP
	var a2 := up_l.signed_angle_to(Vector3.UP - axis_w * Vector3.UP.dot(axis_w), axis_w)
	part.transform = Transform3D(Basis(_axis, a2) * _rest.basis, _rest.origin)


# ------------------------------------------------------------------ joint carry (physics QA job 4)
func _cp() -> PsxContainerPreset:
	var s := _settings()
	return s as PsxContainerPreset if s is PsxContainerPreset else PsxContainerPreset.new()


## The bail body's transform for bail angle `deg` (about the hinge axis through the pivot, bucket pose now).
func _bail_xf(deg: float) -> Transform3D:
	var pg := (prop.global_transform * prop.body_xf(part.get_parent())).basis
	return Transform3D(pg * Basis(_node_axis(), deg_to_rad(deg - rest_deg)) * _rest.basis, pivot_world())


## The grip in world space now (the bail body's, or the raised bail's while not carried).
func grip_world() -> Vector3:
	if bail_body != null and is_instance_valid(bail_body):
		return bail_body.global_transform * grip_local
	return prop.global_transform * grip


## The hinge pivot in world space.
func pivot_world() -> Vector3:
	return prop.global_transform * pivot


## The bail angle about its hinge now (deg; psx_rest when not carried).
func bail_angle() -> float:
	if bail_body == null or not is_instance_valid(bail_body):
		return rest_deg
	var pg := (prop.global_transform * prop.body_xf(part.get_parent())).basis
	var rel := (pg.inverse() * bail_body.global_basis * _rest.basis.inverse()).orthonormalized()
	var q := rel.get_rotation_quaternion()
	return rest_deg + rad_to_deg(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(_node_axis()), q.w))


func _start_joints() -> void:
	_stop_joints()
	if _fall != null and _fall.is_valid():
		_fall.kill()
	var cp := _cp()
	var world := prop.get_parent()
	# the bail body: raised (angle 0), no collision, a little mass
	bail_body = RigidBody3D.new()
	bail_body.name = "%s_BailBody" % prop.name
	bail_body.mass = cp.f("bail_mass")
	bail_body.inertia = Vector3.ONE * cp.f("bail_inertia")
	bail_body.can_sleep = false
	bail_body.collision_layer = 0
	bail_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.03
	cs.shape = sp
	cs.position = grip_local * 0.5
	bail_body.add_child(cs)
	world.add_child(bail_body)
	bail_body.global_transform = _bail_xf(0.0)
	bail_body.linear_velocity = prop.linear_velocity
	prop.add_collision_exception_with(bail_body)
	# the hand: kinematic, at the grip
	# a heavy dynamic body driven by velocity (a teleported kinematic hand makes the joints lag and stretch)
	hand_body = RigidBody3D.new()
	hand_body.name = "%s_Hand" % prop.name
	hand_body.mass = 60.0
	hand_body.gravity_scale = 0.0
	hand_body.lock_rotation = true
	hand_body.can_sleep = false
	hand_body.collision_layer = 0
	hand_body.collision_mask = 0
	var hs := CollisionShape3D.new()
	var hsp := SphereShape3D.new()
	hsp.radius = 0.02
	hs.shape = hsp
	hand_body.add_child(hs)
	world.add_child(hand_body)
	_hand_at = grip_world()
	hand_body.global_position = _hand_at
	# the hinge: bail <-> bucket at the pivot about the bucket's axis, limits psx_min..psx_max (the bail at 0 now)
	hinge = HingeJoint3D.new()
	hinge.name = "%s_BailHinge" % prop.name
	var z := (prop.global_basis * axis_local).normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	world.add_child(hinge)
	hinge.global_transform = Transform3D(Basis(x, z.cross(x), z), pivot_world())
	hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -deg_to_rad(maxf(lo_deg, hi_deg)))     # Jolt: the other way round
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, -deg_to_rad(minf(lo_deg, hi_deg)))
	hinge.node_a = prop.get_path()
	hinge.node_b = bail_body.get_path()
	# the pin: hand <-> bail at the grip
	pin = PinJoint3D.new()
	pin.name = "%s_BailPin" % prop.name
	world.add_child(pin)
	pin.global_position = _hand_at
	pin.node_a = hand_body.get_path()
	pin.node_b = bail_body.get_path()
	prop.gravity_scale = 1.0
	prop.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	prop.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	PsxEventBus.send(&"carried", prop, {"by": "bail", "mass": prop.mass})


func _stop_joints() -> void:
	for n in [pin, hinge, hand_body, bail_body]:
		if n != null and is_instance_valid(n):
			if n is Joint3D:
				(n as Joint3D).node_a = NodePath()
				(n as Joint3D).node_b = NodePath()
			(n as Node).queue_free()
	var had := bail_body != null
	var a0 := bail_angle() if had and is_instance_valid(bail_body) else rest_deg
	pin = null
	hinge = null
	hand_body = null
	bail_body = null
	if prop != null and is_instance_valid(prop):
		prop.angular_damp_mode = RigidBody3D.DAMP_MODE_COMBINE
		prop.linear_damp_mode = RigidBody3D.DAMP_MODE_COMBINE
		prop.linear_damp = 0.0
	if had and part != null and is_instance_valid(part) and part.is_inside_tree():
		# the bail falls back onto the rim
		_show_angle(a0)
		var t := _cp().f("bail_fall_s")
		_fall = part.create_tween()
		_fall.tween_method(_show_angle, a0, rest_deg, maxf(t, 0.01))
		PsxEventBus.send(&"put_down", prop, {"by": "bail"})


## The bail mesh at angle `deg` about its hinge (its rest pose is psx_rest).
func _show_angle(deg: float) -> void:
	if part == null or not is_instance_valid(part):
		return
	part.transform = Transform3D(Basis(_node_axis(), deg_to_rad(deg - rest_deg)) * _rest.basis, _rest.origin)


## The hinge axis in the bail node's parent space.
func _node_axis() -> Vector3:
	return (prop.body_xf(part.get_parent()).basis.inverse() * axis_local).normalized()


## Player hook (PsxProp.carry_by_joint): move the hand toward `hand` (world) at most hand_speed; returns the
## distance from the grip to the hand (the player drops it when it is stuck too far away).
func carry(hand: Vector3, delta: float) -> float:
	if hand_body == null or not is_instance_valid(hand_body):
		return -1.0
	var cp := _cp()
	var vt := (hand - _hand_at) / maxf(delta, 0.0001) if _hand_at != Vector3.ZERO else Vector3.ZERO
	_hand_at = hand
	var d := hand - hand_body.global_position
	var dl := d.length()
	# brake in time (no overshoot): at most sqrt(2 a d), the speed limit and a 15/s approach
	var want := vt.limit_length(6.0) + (Vector3.ZERO if dl < 0.0005 else d / dl * minf(minf(cp.f("hand_speed"), sqrt(2.0 * cp.f("hand_accel") * dl)), dl * 15.0))
	hand_body.linear_velocity = hand_body.linear_velocity.move_toward(want, cp.f("hand_accel") * delta)
	# the stretch of the joints (the bucket stuck behind something), not the arm's lag behind the hand point
	return grip_world().distance_to(hand_body.global_position)


func _joint_step(delta: float) -> void:
	if bail_body == null or not is_instance_valid(bail_body):
		return
	var cp := _cp()
	prop.angular_damp = cp.f("hang_damping") * 0.5
	prop.linear_damp = 0.0
	bail_body.angular_damp = cp.f("hang_damping") * 0.5
	# the swing is damped RELATIVE to the hand (the arm and the wrist), so walking does not drag the bucket back
	if hand_body != null and is_instance_valid(hand_body):
		var rel := prop.linear_velocity - hand_body.linear_velocity
		prop.apply_central_impulse(-rel * prop.mass * clampf(cp.f("hang_damping") * delta, 0.0, 0.5))
	prop.gravity_scale = 1.0
	prop.sleeping = false
	_show_angle(bail_angle())
	# the swing from straight down (for swing_deg and the spill check of the container)
	var up := prop.global_basis.y.normalized()
	phi = Vector2(asin(clampf(-up.x, -1.0, 1.0)), asin(clampf(-up.z, -1.0, 1.0)))
