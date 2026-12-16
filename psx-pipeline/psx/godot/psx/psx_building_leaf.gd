class_name PsxBuildingLeaf
extends PsxBuildingPart
## The body of a door leaf in a PsxBuilding (psx-pipeline, building kit).
## PsxBuilding._make_piece_body makes it for a piece with psx_body "separate" and psx_interact "slide" or "hinge":
## an internal child of the leaf piece, with the leaf's psx_collision box and the boxes of its child meshes (glass
## pane with psx_impact_class, handle, hasp plate, staple).
## Sliding leaf: E (or Q) slides it along its psx_axis to the open limit of its track (the end of
## PsxBuildingPiece.slide_range() farther from psx_rest) and back to psx_rest; speed leaf_speed (m/s).
## Hinged leaf (store-room doors): E (or Q) swings it about its hinge (the frame's psx_hinges: axis, 0..100 deg,
## outward = to the street) to its open limit and back; speed hinge_speed (deg/s). It opens only when its door is
## not locked (PsxBuildingPiece.door_locked(): the padlock on the frame's `locked`, the hasp bar not flipped).
## Pressing again while it moves reverses it. Speeds: the building preset (pristine / decrepit).
## Step 10a: a sliding leaf is PUSHED along its track by the player walking against it (PsxPlayer._push -> push_by)
## and by loose props (their contacts, now real physics). A LOCKED door (its frame's `locked`,
## PsxBuildingPiece.slide_locked(); the open sign shows 準備中) does not slide, open or get pushed, and E shows
## "locked"; it still breaks (glass: tempered, PsxImpact).
## Physics QA pass job 2 (agreed design Q13): the leaf is a PHYSICS DOOR (PsxJointDoor): a rigid body (top level, no
## longer carried by its piece) on a HingeJoint3D (hinged leaves) or a SliderJoint3D (sliding leaves) to the
## building's static body; the piece (mesh, glass, handle, fittings) follows the body (`swing` / `slide`). E drives a
## limited-torque motor (PsxDoorPreset), a closed leaf LATCHES (frozen kinematic at rest: stops the player and props,
## costs nothing), a prop in the way stalls it (`blocked`), no collision with the building's static body (its frame and
## wall: the joint limits stop it), nor with the other leaves of its frame and its own fittings. A hinged leaf that is
## not latched is pushed by the player walking into it; a latched one stops him and is never pushed.
## Events (here and on PsxEvents, source = this leaf): opened(), closed(), latched(), unlatched(), blocked(by, value),
## moved(open) (on each use). API: open(), close(), use() (toggle), set_open(t), get_value(), is_latched(),
## is_blocked(), moving(), close_now(), push(amount), push_by(v, delta, at). `door` = its PsxJointDoor.

signal moved(open: bool)
signal opened()
signal closed()
signal latched()
signal unlatched()
signal blocked(by: Node, value: float)

## This leaf alone is locked (a hook; doors lock on their frame: PsxBuildingPiece.locked).
var locked := false
## The leaf is open (or opening).
var is_open := false
## The fittings of a hinged leaf with their own body (PsxBuildingHasp, PsxBuildingPadlock), internal children of the
## same piece.
var attachments: Array[PsxBuildingPart] = []
## The physics door that drives this body.
var door: PsxJointDoor
var _push_frame := -1
## Pushes slower than this along the track (m/s) do not move the leaf (a hand resting on it).
const PUSH_MIN := 0.05


func _ready() -> void:
	set_physics_process(false)
	_setup_door.call_deferred()
	if piece != null and piece.is_slide():
		# a loose prop touching a sliding leaf drags it along its track (also from the latched rest)
		body_entered.connect(func(_b: Node) -> void: set_physics_process(true))


## Sliding leaves: the loose props touching it give it their speed along the track (as the player's hand does).
func _physics_process(delta: float) -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null or st.get_contact_count() == 0 or door == null:
		set_physics_process(false)
		return
	var best := 0.0
	var ax := axis()
	for i in st.get_contact_count():
		var o := st.get_contact_collider_object(i)
		if o is RigidBody3D and not (o as RigidBody3D).freeze and not o is PsxBuildingPart:
			var cv := st.get_contact_collider_velocity_at_position(i).dot(ax)
			if absf(cv) > absf(best):
				best = cv
	if absf(best) >= PUSH_MIN and can_open():
		var dv := best - (linear_velocity.dot(ax) if not freeze else 0.0)
		if dv * best > 0.0:
			var lim := door.settings().f("player_push") * delta
			door.push(ax * clampf(mass * dv, -lim, lim), global_position)


