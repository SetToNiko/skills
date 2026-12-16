class_name PsxContainer
extends Node
## A container prop (psx-pipeline batch 7b; reusable for the fridge, the bike basket and the register drawer later).
## PsxProp adds it (internal child "Container") when a node of the asset has the glTF extra psx_container true; it
## drives its parent prop. Extras on that node: psx_capacity_l (litres of water), psx_spill_deg (tilt from upright
## where water pours out), psx_nest + psx_nest_offset (buckets stack inside each other), psx_mass_empty,
## psx_collision_parts (base + walls, open top: replaces the psx_collision shape so props go inside; an Array or a
## JSON string, as PsxCrate). A child mesh with psx_liquid_surface (+ psx_liquid_max_radius: its radius at the rim)
## is the water disc.
## - WATER (`water_l`): pour_at(hit, litres) adds water where a stream lands in the opening (PsxWaterStream pours the
##   tap's water_flow into whatever its ray hits: PsxBuildingTap.hit()). The disc rises with the level: the inner
##   wall is taken as a cone from the disc's authored radius at its authored height to psx_liquid_max_radius at the
##   rim; capacity_l fills it to the level that holds that volume (at most the rim). Mass = mass_empty + water x
##   water_density + the props riding inside. Tilted past spill_deg the water pours out at spill_rate .. spill_rate_max
##   (upside down) from the lowest point of the rim (particles in the pack palette colour "water") and the level drops.
##   Water stays while carried upright. When the container breaks (PsxProp.shatter) its water splashes out.
## - RIDE ALONG: loose props resting inside (centre in the inner volume, slower than ride_capture_speed relative to
##   it) are captured when the container is picked up or moves (faster than 0.15 m/s or 0.6 rad/s): frozen kinematic, a collision exception with
##   the container, re-placed with it each physics frame. They are let go (as normal bodies) when the container
##   sleeps again, and thrown loose (with its velocity) when it tips past spill_deg or a jolt exceeds ride_max_accel
##   (not while carried). The player takes one out with E (PsxProp.on_pickup -> release).
## - NESTING (psx_nest): a nesting container dropped onto another (base within nest_reach of its axis, between its
##   nest offset and its rim, both upright) snaps in at psx_nest_offset and rides with it (it stays nested at rest;
##   the colliders overlap, so the exception stays until the two have separated after a release). One per container.
## Preset: PsxContainerPreset (res://psx/presets/container.tres, live); the tap's flow: building preset water_flow.
## Idle costs nothing: the physics process runs while the container is awake, held or pouring.

const DEFAULT_PRESET := "res://psx/presets/container.tres"
const GROUP := "psx_containers"
## Physics frames between two looks for props to capture / a container to nest into.
const CHECK_EVERY := 6

signal level_changed(litres: float)
signal spilled(litres: float)
signal contents_changed(count: int)
## Game event (physics QA job 1): the water crossed a whole litre going up, or reached capacity (litres now).
signal filled(litres: float)

@export var preset: PsxContainerPreset
var prop: PsxProp
var node: Node3D                   ## the GLB node with psx_container
var capacity_l := 0.0
var spill_deg := 60.0
var nests := false
var nest_offset := 0.0
var mass_empty := 0.0
var water_l := 0.0
## The water disc (null if the asset has none).
var surface: MeshInstance3D
## The inner volume (body space): a prop whose centre is in it rides along.
var inner := AABB()
## The rim height and radius (body space).
var rim_y := 0.0
var rim_r := 0.0
## [{"body": RigidBody3D, "rel": Transform3D (body space), "nested": bool}]
var captured: Array = []
var held := false
var pour: CPUParticles3D
var _surf_xf := Transform3D.IDENTITY
var _surf_r0 := 0.1
var _surf_rmax := 0.14
var _surf_y0 := 0.0
var _vol: PackedFloat32Array = []  ## cumulative volume (L) at LEVELS steps from _surf_y0 to rim_y
const LEVELS := 32
var _frame := 0
var _prev_v := Vector3.ZERO
var _pouring := false


