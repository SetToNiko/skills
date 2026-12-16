class_name PsxVehicle
extends Node
## Grab-and-push vehicles (psx-pipeline batch 7c): the hand trolley (C11) and the bicycle (C17); reusable for carts
## and, later, the fridge door. PsxProp adds it (internal child "Vehicle") when a node of the asset has the glTF
## extra psx_vehicle ("trolley", "bicycle"); it drives its parent prop. Riding is later vehicle work (the tag stays).
##
## MODEL (one wheel solver in PsxProp._integrate_forces -> integrate()):
## - WHEELS: every node with psx_spin + psx_wheel_r is a wheel. Each physics step a ray from its hub straight down
##   (body axes) finds the ground; the wheel is a contact solved here, not by Jolt: a normal row (support, no pull),
##   a side row (grip x wheel load; fixed castors and bike wheels; a SWIVEL castor (psx_castor "swivel") has none:
##   it trails) and a rolling row (rolling_resistance x wheel load). So the trolley's fixed castors steer it and its
##   swivel castors trail, the bike's front wheel grips along the turned fork. The body shapes stay clear of the
##   ground (boxes touching the floor are cut at the lowest hub; wheel cylinders are 3 cm smaller), so Jolt never
##   drags a wheel; the body friction (body_friction) is for the loads on it and for a fallen or upended vehicle.
##   Wheels are off when the body is tipped more than 50 deg (a fallen bike lies on its frame and wheel shapes).
## - GRAB (E): the player's hands hold the grip (SOCKET_grip, or the middle of SOCKET_grip_l / _r) at a point in
##   front of him (trolley_reach; the bike also bike_side to his right). Two more rows in the same solver: the grip's
##   horizontal velocity toward that point (player velocity + gap x grab_gain, at most grab_force) and the heading
##   (+X, psx_push_dir) toward his (yaw_gain, at most grab_torque). Yaw only, never lifted. The wheels decide how
##   the body follows. The vehicle never moves the player (Q14, physics QA 2026-12-16: the former pull of the player
##   toward the grip, follow_gain, shoved him up to 1.4 m when he grabbed the bike off his place; removed). E again lets go: it keeps its velocity and rolls on, slowed by rolling resistance.
##   The player walks at push_speed, slower when the grip lags (slow_lag .. max_lag), and lets go past max_lag.
## - TROLLEY: loads ride on the deck by Jolt friction (body_friction) and slide or tip off on fast turns and hits.
##   load_kg() = the masses of the loose bodies above the deck (a crate's bottles and a container's water are in
##   its mass); above psx_capacity_kg (150) the hands cannot move it. Handle (psx_interact "fold", 0..psx_max):
##   E on the lower part of the handle folds it flat (only empty and not grabbed), E on the folded handle raises it.
##   Folded, E on the deck tips the trolley up onto its +X (fixed castor) end (psx_stand_on_end; the deck top faces
##   +X, the castors -X), E again lays it down; set_stood(true, true) places it standing (a level pose).
## - BICYCLE: parked on its kickstand (psx_interact "kickstand", 0 = down): the stand foot is a small box, so the
##   bike leans onto it (the modeled 5.1 deg). E on the stand toggles it. Grabbing the bars kicks the stand up;
##   while held, assisted balance (balance_gain, balance_torque) keeps it upright, the fork (psx_steer, about its
##   own axis, psx_min..psx_max) turns with the heading error x steer_gain, the wheels roll. Released without the
##   stand it falls over (release_nudge toward the stand side). E on the bell while holding rings it (bell_rung:
##   the sound hook). The basket (psx_container) is a PsxContainer with code-made walls; it turns with the fork and
##   its contents ride along.
## Idle costs nothing: integrate() runs only while Jolt keeps the body awake; the animation process only while a
## part moves.

const DEFAULT_PRESET := "res://psx/presets/vehicle.tres"
const GROUP := "psx_vehicles"
## Ray reach below a wheel (m): a wheel this far above the ground still counts (speculative contact).
const REACH := 0.06
## Push-out of a sunk wheel per step (Baumgarte).
const BETA := 0.25
## Wheels work up to this tilt of the body (deg).
const WHEEL_TILT := 50.0
## Wheel collision cylinders are this much smaller than the wheel (m): only the rays touch the ground upright.
const WHEEL_SHAPE_GAP := 0.03
const ITERATIONS := 8
## Aim zones (m): the bell, the kickstand.
const BELL_ZONE := 0.12
const STAND_ZONE := 0.22
## Lower part of the trolley handle that folds it (fraction of its length); above it is the grip.
const FOLD_ZONE := 0.6
## A parked bike not yet leaning on its stand rolls toward it at this rate (rad/s), with at most this torque (N m).
const PARK_RATE := 0.1
const PARK_TORQUE := 20.0
## ... for at most this many steps after it was parked (then it rests on whatever holds it).
const PARK_FRAMES := 120
## Slower than this (m/s, rad/s) and resting on wheels or the floor, unheld: the vehicle is held still (Jolt sleeps it).
const REST_V := 0.01
const REST_W := 0.02
const REST_FRAMES := 10
## Height of the rest pads under the wheels (m).
const PAD_H := 0.01

signal grabbed_changed(on: bool)
## The sound hook of the bell (C17): emitted on each ring.
signal bell_rung
signal kickstand_changed(down: bool)
signal folded_changed(folded: bool)
signal stood_changed(stood: bool)

