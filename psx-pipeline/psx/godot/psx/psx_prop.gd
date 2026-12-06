class_name PsxProp
extends RigidBody3D
## One asset of the pack as a physics prop (psx-pipeline).
## It builds its collision from the glTF extras (psx_collision, psx_collision_size,
## psx_collision_offset) and sets its materials for the lighting mode of the pack:
## per-vertex shading (hybrid, engine) or unshaded (painted), Nearest Mipmap filter,
## back faces culled. Use it in the game too, not only in the zoo, gym and museum.
## Multi-body assets (pipeline 1.20): a top-level GLB node with the extra psx_body = "separate" becomes its own
## PsxProp (a sibling RigidBody3D) with that node's own psx_collision and psx_mass; its mesh and children go with it.
## Unmarked nodes stay in this body exactly as before. If every top-level node is marked, this body takes the
## first one. All bodies of an asset share the asset origin (the GLB positions are kept); the split bodies join
## this body's parent at the end of the frame it entered the tree (split_bodies, bodies(); built at once).

@export var asset_scene: PackedScene
@export_enum("hybrid", "painted", "engine") var lighting: String = "hybrid"
@export var prop_mass: float = 0.3
@export var show_collision: bool = false
## Texture filter override for the museum (-1 = the pack default, Nearest Mipmap).
@export var filter_override: int = -1
## The player can aim at it, pick it up and open it. False for zoo exhibits.
@export var interactive: bool = true
## Family variant (soda can brand). Empty: the first variant in the glTF. Change it at run time with set_variant().
@export var variant: String = ""

## Stock (psx-pipeline 1.18, PsxStock.tag): an item stocked frozen on a shelf or peg hook. It wakes when hit
## (PsxStockPreset speeds) and keeps its price after it is knocked off. Vending lane cans and loose props: false.
var stock := false
## The price of a stock item in cents (-1 = not priced). The player sees price_text() when aiming at it.
var price := -1
## The brand title shown with the price ("Talkers").
var price_title := ""

## A part opened (open_part). loose_body is the new physics body of a detached part, else null.
signal part_opened(part: Node3D, loose_body: RigidBody3D)

var collision_info: Dictionary = {}
var visual: Node3D
var _casters: Array[Node3D] = []

## Multi-body assets (psx_body = "separate"): the GLB node this body was built from ("" = the whole asset).
var body_name := ""
## The other bodies split off this asset (built with it, added to this body's parent). Empty for one-body assets.
var split_bodies: Array[PsxProp] = []
## The body that built the asset (null on the main body itself).
var main_body: PsxProp
var _split_node: Node3D          # set on a split body before build: its content (instead of asset_scene)
var _hold_offset := Vector3.ZERO # the collision centre of a split body: the player holds it there, not at the asset origin
## The glTF extra that marks a top-level node as its own body, and its value.
const BODY_KEY := "psx_body"
const BODY_SEPARATE := "separate"

## A free hinge (psx_max - psx_min >= FREE_TURN degrees) with its pivot lower than CASTER_HEIGHT
## above the prop origin is a caster. Higher, it is a swivel (a chair seat).
const FREE_TURN := 359.0
const CASTER_HEIGHT := 0.15
## Friction of props with casters: they roll when the player pushes them.
const CASTER_FRICTION := 0.08

static var _material_cache: Dictionary = {}
static var _atlas_cache: Dictionary = {}
const ATLAS_SHADER := preload("res://psx/psx_atlas.gdshader")
const ATLAS_SHADER_UNSHADED := preload("res://psx/psx_atlas_unshaded.gdshader")


func _ready() -> void:
	if (asset_scene != null or _split_node != null) and visual == null:
		build()
	if not split_bodies.is_empty():
		_place_split.call_deferred()      # after the caller set this body's position (add_child, then position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for p in split_bodies:            # split bodies never placed in the tree would leak
			if is_instance_valid(p) and not p.is_inside_tree():
				p.free()


func build() -> void:
	if _split_node != null:
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
		visual.add_child(_split_node)     # keeps its GLB transform: the body origin is the asset origin
		body_name = String(_split_node.name)
		mass = maxf(prop_mass, 0.01)
		collision_info = PsxProp.node_collision(_split_node)
		_finish_build()
		return
	visual = asset_scene.instantiate() as Node3D
	add_child(visual)
	mass = maxf(prop_mass, 0.01)      # kits (gondola) have mass 0 in the pack: a body needs > 0
	PsxProp.fix_materials(visual, lighting, filter_override)
	if not PsxProp.family_meta(visual).is_empty():
		PsxProp.use_atlas_materials(visual, lighting)
		set_variant(variant)
	var marked := PsxProp.separate_nodes(visual)
	if marked.is_empty():
		collision_info = PsxProp.collision_meta(visual)
	else:
		_split(marked)
	_finish_build()


