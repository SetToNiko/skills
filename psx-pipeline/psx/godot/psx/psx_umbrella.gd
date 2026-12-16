class_name PsxUmbrella
extends PsxProp
## The long umbrella (psx-pipeline batch 7d: multi C16, decision C16 Q1). One GLB with two roots: Umbrella_Folded and
## Umbrella_Open (glTF extras psx_swap: the other one; psx_hang "j_handle" with the hook point = the node origin, the
## J-handle; psx_tool; psx_wind_open = the open canopy's drag area in m^2 on Umbrella_Open; psx_mass 0.4).
## - Hangs on a hook: hang_on(body, point) ties the J-handle (the origin) to `point` with a PinJoint3D, to `body` (a
##   store-room leaf: PsxBuildingLeaf, a frozen kinematic body) or to the world (null). It swings like a pendulum when
##   bumped and when the leaf swings (the joint drags it along); angular damping umbrella_hang_damp (wind preset).
## - E takes it (unhooks it); held folded it hangs from the hand by the J-handle and swings (PsxBail.setup_point).
##   E while held opens / closes it (use_held: the mesh swap, the collision box follows), Q puts it down. Held open, the
##   canopy points up and the wind tugs it away from the hand (umbrella_tug_m at most).
## - Dropped open: it tumbles in the shared wind (PsxWind.at): drag 1/2 x air density x umbrella_drag x psx_wind_open x
##   relative speed^2 at the canopy centre (so it turns and rolls as well as slides).
## - psx_tool: in the group "psx_tools" (the later item system).
## The physics process runs only while it is open and loose (wind) or held open (pose); folded and hung up it is a
## plain body Jolt puts to sleep.

const GROUP_TOOLS := "psx_tools"

var folded_node: MeshInstance3D
var open_node: MeshInstance3D
var is_open := false
var held := false
## The hook joint (null when not hanging) and what it hangs on (null = the world).
var hook_joint: PinJoint3D
var hook_body: PhysicsBody3D
## The drag area of the open canopy (m^2; psx_wind_open).
var drag_area := 0.64
var _shape: CollisionShape3D
var _canopy := Vector3.ZERO           # canopy centre, body space
var _rest_damp := 0.0
var _rest_lin := 0.0


func build() -> void:
	super.build()
	for c in visual.get_children():
		if not c is MeshInstance3D:
			continue
		if PsxProp.extra(c, "psx_wind_open", null) != null:
			open_node = c as MeshInstance3D
		elif PsxProp.extra(c, "psx_swap", null) != null:
			folded_node = c as MeshInstance3D
	if open_node != null:
		drag_area = float(PsxProp.extra(open_node, "psx_wind_open", 0.64))
		var bb := open_node.mesh.get_aabb()
		_canopy = body_xf(open_node) * Vector3(bb.get_center().x, bb.position.y + bb.size.y * 0.15, bb.get_center().z)
	if bool(PsxProp.extras_value(visual, "psx_tool", false)):
		add_to_group(GROUP_TOOLS)
	for c in get_children():
		if c is CollisionShape3D:
			_shape = c as CollisionShape3D
			break
	bail = PsxBail.new()
	bail.name = "Hang"
	add_child(bail, false, Node.INTERNAL_MODE_BACK)
	bail.setup_point(self, Vector3.ZERO, PsxTuning.live("res://psx/presets/container.tres") as PsxPreset)
	_rest_damp = angular_damp
	_rest_lin = linear_damp
	set_open(false)
	set_physics_process(false)


func is_tool() -> bool:
	return is_in_group(GROUP_TOOLS)


## Game events (physics QA job 1): opened_changed(open) on each swap; hung(body) when it is hung on a hook.
signal opened_changed(open: bool)
signal hung(body: Node)