func settings() -> PsxContainerPreset:
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxContainerPreset
		if preset == null:
			preset = PsxContainerPreset.new()
	return preset


func setup(p: PsxProp) -> void:
	PsxEventBus.forward(self, PackedStringArray(["spilled", "contents_changed", "filled"]), p)
	prop = p
	settings()
	node = PsxProp.node_with(p.visual, "psx_container")
	if node == null:
		node = p.visual
	capacity_l = float(PsxProp.extra(node, "psx_capacity_l", 0.0))
	spill_deg = float(PsxProp.extra(node, "psx_spill_deg", 60.0))
	nests = bool(PsxProp.extra(node, "psx_nest", false))
	nest_offset = float(PsxProp.extra(node, "psx_nest_offset", 0.0))
	mass_empty = float(PsxProp.extra(node, "psx_mass_empty", p.mass))
	var nxf := p.body_xf(node)
	_build_parts(nxf)
	# the inner volume and the rim from the container mesh (its own surfaces, not the bail or the disc)
	var bb := AABB(Vector3(-0.1, 0, -0.1), Vector3(0.2, 0.2, 0.2))
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		bb = nxf * (node as MeshInstance3D).mesh.get_aabb()
	rim_y = bb.end.y
	rim_r = minf(bb.size.x, bb.size.z) / 2.0
	var c := bb.get_center()
	inner = AABB(Vector3(c.x - bb.size.x * 0.44, bb.position.y + 0.005, c.z - bb.size.z * 0.44),
		Vector3(bb.size.x * 0.88, bb.size.y + 0.045, bb.size.z * 0.88))
	# the water disc
	var s := PsxProp.node_with(node, "psx_liquid_surface")
	if s is MeshInstance3D:
		surface = s as MeshInstance3D
		_surf_xf = surface.transform
		_surf_r0 = maxf(0.005, (surface.mesh.get_aabb().size.x) / 2.0)
		_surf_rmax = float(PsxProp.extra(surface, "psx_liquid_max_radius", rim_r))
		_surf_y0 = p.body_xf(surface).origin.y
	_build_levels()
	pour = CPUParticles3D.new()
	pour.name = "Pour"
	pour.emitting = false
	pour.local_coords = false
	add_child(pour)
	add_to_group(GROUP)
	p.sleeping_state_changed.connect(_on_sleep)
	_apply_water()
	set_physics_process(true)


## psx_collision_parts (Blender axes, relative to the container node): replace the prop's main shape by the base
## and the walls (open top). Nothing to do without parts (a bowl keeps its cylinder; props rest on its top).
func _build_parts(nxf: Transform3D) -> void:
	var parts := PsxCrate.parts_of(PsxProp.extra(node, "psx_collision_parts", []))
	if parts.is_empty():
		return
	for ch in prop.get_children():
		if ch is CollisionShape3D and not String(ch.name).begins_with("Collision_"):
			prop.remove_child(ch)
			ch.free()
			break
	for pt in parts:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(pt["size"][0]), float(pt["size"][2]), float(pt["size"][1]))
		cs.shape = bs
		cs.transform = nxf * Transform3D(PsxFixture.part_basis(pt), PsxVending.b2g(pt["offset"]))
		cs.name = "Collision_%s" % pt.get("name", "part")
		prop.add_child(cs)
	prop.collision_info = {"shape": "parts", "count": parts.size()}


# ------------------------------------------------------------------ water
## The cumulative volume table: the inner wall a cone from the disc (radius _surf_r0 at _surf_y0) to the rim
## (_surf_rmax at rim_y).
func _build_levels() -> void:
	_vol.resize(LEVELS + 1)
	var span := maxf(rim_y - _surf_y0, 0.001)
	var acc := 0.0
	_vol[0] = 0.0
	for i in LEVELS:
		var ra := _radius_at(_surf_y0 + span * i / LEVELS)
		var rb := _radius_at(_surf_y0 + span * (i + 1) / LEVELS)
		acc += PI * (span / LEVELS) * (ra * ra + ra * rb + rb * rb) / 3.0 * 1000.0
		_vol[i + 1] = acc


