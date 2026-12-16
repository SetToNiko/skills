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
## Families with several base meshes in one GLB (bottle: Bottle_Small / Bottle_Beer / Bottle_Large): the top-level GLB
## node to keep (the others are dropped; it stands at the prop origin). Empty: the node whose psx_variants holds
## `variant`, else the first. GLBs with one top-level node ignore it.
@export var form: String = ""
## Full or empty (impact system, containers): -1 = the glTF extra psx_full (default true), 0 = empty, 1 = full.
## With psx_mass_full / psx_mass_empty in the extras the mass follows it; a full one splashes psx_liquid_colour when it breaks.
@export_range(-1, 1, 1) var fill_state: int = -1:
	set(v):
		fill_state = v
		if visual != null:
			_apply_fill()
## Per-instance colour over an atlas texture (instance uniform tint_color; white = none). Alpha 0 (default) = the
## glTF extra psx_tints[variant] or psx_tint_default (per variant or one colour), else none. Every tint is an sRGB
## colour (as painted on the approved contact sheet: black reads black); _apply_tint converts it to linear before the
## shader multiplies (batch 7b fix: it was converted the wrong way and black crates looked grey).
## Only surfaces whose material has the extra psx_tint "instance" (or no psx_tint) take it; "none" (labels) do not.
@export var tint: Color = Color(1, 1, 1, 0):
	set(v):
		tint = v
		if visual != null:
			_apply_tint()

## Stock (psx-pipeline 1.18, PsxStock.tag): an item stocked frozen on a shelf or peg hook. It wakes when hit
## (PsxStockPreset speeds) and keeps its price after it is knocked off. Vending lane cans and loose props: false.
var stock := false
## The price of a stock item in cents (-1 = not priced). The player sees price_text() when aiming at it.
var price := -1
## The brand title shown with the price ("Talkers").
var price_title := ""

## Impact system (PsxImpact, S1): this prop's impact class (glTF extra psx_impact_class: "bottle_glass", "terracotta",
## "ceramic", "padlock" ...; "" = none). A loose (awake) prop measures its own new contacts (_integrate_forces) and
## routes them: to itself and to whatever it hit unless that is a loose prop too (which measures for itself).
var impact_class := ""
## Full (see fill_state).
var full := true
## The drink colour of a full container (psx_liquid_colour, per variant or one colour).
var liquid_colour := Color(0, 0, 0, 0)
## The crate (PsxCrate) holding this prop frozen in a slot; null when loose.
var crate: Node
## Broken (shatter() ran): the prop is gone, its shards and neck are in its parent.
var broken := false
## A broken prop's shards, its splash and its neck piece (null if none).
var shards: Array[RigidBody3D] = []
var neck: PsxProp
## Pre-cut break pieces (PsxBreakPieces: a node with psx_pieces, the bottle family): the chunk grouping and the break.
var pieces: PsxBreakPieces
## The chunks of the last break (pre-cut pieces) and the small bits.
var chunks: Array[PsxProp] = []
## The seed of the break-piece grouping (0 = a random one at creation, then stored here: the same prop breaks the
## same way, every prop differently).
@export var break_seed: int = 0
## Held by the player (on_pickup .. on_drop): contacts are not measured as impacts (it never breaks from a bump while
## held; the break key goes through the impact API). Playtest 1, I021.
var held := false
## A free direction out of a tight spot (global offset, m): on pick-up the prop first slides along it (a bottle up
## out of its crate slot, a fridge item forward out of its lane), then goes to the hand (hold_target).
var slide_out := Vector3.ZERO
var _slide_from := Vector3.INF
var _slide_t0 := 0
## Game event (physics QA run B, job 5): a prop with pre-cut pieces broke into its chunks (PsxProp list) and bits
## (RigidBody3D list); after `broke`.
signal broke_into(chunk_props: Array, bits: Array)
var _pre_v := Vector3.ZERO           # velocity before the last physics step (impact measure)
var _touching: Dictionary = {}       # contacts of the last step (collider id / shape -> true)
signal shattered(prop: PsxProp)
## Game events (physics QA job 1; also on PsxEvents): broke when it shatters (its impact class, the hit energy, the
## world point); picked_up / dropped / thrown by the player (PsxPlayer emits them on the prop).
signal broke(cls: String, energy: float, point: Vector3)
signal picked_up(by: Node)
signal dropped(by: Node, impulse: Vector3)
signal thrown(by: Node, velocity: Vector3)
## The surface of this prop for sounds (glTF extra psx_surface: "metal" for the keg; "" = none).
var surface := ""
## HOOK (sound later, batch 7b): every measured hit of a prop with a psx_surface (energy in joules, the other body).
## The keg's metal clang. Emitted after the physics step.
signal struck(energy: float, other: Object)

## Components built from the glTF extras (batch 7b), children of this body (null if the asset has none):
## PsxContainer (psx_container: water, ride-along contents, nesting), PsxCrush (psx_crush: lasting squash and dent),
## PsxBail (psx_interact "bail": carried hanging from the hand).
var container: PsxContainer
var crush: PsxCrush
## Crumple zones (physics QA job 3: psx_physics "crumple": boxes, keg, cans); replaces `crush` on those props.
var crumple: PsxCrumple
var bail: PsxBail
## Grab-and-push vehicle (psx_vehicle: the hand trolley, the bicycle; batch 7c), null if none. It owns every moving
## part of the asset (wheels, castors, fork, handle, kickstand, bell: part_role "vehicle", never opened or loose).
var vehicle: PsxVehicle
## The cash register behaviour (batch 7e: psx_shop_hook; PsxRegister), null if none.
var register: PsxRegister
## The container this prop rides in (PsxContainer.capture: frozen kinematic, placed with it), null when loose.
var carrier: PsxContainer
## Nodes swapped by deterioration (glTF extras psx_det_min / psx_det_max, or psx_deterioration_variant "a-b": the
## pot's Plant_Green / Plant_Wilted / Plant_Dead): the one whose range holds PsxTuning.deterioration is shown, live.
var det_nodes: Array[Node3D] = []
## A broken pot's soil clump (psx_soil_z; with its plant lying in it), null if none.
var soil: PsxProp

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
const ATLAS_SHADER_SURFACE := preload("res://psx/psx_atlas_surface.gdshader")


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
	_pick_form()
	add_child(visual)
	mass = maxf(prop_mass, 0.01)      # kits (gondola) have mass 0 in the pack: a body needs > 0
	PsxProp.fix_materials(visual, lighting, filter_override)
	if not PsxProp.family_meta(visual).is_empty():
		PsxProp.use_atlas_materials(visual, lighting)
		set_variant(variant)
	var marked := PsxProp.separate_nodes(visual)
	if marked.is_empty():
		collision_info = PsxProp.collision_meta(visual)
		if collision_info.is_empty() and _generic_parts():
			collision_info = PsxProp.parts_meta(visual)       # psx_collision_parts only (drain_grate: frame + bars)
		var own := PsxProp.top_mass(visual)
		if own > 0.0:
			mass = own                                  # the GLB's psx_mass wins over the manifest mass (batch 7d)
	else:
		_split(marked)
	_finish_build()


