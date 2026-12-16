class_name PsxJointDoor
extends Node
## A physics door (physics QA pass job 2, agreed design Q13): a reusable component that drives a RigidBody3D `body`
## on a HingeJoint3D (swinging doors, lids) or a SliderJoint3D (sliding leaves) to an `anchor` body (the building's
## static body, the fixture; null = the world). Used by PsxBuildingLeaf (store-room and shop-front leaves) and
## PsxFixturePart (fridge door, breaker lid); any owner can use it (cabinet / wardrobe doors: the same calls).
## - The door's VALUE is degrees about the hinge (hinge) or metres along the track (slide) from its zero pose
##   (`zero_xf`, the body transform at value 0); `rest` is closed, `open_value` the open limit, `lo..hi` the joint
##   limits (the joint stops it, never the code).
## - Latched: closed and frozen kinematic at its rest pose: it stops the player and props, nothing moves it, it costs
##   nothing. open() unlatches it (a new joint at the rest pose) and drives a LIMITED-TORQUE motor (torque / force from
##   PsxDoorPreset, speed from the owner's `speed` Callable) toward the target; a prop or the player in the way stalls
##   it (`blocked` after blocked_s; the motor gives up after give_up_s, the door stays there). Back within
##   latch_tolerance of rest it latches again (also when pushed shut by hand or by a prop).
## - Free (unlatched, not driven): a real body: props and the player's walk push it (`push`), damping slows it.
## - `spring` (the fridge): spring_hold() seconds after it reached open, a damped spring pulls it shut (replaces the timer).
## - No wall clipping: the body has a collision exception with its anchor (the frame / wall it is hinged in) and with
##   `exceptions` (the other leaf, fittings); the joint limits stop it.
## - The owner shows the value (`on_value` Callable: the piece's swing / slide, the fixture node's angle).
## Events (signals here and PsxEvents with source = `owner_node`): opened(), closed(), latched(), unlatched(),
## blocked(by, value). API: open(), close(), toggle(), set_open(t), get_value(), get_open_fraction(), is_open(),
## is_latched(), is_blocked(), is_moving(), latch_now(), push(impulse, at), stop().
## Physics process only while unlatched and awake.

const DEFAULT_PRESET := "res://psx/presets/door.tres"

signal opened()
signal closed()
signal latched()
signal unlatched()
signal blocked(by: Node, value: float)

@export var preset: PsxDoorPreset
## "hinge" or "slide".
var kind := "hinge"
## "leaf", "slide", "fridge" or "lid": which preset group (mass, torque / force, damping).
var profile := "leaf"
var body: RigidBody3D
var anchor: PhysicsBody3D
## The node games see as the door (event source): the leaf body, the fixture part.
var owner_node: Node
## World pivot point and unit axis (positive value = this way) at the zero pose.
var pivot := Vector3.ZERO
var axis := Vector3.UP
var zero_xf := Transform3D.IDENTITY
var rest := 0.0
var open_value := 90.0
var lo := 0.0
var hi := 90.0
var spring := false
## Owner hooks: speed() -> float (value units per second), can_open() -> bool, on_value(v: float).
var speed: Callable
var can_open: Callable
var on_value: Callable
## spring_hold() -> float: seconds the spring door stays open before the spring pulls (default 4).
var spring_hold: Callable
## Bodies this door never collides with (besides the anchor).
var exceptions: Array[PhysicsBody3D] = []

var joint: Joint3D
var target := NAN
var _latched := false
var _armed := false
var _slow_t := 0.0
var _blocked := false
var _opened_sent := false
var _open_at := -1.0
var _shown := NAN
## After it arrived: it rests at this value (a weak hold: the stop and the hinge friction; a push moves it).
var _rest_at := NAN
var _pushed_frame := -100


func settings() -> PsxDoorPreset:
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxDoorPreset
		if preset == null:
			preset = PsxDoorPreset.new()
	return preset


## Set up on `b` (already in the tree, at its CLOSED pose = rest) and latch it.
func setup(b: RigidBody3D, a: PhysicsBody3D, door_kind: String, door_profile: String) -> void:
	body = b
	anchor = a
	kind = door_kind
	profile = door_profile
	if owner_node == null:
		owner_node = b
	settings()
	body.mass = _num("mass")
	body.can_sleep = true
	body.contact_monitor = true
	body.max_contacts_reported = maxi(body.max_contacts_reported, 8)
	if anchor != null:
		body.add_collision_exception_with(anchor)
	for e in exceptions:
		if is_instance_valid(e):
			body.add_collision_exception_with(e)
	if not body.sleeping_state_changed.is_connected(_on_wake):
		body.sleeping_state_changed.connect(_on_wake)
	if not body.body_entered.is_connected(_on_touch):
		body.body_entered.connect(_on_touch)
	latch_now(false)


