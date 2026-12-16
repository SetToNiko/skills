class_name PsxBuildingLeaf
extends PsxBuildingPart
## The body of a door leaf in a PsxBuilding (psx-pipeline, building kit; interim until step 9).
## PsxBuilding._make_piece_body makes it for a piece with psx_body "separate" and psx_interact "slide" or "hinge":
## an internal child of the leaf piece (it moves with the piece), frozen kinematic, with the leaf's psx_collision
## box and the boxes of its child meshes (glass pane with psx_impact_class, handle, hasp plate, staple).
## Sliding leaf: E (or Q) slides it along its psx_axis to the open limit of its track (the end of
## PsxBuildingPiece.slide_range() farther from psx_rest) and back to psx_rest; speed leaf_speed (m/s).
## Hinged leaf (store-room doors): E (or Q) swings it about its hinge (the frame's psx_hinges: axis, 0..100 deg,
## outward = to the street) to its open limit and back; speed hinge_speed (deg/s). It opens only when its door is
## not locked (PsxBuildingPiece.door_locked(): the padlock on the frame's `locked`, the hasp bar not flipped).
## Both stop exactly at the limit; pressing again while it moves reverses it. Speeds: the building preset
## (pristine / decrepit).
## Step 10a: a sliding leaf is PUSHED along its track: the player walking against it (PsxPlayer._push -> push_by:
## his walk along the track axis moves it) or a loose prop touching it (contact monitor: the prop's velocity along the
## axis at the contact), within its track limits (the slide range), at the pusher's speed. A LOCKED door (its frame's
## `locked`, PsxBuildingPiece.slide_locked(); the open sign shows 準備中) does not slide, open or get pushed, and E
## shows "locked"; it still breaks (glass: tempered, PsxImpact). Physics process only while a prop touches it.
## Hooks: `locked` (this leaf only), push() (a hinged leaf: degrees), glass breaking (PsxBuilding.glass_of).

signal moved(open: bool)

## This leaf alone is locked (a hook; doors lock on their frame: PsxBuildingPiece.locked).
var locked := false
## The leaf is open (or opening).
var is_open := false
## The fittings of a hinged leaf with their own body (PsxBuildingHasp, PsxBuildingPadlock), internal children of the
## same piece.
var attachments: Array[PsxBuildingPart] = []
var _tw: Tween
var _push_frame := -1
## Pushes slower than this along the track (m/s) do not move the leaf (a hand resting on it).
const PUSH_MIN := 0.05


func _ready() -> void:
	if piece != null and piece.is_slide():
		contact_monitor = true                    # a loose prop pushing the leaf (frozen kinematic still reports it)
		max_contacts_reported = 4
		body_entered.connect(func(_b: Node) -> void: set_physics_process(true))
	set_physics_process(false)


## Build the collision boxes from the piece (again after a track change: the handle moves to the other face, a
## hinged leaf shows the fittings of its side) and the bodies of its fittings.
func setup(p: PsxBuildingPiece) -> void:
	piece = p
	clear_boxes()
	for b in p.boxes() + p.kid_boxes():
		add_box(b)
	if p.is_hinge():
		_setup_attachments()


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
	var rest := piece.slide_rest()
	return r.y if absf(r.y - rest) >= absf(r.x - rest) else r.x


## Where the leaf rests (closed).
func rest() -> float:
	return 0.0 if piece.is_hinge() else piece.slide_rest()


## Whether the leaf may open now: the hook `locked` and, for hinged leaves, the door's padlock and hasp bar.
func can_open() -> bool:
	return not locked and not piece.door_locked()


## Shove the leaf by `amount` (metres along a sliding leaf's axis, degrees about a hinged leaf's axis) at once,
## clamped to its range. Locked doors stay shut.
func push(amount: float) -> void:
	if not can_open() or amount == 0.0:
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var hinge := piece.is_hinge()
	var r := piece.hinge_range() if hinge else piece.slide_range()
	var target := clampf(value() + amount, minf(r.x, r.y), maxf(r.x, r.y))
	if hinge:
		piece.set_swing(target)
	else:
		piece.set_slide(target)
	is_open = absf(target - rest()) > 0.01


## A pusher moving at world velocity `v` against this sliding leaf for `delta` seconds (the player walking into it):
## the leaf slides by the part of v along its track axis (once per physics frame).
func push_by(v: Vector3, delta: float) -> void:
	if piece == null or not piece.is_slide():
		return
	var f := Engine.get_physics_frames()
	if f == _push_frame:
		return
	var along := v.dot(axis())
	if absf(along) < PUSH_MIN:
		return
	_push_frame = f
	push(along * delta)


## The sliding axis in world space (unit).
func axis() -> Vector3:
	return (piece.global_basis * piece.slide_axis()).normalized()


## Loose props touching the leaf push it with their speed along the track.
func _physics_process(delta: float) -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null or st.get_contact_count() == 0:
		set_physics_process(false)
		return
	var best := Vector3.ZERO
	var ax := axis()
	for i in st.get_contact_count():
		var o := st.get_contact_collider_object(i)
		if o is RigidBody3D and not (o as RigidBody3D).freeze:
			var cv := st.get_contact_collider_velocity_at_position(i)
			if absf(cv.dot(ax)) > absf(best.dot(ax)):
				best = cv
	push_by(best, delta)


## Close at the leaf speed (the frame was locked while it stood open).
func shut() -> void:
	is_open = false
	move_to(rest())


## Open or close (the player's E / Q). A locked door does nothing (an open hinged leaf may still be shut).
func use() -> void:
	if not can_open() and (not is_open or piece.slide_locked()):
		return
	is_open = not is_open
	move_to(open_limit() if is_open else rest())
	moved.emit(is_open)


## The leaf's current amount: slide (metres) or swing (degrees).
func value() -> float:
	return piece.swing if piece.is_hinge() else piece.slide


## Move to `target` (clamped to the range) at the preset speed.
func move_to(target: float) -> void:
	var hinge := piece.is_hinge()
	var r := piece.hinge_range() if hinge else piece.slide_range()
	target = clampf(target, minf(r.x, r.y), maxf(r.x, r.y))
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var speed := 120.0 if hinge else 1.2
	if piece.building != null:
		speed = maxf(piece.building.settings().f("hinge_speed" if hinge else "leaf_speed"), 0.05)
	var setter := piece.set_swing if hinge else piece.set_slide
	var t := absf(target - value()) / speed
	if t <= 0.0:
		setter.call(target)
		return
	_tw = create_tween()
	_tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tw.tween_method(setter, value(), target, t)


## Old name of move_to (sliding leaves).
func slide_to(target: float) -> void:
	move_to(target)


## Close at once (restore hooks: the Gym, the Zoo).
func close_now() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	is_open = false
	if piece.is_hinge():
		piece.set_swing(0.0)
	else:
		piece.set_slide(piece.slide_rest())


## The leaf is moving.
func moving() -> bool:
	return _tw != null and _tw.is_valid() and _tw.is_running()


func hint() -> String:
	if not can_open() and (not is_open or piece.slide_locked()):
		return piece.lock_hint() if piece.door_locked() else "locked"
	return "E close" if is_open else "E open"