func _radius_at(y: float) -> float:
	var t := clampf((y - _surf_y0) / maxf(rim_y - _surf_y0, 0.001), 0.0, 1.0)
	return lerpf(_surf_r0, _surf_rmax, t)


## The water level (body space y) for `litres`: capacity_l fills the cone to the level holding that volume, at most
## the rim (a shallow bowl's capacity reaches the rim).
func level_y(litres: float = -1.0) -> float:
	if litres < 0.0:
		litres = water_l
	if capacity_l <= 0.0 or _vol.is_empty():
		return _surf_y0
	var geo := minf(capacity_l, _vol[LEVELS]) * clampf(litres / capacity_l, 0.0, 1.0)
	var span := maxf(rim_y - _surf_y0, 0.001)
	for i in LEVELS:
		if geo <= _vol[i + 1]:
			var f := (geo - _vol[i]) / maxf(_vol[i + 1] - _vol[i], 0.000001)
			return _surf_y0 + span * (float(i) + f) / LEVELS
	return rim_y


## The water in it (litres).
func fill_level() -> float:
	return water_l


func fill_fraction() -> float:
	return water_l / capacity_l if capacity_l > 0.0 else 0.0


## Add water (litres; negative removes). Returns the amount taken (overflow past capacity is lost).
func add_water(litres: float) -> float:
	var before := water_l
	water_l = clampf(water_l + litres, 0.0, capacity_l)
	if not is_equal_approx(before, water_l):
		_apply_water()
		level_changed.emit(water_l)
		if water_l > before and (floorf(water_l) > floorf(before) or (water_l >= capacity_l - 0.0001 and before < capacity_l - 0.0001)):
			filled.emit(water_l)
	return water_l - before


## Pour `litres` into the container a stream lands in: `hit` is a ray result (PsxWaterStream.hit: "collider",
## "position"). The water goes in when the point lies inside the rim (a prop riding inside passes it on to its
## container) and the container is not tipped past its spill angle. Returns the litres taken.
static func pour_at(hit: Dictionary, litres: float) -> float:
	var col = hit.get("collider")                    # untyped: a freed collider must not be assigned to a typed var
	if col == null or not is_instance_valid(col) or not col is PsxProp:
		return 0.0
	var p := col as PsxProp
	var c := p.container
	if c == null and p.carrier != null and is_instance_valid(p.carrier):
		c = p.carrier
	if c == null or c.capacity_l <= 0.0:
		return 0.0
	var lp := c.prop.global_transform.affine_inverse() * (hit.get("position", c.prop.global_position) as Vector3)
	var nxf := c.prop.body_xf(c.node)
	var off := lp - nxf.origin
	if Vector2(off.x, off.z).length() > c.rim_r or c.tilt_deg() >= c.spill_deg:
		return 0.0
	return c.add_water(litres)


func _apply_water() -> void:
	update_mass()
	if surface == null:
		return
	surface.visible = water_l > 0.0005
	var y := level_y()
	var k := _radius_at(y) / _surf_r0
	var t := _surf_xf
	t.basis = _surf_xf.basis.scaled(Vector3(k, 1.0, k))
	t.origin = _surf_xf.origin + Vector3(0, y - _surf_y0, 0)
	surface.transform = t


## Mass = empty + water + the props riding inside.
func update_mass() -> void:
	var m := mass_empty + water_l * settings().f("water_density")
	for c in captured:
		if is_instance_valid(c["body"]):
			m += (c["body"] as RigidBody3D).mass
	prop.mass = maxf(m, 0.01)


## Tilt from upright (deg).
func tilt_deg() -> float:
	var up := (prop.global_basis * prop.body_xf(node).basis).y.normalized()
	return rad_to_deg(acos(clampf(up.dot(Vector3.UP), -1.0, 1.0)))