func add_exception(e: PhysicsBody3D) -> void:
	if e == null or exceptions.has(e):
		return
	exceptions.append(e)
	if body != null:
		body.add_collision_exception_with(e)


func _num(what: String) -> float:
	var st := settings()
	match what:
		"mass":
			return st.f({"leaf": "leaf_mass", "slide": "slide_mass", "fridge": "fridge_mass", "lid": "lid_mass"}.get(profile, "leaf_mass"))
		"drive":
			return st.f({"leaf": "leaf_torque", "slide": "slide_force", "fridge": "fridge_torque", "lid": "lid_torque"}.get(profile, "leaf_torque"))
		"damp":
			return st.f({"leaf": "leaf_damping", "slide": "slide_damping"}.get(profile, "fixture_damping"))
	return 0.0


## Value units of the preset's tolerances: degrees (hinge) or metres (slide: the preset number x 0.01).
func _tol(key: String) -> float:
	return settings().f(key) * (0.01 if kind == "slide" else 1.0)


# ------------------------------------------------------------------ geometry
## The body transform at value `v`.
func xf_at(v: float) -> Transform3D:
	if kind == "slide":
		return Transform3D(zero_xf.basis, zero_xf.origin + axis * v)
	var r := Basis(axis, deg_to_rad(v))
	return Transform3D(r * zero_xf.basis, pivot + r * (zero_xf.origin - pivot))


## The value of a body transform.
func value_of(xf: Transform3D) -> float:
	if kind == "slide":
		return (xf.origin - zero_xf.origin).dot(axis)
	var q := (xf.basis.orthonormalized() * zero_xf.basis.orthonormalized().inverse()).get_rotation_quaternion()
	var a := rad_to_deg(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w))
	return wrapf(a, -180.0, 180.0)


## The door's value now (deg / m).
func get_value() -> float:
	return rest if body == null or _latched else value_of(body.global_transform)


## 0 = closed, 1 = at the open limit.
func get_open_fraction() -> float:
	var span := open_value - rest
	return 0.0 if is_zero_approx(span) else clampf((get_value() - rest) / span, 0.0, 1.0)


## The rate of the value (deg/s or m/s).
func rate() -> float:
	if body == null or _latched:
		return 0.0
	return body.linear_velocity.dot(axis) if kind == "slide" else rad_to_deg(body.angular_velocity.dot(axis))


func is_latched() -> bool:
	return _latched


func is_open() -> bool:
	return not _latched and absf(get_value() - rest) > _tol("latch_tolerance")


func is_blocked() -> bool:
	return _blocked


## Driven toward a target now.
func is_moving() -> bool:
	return not is_nan(target)


# ------------------------------------------------------------------ API
## Open to the open limit (false: locked).
func open() -> bool:
	return drive_to(open_value)


## Close (it latches when it gets there).
func close() -> bool:
	return drive_to(rest)


## Open when closed or closing, close when open or opening.
func toggle() -> bool:
	if _latched:
		return open()
	if not is_nan(target):
		return open() if absf(target - rest) <= _tol("latch_tolerance") else close()
	return open() if get_open_fraction() < 0.5 else close()


## Drive to the open fraction `t` (0 closed .. 1 open).
func set_open(t: float) -> bool:
	return drive_to(lerpf(rest, open_value, clampf(t, 0.0, 1.0)))


## Drive the motor to value `v` (clamped to lo..hi). False when the door may not open (locked).
func drive_to(v: float) -> bool:
	v = clampf(v, minf(lo, hi), maxf(lo, hi))
	var opening := absf(v - rest) > _tol("latch_tolerance")
	if opening and can_open.is_valid() and not bool(can_open.call()):
		return false
	if _latched:
		if not opening:
			return true
		unlatch()
	_rest_at = NAN
	target = v
	_slow_t = 0.0
	_blocked = false
	_open_at = -1.0
	body.sleeping = false
	set_physics_process(true)
	return true


## Stop driving (the door stays free where it is).
func stop() -> void:
	target = NAN


## A push on the free door (impulse N s, at a world point). A latched door does not move (sliding leaves unlatch
## when `unlatch_slide`: they have no latch, only rest).
func push(impulse: Vector3, at: Vector3, unlatch_slide: bool = true) -> void:
	if body == null:
		return
	if _latched:
		if kind != "slide" or not unlatch_slide or (can_open.is_valid() and not bool(can_open.call())):
			return
		unlatch()
	_rest_at = NAN
	_pushed_frame = Engine.get_physics_frames()
	stop()
	body.sleeping = false
	body.apply_impulse(impulse, at - body.global_position)
	set_physics_process(true)