func _finish_build() -> void:
	if String(collision_info.get("shape", "")) == "parts" and collision_info.has("parts"):
		_add_parts(collision_info)
	var cs := PsxProp.make_shape(collision_info) if String(collision_info.get("shape", "")) != "parts" else null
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
	if PsxVehicle.is_vehicle(visual):
		mass = maxf(float(PsxProp.extras_value(visual, "psx_mass", mass)), 0.01)     # the vehicle's own psx_mass
	impact_class = String(PsxProp.extras_value(visual, "psx_impact_class", get_meta("psx_impact_class", "")))
	surface = String(PsxProp.extras_value(visual, "psx_surface", ""))
	max_contacts_reported = maxi(max_contacts_reported, 4)     # impact measure (contacts in _integrate_forces)
	for n in visual.find_children("*", "Node3D", true, false):
		if bool(PsxProp.extra(n, "psx_hidden", false)):
			(n as Node3D).visible = false      # hidden until something shows it (pre-cut break pieces)
	_apply_fill()
	_apply_tint()
	_build_components()

	PsxEventBus.forward(self)                 # every signal of the prop (and its subclass) on PsxEvents too
	if not _casters.is_empty():
		var pm := PhysicsMaterial.new()
		pm.friction = CASTER_FRICTION
		physics_material_override = pm
		angular_damp = 3.0


# ------------------------------------------------------------------ multi-body assets (psx_body, pipeline 1.20)
## A loose prop from one node (a MeshInstance3D with its glTF extras as the meta "extras": psx_collision*), with
## `mass_kg`; the node keeps its materials (already set for the pack) and becomes the prop's visual at the body
## origin. Built at once. The broken-off store-room padlock (PsxBuildingPiece.pop_padlock).
static func from_node(n: Node3D, mass_kg: float, mode: String = "hybrid") -> PsxProp:
	var p := PsxProp.new()
	p.lighting = mode
	p.prop_mass = mass_kg
	n.transform = Transform3D.IDENTITY
	p._split_node = n
	p.build()
	return p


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
	return n.get_meta(key) if n.has_meta(key) else fallback     # get_meta with a null default errors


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
	if bail != null:
		return bail.hold_target(hand)        # hangs from the hand by its bail
	if _slide_from != Vector3.INF:
		# playtest 1 (I021): out of a tight spot first (up out of a crate slot, forward out of a fridge lane)
		var goal := _slide_from + slide_out
		if global_position.distance_to(goal) < 0.02 or Time.get_ticks_msec() - _slide_t0 > 1000:
			_slide_from = Vector3.INF
			slide_out = Vector3.ZERO
		else:
			return goal
	return hand - global_basis * _hold_offset


## Player hook: is the prop still sliding out of its tight spot (crate slot, fridge lane) toward its free side?
func sliding_out() -> bool:
	return _slide_from != Vector3.INF


## Player hook (physics QA job 4): a prop carried by JOINTS (a bucket by its bail: PsxBail jointed) follows the hand
## through them; the player calls this each physics frame instead of driving its velocity. Returns the distance from
## its grip to the hand, or -1 when it is not carried by joints (the player drives it as usual).
func carry_by_joint(hand: Vector3, delta: float) -> float:
	if bail != null and bail.jointed and bail.held:
		return bail.carry(hand, delta)
	return -1.0


## Player hook: the heaviest this prop may be to be carried (kg). A container with a bail: its preset's carry_max
## (a full bucket); else the player's CARRY_MAX.
func carry_max() -> float:
	if vehicle != null:
		return 0.0                            # grabbed and pushed (PsxVehicle), never carried
	if bail != null and container != null:
		return container.settings().f("carry_max")
	if register != null:
		return register.settings().carry_max    # the 12 kg register is lifted
	return PsxPlayer.CARRY_MAX


## Player hook (Q14, physics QA 2026-12-16): the bodies that ride on this prop while the player holds or grabs it and
## must not touch him either: container contents (a bucket's cans, the bike basket), the hose segments behind a held
## nozzle. Collision children (crate bottles) are found by the player himself.
func attached_bodies() -> Array:
	var out: Array = []
	if bail != null and bail.bail_body != null and is_instance_valid(bail.bail_body):
		out.append(bail.bail_body)           # the jointed bail (no collision; listed for completeness)
	if container != null and is_instance_valid(container):
		out.append_array(container.contents())
	if vehicle != null and is_instance_valid(vehicle):
		for b in vehicle.load_bodies:
			if is_instance_valid(b):
				out.append(b)               # the trolley's deck load
	return out


## Player hook (batch 7e): E at a world point of this prop that one of its parts uses (the register's drawer), or Q
## anywhere (`any`). True if used (then E does not lift it).
func press_at(p: Vector3, any: bool = false) -> bool:
	if register != null and register.drawer != null and (any or register.on_drawer(p)):
		register.toggle()
		return true
	return false


## Player hook: the key hint for a world point of this prop ("" = the usual pick-up hint).
func aim_hint(p: Vector3) -> String:
	if register != null and register.drawer != null and register.on_drawer(p):
		return register.hint()
	return ""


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


