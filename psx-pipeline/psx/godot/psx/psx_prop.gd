class_name PsxProp
extends RigidBody3D
## One asset of the pack as a physics prop (psx-pipeline).
## It builds its collision from the glTF extras (psx_collision, psx_collision_size,
## psx_collision_offset) and sets its materials for the lighting mode of the pack:
## per-vertex shading (hybrid, engine) or unshaded (painted), Nearest Mipmap filter,
## back faces culled. Use it in the game too, not only in the zoo, gym and museum.

@export var asset_scene: PackedScene
@export_enum("hybrid", "painted", "engine") var lighting: String = "hybrid"
@export var prop_mass: float = 0.3
@export var show_collision: bool = false
## Texture filter override for the museum (-1 = the pack default, Nearest Mipmap).
@export var filter_override: int = -1
## The player can aim at it, pick it up and open it. False for zoo exhibits.
@export var interactive: bool = true

## A part opened (open_part). loose_body is the new physics body of a detached part, else null.
signal part_opened(part: Node3D, loose_body: RigidBody3D)

var collision_info: Dictionary = {}
var visual: Node3D

static var _material_cache: Dictionary = {}


func _ready() -> void:
	if asset_scene != null and visual == null:
		build()


func build() -> void:
	visual = asset_scene.instantiate() as Node3D
	add_child(visual)
	mass = prop_mass
	PsxProp.fix_materials(visual, lighting, filter_override)
	collision_info = PsxProp.collision_meta(visual)
	var cs := PsxProp.make_shape(collision_info)
	if cs != null:
		add_child(cs)
		if show_collision:
			add_child(PsxProp.make_shape_preview(collision_info))


## Collision values from the glTF extras. Godot imports glTF extras as node metadata:
## one "extras" dictionary, or one metadata entry for each key. Empty if none.
static func collision_meta(n: Node) -> Dictionary:
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary and e.has("psx_collision"):
			return {"shape": str(e["psx_collision"]), "size": e["psx_collision_size"], "offset": e["psx_collision_offset"]}
	if n.has_meta("psx_collision"):
		return {"shape": str(n.get_meta("psx_collision")), "size": n.get_meta("psx_collision_size"), "offset": n.get_meta("psx_collision_offset")}
	for c in n.get_children():
		var r := PsxProp.collision_meta(c)
		if not r.is_empty():
			return r
	return {}


## Blender is Z up, Godot is Y up: the offset (x, y, z) becomes (x, z, -y).
static func _offset(info: Dictionary) -> Vector3:
	var o = info.get("offset", [0.0, 0.0, 0.0])
	return Vector3(float(o[0]), float(o[2]), -float(o[1]))


static func make_shape(info: Dictionary) -> CollisionShape3D:
	if info.is_empty():
		return null
	var size = info["size"]
	var cs := CollisionShape3D.new()
	match String(info["shape"]):
		"cylinder":
			var s := CylinderShape3D.new()
			s.radius = float(size[0]); s.height = float(size[1]); cs.shape = s
		"capsule":
			var s := CapsuleShape3D.new()
			s.radius = float(size[0]); s.height = float(size[1]); cs.shape = s
		"sphere":
			var s := SphereShape3D.new()
			s.radius = float(size[0]); cs.shape = s
		_:
			var s := BoxShape3D.new()
			s.size = Vector3(float(size[0]), float(size[2]), float(size[1])); cs.shape = s
	cs.position = PsxProp._offset(info)
	return cs


## A see-through copy of the collision shape (museum, debugging).
static func make_shape_preview(info: Dictionary) -> MeshInstance3D:
	var size = info["size"]
	var mi := MeshInstance3D.new()
	match String(info["shape"]):
		"cylinder", "capsule":
			var m := CylinderMesh.new()
			m.top_radius = float(size[0]); m.bottom_radius = float(size[0]); m.height = float(size[1]); m.radial_segments = 16
			mi.mesh = m
		"sphere":
			var m := SphereMesh.new()
			m.radius = float(size[0]); m.height = 2.0 * float(size[0]); mi.mesh = m
		_:
			var m := BoxMesh.new()
			m.size = Vector3(float(size[0]), float(size[2]), float(size[1])); mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 1.0, 0.4, 0.25)
	mat.no_depth_test = false
	mi.material_override = mat
	mi.position = PsxProp._offset(info)
	return mi


