class_name PsxHose
extends PsxProp
## The garden hose (psx-pipeline batch 7d: multi C13, decision C13 Q1). GLB: HoseCoil (the coiled hose, origin at
## the wall-hook point; psx_hose_length 8, psx_gauge "cable" / psx_gauge_m 0.02, psx_socket_start "SOCKET_hose"),
## HoseNozzle (psx_hose_nozzle, psx_interact "grab"; tail at its origin, tip up its +y) and HoseSegment (one PsxCable
## segment mesh along +y, psx_segment_length 0.25; a template, hidden).
## - Coiled (the start): a static coil on the hook under the tap (frozen when a tap, PsxBuildingTap, is within
##   tap_reach_m of its hook point; anywhere else it is a loose prop).
## - E on the coil (pick_target): it uncoils. The coil hides, a PHYSICAL PsxCable of hose_segments (32) segments of the
##   hose's length starts at the tap's SOCKET_hose (PsxBuildingTap.hose_socket(); no tap: the hook point), lies in a
##   loose pile on the floor under the hook and ends in the nozzle, a small loose prop the player now holds. Drag it:
##   it drapes over things and snags; it reaches the hose length from the tap.
## - Water: while the tap runs and the hose is out, the water leaves the nozzle tip (a PsxWaterStream jet at
##   jet_speed along the nozzle) instead of the tap spout, and fills a container it lands in (PsxContainer.pour_at,
##   the building preset water_flow) at a distance.
## - E with the nozzle in hand while aiming at the hook (within coil_reach_m): it coils back (the cable and the nozzle
##   go, the coil shows again). E elsewhere drops the nozzle (it lies where it fell, E takes it again).
## The hose has no psx_collision yet: its collision is a box around the coil mesh (exporter: add psx_collision and
## psx_mass to HoseCoil). Numbers: res://psx/presets/cable.tres ("Hose").

## The nozzle: a small prop held in the hand; E with it at the hook coils the hose back.
class Nozzle extends PsxProp:
	var hose: PsxHose
	var held := false
	var jet: PsxWaterStream

	func on_pickup() -> void:
		held = true
		if hose != null and is_instance_valid(hose):
			mass = hose.preset.f("nozzle_held_mass")      # the hand drags the hose behind it
		super.on_pickup()
		set_physics_process(true)

	func on_drop(impulse: Vector3 = Vector3.ZERO) -> void:
		held = false
		if hose != null and is_instance_valid(hose):
			mass = hose.preset.f("nozzle_mass")
		super.on_drop(impulse)

	## Q14: the hose segments dragged behind the held nozzle never touch the player.
	func attached_bodies() -> Array:
		var out := super.attached_bodies()
		if hose != null and is_instance_valid(hose) and hose.cable != null and is_instance_valid(hose.cable):
			out.append_array(hose.cable.bodies)
		return out

	func use_held(player: Node) -> bool:
		if hose != null and is_instance_valid(hose) and hose.aims_at_hook(player):
			hose.coil_back(player)
			return true
		return false

	## Held: never further from the tap than the hose is long (the hand cannot stretch it; the player lets go of a
	## nozzle stuck that far behind the hand).
	func hold_target(hand: Vector3) -> Vector3:
		var t := super.hold_target(hand)
		if hose == null or not is_instance_valid(hose):
			return t
		var s := hose.start_point()
		var d := t - s
		var lim := hose.hose_length
		return s + d.limit_length(lim) if d.length() > lim else t

	func held_hint() -> String:
		return "E drop  ·  aim at the hook: E coil the hose"

	## Held: the nozzle points along the view, a little down.
	func _physics_process(delta: float) -> void:
		super._physics_process(delta)
		if not held:
			set_physics_process(false)
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var want := (-cam.global_basis.z + Vector3.DOWN * 0.15).normalized()
		var q := Quaternion(global_basis.y.normalized(), want)
		var ang := q.get_angle()
		angular_velocity = (q.get_axis() * ang * 10.0).limit_length(15.0) if ang > 0.002 else Vector3.ZERO


var coil: MeshInstance3D
var nozzle_node: MeshInstance3D
var segment_node: MeshInstance3D
## The hose length (m; psx_hose_length) and diameter (psx_gauge_m).
var hose_length := 8.0
var gauge_m := 0.02
## The tap it hangs under (null: none found).
var tap: PsxBuildingTap
## While uncoiled: the physical cable and the loose nozzle.
var cable: PsxCable
var nozzle: Nozzle
var uncoiled := false
var preset: PsxCablePreset
var _shape: CollisionShape3D