# ------------------------------------------------------------------ process
func _wake() -> void:
	set_physics_process(true)


func _on_sleep() -> void:
	if not prop.sleeping:
		_wake()


func on_pickup() -> void:
	held = true
	capture_contents()
	_wake()


func on_drop() -> void:
	held = false
	_prev_v = prop.linear_velocity
	_wake()


func _physics_process(delta: float) -> void:
	if prop == null or not is_instance_valid(prop) or prop.broken:
		set_physics_process(false)
		return
	_frame += 1
	var st := settings()
	var tilt := tilt_deg()
	# water pours out past the spill angle
	if water_l > 0.0 and tilt > spill_deg:
		var k := clampf((tilt - spill_deg) / maxf(1.0, 180.0 - spill_deg), 0.0, 1.0)
		var out := minf(water_l, lerpf(st.f("spill_rate"), st.f("spill_rate_max"), k) * delta)
		add_water(-out)
		spilled.emit(out)
		_pour(true)
	elif _pouring:
		_pour(false)
	# contents: thrown loose on a tip or a jolt, else kept in place
	var v := prop.linear_velocity
	var acc := (v - _prev_v).length() / maxf(delta, 0.0001)
	_prev_v = v
	if not captured.is_empty():
		if tilt > spill_deg:
			release_all(true, true)
		elif not held and not prop.freeze and acc > st.f("ride_max_accel"):
			release_all(true, false)
		else:
			place_captured()
	var moving := held or v.length() > 0.15 or prop.angular_velocity.length() > 0.6
	if _frame % CHECK_EVERY == 0 and not prop.freeze and not prop.sleeping and tilt < spill_deg * 0.5:
		if moving:
			capture_contents()                 # only a moving container takes its contents along (at rest they are loose)
		if nests and prop.carrier == null and not held:
			_try_nest()
	if not held and not _pouring and (prop.sleeping or prop.freeze):
		place_captured()
		if prop.sleeping:
			release_all(false, false)          # at rest: the contents are normal bodies again (nested ones stay)
		set_physics_process(false)


## Pour particles at the lowest point of the rim while pouring.
func _pour(on: bool) -> void:
	_pouring = on
	if on:
		var st := settings()
		var amount := maxi(1, int(round(st.f("spill_drops"))))
		if pour.amount != amount:
			pour.amount = amount
		if pour.mesh == null:
			var m := BoxMesh.new()
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.material = mat
			pour.mesh = m
			pour.lifetime = 0.6
			pour.spread = 15.0
			pour.gravity = Vector3(0, -9.8, 0)
			pour.initial_velocity_min = 0.3
			pour.initial_velocity_max = 0.8
		var bm := pour.mesh as BoxMesh
		bm.size = Vector3.ONE * st.f("spill_drop_size")
		(bm.material as StandardMaterial3D).albedo_color = PsxContainer.water_colour()
		var gb := prop.global_basis * prop.body_xf(node).basis
		var down := gb.inverse() * Vector3.DOWN
		var d := Vector2(down.x, down.z)
		d = d.normalized() if d.length() > 0.001 else Vector2(1, 0)
		var lip := prop.global_transform * (prop.body_xf(node) * Vector3(d.x * rim_r, rim_y, d.y * rim_r))
		pour.global_position = lip
		var out := (prop.global_basis * Vector3(d.x, 0, d.y)).normalized()
		pour.direction = (out + Vector3.DOWN * 0.5).normalized()
	pour.emitting = on


## The pack palette colour "water" (else the building preset's water colour).
static func water_colour() -> Color:
	var pal = PsxKit.manifest().get("pack", {}).get("palette", {})
	if pal is Dictionary and (pal as Dictionary).get("water") is Array:
		var w: Array = pal["water"]
		return Color(float(w[0]), float(w[1]), float(w[2]))
	return PsxTuning.snap(Color(0.66, 0.8, 0.9))