## Open (true) or folded (false): the mesh swap; the collision box of the shown form.
func set_open(on: bool) -> void:
	var was := is_open
	is_open = on and open_node != null
	if folded_node != null:
		folded_node.visible = not is_open
	if open_node != null:
		open_node.visible = is_open
	var node := open_node if is_open else folded_node
	if node != null and _shape != null:
		var info := PsxProp.collision_meta(node)
		if not info.is_empty():
			var cs := PsxProp.make_shape(info)
			_shape.shape = cs.shape
			_shape.transform = node.transform * cs.transform
			cs.free()
			collision_info = info
	if held:
		if is_open:
			bail.on_drop()                    # held open: no pendulum, the canopy points up
		else:
			bail.on_pickup()
	if was != is_open:
		opened_changed.emit(is_open)
	sleeping = false
	_update_process()


func _update_process() -> void:
	set_physics_process(is_open and (held or hook_joint == null))


## Hang it by the J-handle on `point` (global), tied to `body` (null = the world). It swings from there.
func hang_on(body: PhysicsBody3D, point: Vector3) -> void:
	unhook()
	set_open(false)
	freeze = false
	global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), point)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	hook_body = body
	hook_joint = PinJoint3D.new()
	hook_joint.name = "Hook"
	add_child(hook_joint, false, Node.INTERNAL_MODE_BACK)
	hook_joint.global_position = point
	hook_joint.node_a = hook_joint.get_path_to(self)
	hung.emit(body)
	if body != null:
		hook_joint.node_b = hook_joint.get_path_to(body)
	angular_damp = PsxWind.settings().f("umbrella_hang_damp")
	linear_damp = PsxWind.settings().f("umbrella_hang_damp")
	_update_process()


## Off the hook (taken).
func unhook() -> void:
	if hook_joint != null and is_instance_valid(hook_joint):
		hook_joint.queue_free()
	hook_joint = null
	hook_body = null
	angular_damp = _rest_damp
	linear_damp = _rest_lin


func hanging() -> bool:
	return hook_joint != null


## The J-handle (hook point) in global space.
func hook_point() -> Vector3:
	return global_position


## The swing from hanging straight down (deg).
func hang_deg() -> float:
	var down := PsxContainer.centre_of(self) - global_position
	return rad_to_deg(down.angle_to(Vector3.DOWN)) if down.length() > 0.01 else 0.0


func pick_hint() -> String:
	return "E take the umbrella"


func on_pickup() -> void:
	unhook()
	held = true
	super.on_pickup()
	if is_open:
		bail.on_drop()
	_update_process()


func on_drop(impulse: Vector3 = Vector3.ZERO) -> void:
	held = false
	super.on_drop(impulse)
	_update_process()


## E while held: open / close. Always used (Q puts it down).
func use_held(_player: Node) -> bool:
	set_open(not is_open)
	return true


func held_hint() -> String:
	return "E close  ·  Q put down" if is_open else "E open  ·  Q put down"


## Held: folded it hangs from the hand (bail); open, the handle is at the hand and the wind tugs it away a little.
func hold_target(hand: Vector3) -> Vector3:
	if not is_open:
		return bail.hold_target(hand)
	var st := PsxWind.settings()
	var w := PsxWind.at(hand)
	var tug := w * 0.03 * st.f("umbrella_drag")
	return hand + tug.limit_length(st.f("umbrella_tug_m"))


## The drag force on the open canopy now (N, world): 1/2 rho Cd A |v| v with v = wind - canopy velocity.
func drag_force() -> Vector3:
	var at := global_transform * _canopy
	var v_c := linear_velocity + angular_velocity.cross(at - global_position)
	var rel := PsxWind.at(at) - v_c
	return rel * rel.length() * 0.5 * PsxWind.AIR_DENSITY * PsxWind.settings().f("umbrella_drag") * drag_area


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_open:
		set_physics_process(false)
		return
	if held:
		# the canopy up: the body's up axis (handle -> tip, Godot +y from the tip to the handle in the GLB) points down
		var goal := Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, global_rotation.y)
		var q := (goal * global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		var ang := q.get_angle()
		if ang > PI:
			ang -= TAU
		angular_velocity = (q.get_axis() * ang * 12.0).limit_length(20.0) if absf(ang) > 0.001 else Vector3.ZERO
		return
	if hook_joint != null:
		return
	var f := drag_force()
	if f.length() > 0.01:
		apply_force(f, global_basis * _canopy)