func build() -> void:
	super.build()
	preset = PsxTuning.live(PsxCable.PRESET_PATH) as PsxCablePreset
	if preset == null:
		preset = PsxCablePreset.new()
	for c in visual.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if PsxProp.extra(mi, "psx_hose_length", null) != null:
			coil = mi
		elif bool(PsxProp.extra(mi, "psx_hose_nozzle", false)):
			nozzle_node = mi
		elif bool(PsxProp.extra(mi, "psx_hose_segment", false)):
			segment_node = mi
	if coil != null:
		hose_length = float(PsxProp.extra(coil, "psx_hose_length", 8.0))
		gauge_m = float(PsxProp.extra(coil, "psx_gauge_m", 0.02))
	if segment_node != null:
		segment_node.visible = false           # a template for the cable segments
	for c in get_children():
		if c is CollisionShape3D:
			_shape = c as CollisionShape3D
	if _shape == null and coil != null:          # no psx_collision on the coil: a box around its mesh
		var bb := coil.mesh.get_aabb()
		_shape = CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bb.size
		_shape.shape = bs
		_shape.transform = body_xf(coil) * Transform3D(Basis(), bb.get_center())
		_shape.name = "CoilBox"
		add_child(_shape)
		collision_info = {"shape": "box", "size": [bb.size.x, bb.size.z, bb.size.y], "from": "the HoseCoil mesh bounds"}
	if PsxProp.top_mass(visual) <= 0.0:
		mass = maxf(preset.f("hose_kg_per_m") * hose_length + preset.f("nozzle_mass"), 0.05)
	_find_tap.call_deferred()


## The tap under whose hook this coil hangs (within tap_reach_m of the hook point); it then stays frozen there.
func _find_tap() -> void:
	if not is_inside_tree():
		return
	var best: PsxBuildingTap = null
	var bd := preset.f("tap_reach_m")
	for t in get_tree().get_nodes_in_group(PsxBuildingTap.GROUP):
		var tp := t as PsxBuildingTap
		if tp == null or tp.hose_socket() == null:
			continue
		var d := global_position.distance_to((tp.hose_socket() as Transform3D).origin)
		if d < bd:
			bd = d
			best = tp
	tap = best
	if tap != null:
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		freeze = true                             # static on its hook
		if not tap.water_toggled.is_connected(_on_water):
			tap.water_toggled.connect(_on_water)


## Where the hose starts (global): the tap's SOCKET_hose, else the hook point.
func start_point() -> Vector3:
	if tap != null and is_instance_valid(tap) and tap.hose_socket() != null:
		return (tap.hose_socket() as Transform3D).origin
	return global_position


func pick_hint() -> String:
	return "E take the hose"


## Game events (physics QA job 1): uncoiled() (the hose leaves the hook), coiled() (back on it).
signal uncoiled_hose()
signal coiled()


## Player hook: E on the coil uncoils it and hands over the nozzle.
func pick_target(_player: Node) -> RigidBody3D:
	if uncoiled:
		return nozzle if nozzle != null and is_instance_valid(nozzle) and not nozzle.held else null
	return uncoil()


## Uncoil: hide the coil, make the nozzle a loose prop at its coiled place and the physical cable from the tap to it.
## Returns the nozzle.
func uncoil() -> RigidBody3D:
	if uncoiled or nozzle_node == null:
		return nozzle
	uncoiled = true
	var parent := get_parent()
	uncoiled_hose.emit()
	# the nozzle: a copy of the GLB node as its own small prop, with a box around its mesh
	var nz := Nozzle.new()
	nz.name = "%s_Nozzle" % name
	nz.lighting = lighting
	nz.prop_mass = preset.f("nozzle_mass")
	nz.hose = self
	var copy := nozzle_node.duplicate() as MeshInstance3D
	copy.transform = Transform3D.IDENTITY
	copy.visible = true
	nz._split_node = copy
	nz.build()
	var bb := copy.mesh.get_aabb()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bb.size.max(Vector3(0.02, 0.02, 0.02))
	cs.shape = bs
	cs.position = bb.get_center()
	nz.add_child(cs)
	nz.collision_info = {"shape": "box", "from": "HoseNozzle mesh bounds"}
	parent.add_child(nz)
	nz.global_transform = global_transform * body_xf(nozzle_node)
	nozzle = nz
	# the jet at the nozzle tip (along its +y)
	var jet := PsxWaterStream.new()
	jet.name = "Jet"
	jet.position = Vector3(bb.get_center().x, bb.end.y, bb.get_center().z)
	jet.jet_speed = preset.f("jet_speed")
	jet.jet_amount = int(preset.f("jet_drops"))
	nz.add_child(jet, false, Node.INTERNAL_MODE_BACK)
	nz.jet = jet
	# the coil hides and stops colliding
	if coil != null:
		coil.visible = false
	nozzle_node.visible = false
	if _shape != null:
		_shape.disabled = true
	# the cable: tap socket -> a pile on the floor under the hook -> the nozzle's tail
	cable = PsxCable.new()
	cable.name = "%s_Cable" % name
	cable.mode = "physical"
	cable.set_meta("psx_long_ok", true)       # the hose is the exception to "physical = short cables only"
	cable.length = hose_length
	cable.segments = int(preset.f("hose_segments"))
	cable.gauge_m = gauge_m
	cable.kg_per_m = preset.f("hose_kg_per_m")
	if segment_node != null:
		cable.segment_mesh = segment_node.mesh
		cable.segment_material = segment_node.get_active_material(0)
	cable.end_body = nz
	cable.end_body_point = Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	cable.start_position = start_point()
	cable.layout = pile(start_point())
	parent.add_child(cable)
	cable.global_transform = Transform3D.IDENTITY
	cable.start_position = start_point()
	_on_water.call_deferred(tap != null and is_instance_valid(tap) and tap.is_running())     # after the cable built
	return nz