# ------------------------------------------------------------------ contents
## The bodies riding inside now.
func contents() -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for c in captured:
		if is_instance_valid(c["body"]):
			out.append(c["body"])
	return out


## What lies inside the inner box now (captured or loose; the wake rule's contents).
func inside() -> Array:
	var out: Array = contents()
	if prop == null or not prop.is_inside_tree():
		return out
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = inner.size
	q.shape = bs
	q.transform = prop.global_transform * Transform3D(Basis(), inner.get_center())
	var ex: Array[RID] = []
	for b in prop.bodies():
		ex.append(b.get_rid())
	q.exclude = ex
	var inv := prop.global_transform.affine_inverse()
	for h in prop.get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b = h.get("collider")
		if b is RigidBody3D and not out.has(b) and inner.has_point(inv * PsxContainer.centre_of(b)):
			out.append(b)
	return out


func nested() -> RigidBody3D:
	for c in captured:
		if c["nested"] and is_instance_valid(c["body"]):
			return c["body"]
	return null


## Capture the loose props resting inside (see the class comment). Returns how many were added.
func capture_contents() -> int:
	if not prop.is_inside_tree():
		return 0
	var st := settings()
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = inner.size
	q.shape = bs
	q.transform = prop.global_transform * Transform3D(Basis(), inner.get_center())
	q.collision_mask = prop.collision_mask
	var ex: Array[RID] = []
	for b in prop.bodies():
		ex.append(b.get_rid())
	q.exclude = ex
	var hits := prop.get_world_3d().direct_space_state.intersect_shape(q, 24)
	var n := 0
	var inv := prop.global_transform.affine_inverse()
	for h in hits:
		var b := h["collider"] as RigidBody3D
		if b == null or b.freeze or b.gravity_scale < 0.5 or _has(b) or b.collision_layer == 0:
			continue                               # frozen, held by the player (gravity off) or already inside
		if b is PsxProp and ((b as PsxProp).main_body == prop or prop.split_bodies.has(b)):
			continue
		if nests and b is PsxProp and (b as PsxProp).container != null and (b as PsxProp).container.nests:
			if (b as PsxProp).container.fits_into(self):
				b.sleeping = false
				(b as PsxProp).container._try_nest()   # a bucket on the rim nests, it is never ordinary content
			continue
		if not inner.has_point(inv * PsxContainer.centre_of(b)):
			continue
		if (b.linear_velocity - prop.linear_velocity).length() > st.f("ride_capture_speed"):
			continue
		capture(b, false)
		n += 1
	return n


## A body's collision centre (global).
static func centre_of(b: Node3D) -> Vector3:
	for c in b.get_children():
		if c is CollisionShape3D:
			return (c as CollisionShape3D).global_position
	return b.global_position


func _has(b: RigidBody3D) -> bool:
	for c in captured:
		if c["body"] == b:
			return true
	return false


## Take a body along: frozen kinematic, no collision with the container, placed with it. `nested` (a nesting
## container): snapped to psx_nest_offset on the axis, upright.
func capture(b: RigidBody3D, is_nested: bool) -> void:
	if _has(b):
		return
	var rel := prop.global_transform.affine_inverse() * b.global_transform
	if is_nested and b is PsxProp and (b as PsxProp).container != null:
		var nxf := prop.body_xf(node)
		var yaw := rel.basis.get_euler().y
		rel = Transform3D(Basis(Vector3.UP, yaw), nxf.origin + Vector3(0, (b as PsxProp).container.nest_offset_into(self), 0))
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.freeze = true
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	prop.add_collision_exception_with(b)
	b.add_collision_exception_with(prop)
	if b is PsxProp:
		(b as PsxProp).carrier = self
	captured.append({"body": b, "rel": rel, "nested": is_nested})
	b.global_transform = prop.global_transform * rel
	update_mass()
	contents_changed.emit(captured.size())
	_wake()


## The nest offset of this container inside `outer` (its own psx_nest_offset: how far it sits above the outer's
## base).
func nest_offset_into(_outer: PsxContainer) -> float:
	return nest_offset