## The psx_collision_parts boxes of an asset without psx_collision (batch 7d: the drain grate, 4 frame sides + 8
## bars, so small props fall through the slots): {"shape": "parts", "parts": [{name, size, offset, origin}], "count"},
## each box in Blender axes relative to its node (an Array, a Dictionary or a JSON string: PsxCrate.parts_of).
## {} if the asset has none (or only names: vehicles list node names there).
static func parts_meta(v: Node) -> Dictionary:
	var n := PsxProp.node_with(v, "psx_collision_parts")
	if n == null:
		return {}
	var parts: Array = []
	for pt in PsxCrate.parts_of(PsxProp.extra(n, "psx_collision_parts", [])):
		if pt is Dictionary and (pt as Dictionary).has("size") and (pt as Dictionary).has("offset"):
			parts.append({"name": String(pt.get("name", pt.get("part", "part"))), "size": pt["size"], "offset": pt["offset"],
				"basis": PsxFixture.part_basis(pt)})     # rot_deg [x, y, z] / rot_z (decision 33)
	if parts.is_empty():
		return {}
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != v:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return {"shape": "parts", "parts": parts, "count": parts.size(), "origin": xf}


func _add_parts(info: Dictionary) -> void:
	var xf: Transform3D = info.get("origin", Transform3D.IDENTITY)
	var k := 0
	for pt in info["parts"]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(pt["size"][0]), float(pt["size"][2]), float(pt["size"][1]))
		cs.shape = bs
		cs.transform = xf * Transform3D(pt.get("basis", Basis()), PsxVending.b2g(pt["offset"]))
		cs.name = "Part%d_%s" % [k, pt["name"]]
		add_child(cs)
		k += 1


## Plain props build their psx_collision_parts boxes here; classes that read the parts themselves do not (PsxVending:
## named glass / button boxes, PsxCrate: the interlock, a psx_container: the open top).
func _generic_parts() -> bool:
	return not (self is PsxVending or self is PsxCrate) and not bool(PsxProp.extras_value(visual, "psx_container", false))


## The psx_mass of the asset's first top-level node that has one (0 if none): the GLB's own mass (the export knows it;
## the 7d manifests carry placeholder masses).
static func top_mass(v: Node) -> float:
	for c in v.get_children():
		var m = PsxProp.extra(c, "psx_mass", null)
		if m != null and float(m) > 0.0:
			return float(m)
	return 0.0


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
## Surface layers: a material with a normal / ORM map or a library type (glTF extras psx_material_type(s)) keeps
## its maps (Nearest, the GLB repeat) and takes its numbers live from the material library (PsxMaterialLibrary);
## with a normal map it is shaded per pixel. Without them: roughness 1, specular 0, per-vertex, as before.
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
					if PsxProp.two_sided(m):
						d.cull_mode = BaseMaterial3D.CULL_DISABLED     # leaf cards, liquid discs (batch 7b)
						d.set_meta("psx_two_sided", true)
					d.roughness = 1.0
					d.metallic_specular = 0.0
					d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if mode == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
					PsxMaterialLibrary.setup(d, m, mode)    # surface layers: maps + library numbers (else unchanged)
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
	if visual != null and PsxVehicle.is_vehicle(visual):
		return "vehicle"                     # wheels, castors, fork, handle, kickstand, bell: PsxVehicle drives them
	if kind == "bail":
		return "bail"                        # carried by it (PsxBail), not opened
	if kind == "grab":
		return "grab"                        # taken in the hand by its owner (the hose nozzle: PsxHose), not opened
	if kind == "slide" and visual != null and PsxRegister.is_register(visual):
		return "register"                    # the cash drawer: E / Q toggles it (PsxRegister), not opened once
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
	return PsxProp.variant_list(PsxProp.family_meta(visual))