@export var preset: PsxVehiclePreset
var prop: PsxProp
## "trolley", "bicycle" (glTF extra psx_vehicle).
var kind := ""
var root_node: Node3D
var capacity_kg := 0.0
## [{node, r, axle (node-local axis), castor (swivel / fixed / ""), mount (castor node or null), spin, contact}]
var wheels: Array = []
var castors: Array[Node3D] = []
var fork: Node3D
var handle: Node3D
var kickstand: Node3D
var bell: Node3D
var basket: Node3D
var grips: Array[Node3D] = []
var steer_deg := 0.0
var fold_deg := 0.0
var stand_deg := 0.0                 ## kickstand angle: 0 = down (parked), psx_max = up
var grabber: Node3D                  ## the player holding the grip (null = free)
## The loose bodies on the deck at the last load_kg() (Q14: they ride on what the player pushes, so they do not
## touch him either: PsxProp.attached_bodies).
var load_bodies: Array[RigidBody3D] = []
var rings := 0
var steer_min := -45.0
var steer_max := 45.0
var fold_max := 90.0
var stand_max := 80.0
var deck_top := 0.15
var deck_half := Vector2(0.45, 0.3)  ## deck x / z half size (body space)
var tipping := false
var _rest: Dictionary = {}           ## node -> rest Transform3D
var _axis: Dictionary = {}           ## node -> local turning axis
var _sign: Dictionary = {}           ## node -> +1 / -1 (fold: the top goes over the deck; stand: the foot goes up)
var _shapes: Array = []              ## [{cs, node, local}] shapes that follow a moving part
var _foot_cs: CollisionShape3D       ## the kickstand foot box
var _pad_cs: CollisionShape3D        ## the trolley's stand pad (enabled while it stands on its end)
var _foot_local := Vector3.ZERO      ## the kickstand foot in the stand's own space
var _fold_target := 0.0
var _steer_target := NAN                 ## NAN = the fork is not being turned by the process
var _stand_target := 0.0
var _bell_t := 1.0
var _load := 0.0
var _load_com := Vector3.INF             ## the centre of the load on the deck (global; load_kg)
var _touch_f := Vector3.ZERO
var _touch_t := Vector3.ZERO
var _frame := 0
var _gravity := Vector3(0, -9.8, 0)
var _still := 0
## At rest: Jolt holds the vehicle on pads under its wheels (see _set_resting).
var resting := false
var _park_frames := 0
var _prev_w := 0.0
var _prev_v := 0.0


func settings() -> PsxVehiclePreset:
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxVehiclePreset
		if preset == null:
			preset = PsxVehiclePreset.new()
	return preset


static func is_vehicle(visual: Node) -> bool:
	return String(PsxProp.extras_value(visual, "psx_vehicle", "")) != ""


func setup(p: PsxProp) -> void:
	PsxEventBus.forward(self, PackedStringArray(), p)
	prop = p
	settings()
	root_node = PsxProp.node_with(p.visual, "psx_vehicle")
	kind = String(PsxProp.extra(root_node, "psx_vehicle", ""))
	capacity_kg = float(PsxProp.extra(root_node, "psx_capacity_kg", 0.0))
	if capacity_kg > 0.0 and p.container == null:
		# the container wake rule (physics QA run B): a hard hit on the trolley knocks its deck load loose
		PsxContentsWake.attach(p, func() -> Array:
			load_kg()
			return load_bodies.duplicate())
	_find(p.visual)
	grips.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))
	for n in [fork, handle, kickstand, bell] + castors:
		if n != null:
			_rest[n] = n.transform
	if fork != null:
		var m := PsxProp.part_meta(fork)
		steer_min = float(m.get("psx_min", -45.0)); steer_max = float(m.get("psx_max", 45.0))
		_axis[fork] = PsxProp.blender_axis(String(m.get("psx_axis", "Z")))
	if handle != null:
		var m := PsxProp.part_meta(handle)
		fold_max = float(m.get("psx_max", 90.0))
		_axis[handle] = PsxProp.blender_axis(String(m.get("psx_axis", "Y")))
		_sign[handle] = _fold_sign()
	if kickstand != null:
		var m := PsxProp.part_meta(kickstand)
		stand_max = float(m.get("psx_max", 80.0))
		_axis[kickstand] = PsxProp.blender_axis(String(m.get("psx_axis", "Y")))
		_foot_local = _lowest_point(kickstand)
		_sign[kickstand] = _stand_sign()
	_build_shapes()
	var pm := PhysicsMaterial.new()
	pm.friction = settings().f("body_friction")
	prop.physics_material_override = pm
	prop.angular_damp = 0.0
	prop.linear_damp = 0.0
	prop.max_contacts_reported = maxi(prop.max_contacts_reported, 8)
	prop.gravity_scale = 0.0                         # gravity is part of the wheel solve (integrate)
	_gravity = Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	add_to_group(GROUP)
	set_physics_process(false)


func _find(n: Node) -> void:
	if n is Node3D:
		var n3 := n as Node3D
		var kind_i := String(PsxProp.extra(n3, "psx_interact", ""))
		if bool(PsxProp.extra(n3, "psx_spin", false)) and PsxProp.extra(n3, "psx_wheel_r", null) != null:
			var mount: Node3D = n3.get_parent() as Node3D
			var ct := String(PsxProp.extra(mount, "psx_castor", "")) if mount != null else ""
			wheels.append({"node": n3, "r": float(PsxProp.extra(n3, "psx_wheel_r", 0.1)),
				"axle": PsxProp.blender_axis(String(PsxProp.extra(n3, "psx_axis", "Y"))),
				"castor": ct, "mount": mount if ct != "" else null, "spin": 0.0, "rolled": 0.0, "contact": false})
			_rest[n3] = n3.transform
		elif String(PsxProp.extra(n3, "psx_castor", "")) != "":
			castors.append(n3)
		if bool(PsxProp.extra(n3, "psx_steer", false)) or kind_i == "steer":
			fork = n3
		elif kind_i == "fold":
			handle = n3
		elif kind_i == "kickstand":
			kickstand = n3
		elif kind_i == "bell":
			bell = n3
		if bool(PsxProp.extra(n3, "psx_container", false)):
			basket = n3
		if String(n3.name).begins_with("SOCKET_grip"):
			grips.append(n3)
	for c in n.get_children():
		_find(c)


## The lowest vertex of a part's mesh (and its mesh children), in the part's space.
func _lowest_point(part: Node3D) -> Vector3:
	var best := Vector3(0, INF, 0)
	for mi in [part] + part.find_children("*", "MeshInstance3D", true, false):
		if not mi is MeshInstance3D or (mi as MeshInstance3D).mesh == null:
			continue
		var to := _rel(mi, part)
		for v in (mi as MeshInstance3D).mesh.get_faces():
			var q: Vector3 = to * v
			if q.y < best.y:
				best = q
	return best if best.y < INF else Vector3.ZERO


