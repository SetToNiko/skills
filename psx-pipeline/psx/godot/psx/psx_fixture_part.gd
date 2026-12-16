class_name PsxFixturePart
extends PsxBuildingPart
## A moving part of a PsxFixture (psx-pipeline step 6): a GLB mesh node with psx_interact "hinge" or "toggle" gets
## this small frozen kinematic body (a PsxBuildingPart, so the player aims at it: E / Q = use(), the hint, the
## yellow border), as an internal child of that mesh node: it moves with the part.
## - "hinge" (the breaker lid: psx_axis "Z", psx_min 0, psx_max 110): E opens to psx_max and closes to psx_min at
##   the preset's hinge_speed. The direction is the one that moves the free edge (the mesh centre) out of the wall
##   (the fixture's +z, Blender -Y), whatever sign the axis has.
## - "toggle": psx_power_main (the breaker lever, psx_axis "X", -30..30) switches the building power
##   (PsxFixture.toggle_power; the lever then shows psx_max = on, psx_min = off); psx_switch_group (the wall switch)
##   switches the fittings of its group, and does nothing while the power is off (PsxFixture.toggle_switch). The node
##   with psx_min / psx_max turns itself; a toggle without them (the wall switch plate) turns its child mesh named
##   "*Rocker*" (its own psx_axis / psx_min / psx_max, else X +-ROCKER_DEG), else nothing visible moves.
## Angles are relative to the GLB rest pose. Box: the node's psx_collision box, else its mesh bounds, grown by PICK;
## a part that sits inside the fixture's static boxes (the lever in the box shell) is stretched to their front face
## so the player can aim at it once the lid is open; while a hinge part of the fixture (the lid) is closed, such an
## inside part cannot be aimed at (its box is disabled: covered).
## Batch 7e (the drinks fridge door): a part with psx_collision_parts gets one box per entry (its frame) and one per
## mesh under it with psx_impact_class (its glass, meta psx_kid = the mesh name, psx_impact_class); none of them is
## stretched or covered. psx_self_close: the door opens and closes on E at the preset's door_speed and, once open,
## swings shut by itself after self_close_delay at self_close_speed (E again closes it at once). Its fixture's lane
## stock can be taken while it is open (PsxFixture.update_lanes on each change). A hit on its glass box at or above
## the class's break energy (B: anywhere on the door, to the glass) breaks that pane (PsxFixture.break_glass).
## Physics QA pass job 2 (Q13): a "hinge" part (breaker lid, fridge door) is a PHYSICS DOOR (PsxJointDoor, profile
## "lid" / "fridge"): a top-level rigid body on a HingeJoint3D to the fixture (no collision with the fixture or its
## other parts: the joint limits stop it), E drives a limited-torque motor (PsxDoorPreset), closed it latches (frozen);
## the fridge door (psx_self_close) closes on a damped SPRING self_close_delay after it reached open (replaces the
## timer; self_close_speed is no longer used). `state` = unlatched (open); `angle` follows the body.
## Events (here and on PsxEvents, source = this part): opened(), closed(), latched(), unlatched(), blocked(by, value)
## (hinge parts); toggled(on) (toggle parts: power lever, switch). API: open(), close(), use(), set_open(t),
## get_value(), is_latched(), moving().

## Pick margin (metres) around a part's box.
const PICK := 0.03
## A switch rocker without psx_min / psx_max tilts this far each way (degrees).
const ROCKER_DEG := 12.0

var fixture: PsxFixture
## The GLB mesh node with psx_interact.
var node: MeshInstance3D
## "hinge" or "toggle".
var kind := ""
## The node that turns (node itself or its rocker child; null: nothing moves).
var turner: Node3D
## The open / on state.
var state := false
## The current angle (degrees, relative to the rest pose).
var angle := 0.0
var axis := Vector3.UP
var lo := 0.0
var hi := 0.0
var dir := 1.0
## The part sits inside the fixture's static boxes (stretched to their front): covered while a lid is closed.
var inside := false
## A self-closing door (psx_self_close).
var self_close := false
## Its pane boxes: mesh name -> CollisionShape3D (meta psx_kid, psx_impact_class).
var panes: Dictionary = {}
var _rest := Basis()
var _tw: Tween
var _close_gen := 0
## The physics door of a hinge part (null for toggles).
var door: PsxJointDoor