## The variant names of family data: psx_variants is {name: [u, v]} (cells, the whole mesh shifts) or a list of
## names (crates: the look is psx_tints + psx_label_offsets).
static func variant_list(fm: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var vs = fm.get("psx_variants", {})
	if vs is Dictionary:
		for k in (vs as Dictionary).keys():
			out.append(String(k))
	elif vs is Array:
		for k in vs:
			out.append(String(k))
	return out


## The UV offset of a variant, or null if the family has no such variant. A list of names takes the offset from
## psx_label_offsets (crates: only the label surface follows it, see atlas_material), else (0, 0).
static func variant_offset(fm: Dictionary, vname: String):
	var vs = fm.get("psx_variants", {})
	var o = null
	if vs is Dictionary:
		if not (vs as Dictionary).has(vname):
			return null
		o = vs[vname]
	elif vs is Array:
		if not (vs as Array).has(vname):
			return null
		var lo = fm.get("psx_label_offsets", {})
		o = lo.get(vname, [0.0, 0.0]) if lo is Dictionary else [0.0, 0.0]
	else:
		return null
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
	_apply_tint()
	return true


## Replace the materials of a family asset with the shared atlas shader (one material for each atlas texture
## and lighting mode). The offset is per instance (cell_offset), so every variant shares this material.
## A mesh with the extra psx_variant_material (cardboard boxes: "box_label") shifts only the surfaces of that
## material to the variant's cell; its other surfaces (the board) keep their UVs (offset off, as crate plastic).
static func use_atlas_materials(n: Node, mode: String) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var vmat := String(PsxProp.extra(m3, "psx_variant_material", ""))
		for i in m3.mesh.get_surface_count():
			var src := m3.get_active_material(i) as BaseMaterial3D
			if src == null or src.albedo_texture == null:
				continue
			var no_offset := vmat != "" and src.resource_name != vmat
			m3.set_surface_override_material(i, PsxProp.atlas_material(src.albedo_texture, mode, false, src, "instance" if no_offset else ""))


## The shared atlas material of texture `tex`. `src` (the pack material it replaces) brings its surface layers:
## with a normal map (lit modes) the per-pixel psx_atlas_surface.gdshader with its normal / ORM / emission maps
## and the live library numbers (PsxMaterialLibrary); else the per-vertex psx_atlas.gdshader as before.
## A ShaderMaterial as `src` (an atlas material already: museum MultiMesh) passes its maps on.
static func atlas_material(tex: Texture2D, mode: String, use_custom: bool = false, src: Material = null, tint_override: String = "") -> ShaderMaterial:
	var info := PsxMaterialLibrary.info_of(src)
	var surf := PsxMaterialLibrary.per_pixel(info, mode)
	var key := "%d|%s|%s|%s" % [tex.get_instance_id(), mode, use_custom, (src.get_instance_id() if src is BaseMaterial3D else 0) if not info.is_empty() else 0]
	if src is ShaderMaterial and not info.is_empty():
		key = "%d|%s|%s|%s" % [tex.get_instance_id(), mode, use_custom, str(info.get("normal")) + str(info.get("orm")) + str(info.get("types"))]
	# per-material flags (crates): alpha MASK -> scissor; extra psx_tint "instance" (no variant offset) / "none" (no tint)
	var clip := -1.0
	var tint_mode := ""
	if src is BaseMaterial3D and (src as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		clip = (src as BaseMaterial3D).alpha_scissor_threshold
	elif src is ShaderMaterial and (src as ShaderMaterial).shader != null and (src as ShaderMaterial).shader.code.contains("#define PSX_CLIP"):
		clip = float((src as ShaderMaterial).get_shader_parameter("alpha_clip"))
	var mex = src.get_meta("extras", {}) if src != null else {}
	if mex is Dictionary:
		var pt = (mex as Dictionary).get("psx_tint", "")
		tint_mode = pt if pt is String else ""          # a colour (the building awning's linear tint) is not a mode
	if src is ShaderMaterial:
		tint_mode = "none" if not bool((src as ShaderMaterial).get_shader_parameter("tint_on")) else ("instance" if not bool((src as ShaderMaterial).get_shader_parameter("offset_on")) else tint_mode)
	if tint_override != "":
		tint_mode = tint_override
	key += "|%.3f|%s" % [clip, tint_mode]
	if not _atlas_cache.has(key):
		var sm := ShaderMaterial.new()
		var sh: Shader = ATLAS_SHADER_UNSHADED if mode == "painted" else (ATLAS_SHADER_SURFACE if surf else ATLAS_SHADER)
		sm.shader = PsxProp.clip_shader(sh) if clip >= 0.0 else sh
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("use_custom", use_custom)
		sm.set_shader_parameter("offset_on", tint_mode != "instance")
		sm.set_shader_parameter("tint_on", tint_mode != "none")
		if clip >= 0.0:
			sm.set_shader_parameter("alpha_clip", clip)
		sm.set_meta("extras", mex if mex is Dictionary else {})
		if surf:
			if src is ShaderMaterial:
				sm.set_meta(PsxMaterialLibrary.META, info)
				PsxMaterialLibrary.setup(sm, sm, mode)
			else:
				PsxMaterialLibrary.setup(sm, src, mode)
		_atlas_cache[key] = sm
	return _atlas_cache[key]


static var _clip_shaders: Dictionary = {}


## The alpha-scissor variant of an atlas shader (#define PSX_CLIP; made once in code).
static func clip_shader(base: Shader) -> Shader:
	if not _clip_shaders.has(base):
		var sh := Shader.new()
		sh.code = base.code.replace("shader_type spatial;", "shader_type spatial;\n#define PSX_CLIP")
		_clip_shaders[base] = sh
	return _clip_shaders[base]


# ------------------------------------------------------------------ forms, fill, tint, hover name (S1, batch 7a)
## A glTF extra anywhere in the visual (the first node that has it), else fallback.
static func extras_value(n: Node, key: String, fallback = null):
	var r = PsxVending.extras_key(n, key)
	if r is Dictionary and (r as Dictionary).is_empty():
		return fallback
	return r


## A per-variant extra: a Dictionary {variant: value} gives this prop's variant's entry, anything else is the value.
func variant_value(key: String, fallback = null):
	var r = PsxProp.extras_value(visual, key, null)
	if r == null:
		return fallback
	if r is Dictionary:
		return (r as Dictionary).get(variant, fallback)
	return r


## Keep one form of a multi-mesh family GLB (see `form`).
func _pick_form() -> void:
	var roots: Array[Node3D] = []
	for c in visual.get_children():
		if c is Node3D and not String(c.name).begins_with("SOCKET"):
			roots.append(c)
	if roots.size() < 2:
		return
	var chosen: Node3D = null
	if form != "":
		for c in roots:
			if String(c.name) == form:
				chosen = c
	else:
		var fam := 0
		for c in roots:
			if not PsxProp.family_meta(c).is_empty():
				fam += 1
		if fam < 2:
			return                      # not a multi-mesh family: every root stays (kits, multi-body assets)
		var has_v := false
		for c in roots:
			var fm := PsxProp.family_meta(c)
			if fm.is_empty():
				continue
			var hv := variant != "" and PsxProp.variant_list(fm).has(variant)
			if chosen == null or (hv and not has_v):
				chosen = c                  # the first form with the variant (cardboard boxes: every form has every variant)
				has_v = hv
	if chosen == null:
		push_warning("PsxProp %s: no form '%s' in the GLB" % [name, form])
		return
	for c in roots:
		if c != chosen:
			visual.remove_child(c)
			c.free()
	chosen.position = Vector3.ZERO
	form = String(chosen.name)


## The top-level GLB nodes of a family that has several forms (empty for one form).
static func forms_of(scene: PackedScene) -> PackedStringArray:
	var out := PackedStringArray()
	if scene == null:
		return out
	var v := scene.instantiate()
	for c in v.get_children():
		if not PsxProp.family_meta(c).is_empty():
			out.append(String(c.name))
	v.free()
	return out if out.size() >= 2 else PackedStringArray()


## The mass and look of full / empty (fill_state, psx_full, psx_mass_full / psx_mass_empty, psx_liquid_colour).
func _apply_fill() -> void:
	full = bool(PsxProp.extras_value(visual, "psx_full", true)) if fill_state < 0 else fill_state == 1
	var mf = PsxProp.extras_value(visual, "psx_mass_full", null)
	var me = PsxProp.extras_value(visual, "psx_mass_empty", null)
	if mf != null and me != null:
		mass = maxf(float(mf) if full else float(me), 0.01)
	var lc = variant_value("psx_liquid_colour", null)
	liquid_colour = Color(float(lc[0]), float(lc[1]), float(lc[2])) if lc is Array and (lc as Array).size() >= 3 else Color(0, 0, 0, 0)
	if crate != null and is_instance_valid(crate) and crate.has_method("update_mass"):
		crate.update_mass()


func set_full(on: bool) -> void:
	fill_state = 1 if on else 0


## The per-instance tint on the atlas meshes (instance uniform tint_color).
func _apply_tint() -> void:
	var c := tint
	if c.a <= 0.0:
		var td = variant_value("psx_tints", null)          # per variant (crates), else the default
		if not (td is Array and (td as Array).size() >= 3):
			td = variant_value("psx_tint_default", null)
		if not (td is Array and (td as Array).size() >= 3):
			return                            # no tint: the meshes keep the shader default (white)
		c = Color(float(td[0]), float(td[1]), float(td[2]))
	if String(PsxProp.extras_value(visual, "psx_tint_space", "srgb")).to_lower() == "linear":
		c = c.linear_to_srgb()                # a linear Blender value (awning style): to the sRGB tint used below
	var lin := c.srgb_to_linear()             # sRGB tint -> linear: the shader multiplies in linear space
	lin.a = 1.0
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_instance_shader_parameter("tint_color", lin)
		_tint_standard(mi as MeshInstance3D, c)


## Standard (non-atlas) materials with the material extra psx_tint true (the bike's bike_frame_tinted): one copy per
## material and tint with albedo_color = the sRGB tint. albedo_color is a source_color: Godot converts it to linear
## before the multiply, exactly as the atlas shader's tint_color (tint_linear() is the multiplier, tests).
func _tint_standard(mi: MeshInstance3D, srgb: Color) -> void:
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i)
		if not m is BaseMaterial3D:
			continue
		var src: Material = m.get_meta("psx_tint_source", m)
		var e = src.get_meta("extras", {})
		if not (e is Dictionary and (e as Dictionary).get("psx_tint", false) is bool and bool((e as Dictionary).get("psx_tint", false))):
			continue
		var key := "%d|tint|%s" % [src.get_instance_id(), srgb.to_html(false)]
		if not _material_cache.has(key):
			var d := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
			d.albedo_color = Color(srgb.r, srgb.g, srgb.b, (src as BaseMaterial3D).albedo_color.a)
			d.set_meta("psx_tint_source", src)
			PsxMaterialLibrary.track(d)
			_material_cache[key] = d
		mi.set_surface_override_material(i, _material_cache[key])


## The linear colour a tinted standard material multiplies its texture by (albedo_color is sRGB), or white.
static func tint_linear(m: Material) -> Color:
	if m is BaseMaterial3D and m.has_meta("psx_tint_source"):
		return (m as BaseMaterial3D).albedo_color.srgb_to_linear()
	return Color.WHITE


## The English in-game name for the hover line (glTF extra psx_hover_name: one name or {variant: name}); "" if none.
func hover_name() -> String:
	if visual == null:
		return ""
	return String(variant_value("psx_hover_name", ""))


## Player hook: taking a prop out of its crate frees it from the slot.
func on_pickup() -> void:
	held = true
	if crate != null and is_instance_valid(crate) and crate.has_method("release"):
		crate.release(self)
	if slide_out != Vector3.ZERO:
		_slide_from = global_position         # hold_target: along slide_out first, then to the hand
		_slide_t0 = Time.get_ticks_msec()
	if carrier != null and is_instance_valid(carrier):
		carrier.release(self, false)          # taken out of a container
	if container != null:
		container.on_pickup()                 # the contents ride along
	if bail != null:
		bail.on_pickup()


## Broken (shattered): the prop is gone (its shards and pieces are in its parent).
func is_broken() -> bool:
	return broken


## Break it from code the way a hit does (the same path as the player's B: PsxImpact). True if something used it.
func apply_impact(energy: float, point: Vector3 = Vector3.INF, normal: Vector3 = Vector3.UP) -> bool:
	var p := global_position if point == Vector3.INF else point
	return PsxImpact.apply_impact(self, energy, p, normal)


## Player hook (PsxPlayer._brush_soft): the player stands on this prop (a crumpling prop takes his weight).
func stood_on(by: Node = null) -> void:
	if crumple != null:
		crumple.stood_on(by)


## Player hook: let go (dropped or thrown).
func on_drop(_impulse: Vector3 = Vector3.ZERO) -> void:
	held = false
	_slide_from = Vector3.INF
	slide_out = Vector3.ZERO
	if bail != null:
		bail.on_drop()
	if container != null:
		container.on_drop()


# ------------------------------------------------------------------ impact (PsxImpact, S1)
## Measure each NEW contact with the velocity from the step before it (E = 1/2 m v_n^2) and route it.
func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	if vehicle != null:
		vehicle.integrate(s)                  # wheels, grab, balance (before the impact measure reads the velocity)
	var n_c := s.get_contact_count()
	if n_c == 0 and _touching.is_empty():
		_pre_v = s.linear_velocity
		return
	var now := {}
	for i in n_c:
		var key := "%d/%d" % [s.get_contact_collider_id(i), s.get_contact_collider_shape(i)]
		if now.has(key):
			continue
		now[key] = true
		if not _touching.has(key) and not broken:
			_new_contact(s, i)
	_touching = now
	_pre_v = s.linear_velocity


func _new_contact(s: PhysicsDirectBodyState3D, i: int) -> void:
	if held:
		return                                 # playtest 1 (I021): a held prop never breaks (or breaks things) by contact
	var other: Object = s.get_contact_collider_object(i)
	if other == null or not is_instance_valid(other):
		return
	var nrm := s.get_contact_local_normal(i)          # out of the other body, toward this one
	var other_loose: bool = other is RigidBody3D and not (other as RigidBody3D).freeze
	var v_other := Vector3.ZERO
	if other is PsxProp and other_loose:
		v_other = (other as PsxProp)._pre_v
	elif other is RigidBody3D:
		v_other = (other as RigidBody3D).linear_velocity if other_loose else Vector3.ZERO
	else:
		v_other = s.get_contact_collider_velocity_at_position(i)
	var rel := _pre_v - v_other
	if rel.dot(nrm) >= 0.0:
		return                                         # not closing in
	var m := PsxImpact.reduced_mass(mass, (other as RigidBody3D).mass) if other_loose else mass
	var e := PsxImpact.energy(m, rel, nrm)
	if e < PsxImpact.MIN_ENERGY:
		return
	var at := s.get_contact_collider_position(i)
	var src: Node = self
	if surface != "":
		_struck.call_deferred(e, other)
	if _wants_impacts():
		_route.call_deferred({"collider": self, "shape": PsxImpact.shape_of(self, s.get_contact_local_shape(i)), "point": at,
			"normal": -nrm, "dir": -rel.normalized(), "energy": e, "source": other})
	if not (other is PsxProp and other_loose):
		_route.call_deferred({"collider": other, "shape": PsxImpact.shape_of(other, s.get_contact_collider_shape(i)), "point": at,
			"normal": nrm, "dir": rel.normalized(), "energy": e, "source": src})


func _struck(e: float, other: Object) -> void:
	struck.emit(e, other)


## Route a measured hit after the physics step (receivers add shards and props to the tree).
func _route(h: Dictionary) -> void:
	PsxImpact.hit(h)


## This prop takes hits on itself (it has an impact class; PsxCrate always).
func _wants_impacts() -> bool:
	return impact_class != "" or crush != null or crumple != null


## Receiver (PsxImpact.hit): a hit on this prop. A prop frozen in a crate passes it on to the crate (it cannot break
## until it wakes); a loose prop of a shattering class breaks when the hit is hard enough (h.break).
func take_impact(h: Dictionary) -> bool:
	if h.get("collider") != self or broken:
		return false
	if crate != null and is_instance_valid(crate):
		return bool(crate.take_impact(h))
	if freeze:
		return false
	if bool(h.get("break", false)) and PsxImpactPreset.SHATTER.has(impact_class):
		shatter(h)
		return true
	if crumple != null:
		var src = h.get("source")
		var area := -1.0 if bool(h.get("synthetic", false)) or not is_instance_valid(src) else crumple.contact_area(src, h.get("normal", Vector3.UP))
		return crumple.apply_impact(float(h.get("energy", 0.0)), h.get("point", global_position), h.get("normal", Vector3.UP), area)
	if crush != null:
		return crush.on_hit(h)                # a lasting dent (cardboard boxes)
	return false


## Break this prop: shards in its class style, a splash of the drink when full, the neck piece of a bottle
## (bottle_glass) as a small prop; the prop itself is freed. `h` = the hit (its dir picks the shard side).
func shatter(h: Dictionary = {}) -> void:
	if broken:
		return
	broken = true
	var parent := get_parent()
	var box := _local_box()
	var xf := global_transform * Transform3D(Basis(), box.get_center())
	var dir: Vector3 = h.get("dir", Vector3.DOWN)
	var gc = variant_value("psx_glass_colour", null)
	var col = Color(float(gc[0]), float(gc[1]), float(gc[2]), 0.8) if gc is Array and (gc as Array).size() >= 3 else null
	if impact_class == "terracotta":           # a pot: large curved pieces of its wall
		shards = PsxImpact.shell_shards(parent, global_transform, box, impact_class, -dir + Vector3.UP * 0.5,
			maxf(0.05, mass - PsxImpact.settings().f("terracotta_soil_mass")), get_instance_id())
	elif pieces != null and pieces.chunk_count() > 0:
		# pre-cut pieces (job 5): the planned chunks + bits_min..bits_max small bits in the prop's own glass colour
		var st := PsxImpact.settings()
		var rng := RandomNumberGenerator.new()
		rng.seed = break_seed
		var nbits := rng.randi_range(int(st.f("bits_min")), maxi(int(st.f("bits_min")), int(st.f("bits_max"))))
		var gcol := glass_colour()
		shards = PsxImpact.shatter_box(parent, xf, box.size, impact_class, -dir + Vector3.UP * 0.5, break_seed, gcol, nbits)
		var me = PsxProp.extras_value(visual, "psx_mass_empty", null)
		chunks = pieces.break_into(parent, float(me) if me != null else mass)
	else:
		shards = PsxImpact.shatter_box(parent, xf, box.size, impact_class, -dir + Vector3.UP * 0.5, get_instance_id(), col)
	if full and liquid_colour.a > 0.0:
		PsxImpact.splash(parent, xf.origin, liquid_colour)
	if container != null:
		container.on_break(parent, xf.origin)  # its water splashes out, its contents fall
	if impact_class == "bottle_glass" and chunks.is_empty():
		neck = _make_neck(parent)
	elif not chunks.is_empty():
		neck = _top_chunk()
	if PsxProp.extras_value(visual, "psx_soil_z", null) != null:
		soil = _make_soil(parent, dir)
	broke.emit(impact_class, float(h.get("energy", 0.0)), h.get("point", global_position))
	if not chunks.is_empty():
		broke_into.emit(chunks.duplicate(), shards.duplicate())
	shattered.emit(self)
	visible = false
	collision_layer = 0
	collision_mask = 0
	freeze = true
	queue_free()


## The chunk whose centre is highest (the neck of a bottle; null if none).
func _top_chunk() -> PsxProp:
	var best: PsxProp = null
	var by := -INF
	for c in chunks:
		var y := (c.get_meta("psx_chunk_top", 0.0) as float) if c.has_meta("psx_chunk_top") else PsxContainer.centre_of(c).y
		if y > by:
			by = y
			best = c
	return best


## The prop's own glass colour (shards and bits): the glTF extra psx_glass_colour (per variant or one), else its tint,
## else the most common colour of its variant's texture region (the mesh's UV bounds shifted by its cell offset),
## else the class default. Alpha 0.8.
func glass_colour() -> Color:
	var gc = variant_value("psx_glass_colour", null)
	if gc is Array and (gc as Array).size() >= 3:
		return Color(float(gc[0]), float(gc[1]), float(gc[2]), 0.8)
	if tint.a > 0.0:
		return Color(tint.r, tint.g, tint.b, 0.8)
	var c = _texture_colour()
	if c is Color:
		return Color((c as Color).r, (c as Color).g, (c as Color).b, 0.8)
	return PsxImpactPreset.SHARD_COLOURS.get(impact_class, Color(0.85, 0.93, 0.97, 0.45))


static var _tex_colours: Dictionary = {}


## The most common texel colour of the first visible atlas mesh's UV region at its cell offset (cached), or null.
func _texture_colour():
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or _hidden(m):
			continue
		var mat := m.get_active_material(0)
		var tex: Texture2D = null
		if mat is ShaderMaterial:
			tex = (mat as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
		elif mat is BaseMaterial3D:
			tex = (mat as BaseMaterial3D).albedo_texture
		if tex == null:
			continue
		var off = m.get_instance_shader_parameter("cell_offset")
		var o: Vector2 = off if off is Vector2 else Vector2.ZERO
		var key := "%d|%s|%s" % [tex.get_instance_id(), o, m.mesh.get_instance_id()]
		if _tex_colours.has(key):
			return _tex_colours[key]
		var img := tex.get_image()
		if img == null:
			return null
		if img.is_compressed():
			img.decompress()
		var uv: PackedVector2Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		if uv.is_empty():
			return null
		var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
		for u in uv:
			lo = lo.min(u + o); hi = hi.max(u + o)
		var w := img.get_width(); var h := img.get_height()
		var counts := {}
		var best := Color.WHITE; var bn := 0
		for y in range(clampi(int(lo.y * h), 0, h - 1), clampi(int(ceil(hi.y * h)), 1, h)):
			for x in range(clampi(int(lo.x * w), 0, w - 1), clampi(int(ceil(hi.x * w)), 1, w)):
				var px := img.get_pixel(x, y)
				if px.a < 0.5:
					continue
				var k := px.to_html(false)
				counts[k] = int(counts.get(k, 0)) + 1
				if counts[k] > bn:
					bn = counts[k]; best = px
		_tex_colours[key] = best if bn > 0 else null
		return _tex_colours[key]
	return null


## True when the mesh is under a hidden node of the visual (pre-cut pieces before the break).
func _hidden(m: Node) -> bool:
	var n := m
	while n != null and n != visual:
		if n is Node3D and not (n as Node3D).visible:
			return true
		n = n.get_parent()
	return false


## The meshes' bounds in body space.
func _local_box() -> AABB:
	var out := AABB()
	var first := true
	var inv := global_transform.affine_inverse()
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or det_nodes.has(m) or (container != null and m == container.surface) or _hidden(m):
			continue                               # the plant, the water disc and hidden pieces are not the body
		var bb := (inv * m.global_transform) * m.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out if not first else AABB(Vector3(-0.05, 0, -0.05), Vector3(0.1, 0.1, 0.1))


## The neck: the triangles above psx_neck_height (Blender z from the base; default neck_from x the height) as a
## loose prop with a cylinder collider, neck_mass_share of the empty mass.
func _make_neck(parent: Node) -> PsxProp:
	var st := PsxImpact.settings()
	var box := _local_box()
	var cut_h = PsxProp.extras_value(visual, "psx_neck_height", null)
	var cut := box.position.y + (float(cut_h) if cut_h != null else box.size.y * st.f("neck_from"))
	var inv := global_transform.affine_inverse()
	var am := ArrayMesh.new()
	var mats: Array = []
	var inst_off = null
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or _hidden(m):
			continue
		var to_body := inv * m.global_transform
		if inst_off == null:
			inst_off = m.get_instance_shader_parameter("cell_offset")
		for si in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				for k in v.size():
					idx.append(k)
			var st2 := SurfaceTool.new()
			st2.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tris := 0
			for t in range(0, idx.size() - 2, 3):
				var ok := true
				for j in 3:
					if (to_body * v[idx[t + j]]).y < cut - 0.0005:
						ok = false
				if not ok:
					continue
				tris += 1
				for j in 3:
					var k := idx[t + j]
					if not nn.is_empty():
						st2.set_normal((to_body.basis * nn[k]).normalized())
					if not uv.is_empty():
						st2.set_uv(uv[k])
					st2.add_vertex(to_body * v[k])
			if tris > 0:
				st2.commit(am)
				mats.append(m.get_active_material(si))
	if am.get_surface_count() == 0:
		return null
	for k in mats.size():
		am.surface_set_material(k, mats[k])
	var nb := am.get_aabb()
	var mi2 := MeshInstance3D.new()
	mi2.name = "Neck"
	mi2.mesh = am
	var c := nb.get_center()
	var r := maxf(nb.size.x, nb.size.z) / 2.0
	mi2.set_meta("extras", {"psx_collision": "cylinder", "psx_collision_size": [maxf(r, 0.005), maxf(nb.size.y, 0.01)],
		"psx_collision_offset": [c.x, -c.z, c.y]})
	var me = PsxProp.extras_value(visual, "psx_mass_empty", null)
	var p := PsxProp.from_node(mi2, maxf(0.01, (float(me) if me != null else mass) * st.f("neck_mass_share")), lighting)
	p.name = "%s_neck" % name
	if inst_off != null:
		mi2.set_instance_shader_parameter("cell_offset", inst_off)
	parent.add_child(p)
	p.global_transform = global_transform
	p.linear_velocity = linear_velocity * 0.3
	return p


# ------------------------------------------------------------------ components, deterioration swap, soil (batch 7b)
## A GLB material that stays double-sided: alpha-clip cards (alpha MASK with the material extra psx_alpha "clip":
## the pot's leaves) and liquid surfaces (material extra psx_liquid_surface) exported double-sided. Everything else is
## back-face culled (the pack rule; the shoe bow, MASK without extras, stays culled).
static func two_sided(m: Material) -> bool:
	if not m is BaseMaterial3D or (m as BaseMaterial3D).cull_mode != BaseMaterial3D.CULL_DISABLED:
		return false
	var ex = m.get_meta("extras", {})
	if not ex is Dictionary:
		return false
	return ((m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and String((ex as Dictionary).get("psx_alpha", "")) == "clip") \
		or bool((ex as Dictionary).get("psx_liquid_surface", false))


## The node (visual or below) whose glTF extras have `key` (null if none).
static func node_with(n: Node, key: String) -> Node3D:
	if n is Node3D and PsxProp.extra(n, key, null) != null:
		return n as Node3D
	for c in n.get_children():
		var r := PsxProp.node_with(c, key)
		if r != null:
			return r
	return null


## The transform of a node of the visual in this body's space.
func body_xf(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != self:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


func _build_components() -> void:
	det_nodes.clear()
	_find_det(visual)
	if not det_nodes.is_empty():
		apply_deterioration(PsxTuning.deterioration)
		var w := PsxTuning.watcher()
		if w != null and not w.deterioration_changed.is_connected(apply_deterioration):
			w.deterioration_changed.connect(apply_deterioration)
	if PsxVehicle.is_vehicle(visual) and vehicle == null:
		vehicle = PsxVehicle.new()
		vehicle.name = "Vehicle"
		add_child(vehicle, false, Node.INTERNAL_MODE_BACK)
	if PsxRegister.is_register(visual) and register == null:
		register = PsxRegister.new()      # batch 7e: the drawer (with its compartments) is the register's, not a PsxContainer
		register.name = "Register"
		add_child(register, false, Node.INTERNAL_MODE_BACK)
		register.setup(self)
	if bool(PsxProp.extras_value(visual, "psx_container", false)) and container == null and register == null:
		container = PsxContainer.new()
		container.name = "Container"
		add_child(container, false, Node.INTERNAL_MODE_BACK)
		container.setup(self)
	if container != null and not has_meta("psx_look_stocks"):
		PsxContentsWake.attach(self, container.inside)       # the container wake rule (physics QA run B)
	if PsxCrumple.wants(visual) and crumple == null:
		crumple = PsxCrumple.new()
		crumple.name = "Crumple"
		add_child(crumple, false, Node.INTERNAL_MODE_BACK)
		crumple.setup(self)
	if bool(PsxProp.extras_value(visual, "psx_crush", false)) and crush == null and crumple == null:
		crush = PsxCrush.new()
		crush.name = "Crush"
		add_child(crush, false, Node.INTERNAL_MODE_BACK)
		crush.setup(self)
	if vehicle != null and vehicle.prop == null:
		vehicle.setup(self)                   # after the container: the vehicle builds every shape (basket walls too)
	if PsxBreakPieces.wants(visual) and pieces == null:
		pieces = PsxBreakPieces.new()
		pieces.name = "BreakPieces"
		add_child(pieces, false, Node.INTERNAL_MODE_BACK)
		pieces.setup(self, break_seed)
		break_seed = pieces.seed
	var b := _find_bail(visual)
	if b != null and bail == null:
		bail = PsxBail.new()
		bail.name = "Bail"
		add_child(bail, false, Node.INTERNAL_MODE_BACK)
		bail.setup(self, b)


func _find_bail(n: Node) -> Node3D:
	if n != visual and n is Node3D and String(PsxProp.part_meta(n).get("psx_interact", "")) == "bail":
		return n as Node3D
	for c in n.get_children():
		var r := _find_bail(c)
		if r != null:
			return r
	return null


func _find_det(n: Node) -> void:
	if n != visual and n is Node3D and PsxProp.det_range(n).x >= 0.0:
		det_nodes.append(n as Node3D)
	for c in n.get_children():
		_find_det(c)


## The deterioration range of a swapped node: psx_det_min / psx_det_max, else psx_deterioration_variant "a-b";
## (-1, -1) if it has none.
static func det_range(n: Node) -> Vector2:
	var lo = PsxProp.extra(n, "psx_det_min", null)
	var hi = PsxProp.extra(n, "psx_det_max", null)
	if lo != null and hi != null:
		return Vector2(float(lo), float(hi))
	var dv = PsxProp.extra(n, "psx_deterioration_variant", null)
	if dv is String and (dv as String).contains("-"):
		var p := (dv as String).split("-")
		return Vector2(float(p[0]), float(p[1]))
	return Vector2(-1, -1)


## Show the swapped node whose range holds deterioration `d` (the upper end is open, except 1.0), hide the others.
func apply_deterioration(d: float) -> void:
	for n in det_nodes:
		if not is_instance_valid(n):
			continue
		var r := PsxProp.det_range(n)
		n.visible = d >= r.x and (d < r.y or (r.y >= 1.0 and d <= 1.0))


## The swapped node shown now (null if none).
func det_shown() -> Node3D:
	for n in det_nodes:
		if is_instance_valid(n) and n.visible:
			return n
	return null


## A broken pot's soil clump: a low cylinder of soil (psx_soil_z: the soil top above the base) lying on its side,
## with the swapped plant nodes in it (they keep swapping by deterioration). Mass and colour: impact preset
## terracotta_soil_mass / _colour.
func _make_soil(parent: Node, dir: Vector3) -> PsxProp:
	var st := PsxImpact.settings()
	var box := _local_box()
	var r := maxf(0.03, minf(box.size.x, box.size.z) * 0.5 * 0.82)
	var h := clampf(float(PsxProp.extras_value(visual, "psx_soil_z", 0.2)) * 0.45, 0.05, 0.12)
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 0.8
	cm.height = h
	cm.radial_segments = 8
	cm.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PsxTuning.snap(st.v("terracotta_soil_colour"))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if lighting == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	cm.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Soil"
	mi.mesh = cm
	mi.position = Vector3(0, h / 2.0, 0)
	var holder := Node3D.new()
	holder.name = "SoilClump"
	holder.add_child(mi)
	holder.set_meta("extras", {"psx_collision": "cylinder", "psx_collision_size": [r, h], "psx_collision_offset": [0.0, 0.0, h / 2.0]})
	var plants: Array[Node3D] = []
	for n in det_nodes:
		if is_instance_valid(n):
			var keep := n.visible
			n.get_parent().remove_child(n)
			n.transform = Transform3D(Basis(), Vector3(0, h * 0.8, 0))
			holder.add_child(n)
			n.visible = keep
			plants.append(n)
	var p := PsxProp.from_node(holder, st.f("terracotta_soil_mass"), lighting)
	p.name = "%s_soil" % name                # build() found the plants (det_nodes) and keeps them swapping
	p.add_to_group("psx_soil_clumps")
	parent.add_child(p)
	var side := dir - Vector3.UP * dir.dot(Vector3.UP)
	var axis := side.cross(Vector3.UP).normalized() if side.length() > 0.01 else Vector3.RIGHT
	var bas := Basis(axis, deg_to_rad(80.0))
	var centre := global_transform * Vector3(0, r + 0.02, 0)
	centre.y = global_position.y + r + 0.02
	p.global_transform = Transform3D(bas, centre - bas * Vector3(0, h / 2.0, 0))
	p.linear_velocity = linear_velocity * 0.3
	return p