## Set the materials of the asset for its lighting mode. One material for each source material
## and mode (a cache), so the props of a family atlas still share one material.
static func fix_materials(n: Node, mode: String, filter: int = -1) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is BaseMaterial3D:
				var key := "%d|%s|%d" % [m.get_instance_id(), mode, filter]
				if not _material_cache.has(key):
					var d := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
					d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if filter < 0 else filter
					d.cull_mode = BaseMaterial3D.CULL_BACK
					d.roughness = 1.0
					d.metallic_specular = 0.0
					d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if mode == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
					_material_cache[key] = d
				mi.set_surface_override_material(i, _material_cache[key])
	for c in n.get_children():
		PsxProp.fix_materials(c, mode, filter)


# ------------------------------------------------------------------ moving parts (psx_interact)
## The psx_interact data of a node (glTF extras), or {} if it is not a moving part.
static func part_meta(n: Node) -> Dictionary:
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary and e.has("psx_interact"):
			return e
	if n.has_meta("psx_interact"):
		return {"psx_interact": n.get_meta("psx_interact"), "psx_axis": n.get_meta("psx_axis", "Z"),
			"psx_min": n.get_meta("psx_min", 0.0), "psx_max": n.get_meta("psx_max", 0.0)}
	return {}


## The moving parts of the asset that are not open yet.
func closed_parts() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if visual != null:
		_find_parts(visual, out)
	return out


func _find_parts(n: Node, out: Array[Node3D]) -> void:
	if n != visual and n is Node3D and not PsxProp.part_meta(n).is_empty() and not n.get_meta("psx_opened", false):
		out.append(n)
	for c in n.get_children():
		_find_parts(c, out)


## Blender axis name -> Godot local axis (Blender is Z up, Godot is Y up).
static func blender_axis(a: String) -> Vector3:
	match a.to_upper():
		"X": return Vector3.RIGHT
		"Y": return Vector3.FORWARD
		_: return Vector3.UP


## Open a moving part (the first closed part if part_name is empty). Use it with await.
## - detach (caps, lids): the part turns `turns` times and moves psx_max along its axis, then it
##   becomes its own RigidBody3D that falls, rolls and can be picked up. Returns that body.
## - hinge (doors): the part turns psx_max degrees about its axis. Returns null.
## - slide (drawers): the part moves psx_max along its axis. Returns null.
func open_part(part_name: String = "", turns: float = 1.25, time: float = 0.6) -> RigidBody3D:
	var part: Node3D = null
	for p in closed_parts():
		if part_name == "" or p.name == part_name:
			part = p
			break
	if part == null:
		return null
	part.set_meta("psx_opened", true)
	var m := PsxProp.part_meta(part)
	var kind := String(m.get("psx_interact", "detach"))
	var axis := PsxProp.blender_axis(String(m.get("psx_axis", "Z")))
	var amount := float(m.get("psx_max", 0.0))
	var b0 := part.transform.basis
	var p0 := part.position
	var hinge_step := func(t: float) -> void:
		part.transform.basis = Basis(axis, deg_to_rad(amount) * t) * b0
	var slide_step := func(t: float) -> void:
		part.position = p0 + axis * amount * t
	var detach_step := func(t: float) -> void:
		part.transform.basis = Basis(axis, TAU * turns * t) * b0
		part.position = p0 + axis * amount * t
	var step: Callable = detach_step
	if kind == "hinge":
		step = hinge_step
	elif kind == "slide":
		step = slide_step
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, time)
	await tw.finished
	if kind == "hinge" or kind == "slide":
		part_opened.emit(part, null)
		return null
	var body := _detach(part)
	part_opened.emit(part, body)
	return body


func _detach(part: Node3D) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = "%s_loose" % part.name
	body.mass = 0.01
	var aabb := AABB(Vector3(-0.02, 0, -0.02), Vector3(0.04, 0.02, 0.04))
	if part is MeshInstance3D:
		aabb = (part as MeshInstance3D).get_aabb()
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = max(aabb.size.x, aabb.size.z) * 0.5
	s.height = max(aabb.size.y, 0.005)
	cs.shape = s
	cs.position = aabb.get_center()
	body.add_child(cs)
	var gt := part.global_transform
	get_parent().add_child(body)
	body.global_transform = gt
	part.reparent(body, true)
	# The loose part does not hit its own bottle in the first moment.
	body.add_collision_exception_with(self)
	add_collision_exception_with(body)
	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.remove_collision_exception_with(self)
			remove_collision_exception_with(body))
	var up := global_basis.y
	body.linear_velocity = linear_velocity + up * 0.8 + global_basis.x * randf_range(-0.25, 0.25)
	body.angular_velocity = up * 10.0 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
	return body