signal opened()
signal closed()
signal latched()
signal unlatched()
signal blocked(by: Node, value: float)
signal toggled(on: bool)


func _init() -> void:
	super()                                   # PsxBuildingPart: frozen kinematic, mass 1000


func _ready() -> void:
	if kind == "hinge":
		_setup_door.call_deferred()


## The physics door of a hinge part: the body at the node's closed pose, the hinge through the node origin.
func _setup_door() -> void:
	if not is_inside_tree() or node == null:
		return
	set_angle(lo)
	top_level = true
	global_transform = node.global_transform
	if door == null:
		door = PsxJointDoor.new()
		door.name = "Door"
		add_child(door, false, Node.INTERNAL_MODE_BACK)
		door.opened.connect(func() -> void: opened.emit())
		door.closed.connect(func() -> void: closed.emit())
		door.latched.connect(_on_latch.bind(true))
		door.unlatched.connect(_on_latch.bind(false))
		door.blocked.connect(func(by: Node, v: float) -> void: blocked.emit(by, v))
	door.owner_node = self
	door.zero_xf = node.global_transform
	door.pivot = node.global_position
	door.axis = (node.global_basis * (axis * dir)).normalized()
	door.lo = minf(lo, hi)
	door.hi = maxf(lo, hi)
	door.rest = lo
	door.open_value = hi
	door.spring = self_close
	door.speed = func() -> float:
		return fixture.settings().f("door_speed" if self_close else "hinge_speed") if fixture != null else 120.0
	door.spring_hold = func() -> float:
		return fixture.settings().f("self_close_delay") if fixture != null else 4.0
	door.on_value = set_angle
	for p in fixture.parts:
		if p != self:
			door.add_exception(p)
	door.setup(self, fixture, "hinge", "fridge" if self_close else "lid")


func _on_latch(on: bool) -> void:
	if on:
		closed_state()
		latched.emit()
	else:
		state = true
		if fixture != null:
			fixture.update_covers()
			if self_close:
				fixture.update_lanes()
		unlatched.emit()


func closed_state() -> void:
	state = false
	if fixture != null:
		fixture.update_covers()
		if self_close:
			fixture.update_lanes()


## Set up from the fixture and its GLB node; `front` = the front (largest z, fixture space) of the fixture's static
## boxes (-INF: none).
func setup_part(f: PsxFixture, n: MeshInstance3D, front: float) -> void:
	fixture = f
	node = n
	name = "Part_%s" % n.name
	var e: Dictionary = PsxProp.part_meta(n)
	kind = String(e.get("psx_interact", ""))
	turner = n
	var src: Dictionary = e
	if kind == "toggle" and not (e.has("psx_min") or e.has("psx_max")):
		turner = null
		for c in n.find_children("*", "Node3D", true, false):
			if String(c.name).to_lower().contains("rocker"):
				turner = c
				var ce = c.get_meta("extras", {})
				src = ce if ce is Dictionary and (ce.has("psx_min") or ce.has("psx_max")) else {"psx_axis": "X", "psx_min": -ROCKER_DEG, "psx_max": ROCKER_DEG}
				break
	axis = PsxProp.blender_axis(String(src.get("psx_axis", "Z" if kind == "hinge" else "X")))
	lo = float(src.get("psx_min", 0.0))
	hi = float(src.get("psx_max", 110.0 if kind == "hinge" else 0.0))
	if turner != null:
		_rest = turner.transform.basis
	if kind == "hinge":
		dir = _hinge_dir()
	self_close = bool(e.get("psx_self_close", false))
	clear_boxes()
	var own := PsxFixture.parts_boxes(e.get("psx_collision_parts"))
	if not own.is_empty():
		# a door: its frame boxes and a pane box per mesh under it with psx_impact_class (the glass)
		for b in own:
			add_box(b)
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var me = m.get_meta("extras", {})
			if not me is Dictionary or not (me as Dictionary).has("psx_impact_class") or (m as MeshInstance3D).mesh == null:
				continue
			var mxf := _node_xf(m as Node3D)
			var bb := (m as MeshInstance3D).mesh.get_aabb()
			var cs := add_box({"size": bb.size, "xf": mxf * Transform3D(Basis(), bb.get_center()), "name": String(m.name),
				"impact_class": String(me["psx_impact_class"])})
			cs.set_meta("psx_kid", String(m.name))
			panes[String(m.name)] = cs
		return
	# the box (node space), stretched to the front of the fixture's static boxes
	var b := PsxFixture.part_box(n)
	if b.is_empty():
		return
	var to_f := fixture.space_of(n)
	if front > -INF:
		var xf: Transform3D = b["xf"]
		var half: Vector3 = b["size"] / 2.0
		var zf := -INF
		for i in 8:
			var c := Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)
			zf = maxf(zf, (to_f * xf * c).z)
		if zf < front:
			inside = true
			var d := (to_f.basis.inverse() * Vector3(0, 0, 1)).normalized()
			var ext := front - zf
			var bb := AABB(xf.origin - half, half * 2.0)
			bb = bb.merge(AABB(bb.position + d * ext, bb.size))
			b = {"size": bb.size, "xf": Transform3D(Basis(), bb.get_center()), "name": b["name"]}
	if n.get_meta("extras", {}) is Dictionary and (n.get_meta("extras", {}) as Dictionary).has("psx_impact_class"):
		b["impact_class"] = String(n.get_meta("extras")["psx_impact_class"])
	add_box(b, PICK)