## Build the collision boxes from the piece (again after a track change: the handle moves to the other face, a
## hinged leaf shows the fittings of its side) and the bodies of its fittings.
func setup(p: PsxBuildingPiece) -> void:
	piece = p
	clear_boxes()
	for b in p.boxes() + p.kid_boxes():
		add_box(b)
	if p.is_hinge():
		_setup_attachments()
	if is_inside_tree() and door != null and door.is_latched() and not door.is_moving():
		_setup_door.call_deferred()        # a rebuilt leaf (track change): the door again, from its closed pose


## The leaf body at the piece's closed pose (value 0) in world space.
func _zero_xf() -> Transform3D:
	var base := Transform3D.IDENTITY
	if piece.is_hinge():
		base = Transform3D(Basis(piece.hinge_axis(), piece.hinge_sign() * deg_to_rad(piece.swing)), Vector3.ZERO)
	else:
		base = Transform3D(Basis(), piece.slide_axis() * piece.slide)
	return piece.global_transform * base.affine_inverse()


## (Re)make the physics door from the piece (closed pose, axis, range); the leaf latches closed.
func _setup_door() -> void:
	if piece == null or not is_inside_tree() or not piece.is_inside_tree():
		return
	top_level = true
	var hinge := piece.is_hinge()
	if door == null:
		door = PsxJointDoor.new()
		door.name = "Door"
		add_child(door, false, Node.INTERNAL_MODE_BACK)
		door.opened.connect(func() -> void:
			is_open = true
			opened.emit())
		door.closed.connect(func() -> void:
			is_open = false
			closed.emit())
		door.latched.connect(func() -> void: latched.emit())
		door.unlatched.connect(func() -> void: unlatched.emit())
		door.blocked.connect(func(by: Node, v: float) -> void: blocked.emit(by, v))
	door.owner_node = self
	var z := _zero_xf()
	door.zero_xf = z
	door.pivot = z.origin
	if hinge:
		door.axis = (z.basis * (piece.hinge_axis() * piece.hinge_sign())).normalized()
		var r := piece.hinge_range()
		door.lo = r.x
		door.hi = r.y
	else:
		door.axis = (z.basis * piece.slide_axis()).normalized()
		var r2 := piece.slide_range()
		door.lo = minf(r2.x, r2.y)
		door.hi = maxf(r2.x, r2.y)
	door.rest = rest()
	door.open_value = open_limit()
	door.speed = func() -> float:
		var s := 120.0 if hinge else 1.2
		if piece.building != null:
			s = maxf(piece.building.settings().f("hinge_speed" if hinge else "leaf_speed"), 0.05)
		return s
	door.can_open = can_open
	door.on_value = _show
	for a in attachments:
		door.add_exception(a)
	for other in _frame_leaves():
		door.add_exception(other)
		for a in other.attachments:
			door.add_exception(a)                # the other leaf's staple / padlock (they overlap at the meeting edge)
		if other.door != null:
			other.door.add_exception(self)
			for a in attachments:
				other.door.add_exception(a)
	door.setup(self, piece.building.body if piece.building != null else null, "hinge" if hinge else "slide", "leaf" if hinge else "slide")
	is_open = false


## The other leaf bodies on the same frame (host).
func _frame_leaves() -> Array[PsxBuildingLeaf]:
	var out: Array[PsxBuildingLeaf] = []
	if piece == null or piece.building == null:
		return out
	for p in piece.building.piece_bodies:
		var b = piece.building.piece_bodies[p]
		if b is PsxBuildingLeaf and b != self and is_instance_valid(b) and (p as PsxBuildingPiece)._host == piece._host:
			out.append(b)
	return out


## The door's value shown on the piece (swing degrees / slide metres).
func _show(v: float) -> void:
	if piece == null:
		return
	if door != null and not door.is_moving():
		is_open = absf(v - rest()) > 0.01
	if piece.is_hinge():
		piece.set_swing(v)
	else:
		piece.set_slide(v)


func _setup_attachments() -> void:
	var want := {}
	for kd in piece.kid_infos():
		var k := PsxBuildingPiece.kid_kind(kd)
		if k == "bar" or k == "padlock":
			want[String(kd["name"])] = k
	for a in attachments.duplicate():
		if not is_instance_valid(a) or not want.has(a.kid_name):
			attachments.erase(a)
			if is_instance_valid(a):
				a.queue_free()
		else:
			want.erase(a.kid_name)
			a.setup(piece)
	for n in want:
		var a: PsxBuildingPart = PsxBuildingHasp.new() if want[n] == "bar" else PsxBuildingPadlock.new()
		a.name = "%s_%s" % ["Hasp" if want[n] == "bar" else "Padlock", n]
		a.kid_name = String(n)
		piece.add_child(a, false, Node.INTERNAL_MODE_BACK)
		a.setup(piece)
		attachments.append(a)
		add_collision_exception_with(a)
		if door != null:
			door.add_exception(a)