## Fold direction: the handle's top goes over the deck (toward the deck centre, body +x from a -x handle).
func _fold_sign() -> float:
	var top := Vector3(0, 0.8, 0)
	var r: Transform3D = _rest[handle]
	var a: Vector3 = _axis[handle]
	var plus := (r * Transform3D(Basis(a, deg_to_rad(fold_max)), Vector3.ZERO)) * top
	var minus := (r * Transform3D(Basis(a, -deg_to_rad(fold_max)), Vector3.ZERO)) * top
	return 1.0 if absf(plus.x) < absf(minus.x) else -1.0


## Kickstand direction: psx_max lifts the foot (the higher end wins).
func _stand_sign() -> float:
	var r: Transform3D = _rest[kickstand]
	var a: Vector3 = _axis[kickstand]
	var plus := (r * Transform3D(Basis(a, deg_to_rad(stand_max)), Vector3.ZERO)) * _foot_local
	var minus := (r * Transform3D(Basis(a, -deg_to_rad(stand_max)), Vector3.ZERO)) * _foot_local
	return 1.0 if plus.y > minus.y else -1.0


# ------------------------------------------------------------------ shapes
## The collision of a vehicle: psx_collision_parts on the root ("Node" or "Node:shape") names the nodes whose own
## psx_collision boxes / cylinders make the body; plus code-made boxes: the kickstand foot, the bars, the basket
## walls, the trolley's stand pad. Shapes on moving parts follow them (_update_shapes).
func _build_shapes() -> void:
	for c in prop.get_children():
		if c is CollisionShape3D:
			prop.remove_child(c)
			c.free()
	var names = PsxProp.extra(root_node, "psx_collision_parts", [])
	if names is String:
		names = JSON.parse_string(names)
	var nodes: Array[Node3D] = []
	if names is Array:
		for e in names:
			var nm := String(e).split(":")[0]
			var nd := prop.visual.find_child(nm, true, false) as Node3D
			if nd != null:
				nodes.append(nd)
	if nodes.is_empty():
		nodes.append(root_node)
	var min_hub := INF
	for w in wheels:
		min_hub = minf(min_hub, prop.body_xf(w["node"]).origin.y)
	var count := 0
	for nd in nodes:
		var e = nd.get_meta("extras", {})
		if not (e is Dictionary and e.has("psx_collision")):
			continue
		var info := {"shape": str(e["psx_collision"]), "size": e["psx_collision_size"], "offset": e.get("psx_collision_offset", [0, 0, 0])}
		var cs := PsxProp.make_shape(info)
		cs.name = "Collision_%s" % nd.name
		var local := cs.transform
		if cs.shape is CylinderShape3D and bool(PsxProp.extra(nd, "psx_spin", false)):
			(cs.shape as CylinderShape3D).radius -= WHEEL_SHAPE_GAP
			if String(PsxProp.extra(nd, "psx_collision_axis", "Z")).to_upper() == "Y":
				local = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), local.origin)   # Blender Y axis = Godot -z
		var body := prop.body_xf(nd) * local
		if cs.shape is BoxShape3D and min_hub < INF and nd == root_node:
			var bs := cs.shape as BoxShape3D
			var bottom := body.origin.y - bs.size.y / 2.0
			if bottom < min_hub:                      # a box down to the floor: cut it at the lowest hub
				var top := body.origin.y + bs.size.y / 2.0
				deck_top = top
				deck_half = Vector2(bs.size.x / 2.0, bs.size.z / 2.0)
				bs.size.y = top - min_hub
				local.origin.y += (min_hub - bottom) / 2.0
		prop.add_child(cs)
		_shapes.append({"cs": cs, "node": nd, "local": local})
		count += 1
	if kickstand != null:
		# The foot pad: a thin box whose bottom edge is where the parked lean (psx_parked_lean_deg, the modeled 5 deg)
		# puts the ground: rolling about the tyre line by lean lifts a point |z| out by |z| tan(lean).
		var rest: Transform3D = _rest[kickstand]
		var fb := rest * _foot_local
		var lean = PsxProp.extra(root_node, "psx_parked_lean_deg", null)
		var dz := 0.015                               # half the pad across: its outer edge touches first
		var bottom := fb.y if lean == null else (absf(fb.z) + dz) * tan(deg_to_rad(float(lean)))
		var h := 0.03
		_foot_cs = _box("Collision_KickstandFoot", Vector3(0.04, h, dz * 2.0))
		var centre := rest.affine_inverse() * Vector3(fb.x, bottom + h / 2.0, fb.z)
		_shapes.append({"cs": _foot_cs, "node": kickstand, "local": Transform3D(Basis(), centre)})
	if grips.size() >= 2 and fork != null:
		var a := _rel(grips[0], fork).origin
		var b := _rel(grips[-1], fork).origin
		var bars := _box("Collision_Bars", Vector3(0.05, 0.05, a.distance_to(b) + 0.06))
		var basis := Basis.looking_at((b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.9 else Vector3.RIGHT)
		_shapes.append({"cs": bars, "node": fork, "local": Transform3D(basis, (a + b) / 2.0)})
	if basket != null and basket is MeshInstance3D:
		var bb := (basket as MeshInstance3D).get_aabb()
		var t := 0.012
		var c := bb.get_center()
		var walls := [
			[Vector3(bb.size.x, t, bb.size.z), Vector3(c.x, bb.position.y + t / 2.0, c.z)],
			[Vector3(t, bb.size.y, bb.size.z), Vector3(bb.position.x + t / 2.0, c.y, c.z)],
			[Vector3(t, bb.size.y, bb.size.z), Vector3(bb.end.x - t / 2.0, c.y, c.z)],
			[Vector3(bb.size.x, bb.size.y, t), Vector3(c.x, c.y, bb.position.z + t / 2.0)],
			[Vector3(bb.size.x, bb.size.y, t), Vector3(c.x, c.y, bb.end.z - t / 2.0)]]
		for i in walls.size():
			var w := _box("Collision_Basket%d" % i, walls[i][0])
			_shapes.append({"cs": w, "node": basket, "local": Transform3D(Basis(), walls[i][1])})
	if handle != null and bool(PsxProp.extra(root_node, "psx_stand_on_end", false)):
		_pad_cs = _box("Collision_StandPad", Vector3(0.05, deck_top, deck_half.y * 2.0))
		_pad_cs.position = Vector3(deck_half.x - 0.025, deck_top / 2.0, 0)
		_pad_cs.disabled = true
	prop.collision_info = {"shape": "vehicle", "count": count, "parts": nodes.map(func(x: Node3D) -> String: return String(x.name))}
	_update_shapes()


func _box(nm: String, size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.name = nm
	prop.add_child(cs)
	return cs


## The transform of node `n` in the space of its ancestor `a`.
func _rel(n: Node, a: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != a:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


func _update_shapes() -> void:
	for s in _shapes:
		(s["cs"] as CollisionShape3D).transform = prop.body_xf(s["node"]) * (s["local"] as Transform3D)
	if _foot_cs != null:
		_foot_cs.disabled = stand_deg > 15.0


# ------------------------------------------------------------------ parts
func _turn(n: Node3D, deg: float) -> void:
	var r: Transform3D = _rest[n]
	n.transform = Transform3D(r.basis * Basis(_axis[n], deg_to_rad(deg) * float(_sign.get(n, 1.0))), r.origin)


## Turn the fork to `deg` (clamped to psx_min..psx_max). The basket's contents turn with it.
func set_steer(deg: float) -> void:
	if fork == null:
		return
	deg = clampf(deg, steer_min, steer_max)
	var before := prop.body_xf(basket) if basket != null else Transform3D()
	steer_deg = deg
	_turn(fork, deg)
	_update_shapes()
	if basket != null and prop.container != null:
		var delta := prop.body_xf(basket) * before.affine_inverse()
		for c in prop.container.captured:
			c["rel"] = delta * (c["rel"] as Transform3D)
		var ctr := prop.container.inner.get_center()
		prop.container.inner.position += delta * ctr - ctr


func set_fold(deg: float) -> void:
	if handle == null:
		return
	fold_deg = clampf(deg, 0.0, fold_max)
	_turn(handle, fold_deg)
	_update_shapes()


func set_kickstand(deg: float) -> void:
	if kickstand == null:
		return
	stand_deg = clampf(deg, 0.0, stand_max)
	_turn(kickstand, stand_deg)
	_update_shapes()


func is_folded() -> bool:
	return handle != null and fold_deg > fold_max - 1.0


func is_parked() -> bool:
	return kickstand != null and stand_deg < 1.0


## The trolley stands on its +X end (its +X axis points down to the floor).
func is_stood() -> bool:
	return prop.global_basis.x.normalized().dot(Vector3.DOWN) > 0.8


## Fold (true) or raise (false) the handle at fold_speed. False if it may not: loaded, grabbed or upended.
func fold(on: bool) -> bool:
	if handle == null or grabber != null or is_stood() or tipping:
		return false
	if on and not is_empty():
		return false
	_fold_target = fold_max if on else 0.0
	set_physics_process(true)
	return true


## Kickstand down (true) or up (false) at kickstand_speed.
func put_stand(down: bool) -> void:
	if kickstand == null:
		return
	_stand_target = 0.0 if down else stand_max
	_park_frames = 0
	if down:
		_steer_target = 0.0                  # parking: the front straightened
	prop.sleeping = false
	set_physics_process(true)


func ring() -> void:
	rings += 1
	_bell_t = 0.0
	bell_rung.emit()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var st := settings()
	var busy := false
	if handle != null and not is_equal_approx(fold_deg, _fold_target):
		var was := is_folded()
		set_fold(move_toward(fold_deg, _fold_target, st.f("fold_speed") * delta))
		prop.sleeping = false
		busy = true
		if is_folded() != was or is_equal_approx(fold_deg, _fold_target):
			folded_changed.emit(is_folded())
	if kickstand != null and not is_equal_approx(stand_deg, _stand_target):
		set_kickstand(move_toward(stand_deg, _stand_target, st.f("kickstand_speed") * delta))
		prop.sleeping = false
		busy = true
		if is_equal_approx(stand_deg, _stand_target):
			kickstand_changed.emit(is_parked())
	if fork != null and not is_nan(_steer_target) and grabber == null:
		set_steer(move_toward(steer_deg, _steer_target, st.f("steer_speed") * delta))
		busy = true
		if is_equal_approx(steer_deg, _steer_target):
			_steer_target = NAN
	if bell != null and _bell_t < 1.0:
		_bell_t = minf(1.0, _bell_t + delta / 0.35)
		var r: Transform3D = _rest[bell]
		bell.transform = Transform3D(r.basis * Basis(Vector3.UP, deg_to_rad(st.f("bell_swing")) * sin(_bell_t * TAU * 2.0) * (1.0 - _bell_t)), r.origin)
		busy = true
	if not busy:
		set_physics_process(false)


# ------------------------------------------------------------------ trolley: load, stand on end
## The masses of the loose bodies standing on the deck (kg): a box from the deck up 1.6 m over the deck's footprint.
## Frozen bodies (bottles in a crate, contents riding in a container) count in their holder's mass.
func load_kg() -> float:
	if not prop.is_inside_tree():
		return 0.0
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(deck_half.x * 2.0, 1.6, deck_half.y * 2.0)
	q.shape = bs
	q.transform = prop.global_transform * Transform3D(Basis(), Vector3(0, deck_top + 0.805, 0))
	var ex: Array[RID] = [prop.get_rid()]
	q.exclude = ex
	var m := 0.0
	var c := Vector3.ZERO
	var seen := {}
	load_bodies.clear()
	for h in prop.get_world_3d().direct_space_state.intersect_shape(q, 64):
		var b := h["collider"] as RigidBody3D
		if b == null or b.freeze or seen.has(b):
			continue
		seen[b] = true
		load_bodies.append(b)
		m += b.mass
		c += PsxContainer.centre_of(b) * b.mass
	_load = m
	_load_com = c / m if m > 0.0 else prop.global_position
	return m


func is_empty() -> bool:
	return load_kg() <= settings().f("empty_kg")


func overloaded() -> bool:
	return capacity_kg > 0.0 and _load > capacity_kg


## Tip the folded trolley up onto its +X end (true) or lay it back down (false), over stand_time. `instant`: place it
## at once (a level pose).
func set_stood(on: bool, instant: bool = false) -> bool:
	if handle == null or tipping or grabber != null:
		return false
	if on == is_stood():
		return false
	if resting:
		_set_resting(false)
	if on and not is_folded():
		if not instant:
			return false
		set_fold(fold_max)
		_fold_target = fold_max
	var xf := prop.global_transform
	var z := xf.basis.z.normalized()
	var pivot := xf * Vector3(deck_half.x, 0.0, 0.0)        # the +X deck edge on the floor: it turns about it
	var ang := -PI / 2.0 if on else PI / 2.0
	var turn := Basis(z, ang)
	var target := Transform3D(turn * xf.basis, pivot + turn * (xf.origin - pivot))
	if not on:                                               # lie flat and upright, on the floor
		var fx := Vector3(target.basis.x.x, 0.0, target.basis.x.z).normalized()
		target.basis = Basis(fx, Vector3.UP, fx.cross(Vector3.UP))
		target.origin.y = _ground_y(target.origin) + 0.002
	if _pad_cs != null:
		_pad_cs.disabled = not on
	if instant:
		prop.global_transform = target
		prop.linear_velocity = Vector3.ZERO
		prop.angular_velocity = Vector3.ZERO
		stood_changed.emit(on)
		return true
	tipping = true
	prop.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	prop.freeze = true
	var start := xf
	var tw := prop.create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(t: float) -> void:
		var a := Basis(z, ang * t)                    # swing about the floor edge
		prop.global_transform = Transform3D(a * start.basis, pivot + a * (start.origin - pivot)), 0.0, 1.0, settings().f("stand_time"))
	tw.finished.connect(func() -> void:
		prop.global_transform = target
		prop.freeze = false
		prop.linear_velocity = Vector3.ZERO
		prop.angular_velocity = Vector3.ZERO
		prop.sleeping = false
		tipping = false
		stood_changed.emit(on))
	return true


func _ground_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 2.0, prop.collision_mask, [prop.get_rid()])
	var h := prop.get_world_3d().direct_space_state.intersect_ray(q)
	return float(h["position"].y) if not h.is_empty() else at.y


# ------------------------------------------------------------------ grab
## The grip point (global): SOCKET_grip, or the middle of the grip sockets.
func grip_point() -> Vector3:
	if grips.is_empty():
		return prop.global_position
	var s := Vector3.ZERO
	for g in grips:
		s += g.global_position
	return s / grips.size()


## Where the player's hands are (global): in front of him (and to his right for the bike), at the grip's height.
func grip_target(player: Node3D) -> Vector3:
	var st := settings()
	var f := -player.global_basis.z
	f.y = 0.0
	f = f.normalized()
	var r := f.cross(Vector3.UP)
	var t := player.global_position
	var side := 0.0
	if kind == "bicycle":
		t += f * st.f("bike_reach")
		side = st.f("bike_side")
	else:
		t += f * st.f("trolley_reach")
	# Q14: the vehicle never moves the player, so his ARMS give: the grip may sit up to hand_slack to either side of
	# its place without a pull (a trolley turning about its fixed castors swings its handle out; the hands go with it).
	var g := grip_point()
	var off := (g - player.global_position).dot(r)
	var slack := st.f("hand_slack")
	t += r * clampf(off, side - slack, side + slack)
	t.y = g.y
	return t


## How far the grip is from the hands (m, horizontal). 0 when free.
func lag() -> float:
	if grabber == null:
		return 0.0
	var d := grip_target(grabber) - grip_point()
	return Vector2(d.x, d.z).length()


## The player's walking speed while pushing (m/s): push_speed, slower as the grip lags behind.
func walk_speed() -> float:
	var st := settings()
	var lo := st.f("slow_lag")
	var hi := st.f("max_lag")
	return st.f("push_speed") * clampf(1.0 - (lag() - lo) / maxf(hi - lo, 0.01), 0.15, 1.0)


func can_grab() -> bool:
	if grips.is_empty() or tipping or grabber != null:
		return false
	if handle != null and (fold_deg > 1.0 or is_stood()):
		return false
	return true


func grab(player: Node3D) -> bool:
	if not can_grab():
		return false
	grabber = player
	if resting:
		_set_resting(false)
	if kickstand != null and is_parked():
		put_stand(false)                  # kick the stand up as the bars are taken
	(prop.physics_material_override as PhysicsMaterial).friction = settings().f("body_friction")
	load_kg()
	prop.sleeping = false
	prop.can_sleep = false
	grabbed_changed.emit(true)
	return true


func release() -> void:
	if grabber == null:
		return
	grabber = null
	_park_frames = 0
	if not is_nan(_steer_target):
		set_physics_process(true)            # straighten the front (the stand went down while holding)
	prop.can_sleep = true
	prop.sleeping = false
	if kind == "bicycle" and not is_parked() and _stand_target > 0.0:
		var f := _forward()
		prop.angular_velocity += f * settings().f("release_nudge") * _stand_side()
	grabbed_changed.emit(false)


func _forward() -> Vector3:
	var f := prop.global_basis.x
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.RIGHT


## +1 / -1: the roll direction (about the forward axis) that leans the bike toward its kickstand.
func _stand_side() -> float:
	if kickstand == null:
		return -1.0
	var foot := (_rest[kickstand] as Transform3D) * _foot_local
	return 1.0 if foot.z > 0.0 else -1.0


## The lean of the body to its left (rad, about its forward axis; + = left).
func roll() -> float:
	var f := _forward()
	var left := Vector3.UP.cross(f).normalized()
	return asin(clampf(prop.global_basis.y.normalized().dot(left), -1.0, 1.0))


## The tilt of the body from upright (deg).
func tilt_deg() -> float:
	return rad_to_deg(acos(clampf(prop.global_basis.y.normalized().dot(Vector3.UP), -1.0, 1.0)))


# ------------------------------------------------------------------ aim and use (player)
## What E does at `point` (global, the aimed point on this vehicle): "grab", "release", "fold", "unfold",
## "stand", "lay", "kickstand", "bell", "" (nothing). `holding`: the player holds this vehicle now. `alt` (Q): the
## part action, never a grab.
func action_at(point: Vector3, holding: bool, alt: bool = false) -> String:
	if tipping:
		return ""
	if kind == "bicycle":
		if bell != null and holding and point.distance_to(bell.global_position) < BELL_ZONE:
			return "bell"
		if kickstand != null and _near_stand(point):
			return "kickstand"
		if alt:
			return "kickstand" if kickstand != null and not holding else ""
		return "release" if holding else ("grab" if can_grab() else "")
	if handle != null:
		if holding:
			return "release"
		if is_stood():
			return "lay"
		if is_folded():
			return "unfold" if alt else "stand"
		if fold_deg > 1.0:
			return ""
		var hl := handle.global_transform.affine_inverse() * point
		var on_handle := absf(hl.x) < 0.08 and hl.y > -0.05 and hl.y < 0.9
		if alt or (on_handle and hl.y < FOLD_ZONE * 0.825):
			return "fold"
	if alt:
		return ""
	return "release" if holding else ("grab" if can_grab() else "")


func _near_stand(point: Vector3) -> bool:
	var a := kickstand.global_position
	var b := kickstand.global_transform * _foot_local
	return point.distance_to((a + b) / 2.0) < STAND_ZONE or point.distance_to(b) < STAND_ZONE * 0.6


## Do what E (alt: Q) does at `point`. Returns the action done ("" if none).
func use_at(player: Node3D, point: Vector3, alt: bool = false) -> String:
	var a := action_at(point, grabber == player, alt)
	match a:
		"grab":
			if not grab(player):
				return ""
		"release":
			release()
		"fold":
			if not fold(true):
				return ""
		"unfold":
			if not fold(false):
				return ""
		"stand":
			if not set_stood(true):
				return ""
		"lay":
			if not set_stood(false):
				return ""
		"kickstand":
			put_stand(not (_stand_target <= 0.0))
		"bell":
			ring()
	return a


## The key hint at `point` (E, and Q when it does something else).
func hint_at(point: Vector3, holding: bool) -> String:
	var keys: Array[String] = []
	var e := _hint_word(action_at(point, holding))
	var q := _hint_word(action_at(point, holding, true)) if not holding else ""
	if e != "":
		keys.append("E " + e)
	if q != "" and q != e:
		keys.append("Q " + q)
	var t := "  ·  ".join(keys)
	if handle != null and not holding and not is_folded() and fold_deg < 1.0 and not is_stood() and (e == "fold the handle" or q == "fold the handle") and not is_empty():
		t += "  ·  unload to fold"
	if holding and kind == "trolley" and overloaded():
		t += "  ·  overloaded %.0f / %.0f kg" % [_load, capacity_kg]
	return t


func _hint_word(a: String) -> String:
	match a:
		"grab": return "grab the bars" if kind == "bicycle" else "grab the handle"
		"release": return "let go"
		"fold": return "fold the handle"
		"unfold": return "raise the handle"
		"stand": return "stand it on its end"
		"lay": return "lay it down"
		"kickstand": return "kickstand up" if _stand_target <= 0.0 else "kickstand down"
		"bell": return "ring the bell"
	return ""


# ------------------------------------------------------------------ the wheel solver
## Called by PsxProp._integrate_forces each step while the body is awake: wheels, the grab, the balance.
func integrate(s: PhysicsDirectBodyState3D) -> void:
	if tipping or prop.freeze:
		return
	if resting:
		# at rest Jolt holds it (gravity on, pads under the wheels): it sleeps; anything that moves it wakes the solver
		if grabber == null and s.linear_velocity.length() < REST_V and s.angular_velocity.length() < REST_W:
			return
		_set_resting(false)
	var st := settings()
	var dt := s.step
	var xf := s.transform
	var up_b := xf.basis.y.normalized()
	var g := _gravity
	var com := xf.origin + s.center_of_mass
	var inv_m := s.inverse_mass
	var inv_i := s.inverse_inertia_tensor
	var v := s.linear_velocity + g * dt              # Jolt adds no gravity (gravity_scale 0): it is solved here
	var w := s.angular_velocity
	# Loads on it (dynamic bodies: crates on the deck): Jolt pushes it down with their weight in the coming step. The
	# wheels carry that too and a force cancels it in the step (else it sinks). A deck (psx_capacity_kg) takes the
	# weight of everything standing on it (load_kg, its centre); other vehicles the last step's contact impulses,
	# smoothed (a bike someone leans a crate against).
	var touch_f := Vector3.ZERO
	var touch_t := Vector3.ZERO
	var touching := false
	for i in s.get_contact_count():
		var o := s.get_contact_collider_object(i)
		if o is RigidBody3D and not (o as RigidBody3D).freeze:
			touching = true
			var imp := s.get_contact_impulse(i)
			touch_f += imp
			touch_t += (s.get_contact_local_position(i) - com).cross(imp)
	var load_f := Vector3.ZERO
	var load_t := Vector3.ZERO
	if touching and capacity_kg > 0.0:
		if _frame % 5 == 0 or _load_com == Vector3.INF:
			load_kg()
		if _load > 0.0:
			load_f = g * _load * dt
			load_t = (_load_com - com).cross(load_f)
	elif touching:
		_touch_f = _touch_f.lerp(touch_f, 0.25)
		_touch_t = _touch_t.lerp(touch_t, 0.25)
		load_f = _touch_f
		load_t = _touch_t
	else:
		_touch_f = Vector3.ZERO
		_touch_t = Vector3.ZERO
	v += load_f * inv_m
	w += inv_i * load_t
	var rows: Array = []
	var parking := false
	_frame += 1
	# wheels
	var wheels_on := up_b.dot(Vector3.UP) > cos(deg_to_rad(WHEEL_TILT))
	var space := s.get_space_state()
	var grip := st.f("wheel_grip")
	var crr := st.f("rolling_resistance")
	for wh in wheels:
		wh["contact"] = false
		if not wheels_on:
			continue
		var wx := xf * prop.body_xf(wh["node"])
		var hub := wx.origin
		var r: float = wh["r"]
		var axle := (wx.basis * (wh["axle"] as Vector3)).normalized()
		# the wheel touches with the lowest point of its rim: a leaning wheel rolls over it (a thin disc), so the
		# ray goes from the hub down in the wheel's plane, not along the body's down
		var dn := Vector3.DOWN - axle * axle.dot(Vector3.DOWN)
		if dn.length() < 0.2:
			continue                                 # a wheel lying flat
		dn = dn.normalized()
		var q := PhysicsRayQueryParameters3D.create(hub, hub + dn * (r + REACH), prop.collision_mask, [prop.get_rid()])
		var h := space.intersect_ray(q)
		if h.is_empty():
			continue
		var p: Vector3 = h["position"]
		var n: Vector3 = h["normal"]
		var pen := (r - hub.distance_to(p)) * maxf(-dn.dot(n), 0.0)
		var bias := pen * BETA / dt if pen > 0.0 else pen / dt
		var nrow := _row(p - com, n, bias, 0.0, INF, inv_m, inv_i)
		rows.append(nrow)
		wh["contact"] = true
		var lat := (axle - n * axle.dot(n))
		if lat.length() < 0.01:
			continue
		lat = lat.normalized()
		var roll_dir := n.cross(lat).normalized()
		wh["roll_dir"] = roll_dir
		if wh["castor"] != "swivel":
			var lrow := _row(p - com, lat, 0.0, 0.0, 0.0, inv_m, inv_i)
			lrow["fric"] = [nrow, grip]
			rows.append(lrow)
		var rrow := _row(p - com, roll_dir, 0.0, 0.0, 0.0, inv_m, inv_i)
		rrow["fric"] = [nrow, crr]
		rows.append(rrow)
	# Jolt's own contacts with the static world (a stand foot, a fallen frame, an upended deck): the same rows, so
	# the velocity written back already rests on them (Jolt solves them again; the result is what it reads back).
	var mu := (prop.physics_material_override as PhysicsMaterial).friction if prop.physics_material_override != null else 0.5
	for i in s.get_contact_count():
		var other := s.get_contact_collider_object(i)
		if other is RigidBody3D and not (other as RigidBody3D).freeze:
			continue
		var n := s.get_contact_local_normal(i)
		var cp := s.get_contact_local_position(i)
		var gap := (cp - s.get_contact_collider_position(i)).dot(n)   # Jolt reports contacts before they touch
		var nrow := _row(cp - com, n, -maxf(gap, 0.0) / dt, 0.0, INF, inv_m, inv_i)
		rows.append(nrow)
		var t1 := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK).normalized()
		for td in [t1, n.cross(t1)]:
			var frow := _row(cp - com, td, 0.0, 0.0, 0.0, inv_m, inv_i)
			frow["fric"] = [nrow, mu]
			rows.append(frow)
	# grab: the grip toward the hands, the heading toward the player's
	if grabber != null and is_instance_valid(grabber):
		var gp := grip_point()
		var tgt := grip_target(grabber)
		var pv: Vector3 = grabber.get("velocity") if grabber.get("velocity") != null else Vector3.ZERO
		var gap := tgt - gp
		var fmax := 0.0 if overloaded() else st.f("grab_force") * dt
		var arm := gp - com
		arm.y = 0.0                                  # the hands push level: no pitching (the vehicle is never lifted)
		var fwd := _forward()
		var side := fwd.cross(Vector3.UP)
		var smax := 0.0 if overloaded() else st.f("grab_side_force") * dt
		for ax in [fwd, side]:
			var want: float = ax.dot(pv) + ax.dot(gap) * st.f("grab_gain")
			var lim := fmax if ax == fwd else smax
			rows.append(_row(arm, ax, want, -lim, lim, inv_m, inv_i))
		var pf := -grabber.global_basis.z
		pf.y = 0.0
		var yaw_err := _forward().signed_angle_to(pf.normalized(), Vector3.UP)
		var tmax := 0.0 if overloaded() else st.f("grab_torque") * dt
		rows.append(_arow(Vector3.UP, yaw_err * st.f("yaw_gain"), -tmax, tmax, inv_i))
		if fork != null:
			var target := clampf(rad_to_deg(yaw_err) * st.f("steer_gain"), steer_min, steer_max)
			var nd := move_toward(steer_deg, target, st.f("steer_speed") * dt)
			if not is_equal_approx(nd, steer_deg):
				set_steer(nd)
		if kind == "bicycle":
			var bmax := st.f("balance_torque") * dt
			rows.append(_arow(_forward(), roll() * st.f("balance_gain"), -bmax, bmax, inv_i))
		if _frame % 10 == 0 and capacity_kg > 0.0:
			load_kg()
	elif kind == "bicycle" and is_parked() and wheels_on and not tipping and _park_frames < PARK_FRAMES:
		# just parked: the bike leans onto its stand (a balanced bike would stand upright on two wheels forever)
		_park_frames += 1
		var lean := roll() * -_stand_side()
		var want := deg_to_rad(float(PsxProp.extra(root_node, "psx_parked_lean_deg", 5.0)))
		if lean < want - deg_to_rad(1.5):
			parking = true
			var pmax := PARK_TORQUE * dt
			rows.append(_arow(_forward(), PARK_RATE * _stand_side(), -pmax, pmax, inv_i))
	# solve
	for it in ITERATIONS:
		for row in rows:
			if row.has("fric"):
				var lim: float = row["fric"][0]["lam"] * row["fric"][1]
				row["lo"] = -lim
				row["hi"] = lim
			var vr: float = (row["lin"] as Vector3).dot(v) + (row["ang"] as Vector3).dot(w)
			var dl: float = row["eff"] * (row["bias"] - vr)
			var old: float = row["lam"]
			row["lam"] = clampf(old + dl, row["lo"], row["hi"])
			dl = row["lam"] - old
			v += (row["lin"] as Vector3) * (inv_m * dl)
			w += inv_i * ((row["ang"] as Vector3) * dl)
	# The vehicle's gravity is applied here (gravity_scale 0): the velocity read back is the real one and Jolt can
	# sleep the body (a force from this callback would keep it awake).
	var supported := s.get_contact_count() > 0 or wheels.any(func(x: Dictionary) -> bool: return x["contact"])
	var small := supported and grabber == null and not parking and v.length() < REST_V and w.length() < REST_W
	# still: small and not speeding up (a bike starting to tip over speeds up) for REST_FRAMES steps
	_still = _still + 1 if small and w.length() <= _prev_w + 1e-4 and v.length() <= _prev_v + 1e-4 else 0
	_prev_w = w.length()
	_prev_v = v.length()
	if _still >= REST_FRAMES:
		# at rest: hand it to Jolt (pads under the wheels, gravity on), so it sleeps and holds its loads stiffly
		s.linear_velocity = Vector3.ZERO
		s.angular_velocity = Vector3.ZERO
		_set_resting(true)
	else:
		s.linear_velocity = v
		s.angular_velocity = w
		if load_f != Vector3.ZERO and dt > 0.0:
			s.apply_central_force(-load_f / dt)
			s.apply_torque(-load_t / dt)
	_animate_wheels(s, dt)


