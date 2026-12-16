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


func setup(p: PsxProp, bail_node: Node3D) -> void:
	prop = p
	part = bail_node
	_rest = part.transform
	_axis = PsxProp.blender_axis(String(PsxProp.extra(part, "psx_pivot_axis", PsxProp.extra(part, "psx_axis", "Y"))))
	var bb := AABB(Vector3.ZERO, Vector3.ZERO)
	if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
		bb = (part as MeshInstance3D).mesh.get_aabb()
	grip = p.body_xf(part) * Vector3(bb.get_center().x, bb.end.y, bb.get_center().z)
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
	var up := prop.global_basis.y.normalized()
	phi = Vector2(asin(clampf(-up.x, -1.0, 1.0)), asin(clampf(-up.z, -1.0, 1.0)))
	omega = Vector2.ZERO
	_have = 0
	set_physics_process(true)


func on_drop() -> void:
	held = false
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