func _exit_tree() -> void:
	for a in attachments:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			a.queue_free()


## The open limit of the leaf: metres along its axis (sliding) or degrees (hinged).
func open_limit() -> float:
	if piece.is_hinge():
		var h := piece.hinge_range()
		return h.y if absf(h.y) >= absf(h.x) else h.x
	var r := piece.slide_range()
	var rst := piece.slide_rest()
	return r.y if absf(r.y - rst) >= absf(r.x - rst) else r.x


## Where the leaf rests (closed).
func rest() -> float:
	return 0.0 if piece.is_hinge() else piece.slide_rest()


## Whether the leaf may open now: the hook `locked` and, for hinged leaves, the door's padlock and hasp bar.
func can_open() -> bool:
	return not locked and not piece.door_locked()


## Drive by `amount` (metres along a sliding leaf's axis, degrees about a hinged leaf's axis), clamped to its range.
## Locked doors stay shut.
func push(amount: float) -> void:
	if not can_open() or amount == 0.0 or door == null:
		return
	door.drive_to(value() + amount)
	is_open = absf(value() + amount - rest()) > 0.01


## A pusher moving at world velocity `v` against this leaf for `delta` seconds (the player walking into it): a
## sliding leaf is pushed along its track, an unlatched hinged leaf at `at` (once per physics frame). A latched hinged
## leaf (closed) stops him; a locked door is not pushed.
func push_by(v: Vector3, delta: float, at: Vector3 = Vector3.INF) -> void:
	if piece == null or door == null:
		return
	var f := Engine.get_physics_frames()
	if f == _push_frame:
		return
	if piece.is_slide():
		var along := v.dot(axis())
		if absf(along) < PUSH_MIN or not can_open():
			return
		_push_frame = f
		# the walk along the track: the leaf gets the walking speed along its axis (the hand gives at most player_push)
		var dv := along - linear_velocity.dot(axis()) if not freeze else along
		var lim := door.settings().f("player_push") * delta
		var j := clampf(mass * dv, -lim, lim)
		door.push(axis() * j, global_position)
		return
	if door.is_latched() or v.length() < PUSH_MIN:
		return
	_push_frame = f
	var p := at if at != Vector3.INF else global_position
	door.push(v.normalized() * door.settings().f("player_push") * delta, p, false)


## The sliding axis in world space (unit).
func axis() -> Vector3:
	return door.axis if door != null else (piece.global_basis * piece.slide_axis()).normalized()


## Close (the frame was locked while it stood open).
func shut() -> void:
	is_open = false
	if door != null:
		door.close()


## Open (false: locked).
func open() -> bool:
	if door == null or not door.open():
		return false
	is_open = true
	moved.emit(true)
	return true


## Close (it latches at rest).
func close() -> bool:
	if door == null:
		return false
	is_open = false
	door.close()
	moved.emit(false)
	return true


## Drive to the open fraction t (0 closed .. 1 open).
func set_open(t: float) -> bool:
	if door == null:
		return false
	var ok := door.set_open(t)
	if ok:
		is_open = t > 0.01
	return ok


## Open or close (the player's E / Q). A locked door does nothing (an open hinged leaf may still be shut).
func use() -> void:
	if door == null:
		return
	if not can_open() and (not is_open or piece.slide_locked()):
		return
	if is_open:
		close()
	else:
		open()


## The leaf's current amount: slide (metres) or swing (degrees).
func value() -> float:
	return piece.swing if piece.is_hinge() else piece.slide


func get_value() -> float:
	return door.get_value() if door != null else value()


func is_latched() -> bool:
	return door == null or door.is_latched()


func is_blocked() -> bool:
	return door != null and door.is_blocked()


## Move to `target` (clamped to the range) with the motor.
func move_to(target: float) -> void:
	if door != null:
		door.drive_to(target)


## Old name of move_to (sliding leaves).
func slide_to(target: float) -> void:
	move_to(target)


## Close and latch at once (restore hooks: the Gym, the Zoo).
func close_now() -> void:
	is_open = false
	if door != null:
		door.latch_now()
	elif piece.is_hinge():
		piece.set_swing(0.0)
	else:
		piece.set_slide(piece.slide_rest())


## The leaf is driven (opening or closing).
func moving() -> bool:
	return door != null and door.is_moving()


func hint() -> String:
	if not can_open() and (not is_open or piece.slide_locked()):
		return piece.lock_hint() if piece.door_locked() else "locked"
	return "E close" if is_open else "E open"