## The pile the uncoiled hose lies in (global polyline): down from the tap socket to the floor under the hook, then a
## flat spiral there (in front of the wall, from the outside in), a little longer than the hose. The cable lays its
## segments along it and the nozzle goes to its end (the player's hand then pulls it up).
func pile(from: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var floor_y := from.y - 2.0
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.05, global_position + Vector3.DOWN * 3.0)
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		floor_y = (h["position"] as Vector3).y
	var out_dir := global_basis.z
	out_dir.y = 0.0
	out_dir = out_dir.normalized() if out_dir.length() > 0.1 else Vector3.BACK
	var side := Vector3.UP.cross(out_dir).normalized()
	var y := floor_y + maxf(gauge_m, 0.016) * 0.5 + 0.004
	var r := 0.45
	var centre := Vector3(from.x, y, from.z) + out_dir * (r + 0.1)
	var down := Vector3(from.x, y, from.z) + out_dir * 0.1
	out.append(down)
	var used := from.distance_to(down)
	var last := down
	var ang := PI                                  # the spiral starts at its point nearest the wall
	while used < hose_length + 0.5 and r > 0.1:
		ang += 0.2
		r -= 0.06 * 0.2 / TAU
		var p := centre + (side * sin(ang) + out_dir * cos(ang)) * r
		used += p.distance_to(last)
		last = p
		out.append(p)
	return out


## The nozzle in the player's hand points at the hook (within coil_reach_m of the view line, up to 3 m away).
func aims_at_hook(player: Node) -> bool:
	var cam: Camera3D = player.get("cam") if player != null else null
	if cam == null:
		return false
	var o := cam.global_position
	var d := -cam.global_basis.z
	var t := clampf((global_position - o).dot(d), 0.0, 3.0)
	return (o + d * t).distance_to(global_position) <= preset.f("coil_reach_m")


## Coil it back: the cable and the nozzle go (the player lets go of it), the coil shows on its hook again.
func coil_back(player: Node = null) -> void:
	if not uncoiled:
		return
	if player != null and player.get("held") == nozzle and player.has_method("_drop"):
		player.call("_drop")
	if cable != null and is_instance_valid(cable):
		cable.queue_free()
	if nozzle != null and is_instance_valid(nozzle):
		nozzle.queue_free()
	cable = null
	nozzle = null
	uncoiled = false
	if coil != null:
		coil.visible = true
	coiled.emit()
	if nozzle_node != null:
		nozzle_node.visible = true
	if _shape != null:
		_shape.disabled = false
	_on_water(tap != null and is_instance_valid(tap) and tap.is_running())


## The water: out of the nozzle while the hose is out and the tap runs (the tap spout stays dry), else from the spout.
func _on_water(on: bool) -> void:
	if tap == null or not is_instance_valid(tap):
		return
	var out := uncoiled and nozzle != null and is_instance_valid(nozzle)
	if tap.stream != null:
		tap.stream.running = on and not out
	if out and nozzle.jet != null:
		var ex: Array[RID] = [nozzle.get_rid()]
		if cable != null:
			for b in cable.bodies:
				ex.append(b.get_rid())
		nozzle.jet.exclude = ex
		nozzle.jet.running = on


## The distance from the hose start (tap socket) to the nozzle tip (m; 0 when coiled).
func reach() -> float:
	if not uncoiled or nozzle == null or not is_instance_valid(nozzle):
		return 0.0
	return start_point().distance_to(nozzle.jet.global_position if nozzle.jet != null else nozzle.global_position)