## Keep the captured bodies in place (and their own contents: a nested bucket's props).
func place_captured() -> void:
	for c in captured:
		var b = c["body"]
		if is_instance_valid(b):
			(b as Node3D).global_transform = prop.global_transform * (c["rel"] as Transform3D)
			if b is PsxProp and (b as PsxProp).container != null:
				(b as PsxProp).container.place_captured()


## Let one body go (the player took it: E; or a release). `wake`: it moves on with the container's motion.
func release(b: RigidBody3D, wake: bool) -> void:
	for i in range(captured.size() - 1, -1, -1):
		if captured[i]["body"] != b:
			continue
		var was_nested: bool = captured[i]["nested"]
		captured.remove_at(i)
		if not is_instance_valid(b):
			continue
		if b is PsxProp:
			(b as PsxProp).carrier = null
		b.freeze = false
		if wake:
			b.linear_velocity = prop.linear_velocity + prop.angular_velocity.cross(b.global_position - prop.global_position)
			b.sleeping = false
		if was_nested or wake:
			_unhook_when_apart(b)              # overlapping (nested) or tumbling out: no collision until apart
		else:
			prop.remove_collision_exception_with(b)
			b.remove_collision_exception_with(prop)
	update_mass()
	contents_changed.emit(captured.size())


## Let every body go. `include_nested`: nested containers too (a tip).
func release_all(wake: bool, include_nested: bool) -> void:
	for c in captured.duplicate():
		if c["nested"] and not include_nested:
			continue
		release(c["body"], wake)


func _unhook_when_apart(b: RigidBody3D) -> void:
	var tree := prop.get_tree()
	if tree == null:
		return
	for i in 200:                                # at most 50 s
		await tree.create_timer(0.25).timeout
		if not is_instance_valid(b) or not is_instance_valid(prop):
			return
		if _has(b):
			return                                   # captured again: keep the exception
		var lp := prop.global_transform.affine_inverse() * PsxContainer.centre_of(b)
		if not inner.grow(0.15).has_point(lp) and prop.global_position.distance_to(b.global_position) > 0.25:
			break
	if is_instance_valid(b) and is_instance_valid(prop) and not _has(b):
		prop.remove_collision_exception_with(b)
		b.remove_collision_exception_with(prop)


## This container's base is where it nests into `outer`: within nest_reach of its axis, between its nest offset
## (- 6 cm) and its rim (+ 8 cm).
func fits_into(outer: PsxContainer) -> bool:
	var rel := outer.prop.global_transform.affine_inverse() * prop.global_transform
	var base := rel.origin - outer.prop.body_xf(outer.node).origin
	return Vector2(base.x, base.z).length() <= settings().f("nest_reach") and base.y >= nest_offset - 0.06 and base.y <= outer.rim_y + 0.08


## A nesting container looks for another one under it to nest into (see the class comment).
func _try_nest() -> void:
	if tilt_deg() > 20.0 or prop.linear_velocity.length() > 0.8 or prop.carrier != null:
		return
	for o in prop.get_tree().get_nodes_in_group(GROUP):
		var c := o as PsxContainer
		if c == null or c == self or not c.nests or c.prop == null or not is_instance_valid(c.prop) or c.prop.broken:
			continue
		if c.nested() != null or c.tilt_deg() > 20.0 or prop.bodies().has(c.prop):
			continue
		if not fits_into(c):
			continue
		release_all(false, false)
		c.capture(prop, true)
		return


## The container broke (PsxProp.shatter): the water splashes out, the contents fall.
func on_break(parent: Node, at: Vector3) -> void:
	if water_l > 0.0:
		var p := PsxImpact.splash(parent, at, PsxContainer.water_colour())
		if p != null:
			p.add_to_group("psx_water_splash")
		var w := water_l
		water_l = 0.0
		spilled.emit(w)
		level_changed.emit(0.0)
	release_all(true, true)
