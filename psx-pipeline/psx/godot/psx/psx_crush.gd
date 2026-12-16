class_name PsxCrush
extends Node
## Lasting crush of a box-shaped prop (psx-pipeline batch 7b: cardboard boxes, glTF extra psx_crush true). A
## reusable component: PsxProp adds it (internal child "Crush") for an asset with psx_crush; it drives its parent.
## The same idea as the soft cap's lasting crush, in the vertex shader (psx_soft.gdshaderinc "box" mode,
## soft_dims.y = 2; no UV2 needed: the box mesh has extra loops so it has vertices to move):
## - LOAD: the weight resting on the top (the masses of the free bodies lying on it, plus what rests on them when
##   they are crushable too, or the contact impulses, whichever is larger) squashes the box for good from
##   load_start_kg to load_full_kg (squash_max of its height; a FULL box carries full_factor times more). The
##   squash only grows. The collision box loses the same height: a crushed box stacks lower.
## - DENT: a hit of at least dent_energy (the impact measure, 1/2 m v_n^2; the box measures its own contacts) leaves
##   a dent at the hit point, depth up to dent_max at dent_full_energy, radius dent_radius. One dent is kept (hits
##   at the same place add up, a deeper one elsewhere replaces it). B (synthetic 1000 J) dents fully.
## Preset: PsxCrushPreset (res://psx/presets/crush.tres, live). Idle costs nothing: the physics process runs only
## while the box is awake (after a contact or a wake) and stops when it sleeps.

const DEFAULT_PRESET := "res://psx/presets/crush.tres"
## After a wake: measure at least this long (s) before turning the process off again.
const AWAKE_S := 0.4

signal crushed(squash: float)
signal dented(depth: float)

@export var preset: PsxCrushPreset
var prop: PsxProp
## Lasting squash (fraction of the height lost).
var squash := 0.0
## The weight on top at the last measure (kg).
var load_kg := 0.0
## The dent: centre and direction into the box (body space), depth (m).
var dent_point := Vector3.ZERO
var dent_dir := Vector3.ZERO
var dent_depth := 0.0
var height := 0.0
var _shape: CollisionShape3D
var _size0 := Vector3.ZERO
var _pos0 := Vector3.ZERO
var _meshes: Array[MeshInstance3D] = []
var _until := 0.0


func settings() -> PsxCrushPreset:
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxCrushPreset
		if preset == null:
			preset = PsxCrushPreset.new()
	return preset


func setup(p: PsxProp) -> void:
	PsxEventBus.forward(self, PackedStringArray(), p)
	prop = p
	settings()
	for c in p.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			_shape = c
			break
	if _shape != null:
		_shape.shape = _shape.shape.duplicate()        # this box's own height
		_size0 = (_shape.shape as BoxShape3D).size
		_pos0 = _shape.position
	for m in p.visual.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(m as MeshInstance3D)
		height = maxf(height, (p.body_xf(m) * (m as MeshInstance3D).mesh.get_aabb()).end.y)
	if height <= 0.0:
		height = _size0.y
	p.contact_monitor = true
	p.max_contacts_reported = maxi(p.max_contacts_reported, 8)
	p.body_entered.connect(func(_b: Node) -> void: _wake())
	p.sleeping_state_changed.connect(func() -> void:
		if not prop.sleeping:
			_wake())
	_apply()
	_wake()


func _wake() -> void:
	_until = PsxSoftCap.now() + AWAKE_S
	set_physics_process(true)


## The top of the box now (body space y).
func top() -> float:
	return height * (1.0 - squash)


## The full collision box height now (m).
func box_height() -> float:
	return (_shape.shape as BoxShape3D).size.y if _shape != null else 0.0


## The squash a load of `kg` gives (lasting: only more than the current counts).
func squash_for(kg: float) -> float:
	var st := settings()
	var k := st.f("full_factor") if prop.full else 1.0      # psx_full / fill_state
	var k0 := st.f("load_start_kg") * k
	var k1 := maxf(k0 + 0.01, st.f("load_full_kg") * k)
	return clampf((kg - k0) / (k1 - k0), 0.0, 1.0) * st.f("squash_max")