## The transform of a node under `node` in this body's (= node's) space.
func _node_xf(m: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = m
	while c != null and c != node:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## The pane box of a mesh under this part (null: none).
func pane_box(kid: String) -> CollisionShape3D:
	return panes.get(kid, null)


## +1 or -1: the turn that moves the mesh centre toward the fixture's +z (out of the wall).
func _hinge_dir() -> float:
	var to_f := fixture.space_of(node)
	var c := to_f * node.get_aabb().get_center()
	var ax := to_f.basis * axis
	var move := ax.cross(c - to_f.origin)
	return 1.0 if move.z >= 0.0 else -1.0


func is_power_main() -> bool:
	return bool(PsxProp.part_meta(node).get("psx_power_main", false))


func is_switch() -> bool:
	return PsxProp.part_meta(node).has("psx_switch_group")


## Set the angle (degrees, clamped to the range) at once.
func set_angle(a: float) -> void:
	var was := angle
	angle = clampf(a, minf(lo, hi), maxf(lo, hi))
	if turner != null:
		turner.transform.basis = _rest * Basis(axis, deg_to_rad(angle * dir))
	if self_close and not state and is_equal_approx(angle, lo) and not is_equal_approx(was, lo) and fixture != null:
		fixture.update_lanes()                 # shut: the stock behind it is look-only again


## Turn to `target` degrees at `speed` deg/s (physics-process tween).
func turn_to(target: float, speed: float) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	target = clampf(target, minf(lo, hi), maxf(lo, hi))
	var t := absf(target - angle) / maxf(speed, 1.0)
	if t <= 0.0 or not is_inside_tree():
		set_angle(target)
		return
	_tw = create_tween()
	_tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tw.tween_method(set_angle, angle, target, t)


## Show a state (open / on) with the matching angle, animated unless `now`.
func show_state(on: bool, now: bool = false) -> void:
	if door != null:
		# a physics door: open / close with the motor; `now` latches it shut at once (restore hooks)
		if on:
			open()
		elif now:
			door.latch_now()
			closed_state()
		else:
			close()
		return
	state = on
	var target := hi if on else lo
	if kind == "hinge":
		fixture.update_covers()
	if now:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		set_angle(target)
	else:
		var st := fixture.settings()
		var speed := st.f("hinge_speed") if kind == "hinge" else st.f("toggle_speed")
		if self_close:
			speed = st.f("door_speed")
		turn_to(target, speed)
	if self_close:
		_close_gen += 1
		if on:
			fixture.update_lanes()                 # open: the stock can be taken
			if is_inside_tree():
				var gen := _close_gen
				var t := absf(hi - angle) / maxf(fixture.settings().f("door_speed"), 1.0) if not now else 0.0
				get_tree().create_timer(t + fixture.settings().f("self_close_delay"), true, true).timeout.connect(_self_close.bind(gen))


## The self-closing door swings shut by itself (unless it was used again since it opened).
func _self_close(gen: int) -> void:
	if gen != _close_gen or not state or not is_instance_valid(fixture):
		return
	state = false
	_close_gen += 1
	turn_to(lo, fixture.settings().f("self_close_speed"))


## Receiver (PsxImpact.hit): a hit on a pane box of this part (the fridge glass) that breaks its class breaks it;
## a synthetic hit (B) anywhere on the part goes to its nearest pane. Other hits: the fixture's own rules.
func take_impact(h: Dictionary) -> bool:
	if h.get("collider") != self or panes.is_empty():
		return false
	var sh = h.get("shape")
	var kid := ""
	for k in panes:
		if panes[k] == sh:
			kid = String(k)
	if kid == "":
		if not bool(h.get("synthetic", false)):
			return false
		var at: Vector3 = h.get("point", global_position)
		var best: CollisionShape3D = null
		for k in panes:
			var cs := panes[k] as CollisionShape3D
			if not cs.disabled and (best == null or cs.global_position.distance_to(at) < best.global_position.distance_to(at)):
				best = cs
				kid = String(k)
		if best == null:
			return false
		PsxImpact.reclassify(h, best)
	if not bool(h.get("break", false)):
		return false
	return fixture.break_glass(self, kid, h)


## Disable (covered) or enable this part's boxes.
func set_covered(c: bool) -> void:
	for cs in get_children():
		if cs is CollisionShape3D:
			(cs as CollisionShape3D).disabled = c


func boxes_count() -> int:
	return get_children().filter(func(c): return c is CollisionShape3D).size()


func covered() -> bool:
	for cs in get_children():
		if cs is CollisionShape3D:
			return (cs as CollisionShape3D).disabled
	return false


func moving() -> bool:
	if door != null:
		return door.is_moving()
	return _tw != null and _tw.is_valid() and _tw.is_running()


## The player's E / Q.
func use() -> void:
	if kind == "hinge":
		if door != null:
			if state and (not door.is_moving() or absf(door.target - door.rest) > 0.01):
				close()
			else:
				open()
			return
		show_state(not state)
	elif is_power_main():
		fixture.toggle_power()
		toggled.emit(fixture.powered())
		PsxEventBus.send(&"toggled", self, {"part": String(node.name), "on": fixture.powered(), "what": "power"})
	elif is_switch():
		fixture.toggle_switch()
		toggled.emit(fixture.switch_on)
		PsxEventBus.send(&"toggled", self, {"part": String(node.name), "on": fixture.switch_on, "what": "switch"})
	else:
		show_state(not state)


func hint() -> String:
	if kind == "hinge":
		var t := "E close" if state else "E open"
		for k in panes:
			if not (panes[k] as CollisionShape3D).disabled:
				return t + "  ·  B break"
		return t
	if is_power_main():
		if fixture.broken:
			return "broken"
		return "E power off" if fixture.powered() else "E power on"
	if is_switch():
		if not fixture.powered():
			return "no power"
		return "E lights off" if fixture.switch_on else "E lights on"
	return "E switch"


func outline_root() -> Node:
	return node


# ------------------------------------------------------------------ physics door API (hinge parts)
## Open with the motor (state true at once: the hint and the lanes follow).
func open() -> bool:
	if door == null:
		show_state(true)
		return true
	if not door.open():
		return false
	state = true
	fixture.update_covers()
	if self_close:
		fixture.update_lanes()
	return true


## Close with the motor (it latches at rest).
func close() -> bool:
	if door == null:
		show_state(false)
		return true
	state = false
	return door.close()


## Drive to the open fraction t (0 closed .. 1 open).
func set_open(t: float) -> bool:
	if door == null:
		show_state(t > 0.5)
		return true
	if t > 0.01:
		state = true
	return door.set_open(t)


## The angle now (degrees from closed).
func get_value() -> float:
	return angle


func is_latched() -> bool:
	return door == null or door.is_latched()