## Rest: the wheel solver hands the vehicle to Jolt: a small pad box under each wheel touching the ground, gravity
## on (Jolt holds loads stiffly and sleeps the body). Off (moving, grabbed): the pads go, the solver carries it.
func _set_resting(on: bool) -> void:
	resting = on
	_still = 0
	prop.gravity_scale = 1.0 if on else 0.0
	for wh in wheels:
		var pad: CollisionShape3D = wh.get("pad")
		if pad == null:
			pad = _box("Collision_RestPad", Vector3(0.03, PAD_H, 0.03))
			wh["pad"] = pad
		pad.disabled = not (on and wh["contact"])
		if on and wh["contact"]:
			var wx := prop.body_xf(wh["node"])
			var axle := (wx.basis * (wh["axle"] as Vector3)).normalized()
			var down := prop.global_basis.inverse() * Vector3.DOWN
			var dn := (down - axle * axle.dot(down)).normalized()
			pad.transform = Transform3D(Basis(), wx.origin + dn * (float(wh["r"]) - PAD_H / 2.0))


func _row(r: Vector3, d: Vector3, bias: float, lo: float, hi: float, inv_m: float, inv_i: Basis) -> Dictionary:
	var ang := r.cross(d)
	var k := inv_m * d.dot(d) + ang.dot(inv_i * ang)
	return {"lin": d, "ang": ang, "eff": 1.0 / maxf(k, 1e-9), "bias": bias, "lo": lo, "hi": hi, "lam": 0.0}