func _physics_process(delta: float) -> void:
	if prop == null or not is_instance_valid(prop) or prop.freeze:
		set_physics_process(false)
		return
	load_kg = _measure_load(delta)
	var want := squash_for(load_kg)
	if want > squash + 0.0005:
		var st := settings()
		squash = minf(want, squash + st.f("squash_max") * delta / maxf(0.02, st.f("squash_time")))
		_apply()
		prop.sleeping = false
		crushed.emit(squash)
		_until = PsxSoftCap.now() + AWAKE_S
	if prop.sleeping and PsxSoftCap.now() > _until:
		set_physics_process(false)


## The weight on the top (kg): the free bodies lying on it (contact normal pointing down onto the top face) with
## what they carry when they are crushable boxes too, or the downward contact impulses there, the larger.
func _measure_load(delta: float) -> float:
	var ds := PhysicsServer3D.body_get_direct_state(prop.get_rid())
	if ds == null:
		return 0.0
	var inv := prop.global_transform.affine_inverse()
	var up := prop.global_basis.y.normalized()
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var by_mass := 0.0
	var by_imp := 0.0
	var seen := {}
	for i in ds.get_contact_count():
		var lp := inv * ds.get_contact_local_position(i)
		if lp.y < top() - 0.03:
			continue                                  # not on the top face
		var o := ds.get_contact_collider_object(i)
		by_imp += maxf(0.0, -ds.get_contact_impulse(i).dot(up)) / maxf(delta, 0.0001) / g
		if o is RigidBody3D and not seen.has(o) and ds.get_contact_local_normal(i).dot(up) < -0.5:
			seen[o] = true
			var rb := o as RigidBody3D
			if rb.freeze and not (rb is PsxProp and (rb as PsxProp).carrier != null):
				continue
			by_mass += rb.mass
			if rb is PsxProp and (rb as PsxProp).crush != null:
				by_mass += (rb as PsxProp).crush.load_kg
			elif rb is PsxProp and (rb as PsxProp).crumple != null:
				by_mass += (rb as PsxProp).crumple.load_kg
	return maxf(by_mass, by_imp)


## Receiver (PsxProp.take_impact): a hit on the box. True when it left a dent.
func on_hit(h: Dictionary) -> bool:
	var st := settings()
	var e := float(h.get("energy", 0.0))
	var e0 := st.f("dent_energy")
	if e < e0:
		return false
	var depth := clampf((e - e0) / maxf(0.1, st.f("dent_full_energy") - e0), 0.15, 1.0) * st.f("dent_max")
	var inv := prop.global_transform.affine_inverse()
	var pt := inv * (h.get("point", prop.global_position) as Vector3)
	var dir := (inv.basis * -(h.get("normal", Vector3.UP) as Vector3)).normalized()
	pt.y = pt.y / maxf(0.01, 1.0 - squash)             # the shader squashes y after placing the dent
	var r := st.f("dent_radius")
	if dent_depth > 0.0 and pt.distance_to(dent_point) < r:
		dent_depth = minf(st.f("dent_max") * 1.5, dent_depth + depth)
	elif depth > dent_depth:
		dent_point = pt
		dent_dir = dir
		dent_depth = depth
	else:
		return false
	_apply()
	dented.emit(dent_depth)
	return true


func _apply() -> void:
	if _shape != null:
		var bs := _shape.shape as BoxShape3D
		bs.size = Vector3(_size0.x, _size0.y * (1.0 - squash), _size0.z)
		_shape.position = Vector3(_pos0.x, _pos0.y - _size0.y * squash / 2.0, _pos0.z)
	var r := settings().f("dent_radius")
	for m in _meshes:
		m.set_instance_shader_parameter("soft_dims", Vector4(height, 2.0, 0.0, 0.0))
		m.set_instance_shader_parameter("soft_dent", Vector4(0, 0, 0, squash))
		m.set_instance_shader_parameter("soft_crush", Vector4(dent_dir.x, dent_dir.y, dent_dir.z, dent_depth))
		m.set_instance_shader_parameter("soft_flap", Vector4(dent_point.x, dent_point.y, dent_point.z, r))