## Unlatch: a dynamic body on a new joint at the rest pose.
func unlatch() -> void:
	if not _latched or body == null:
		return
	_latched = false
	_armed = false
	_rest_at = NAN
	body.global_transform = xf_at(rest)
	body.freeze = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.linear_damp = _num("damp") if kind == "slide" else 0.0
	body.angular_damp = _num("damp") if kind == "hinge" else 0.0
	_make_joint()
	set_physics_process(true)
	unlatched.emit()
	PsxEventBus.send(&"unlatched", owner_node, {"door": profile, "value": rest})


## Latch at the rest pose now (restore hooks; `events` false: silent).
func latch_now(events: bool = true) -> void:
	if body == null:
		return
	var was := _latched
	_latched = true
	target = NAN
	_rest_at = NAN
	_blocked = false
	_opened_sent = false
	_free_joint()
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.global_transform = xf_at(rest)
	_show(rest)
	set_physics_process(false)
	if events and not was:
		closed.emit()
		PsxEventBus.send(&"closed", owner_node, {"door": profile, "value": rest})
		latched.emit()
		PsxEventBus.send(&"latched", owner_node, {"door": profile, "value": rest})


func _make_joint() -> void:
	_free_joint()
	var v0 := rest
	if kind == "slide":
		var sj := SliderJoint3D.new()
		var x := axis.normalized()
		var up := Vector3.UP if absf(x.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
		var z := x.cross(up).normalized()
		sj.transform = Transform3D(Basis(x, z.cross(x), z), xf_at(v0).origin)
		sj.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_LOWER, minf(lo, hi) - v0)
		sj.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_UPPER, maxf(lo, hi) - v0)
		joint = sj
	else:
		var hj := HingeJoint3D.new()
		var z := axis.normalized()
		var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
		var x := up.cross(z).normalized()
		hj.transform = Transform3D(Basis(x, z.cross(x), z), pivot)
		hj.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		# Jolt measures the hinge angle the other way round (measured: +rotation about the joint z = negative angle)
		hj.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -deg_to_rad(maxf(lo, hi) - v0))
		hj.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, -deg_to_rad(minf(lo, hi) - v0))
		joint = hj
	joint.name = "Joint"
	add_child(joint)
	if anchor != null:
		joint.node_a = anchor.get_path()
	joint.node_b = body.get_path()


func _free_joint() -> void:
	if joint != null and is_instance_valid(joint):
		joint.node_b = NodePath()
		joint.queue_free()
	joint = null


func _on_wake() -> void:
	if body != null and not body.sleeping and not _latched:
		set_physics_process(true)


func _on_touch(_b: Node) -> void:
	if not _latched:
		set_physics_process(true)


func _show(v: float) -> void:
	if not is_nan(_shown) and absf(v - _shown) < 0.0001:
		return
	_shown = v
	if on_value.is_valid():
		on_value.call(v)