func _finish_build() -> void:
	var cs := PsxProp.make_shape(collision_info)
	if cs != null:
		add_child(cs)
		if show_collision:
			add_child(PsxProp.make_shape_preview(collision_info))
		if body_name != "":
			_hold_offset = cs.position
		for ex in collision_info.get("extra", []):
			var xs := PsxProp.make_shape(ex)
			xs.name = "Collision_%s" % ex["name"]
			add_child(xs)
			if show_collision:
				add_child(PsxProp.make_shape_preview(ex))
	_casters = parts_with_role("caster")
	set_physics_process(not _casters.is_empty())     # only casters need it: a shop full of props costs nothing
	if not _casters.is_empty():
		var pm := PhysicsMaterial.new()
		pm.friction = CASTER_FRICTION
		physics_material_override = pm
		angular_damp = 3.0


# ------------------------------------------------------------------ multi-body assets (psx_body, pipeline 1.20)
## The top-level nodes of an instantiated asset marked with the extra psx_body = "separate".
static func separate_nodes(v: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in v.get_children():
		if c is Node3D and String(PsxProp.extra(c, BODY_KEY, "")) == BODY_SEPARATE:
			out.append(c)
	return out


## One glTF extra of a node (the "extras" dictionary or one metadata entry per key), else fallback.
static func extra(n: Node, key: String, fallback = null):
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary and e.has(key):
			return e[key]
	return n.get_meta(key, fallback)


## The mass of a marked node (its psx_mass extra), else fallback.
static func node_mass(n: Node, fallback: float) -> float:
	var m = PsxProp.extra(n, "psx_mass", null)
	return float(m) if m != null else fallback


## The collision of one body node (its own psx_collision or the first one below it), placed by the node's
## transform inside the asset ("origin"). {} if it has none.
static func node_collision(n: Node3D) -> Dictionary:
	var info := PsxProp.collision_meta(n)
	if not info.is_empty():
		info["origin"] = n.transform
		for ex in info.get("extra", []):
			ex["origin"] = n.transform
	return info


## Split the marked nodes off into their own bodies. This body keeps the unmarked nodes, or the first marked
## node when every node is marked.
func _split(marked: Array[Node3D]) -> void:
	var own: Node3D = null
	var rest := visual.get_children().filter(func(c: Node) -> bool: return c is Node3D and not marked.has(c))
	if rest.is_empty():
		own = marked.pop_front()
	for n in marked:
		var p := PsxProp.new()
		p.name = "%s_%s" % [name, n.name]
		p.lighting = lighting
		p.filter_override = filter_override
		p.interactive = interactive
		p.show_collision = show_collision
		p.variant = variant
		p.freeze = freeze
		p.freeze_mode = freeze_mode
		p.prop_mass = PsxProp.node_mass(n, prop_mass)
		p.main_body = self
		visual.remove_child(n)
		p._split_node = n
		p.build()                          # built now (collider, mass, body_name): usable before it enters the tree
		split_bodies.append(p)
	if own != null:
		body_name = String(own.name)
		mass = maxf(PsxProp.node_mass(own, prop_mass), 0.01)
		collision_info = PsxProp.node_collision(own)
	else:
		collision_info = PsxProp.collision_meta(visual)


func _place_split() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for p in split_bodies:
		if is_instance_valid(p) and not p.is_inside_tree():
			p.transform = transform        # before add_child: same parent, so the GLB positions are kept
			parent.add_child(p)


## Every body of this asset: this one and the split bodies.
func bodies() -> Array[PsxProp]:
	var out: Array[PsxProp] = [self]
	for p in split_bodies:
		if is_instance_valid(p):
			out.append(p)
	return out


## Player hook: where the body origin goes so the hand holds it at its collision centre. One-body props: the hand.
func hold_target(hand: Vector3) -> Vector3:
	return hand - global_basis * _hold_offset


## The hover price line ("Talkers  $1.20"), or "" for an item without a price (loose props, vending cans).
func price_text() -> String:
	if not stock or price < 0:
		return ""
	return PsxStock.price_line(price_title if price_title != "" else variant, price)


## Collision values from the glTF extras. Godot imports glTF extras as node metadata:
## one "extras" dictionary, or one metadata entry for each key. Empty if none.
static func collision_meta(n: Node) -> Dictionary:
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary and e.has("psx_collision"):
			var info := {"shape": str(e["psx_collision"]), "size": e["psx_collision_size"], "offset": e["psx_collision_offset"]}
			var more := PsxProp._extra_shapes(e)
			if not more.is_empty():
				info["extra"] = more          # only assets with named extra shapes (a cap's brim) get the key
			return info
	if n.has_meta("psx_collision"):
		return {"shape": str(n.get_meta("psx_collision")), "size": n.get_meta("psx_collision_size"), "offset": n.get_meta("psx_collision_offset")}
	for c in n.get_children():
		var r := PsxProp.collision_meta(c)
		if not r.is_empty():
			return r
	return {}


## Further named shapes of the same node: psx_collision_<part> (shape), psx_collision_<part>_size and
## psx_collision_<part>_offset (a cap's brim box: psx_collision_brim). Each becomes one more CollisionShape3D
## named "Collision_<part>" on the same body.
static func _extra_shapes(e: Dictionary) -> Array:
	var out: Array = []
	for k in e:
		var key := String(k)
		if not key.begins_with("psx_collision_") or key.ends_with("_size") or key.ends_with("_offset"):
			continue
		var part := key.trim_prefix("psx_collision_")
		if not e.has(key + "_size"):
			continue
		out.append({"name": part, "shape": str(e[key]), "size": e[key + "_size"], "offset": e.get(key + "_offset", [0.0, 0.0, 0.0])})
	return out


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
	if info.has("origin"):                 # a body node of a multi-body asset: its transform inside the asset
		cs.transform = (info["origin"] as Transform3D) * cs.transform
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
	if info.has("origin"):
		mi.transform = (info["origin"] as Transform3D) * mi.transform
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


## The moving parts that Q opens and that are not open yet. Lifts, swivels and casters are not in
## this list: the player adjusts them (adjust_lift, turn_swivel), and casters follow the motion.
func closed_parts() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if visual != null:
		_find_parts(visual, out)
	return out


func _find_parts(n: Node, out: Array[Node3D]) -> void:
	if n != visual and n is Node3D and not PsxProp.part_meta(n).is_empty() and not n.get_meta("psx_opened", false) \
			and part_role(n as Node3D) == "":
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


# ------------------------------------------------------------------ adjustable parts (lifts, swivels, casters)
## The role of a moving part:
## - "lift": a slide along the Blender Z axis (a gas-lift post). adjust_lift moves it.
## - "swivel": a free hinge above CASTER_HEIGHT (a chair seat). turn_swivel turns it.
## - "caster": a free hinge below CASTER_HEIGHT. It turns to trail behind the motion of the prop.
## - "": a part that Q opens (open_part): caps, lids, doors, drawers.
func part_role(part: Node3D) -> String:
	var m := PsxProp.part_meta(part)
	if m.is_empty():
		return ""
	var kind := String(m.get("psx_interact", ""))
	var axis := String(m.get("psx_axis", "Z")).to_upper()
	if kind == "slide" and axis == "Z":
		return "lift"
	if kind == "hinge" and absf(float(m.get("psx_max", 0.0)) - float(m.get("psx_min", 0.0))) >= FREE_TURN:
		return "caster" if _height(part) < CASTER_HEIGHT else "swivel"
	return ""


## Height of the pivot of a part above the prop origin (Godot Y), from the local transforms.
func _height(part: Node3D) -> float:
	var t := Transform3D.IDENTITY
	var n: Node = part
	while n != null and n != visual and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t.origin.y


func parts_with_role(role: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if visual != null:
		_find_role(visual, role, out)
	return out


func _find_role(n: Node, role: String, out: Array[Node3D]) -> void:
	if n != visual and n is Node3D and part_role(n as Node3D) == role:
		out.append(n)
	for c in n.get_children():
		_find_role(c, role, out)


## The current value of an adjustable part: metres for a lift, degrees for a swivel. 0 = rest.
static func part_value(part: Node3D) -> float:
	return float(part.get_meta("psx_value", 0.0))


func _set_part(part: Node3D, v: float) -> void:
	var m := PsxProp.part_meta(part)
	if not part.has_meta("psx_rest"):
		part.set_meta("psx_rest", part.transform)
	var rest: Transform3D = part.get_meta("psx_rest")
	var axis := PsxProp.blender_axis(String(m.get("psx_axis", "Z")))
	if String(m.get("psx_interact", "")) == "slide":
		part.position = rest.origin + axis * v
	else:
		part.transform.basis = Basis(axis, deg_to_rad(v)) * rest.basis
	part.set_meta("psx_value", v)


## Raise (delta > 0) or lower each lift by delta metres, within psx_min..psx_max. True if a part moved.
func adjust_lift(delta: float) -> bool:
	var moved := false
	for p in parts_with_role("lift"):
		var m := PsxProp.part_meta(p)
		var old := PsxProp.part_value(p)
		var v := clampf(old + delta, float(m.get("psx_min", 0.0)), float(m.get("psx_max", 0.0)))
		if not is_equal_approx(v, old):
			_set_part(p, v)
			moved = true
	return moved


## Turn each swivel by delta degrees (free hinges have no limit). True if a part turned.
func turn_swivel(delta_deg: float) -> bool:
	var parts := parts_with_role("swivel")
	for p in parts:
		_set_part(p, fposmod(PsxProp.part_value(p) + delta_deg + 180.0, 360.0) - 180.0)
	return not parts.is_empty()


## Casters turn about their stem so that the wheel trails behind the motion (as real casters do).
func _physics_process(delta: float) -> void:
	if _casters.is_empty() or freeze:
		return
	var up := global_basis.y
	var v := linear_velocity - up * linear_velocity.dot(up)
	if v.length() < 0.05:
		return
	for c in _casters:
		var mi: MeshInstance3D = c as MeshInstance3D if c is MeshInstance3D else c.find_child("*", true, false) as MeshInstance3D
		if mi == null:
			continue
		var trail := mi.global_transform * mi.get_aabb().get_center() - c.global_position
		trail -= up * trail.dot(up)
		if trail.length() < 0.001:
			continue
		var ang := trail.signed_angle_to(-v, up)
		c.global_rotate(up, ang * minf(1.0, delta * 12.0))


# ------------------------------------------------------------------ family atlas (pipeline 1.11)
## The family data of the asset (glTF extras of the base mesh node): psx_family, psx_atlas_px, psx_cell_px
## and psx_variants {name: [u offset, v offset]} in glTF UV space. {} if the asset is not a family atlas.
static func family_meta(n: Node) -> Dictionary:
	if n == null:
		return {}
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary and e.has("psx_variants"):
			return e
	if n.has_meta("psx_variants"):
		return {"psx_family": n.get_meta("psx_family", ""), "psx_variants": n.get_meta("psx_variants")}
	for c in n.get_children():
		var r := PsxProp.family_meta(c)
		if not r.is_empty():
			return r
	return {}


## The variant names of this prop, in the order of the glTF (empty if it is not a family atlas).
func variants() -> PackedStringArray:
	var out := PackedStringArray()
	var fm := PsxProp.family_meta(visual)
	if not fm.is_empty():
		for k in (fm["psx_variants"] as Dictionary).keys():
			out.append(String(k))
	return out


## The UV offset of a variant, or null if the family has no such variant.
static func variant_offset(fm: Dictionary, vname: String):
	var vs: Dictionary = fm.get("psx_variants", {})
	if not vs.has(vname):
		return null
	var o = vs[vname]
	return Vector2(float(o[0]), float(o[1]))


## Show another variant: the same mesh, the texture offset to the cell of that variant. Works at run time.
## An empty name picks the first variant. Returns false for an unknown name or a prop that is not a family.
func set_variant(vname: String) -> bool:
	var fm := PsxProp.family_meta(visual)
	if fm.is_empty():
		return false
	if vname == "":
		var names := variants()
		if names.is_empty():
			return false
		vname = names[0]
	var off = PsxProp.variant_offset(fm, vname)
	if off == null:
		push_warning("PsxProp: %s has no variant '%s' (variants: %s)" % [self.name, vname, ", ".join(variants())])
		return false
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_instance_shader_parameter("cell_offset", off)
	variant = vname
	return true


## Replace the materials of a family asset with the shared atlas shader (one material for each atlas texture
## and lighting mode). The offset is per instance (cell_offset), so every variant shares this material.
static func use_atlas_materials(n: Node, mode: String) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for i in m3.mesh.get_surface_count():
			var src := m3.get_active_material(i) as BaseMaterial3D
			if src == null or src.albedo_texture == null:
				continue
			m3.set_surface_override_material(i, PsxProp.atlas_material(src.albedo_texture, mode))


static func atlas_material(tex: Texture2D, mode: String, use_custom: bool = false) -> ShaderMaterial:
	var key := "%d|%s|%s" % [tex.get_instance_id(), mode, use_custom]
	if not _atlas_cache.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = ATLAS_SHADER_UNSHADED if mode == "painted" else ATLAS_SHADER
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("use_custom", use_custom)
		_atlas_cache[key] = sm
	return _atlas_cache[key]