func _arow(a: Vector3, bias: float, lo: float, hi: float, inv_i: Basis) -> Dictionary:
	var k := a.dot(inv_i * a)
	return {"lin": Vector3.ZERO, "ang": a, "eff": 1.0 / maxf(k, 1e-9), "bias": bias, "lo": lo, "hi": hi, "lam": 0.0}


## Wheels spin with the ground speed, swivel castors turn to trail behind their motion.
func _animate_wheels(s: PhysicsDirectBodyState3D, dt: float) -> void:
	var v := s.linear_velocity
	var w := s.angular_velocity
	var com := s.transform.origin + s.center_of_mass
	var rate := deg_to_rad(settings().f("castor_swivel_rate")) * dt
	for c in castors:
		if String(PsxProp.extra(c, "psx_castor", "")) != "swivel":
			continue
		var at := c.global_position
		var pv := v + w.cross(at - com)
		var lv := s.transform.basis.inverse() * pv
		if Vector2(lv.x, lv.z).length() < 0.05:
			continue
		var want := atan2(-lv.z, lv.x)                # the wheel (offset -x) trails behind the motion
		var cur := float(c.get_meta("psx_swivel", 0.0))
		var nv := cur + clampf(wrapf(want - cur, -PI, PI), -rate, rate)
		c.set_meta("psx_swivel", nv)
		var r: Transform3D = _rest[c]
		c.transform = Transform3D(r.basis * Basis(Vector3.UP, nv), r.origin)
	for wh in wheels:
		if not wh["contact"] or not wh.has("roll_dir"):
			continue
		var n3: Node3D = wh["node"]
		var at := n3.global_position
		var pv := v + w.cross(at - com)
		var speed := pv.dot(wh["roll_dir"])
		wh["spin"] = wrapf(float(wh["spin"]) + speed / float(wh["r"]) * dt, -TAU, TAU)
		wh["rolled"] = float(wh["rolled"]) + absf(speed) * dt
		var r: Transform3D = _rest[n3]
		n3.transform = Transform3D(r.basis * Basis(wh["axle"], -float(wh["spin"])), r.origin)


## The wheel spin angle (rad, wrapped) of wheel i.
func spin_of(i: int) -> float:
	return float(wheels[i]["spin"])


## How far wheel i has rolled on the ground (m, total; the spin is rolled / psx_wheel_r).
func rolled_of(i: int) -> float:
	return float(wheels[i]["rolled"])


## The swivel angle (rad) of castor c (tests).
static func swivel_of(c: Node3D) -> float:
	return float(c.get_meta("psx_swivel", 0.0))