func _physics_process(delta: float) -> void:
	if body == null or not is_instance_valid(body) or _latched:
		set_physics_process(false)
		return
	var st := settings()
	var v := get_value()
	var w := rate()
	_show(v)
	var tol := _tol("latch_tolerance")
	if absf(v - rest) > 2.0 * tol:
		_armed = true
	# opened: first time at the open limit
	if not _opened_sent and absf(v - open_value) <= tol:
		_opened_sent = true
		_open_at = PsxSoftCap.now()
		opened.emit()
		PsxEventBus.send(&"opened", owner_node, {"door": profile, "value": v})
	if absf(v - open_value) > 3.0 * tol:
		_opened_sent = false
	# back at rest: latch
	var closing := not is_nan(target) and absf(target - rest) <= tol
	if absf(v - rest) <= tol and (closing or (_armed and is_nan(target) and (v - rest) * w <= 0.01)):
		latch_now()
		return
	# never shove a character (the player): a door moving into one stops there (its move_and_slide would give way)
	var ch := _character_ahead()
	if ch != null:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		if not is_nan(target) and not _blocked:
			_blocked = true
			blocked.emit(ch, v)
			PsxEventBus.send(&"blocked", owner_node, {"door": profile, "value": v, "by": ch})
		target = NAN
		return
	var spd := maxf(0.001, float(speed.call()) if speed.is_valid() else (120.0 if kind == "hinge" else 1.2))
	if not is_nan(target):
		var d := target - v
		var at_limit := is_equal_approx(target, lo) or is_equal_approx(target, hi)
		var arrive := (0.1 if kind == "hinge" else 0.0005) if at_limit else tol * 0.5
		if (absf(d) <= arrive or (at_limit and absf(d) <= tol and absf(w) < 0.05 * spd)) and not closing:
			target = NAN                       # arrived (open or part-way): free, damping holds it
			_rest_at = v
			body.angular_velocity = Vector3.ZERO     # the hand stops it there (no rebound off the stop)
			body.linear_velocity = Vector3.ZERO
		else:
			var ease := clampf(absf(d) / _tol("ease_range"), 0.25, 1.0)
			var want := signf(d) * spd * ease
			_drive(want - w, delta)
			# stall: driven but hardly moving
			if absf(w) < st.f("blocked_speed") * spd * ease:
				_slow_t += delta
				if _slow_t >= st.f("blocked_s") and not _blocked:
					_blocked = true
					var by: Node = null
					for c in body.get_colliding_bodies():
						if c != anchor and (by == null or (by is StaticBody3D and not c is StaticBody3D)):
							by = c         # a loose prop or a character before a static floor
					blocked.emit(by, v)
					PsxEventBus.send(&"blocked", owner_node, {"door": profile, "value": v, "by": by})
				if _slow_t >= st.f("blocked_s") + st.f("give_up_s"):
					target = NAN               # the hand gives up: the door stays where it stalled
			else:
				_slow_t = 0.0
				_blocked = false
	elif not is_nan(_rest_at) and not (spring and _open_at >= 0.0 and PsxSoftCap.now() - _open_at >= _hold()):
		# resting where it stopped (against the open stop): a weak hold, no drift; a push clears it
		var dd := _rest_at - v
		if absf(dd) > 0.05 * tol or absf(w) > 0.5:
			var lim2 := _num("drive") * 0.15 * delta
			if kind == "slide":
				body.apply_central_impulse(axis * clampf(body.mass * (dd * 10.0 - w), -lim2, lim2))
			else:
				body.apply_torque_impulse(axis * clampf(inertia() * deg_to_rad(dd * 10.0 - w), -lim2, lim2))
	elif spring and _open_at >= 0.0 and PsxSoftCap.now() - _open_at >= _hold():
		# the fridge spring: a damped pull toward closed
		var k := st.f("spring_stiffness")
		var c := st.f("spring_damping")
		var tq := -k * deg_to_rad(v - rest) - c * deg_to_rad(w)
		body.apply_torque_impulse(axis * tq * delta)
		_armed = true
	elif spring and _opened_sent and _open_at < 0.0:
		_open_at = PsxSoftCap.now()
	if is_nan(target) and body.sleeping and not (spring and _open_at >= 0.0):
		set_physics_process(false)


## One step of the limited motor: change the rate by `dw` (value units/s) with at most the preset torque / force.
func _drive(dw: float, delta: float) -> void:
	var lim := _num("drive") * delta
	if kind == "slide":
		var j := clampf(body.mass * dw, -lim, lim)
		body.apply_central_impulse(axis * j)
		return
	var ih := inertia()
	var j2 := clampf(ih * deg_to_rad(dw), -lim, lim)
	body.apply_torque_impulse(axis * j2)


## The body's moment of inertia about the hinge line (kg m^2).
func inertia() -> float:
	var ds := PhysicsServer3D.body_get_direct_state(body.get_rid())
	var m := body.mass
	if ds == null:
		return m * 0.3
	var inv := ds.inverse_inertia
	var ii := ds.inverse_inertia_tensor
	var ia := axis.dot(ii * axis)
	var icom := 1.0 / ia if ia > 1e-9 else m * 0.1
	var com := body.global_position + ds.center_of_mass
	var r := com - pivot
	var d := (r - axis * r.dot(axis)).length()
	return icom + m * d * d if inv != Vector3.ZERO else icom


func _hold() -> float:
	return float(spring_hold.call()) if spring_hold.is_valid() else 4.0


## A CharacterBody3D (the player) the door touches and moves INTO at the contact (null: none).
func _character_ahead() -> CharacterBody3D:
	var ds := PhysicsServer3D.body_get_direct_state(body.get_rid())
	if ds == null:
		return null
	for i in ds.get_contact_count():
		var o := ds.get_contact_collider_object(i)
		if not o is CharacterBody3D:
			continue
		var pt := ds.get_contact_local_position(i)
		var v := ds.get_velocity_at_local_position(pt - body.global_position)
		var out := -ds.get_contact_local_normal(i)          # from the door toward the character
		out.y = 0.0
		if v.dot(out.normalized()) > 0.02 or (not is_nan(target) and v.length() < 0.05 and Engine.get_physics_frames() - _pushed_frame > 2):
			return o as CharacterBody3D
	return null
