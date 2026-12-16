@tool
class_name PsxFixture
extends StaticBody3D
## A fixture of the asset pack (psx-pipeline; pack.json grid tier "fixture", manifest `tier` "fixture" and `static`
## not false): a STATIC body, not a prop. No RigidBody3D, the player cannot pick it up or push it; props rest on it.
## Collision: one box per psx_collision_parts entry of its GLB nodes (the wall shelf: 3 decks + 4 uprights, so crates
## and kegs sit on the decks and the space between them stays free), else the node's psx_collision box. Moving parts
## (psx_interact, psx_spin) have no box in the static body (see Behaviours).
## Grid: `grid_footprint` (manifest, from psx_grid_footprint: Blender x, y in metres) is the smallest grid-cell box
## around the model, from the mesh bounds' minimum corner (the shelf: 1.0 x 0.5 from its back-left corner). With
## `snap_to_grid` the fixture turns in 5 degree steps about every axis like the building kit pieces
## (PsxBuildingPiece.snap_basis, PsxBuilding.rotation_step_of: the pack's grid.rotation_step_deg) and keeps the
## minimum corner of its TURNED footprint box (the axis-aligned box around the 8 turned corners) on the `grid`
## (0.25 m, the pack's unit_m) in x and z whenever it moves (in its parent's space). Height is not snapped. At
## 0 / 90 / 180 / 270 degrees of yaw that is exactly the footprint (as before).
## Make one with PsxKit.fixture(asset) or add a PsxFixture node and set `asset` (manifest name); it shows and
## snaps in the editor too (@tool). The model and the boxes are internal children (not saved in the scene).
## `root_node` picks one GLB root node (the breaker_box GLB's "WallSwitch" stands on its own); empty = every root
## node that is not a wall switch (no psx_switch_group).
## Later (S8): the building-kit snapping tool reads footprint_box() for placement.
##
## Behaviours (step 6, from the glTF extras; the same code for the real GLB and the tests' synthetic modules):
## - Light fitting: each empty named SOCKET_light* (or with psx_light "omni") becomes an OmniLight3D (internal child)
##   with a PsxFlicker (light_preset, default res://psx/presets/fluorescent.tres). Meshes with psx_tube (0, 1, ...)
##   are the tubes: each tube surface with emission gets its OWN material copy (per tube and fitting), its glow
##   energy = the pack material library's emission (neon), flickering with the light. Decrepit: each fitting rolls
##   once (its `seed`) whether ONE tube is dead (dead_tube_chance): that tube's glow is 0 and the light energy is
##   multiplied by dead_tube_energy (0.5). Pristine the flicker is steady and does not run (no process).
##   Lit = `on` and the switch group's state (`switched`) and the power (powered()).
## - Switch groups: a light fitting is in the group "lights" (`switch_group`; "none" = no group). A fixture with a
##   psx_switch_group toggle (the wall switch) switches every light fitting of the same group, the same power source
##   (power_source(): the same building, or none) and the same `room`. While the power is off it does nothing.
## - Power: power_source() is the PsxBuilding the fixture is placed in (an ancestor), else the nearest building
##   whose bounds grown by the preset's building_reach (1 m) contain the fixture (PsxBuilding.power_of; resolved
##   once, one frame after _ready). Its `powered` (signal power_changed) powers the lights, the switch and the dial.
##   No building: the fixture's own power (a breaker lever then switches only its own fixture).
## - Breaker: a toggle with psx_power_main (the breaker lever) calls toggle_power(): PsxBuilding.set_powered (signs,
##   fittings, switches, dials of that building). The lever shows psx_max = on, psx_min = off, also when the power
##   changes elsewhere. HOOK (step 9, impact class "breaker_box", 80 J, sparks): break_power() cuts the power for
##   good (the lever does nothing, `broken`); the impact system calls it for a hard hit on a box whose meta
##   psx_impact_class is "breaker_box" (from the glTF extra psx_impact_class), and adds the sparks there.
## - Hinge (psx_interact "hinge": the breaker lid 0..110 deg) and toggle parts: PsxFixturePart bodies (E / Q).
## - Spin (psx_spin: the meter dial, about its psx_axis): turns at the preset's dial_speed while powered (process
##   only then).
## Batch 7e (the shop counter, the drinks fridge; the same extras work on any fixture):
## - psx_collision_parts may be an Array, a Dictionary or a JSON string (PsxCrate.parts_of); an entry's "rot_z" turns
##   its box about the vertical axis (degrees, Blender Z = Godot Y; the counter corner's 45 deg boxes). Meshes under a
##   moving part (the fridge door's glass) have no box in the static body: they move with the part (its body).
## - Holders (PsxHolder): each node with psx_container (the counter's wire baskets: psx_inner_size) and, with lane
##   stock, the cavity around the lanes; holders() / holder_at(point); contents() = what lies in it.
## - Lane stock (PsxLanes, internal child "Lanes"): SOCKET_lane_* empties with psx_lane_family get frozen props of the
##   real families at the end of the first frame (after the fixture has its place); they can be taken while the
##   self-closing door is open or its glass is broken (lanes_open()).
## - A strip light (a mesh with psx_light "strip": the fridge's inside light) is an OmniLight3D at the mesh centre
##   with a PsxFlicker of its psx_flicker_preset (res://psx/presets/<name>.tres, e.g. "fluorescent"); energy and
##   range from the preset's "Strip light" group. It is not in a switch group (only SOCKET_light fittings are).
## - Power consumers (psx_power_consumer on any node): every emissive material of the fixture gets an own copy
##   (PsxMaterialLibrary.own_emissive) whose glow = PsxMaterialLibrary.glow_energy (neon) while powered, 0 without
##   power (the fridge's クーカコーラ header and strip). They flicker with the strip light.
## - A hinge part with psx_self_close (the fridge door) opens on E at door_speed and swings shut by itself after
##   self_close_delay (PsxFixturePart). Its boxes are its psx_collision_parts (door space) and a box for each mesh
##   under it with psx_impact_class (the glass; meta psx_kid). A hit on that box at or above the class's break energy
##   (tempered 60 J pristine; B = 1000 J anywhere on the door) breaks it: break_glass() hides the pane, turns its box
##   off, throws the shards (PsxImpact.shatter_box: tempered cubes) on the hit side and frees the lane stock.
##   restore_glass() puts it back. Signal glass_broken.
## - psx_footprint_rect [x, y, w, d] (Blender axes) on the root, when present, is the footprint (the fridge keeps
##   0.15 m swing room on its hinge side inside its 0.75 x 0.75 footprint), else mesh bounds min + grid_footprint.
## - chain_end(): the transform (fixture space) of the empty with psx_chain_end (counter modules: SOCKET_end);
##   PsxCounter places the next module there.
## Settings: `preset` (PsxFixturePreset, default res://psx/presets/fixture.tres: part speeds, dial, building reach,
## self-closing doors, strip light), `light_preset` (PsxFluorescentPreset). Tests set `asset_scene` (a synthetic
## module set; empty = the manifest GLB).

signal glass_broken(part: PsxFixturePart, kid: String)
signal glass_restored
## Game events (physics QA job 1): the breaker box broke (a hard hit) and was restored; the building power it switches
## is PsxBuilding.power_changed.
signal power_broke()
signal power_restored()

const GROUP := "psx_fixtures"
const PRESET_PATH := "res://psx/presets/fixture.tres"
const LIGHT_PRESET_PATH := "res://psx/presets/fluorescent.tres"
## The switch group of a light fitting when `switch_group` is empty.
const DEFAULT_SWITCH_GROUP := "lights"
## A basket holder reaches this far above the rim (m), like PsxContainer's inner box.
const HOLDER_RIM := 0.045

## The manifest asset (name). Set it before the node enters the tree.
@export var asset: String = ""
## The GLB root node to show ("WallSwitch"). Empty: every root node without psx_switch_group.
@export var root_node: String = ""
## Snap the turned footprint box to the grid and the rotation to rotation steps (5 deg) whenever the fixture moves.
@export var snap_to_grid: bool = true
## The grid in metres (the pack's grid unit_m).
@export_range(0.05, 1.0, 0.05) var grid: float = 0.25

@export_group("Behaviour")
## A light fitting: on (its own switch; the wall switch and the power must be on too).
@export var on: bool = true:
	set(v):
		on = v
		if is_inside_tree():
			update_power()
## The switch group (a light fitting joins it, a wall switch switches it). Empty: the GLB's psx_switch_group, else
## "lights" for a light fitting. "none": no group.
@export var switch_group: String = ""
## A scope inside the building: a wall switch switches only the fittings with the same room.
@export var room: String = ""
## 0 = a random seed (flicker and dead tube differ per fitting).
@export var seed: int = 0
## Part speeds, the dial, the building reach. Empty: res://psx/presets/fixture.tres (shared, live).
@export var preset: PsxFixturePreset
## The light and flicker of a light fitting. Empty: res://psx/presets/fluorescent.tres (shared, live).
@export var light_preset: PsxFluorescentPreset

## Tests: the GLB scene to use (a synthetic module set). Null: the manifest asset's GLB.
var asset_scene: PackedScene
## The footprint in metres (Godot x, z); from the manifest grid_footprint. ZERO: the mesh bounds.
var grid_footprint := Vector2.ZERO
var lighting := "hybrid"
var visual: Node3D
## The light fitting's lights (OmniLight3D at the SOCKET_light sockets) and their flickers.
var lights: Array[OmniLight3D] = []
var flickers: Array[PsxFlicker] = []
## The tubes: [{"index" (psx_tube), "mesh", "materials": [own copies with emission], "base": [library energy]}].
var tubes: Array = []
## The dead tube's psx_tube index (-1: none).
var dead_tube := -1
## The moving parts (lid, lever, switch).
var parts: Array[PsxFixturePart] = []
## The spinning nodes (meter dial): [{"node", "rest" (Basis), "axis", "angle"}].
var spinners: Array = []
## The state of this fixture's switch group (set by a wall switch).
var switched := true
## A wall switch: its state (on = its group's fittings lit).
var switch_on := true
## The building that powers it (resolved one frame after _ready; null: its own power).
var building: PsxBuilding
## Broken by an impact (step 9 hook, break_power): no power, the lever does nothing.
var broken := false
## The holders (PsxHolder: baskets, the cavity).
var holders: Array[PsxHolder] = []
## Lane stock (null: none).
var lanes: PsxLanes
## The power-consumer glow materials (own copies) and their library energy.
var glows: Array[BaseMaterial3D] = []
## Lights by kind: "omni" (SOCKET_light) or "strip" (psx_light strip), same order as `lights`.
var light_kinds: PackedStringArray = []
## A power consumer (psx_power_consumer on any node): the glows go dark without power.
var consumer := false
## The shards of broken glass (removed by restore_glass).
var shard_nodes: Array[RigidBody3D] = []
## Broken panes: [part, kid name].
var broken_panes: Array = []
var _own_power := true
var _resolved := false
var _bounds := AABB()
var _snapping := false
var _footprint_rect := PackedFloat32Array()
var _roll := 1.0
var _roll_tube := 0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if visual == null:
		build()
	set_notify_local_transform(true)
	if not Engine.is_editor_hint():
		PsxEventBus.forward(self)          # glass, power events on PsxEvents (QA job 1)
	snap()
	set_process(false)
	update_power()
	if Engine.is_editor_hint():
		return
	var w := PsxTuning.watcher()
	if w != null and not w.deterioration_changed.is_connected(_on_deterioration):
		w.deterioration_changed.connect(_on_deterioration)
	for r in [settings(), lights_settings(), PsxMaterialLibrary.lib()]:
		if r != null and not (r as Resource).changed.is_connected(update_power):
			(r as Resource).changed.connect(update_power)
	_resolve.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and not _snapping and visual != null:
		snap()


func settings() -> PsxFixturePreset:
	if preset == null:
		preset = PsxTuning.live(PRESET_PATH) as PsxFixturePreset
	return preset


func lights_settings() -> PsxFluorescentPreset:
	if light_preset == null:
		light_preset = PsxTuning.live(LIGHT_PRESET_PATH) as PsxFluorescentPreset
	return light_preset


## Load the GLB of `asset`, fix its materials for the pack, make the boxes and the behaviours.
func build() -> void:
	var a := PsxKit.asset(asset)
	if a.is_empty() and asset_scene == null:
		push_warning("PsxFixture %s: no asset '%s' in the manifest" % [name, asset])
		return
	lighting = String(a.get("lighting", "hybrid"))
	var ps := asset_scene if asset_scene != null else load(String(a["glb"])) as PackedScene
	if ps == null:
		return
	visual = ps.instantiate() as Node3D
	visual.name = "Visual"
	_pick_roots()
	var fp = a.get("grid_footprint")
	if root_node != "":
		fp = null                                  # one root node: its own bounds
	elif fp == null:
		for c in visual.get_children():          # no manifest entry (tests): the root node's psx_grid_footprint
			var e = c.get_meta("extras", {})
			if e is Dictionary and (e as Dictionary).has("psx_grid_footprint"):
				fp = e["psx_grid_footprint"]
				break
	if fp is Array and (fp as Array).size() >= 2:
		grid_footprint = Vector2(float(fp[0]), float(fp[1]))
	_footprint_rect = PackedFloat32Array()
	if root_node == "":
		for c in visual.get_children():
			var e = c.get_meta("extras", {})
			if e is Dictionary and (e as Dictionary).get("psx_footprint_rect") is Array and ((e as Dictionary)["psx_footprint_rect"] as Array).size() >= 4:
				for k in 4:
					_footprint_rect.append(float(e["psx_footprint_rect"][k]))
				break
	add_child(visual, false, Node.INTERNAL_MODE_BACK)
	PsxProp.fix_materials(visual, lighting)
	_bounds = AABB()
	var first := true
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := space_of(m)
		var bb := xf * m.mesh.get_aabb()
		_bounds = bb if first else _bounds.merge(bb)
		first = false
		if under_part(m):
			continue                               # the fridge door's glass: in the door's own body
		for b in PsxFixture.node_boxes(m):
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = b["size"]
			cs.shape = bs
			cs.name = "Box_%s_%s" % [m.name, b["name"]]
			cs.transform = xf * (b["xf"] as Transform3D)
			var ex = m.get_meta("extras", {})
			if ex is Dictionary and (ex as Dictionary).has("psx_impact_class"):
				cs.set_meta("psx_impact_class", String(ex["psx_impact_class"]))
			add_child(cs, false, Node.INTERNAL_MODE_BACK)
	_make_behaviours()


## Keep only the chosen GLB root node(s) (root_node; empty: every root without psx_switch_group). A single chosen
## root keeps its rotation but stands at the fixture's origin.
func _pick_roots() -> void:
	for c in visual.get_children():
		var e = c.get_meta("extras", {})
		var is_switch: bool = e is Dictionary and (e as Dictionary).has("psx_switch_group")
		var keep := String(c.name) == root_node if root_node != "" else not is_switch
		if not keep:
			visual.remove_child(c)
			c.free()
		elif root_node != "" and c is Node3D:
			(c as Node3D).position = Vector3.ZERO


## The GLB root nodes of an asset that are wall switches (psx_switch_group): each stands on its own
## (root_node = the name). The Zoo shows them next to their asset.
static func switch_roots(a: Dictionary, scene: PackedScene = null) -> PackedStringArray:
	var out := PackedStringArray()
	var ps := scene if scene != null else (load(String(a.get("glb", ""))) as PackedScene if a.has("glb") else null)
	if ps == null:
		return out
	var st := ps.get_state()
	for i in st.get_node_count():
		var path := String(st.get_node_path(i))
		if path.count("/") != 1:                  # "./<root node>" only
			continue
		for k in st.get_node_property_count(i):
			if st.get_node_property_name(i, k) == &"metadata/extras":
				var e = st.get_node_property_value(i, k)
				if e is Dictionary and (e as Dictionary).has("psx_switch_group"):
					out.append(String(st.get_node_name(i)))
	return out


## The transform of a GLB node in the fixture's space.
func space_of(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != visual:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return visual.transform * t


## The boxes of one GLB node: one per psx_collision_parts entry, else its psx_collision box (node space, Godot axes).
## Moving parts (psx_interact, psx_spin) have none: their boxes are in their own body (part_box).
static func node_boxes(n: Node) -> Array:
	var e = n.get_meta("extras", {})
	if not e is Dictionary:
		return []
	if (e as Dictionary).has("psx_interact") or (e as Dictionary).has("psx_spin"):
		return []
	var out := PsxFixture.parts_boxes(e.get("psx_collision_parts"))
	if not out.is_empty():
		return out
	var b := PsxBuildingPiece.box_of(e, "bounds")
	return [] if b.is_empty() else [b]


## The rotation of one psx_collision_parts box (decision 33, eval fps_glock G1), Godot axes, about the box centre:
## "rot_deg" [x, y, z] (Blender Euler XYZ degrees, like psx_hinges rotation_deg) wins; else "rot_z" (degrees about
## Blender Z = Godot Y, the counter corner). Identity if neither. Every reader of psx_collision_parts uses this.
static func part_basis(pt) -> Basis:
	if not pt is Dictionary:
		return Basis()
	var r = (pt as Dictionary).get("rot_deg")
	if r is Array and (r as Array).size() >= 3:
		return PsxBuilding.b2g_basis(r)
	var rz := float((pt as Dictionary).get("rot_z", 0.0))
	return Basis(Vector3.UP, deg_to_rad(rz)) if absf(rz) > 0.0001 else Basis()


## Boxes from a psx_collision_parts value (Array, Dictionary or JSON string; Blender axes, node space): one
## {size, center, xf, name} per entry with size and offset; "rot_deg" [x, y, z] or "rot_z" turns the box about its
## centre (part_basis: the Glock grip, the counter corner); such boxes also carry "rot_z" or "rot_deg". [] if none.
static func parts_boxes(v) -> Array:
	var out: Array = []
	if v == null:
		return out
	for pt in PsxCrate.parts_of(v):
		if not pt is Dictionary or not (pt as Dictionary).has("size") or not (pt as Dictionary).has("offset"):
			continue
		var b := PsxBuildingPiece._part(pt["size"], pt["offset"], String(pt.get("name", "part")))
		var bs := PsxFixture.part_basis(pt)
		if not bs.is_equal_approx(Basis()):
			b["xf"] = Transform3D(bs, b["center"])
			if pt.has("rot_deg"):
				b["rot_deg"] = pt["rot_deg"]
			else:
				b["rot_z"] = float(pt.get("rot_z", 0.0))
		out.append(b)
	return out


## True if a node of the GLB lies under a moving part (psx_interact / psx_spin ancestor below the visual): its boxes
## belong to that part's body.
func under_part(n: Node) -> bool:
	var c := n.get_parent()
	while c != null and c != visual:
		var e = c.get_meta("extras", {})
		if e is Dictionary and ((e as Dictionary).has("psx_interact") or (e as Dictionary).has("psx_spin")):
			return true
		c = c.get_parent()
	return false


## The box of a moving part (node space): its psx_collision box, else its mesh bounds. {} if it has no mesh.
static func part_box(n: MeshInstance3D) -> Dictionary:
	var e = n.get_meta("extras", {})
	if e is Dictionary:
		var b := PsxBuildingPiece.box_of(e, String(n.name))
		if not b.is_empty():
			return b
	if n.mesh == null:
		return {}
	var bb := n.mesh.get_aabb()
	return {"size": bb.size, "xf": Transform3D(Basis(), bb.get_center()), "name": String(n.name)}


## The collision boxes of this fixture.
func boxes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for c in get_children(true):
		if c is CollisionShape3D:
			out.append(c)
	return out


## The footprint box in the fixture's space: from the mesh bounds' minimum corner, grid_footprint wide (x) and
## deep (z), as tall as the mesh.
func footprint_box() -> AABB:
	if _footprint_rect.size() >= 4:            # psx_footprint_rect [x, y, w, d] (Blender): x, then -y - d .. -y
		var r := _footprint_rect
		return AABB(Vector3(r[0], _bounds.position.y, -r[1] - r[3]), Vector3(r[2], _bounds.size.y, r[3]))
	var size := Vector3(grid_footprint.x, _bounds.size.y, grid_footprint.y)
	if grid_footprint == Vector2.ZERO:
		size = _bounds.size
	return AABB(_bounds.position, size)


## The mesh bounds in the fixture's space.
func mesh_bounds() -> AABB:
	return _bounds


## Snap: the rotation to rotation steps about every axis (PsxBuildingPiece.snap_basis), the minimum corner of the
## turned footprint box (in the parent's space) onto the grid in x and z.
func snap() -> void:
	if not snap_to_grid or _snapping or visual == null:
		return
	var b := PsxBuildingPiece.snap_basis(transform.basis, PsxBuilding.rotation_step_of())
	var fb := footprint_box()
	var lo := Vector3(INF, 0, INF)
	for i in 8:
		var c := fb.position + Vector3(fb.size.x if i & 1 else 0.0, fb.size.y if i & 4 else 0.0, fb.size.z if i & 2 else 0.0)
		var w := b * c
		lo = Vector3(minf(lo.x, w.x), 0, minf(lo.z, w.z))
	var corner := transform.origin + lo
	var want := Vector3(roundf(corner.x / grid) * grid, corner.y, roundf(corner.z / grid) * grid)
	_snapping = true
	transform = Transform3D(b, transform.origin + (want - corner))
	_snapping = false


# ------------------------------------------------------------------ behaviours (step 6)
func _make_behaviours() -> void:
	var rng := RandomNumberGenerator.new()
	if seed == 0:
		rng.randomize()
	else:
		rng.seed = seed
	_roll = rng.randf()
	var front := -INF
	for cs in boxes():
		var half := ((cs.shape as BoxShape3D).size) / 2.0
		for i in 8:
			var c := Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)
			front = maxf(front, (cs.transform * c).z)
	var game := not Engine.is_editor_hint()
	var strips: Array[MeshInstance3D] = []
	for n in visual.find_children("*", "Node3D", true, false):
		var e = n.get_meta("extras", {})
		if not e is Dictionary:
			e = {}
		if bool(e.get("psx_power_consumer", false)):
			consumer = true
		if bool(e.get("psx_container", false)) and n is MeshInstance3D:
			_add_holder(n as MeshInstance3D, e)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if String(e.get("psx_light", "")) == "strip":
				strips.append(mi)
			if e.has("psx_tube"):
				_add_tube(mi, int(e["psx_tube"]))
			if e.has("psx_spin"):
				spinners.append({"node": mi, "rest": mi.transform.basis, "axis": PsxProp.blender_axis(String(e.get("psx_axis", "Y"))), "angle": 0.0})
			var kind := String(e.get("psx_interact", ""))
			if game and (kind == "hinge" or kind == "toggle"):
				var p := PsxFixturePart.new()
				p.setup_part(self, mi, front)
				mi.add_child(p, false, Node.INTERNAL_MODE_BACK)
				parts.append(p)
		elif String(n.name).to_lower().begins_with("socket_light") or String(e.get("psx_light", "")) == "omni":
			_add_light(n as Node3D, rng.randi())
	for mi in strips:
		_add_strip(mi, rng.randi())
	if consumer:
		var tube_meshes: Array = tubes.map(func(t): return t["mesh"])
		glows = PsxMaterialLibrary.own_emissive(visual, tube_meshes)
	if not PsxLanes.sockets_of(self).is_empty():
		lanes = PsxLanes.new()
		lanes.name = "Lanes"
		lanes.seed = seed
		add_child(lanes, false, Node.INTERNAL_MODE_BACK)
		lanes.setup(self)
		_add_cavity()
		if game:
			_stock_lanes.call_deferred()
	tubes.sort_custom(func(x, y): return int(x["index"]) < int(y["index"]))
	if tubes.size() >= 2:
		_roll_tube = int(tubes[rng.randi() % tubes.size()]["index"])
	for p in parts:
		if p.is_power_main():
			p.show_state(powered(), true)
		elif p.is_switch():
			p.show_state(switch_on, true)
	update_covers()


## Parts inside the box (the lever) are covered while a hinge part (the lid) is closed.
func update_covers() -> void:
	var closed := false
	for p in parts:
		if p.kind == "hinge" and not p.state:
			closed = true
	for p in parts:
		if p.inside:
			p.set_covered(closed)


func _add_tube(mi: MeshInstance3D, index: int) -> void:
	var t := {"index": index, "mesh": mi, "materials": [], "base": []}
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as BaseMaterial3D
		if m == null or not m.emission_enabled:
			continue
		var own := m.duplicate() as BaseMaterial3D         # this tube's own glow (keeps the library info meta)
		mi.set_surface_override_material(s, own)
		t["materials"].append(own)
		t["base"].append(m.emission_energy_multiplier)
	tubes.append(t)


func _add_light(sk: Node3D, light_seed: int) -> void:
	var l := OmniLight3D.new()
	l.name = "Light_%s" % sk.name
	l.transform = space_of(sk)
	l.shadow_enabled = false
	var fl := PsxFlicker.new()
	fl.name = "Flicker"
	fl.preset = lights_settings()
	fl.seed = light_seed if light_seed != 0 else 1
	l.add_child(fl)
	add_child(l, false, Node.INTERNAL_MODE_BACK)
	lights.append(l)
	flickers.append(fl)
	light_kinds.append("omni")


## A strip light (psx_light "strip"): an OmniLight3D at the mesh centre with a PsxFlicker of the mesh's
## psx_flicker_preset (res://psx/presets/<name>.tres; else the fluorescent preset).
func _add_strip(mi: MeshInstance3D, light_seed: int) -> void:
	var e: Dictionary = mi.get_meta("extras", {})
	var l := OmniLight3D.new()
	l.name = "Light_%s" % mi.name
	l.transform = Transform3D(Basis(), space_of(mi) * mi.get_aabb().get_center())
	l.shadow_enabled = false
	var fl := PsxFlicker.new()
	fl.name = "Flicker"
	var pname := String(e.get("psx_flicker_preset", ""))
	var path := "res://psx/presets/%s.tres" % pname
	var fp: PsxFlickerPreset = null
	if pname != "" and ResourceLoader.exists(path):
		fp = PsxTuning.live(path) as PsxFlickerPreset
	fl.preset = fp if fp != null else lights_settings()
	fl.seed = light_seed if light_seed != 0 else 1
	l.add_child(fl)
	add_child(l, false, Node.INTERNAL_MODE_BACK)
	lights.append(l)
	flickers.append(fl)
	light_kinds.append("strip")


## A holder for a node with psx_container (a counter basket): psx_inner_size (Blender x, y, z) centred on the mesh,
## from the inner floor up to the rim + 4.5 cm (like PsxContainer's inner box).
func _add_holder(mi: MeshInstance3D, e: Dictionary) -> void:
	var bb := mi.get_aabb()
	var inner = e.get("psx_inner_size")
	var size := bb.size
	if inner is Array and (inner as Array).size() >= 3:
		size = Vector3(float(inner[0]), float(inner[2]), float(inner[1]))
	var top := bb.end.y
	var h := PsxHolder.new()
	h.name = "Holder_%s" % mi.name
	h.kind = "basket"
	h.size = Vector3(size.x, size.y + HOLDER_RIM, size.z)
	var c := Vector3(bb.get_center().x, top - size.y + h.size.y / 2.0, bb.get_center().z)
	h.transform = space_of(mi) * Transform3D(Basis(), c)
	add_child(h, false, Node.INTERNAL_MODE_BACK)
	holders.append(h)
	# the container wake rule (physics QA run B): an impact on the fixture over disturb_energy knocks loose what lies
	# in its baskets (the counter)
	PsxContentsWake.attach(self, _holder_contents)


## What lies in the holders (baskets; frozen ones too).
func _holder_contents() -> Array:
	var out: Array = []
	for h in holders:
		if is_instance_valid(h) and h.kind != "cavity":
			out.append_array(h.contents(true))
	return out


## The cavity holder of a fixture with lane stock: the box around its lane sockets, grown to the shelf walls.
func _add_cavity() -> void:
	var bb := AABB()
	var first := true
	for s in lanes.sockets:
		var p: Vector3 = (s["xf"] as Transform3D).origin
		bb = AABB(p, Vector3.ZERO) if first else bb.expand(p)
		first = false
	bb = AABB(bb.position - Vector3(0.06, 0.0, 0.1), bb.size + Vector3(0.12, 0.2, 0.2))   # lane pitch / 2, a bottle up, a row
	var h := PsxHolder.new()
	h.name = "Holder_Cavity"
	h.kind = "cavity"
	h.size = bb.size
	h.position = bb.get_center()
	add_child(h, false, Node.INTERNAL_MODE_BACK)
	holders.append(h)


func _stock_lanes() -> void:
	if lanes == null:
		return
	if not is_inside_tree():
		ready.connect(_stock_lanes, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	lanes.stock()
	update_lanes()


## The holder a world point lies in (null: none).
func holder_at(p: Vector3) -> PsxHolder:
	return PsxHolder.at(holders, p)


## The empty with psx_chain_end (counter modules: SOCKET_end) in fixture space; identity if none.
func chain_end() -> Transform3D:
	if visual == null:
		return Transform3D.IDENTITY
	for n in visual.find_children("*", "Node3D", true, false):
		var e = n.get_meta("extras", {})
		if e is Dictionary and bool((e as Dictionary).get("psx_chain_end", false)):
			return space_of(n as Node3D)
	return Transform3D.IDENTITY


## The self-closing door part (null: none).
func door() -> PsxFixturePart:
	for p in parts:
		if p.self_close:
			return p
	return null


## The lane stock can be taken: a door of the fixture is open (or opening), or its glass is broken; no door: open.
func lanes_open() -> bool:
	if not broken_panes.is_empty():
		return true
	var any := false
	for p in parts:
		if p.kind == "hinge":
			any = true
			if p.state or absf(p.angle - p.lo) > 0.5:
				return true
	return not any


## Apply lanes_open() to the lane stock (a part calls it when it opens or has shut).
func update_lanes() -> void:
	if lanes != null:
		lanes.set_open(lanes_open())


## A pane of a part (a mesh under it with psx_impact_class: the fridge door glass) breaks: the mesh hides, its box
## turns off, shards fly to the hit side (PsxImpact.shatter_box of its class), the lane stock can be taken.
func break_glass(p: PsxFixturePart, kid: String, h: Dictionary = {}) -> bool:
	var cs := p.pane_box(kid)
	if cs == null or cs.disabled:
		return false
	var mesh := p.node.find_child(kid, true, false) as Node3D
	if mesh != null:
		mesh.visible = false
	cs.set_deferred("disabled", true)
	var dir: Vector3 = h.get("dir", Vector3.ZERO)
	var toward := -dir.normalized() if dir.length() > 0.001 else global_basis.z
	var cls := String(cs.get_meta("psx_impact_class", "tempered"))
	for b in PsxImpact.shatter_box(self, cs.global_transform, (cs.shape as BoxShape3D).size, cls, toward, seed + 77 + shard_nodes.size()):
		shard_nodes.append(b)
	broken_panes.append([p, kid])
	update_lanes()
	glass_broken.emit(p, kid)
	return true


## Put the broken panes back (the shards go; the lane stock follows the door again).
func restore_glass() -> void:
	for b in shard_nodes:
		if is_instance_valid(b):
			b.queue_free()
	shard_nodes.clear()
	for bp in broken_panes:
		var p: PsxFixturePart = bp[0]
		var mesh := p.node.find_child(String(bp[1]), true, false) as Node3D
		if mesh != null:
			mesh.visible = true
		var cs := p.pane_box(String(bp[1]))
		if cs != null:
			cs.set_deferred("disabled", false)
	broken_panes.clear()
	update_lanes()
	glass_restored.emit()


func _resolve() -> void:
	if not is_inside_tree():
		return
	building = PsxBuilding.power_of(self, settings().f("building_reach") if settings() != null else 1.0)
	_resolved = true
	if building != null and not building.power_changed.is_connected(_on_power):
		building.power_changed.connect(_on_power)
	update_power()


func _on_power(_on: bool) -> void:
	update_power()


func _on_deterioration(_v: float) -> void:
	update_power()


## The building (or none) whose power this fixture uses: power_source() == building after the first frame.
func power_source() -> PsxBuilding:
	if not _resolved and is_inside_tree() and not Engine.is_editor_hint():
		_resolve()
	return building


## The fixture has power: its building is powered (no building: its own power), and it is not broken.
func powered() -> bool:
	if broken:
		return false
	return building.powered if building != null else _own_power


## A light fitting shines: on, its switch group on, powered.
func lit() -> bool:
	return on and switched and powered()


## The switch group: "" = none.
func group_name() -> String:
	if switch_group == "none":
		return ""
	if switch_group != "":
		return switch_group
	for p in parts:
		if p.is_switch():
			return String(PsxProp.part_meta(p.node)["psx_switch_group"])
	if light_kinds.has("omni"):
		return DEFAULT_SWITCH_GROUP
	return ""


## The light fittings a wall switch here switches: same group, same power source, same room.
func group_members() -> Array[PsxFixture]:
	var out: Array[PsxFixture] = []
	var g := group_name()
	if g == "" or not is_inside_tree():
		return out
	var src := power_source()
	for f in get_tree().get_nodes_in_group(GROUP):
		var fx := f as PsxFixture
		if fx == null or fx == self or not fx.light_kinds.has("omni"):
			continue
		if fx.group_name() == g and fx.power_source() == src and fx.room == room:
			out.append(fx)
	return out


## The wall switch: switch the group's fittings (nothing while the power is off). True if it switched.
func toggle_switch() -> bool:
	if not powered():
		return false
	switch_on = not switch_on
	for p in parts:
		if p.is_switch():
			p.show_state(switch_on)
	for f in group_members():
		f.switched = switch_on
		f.update_power()
	return true


## The main breaker: switch the building's power (no building: this fixture's own). Nothing when broken.
func toggle_power() -> void:
	if broken:
		return
	set_power(not powered())


func set_power(on_: bool) -> void:
	var b := power_source()
	if b != null:
		b.set_powered(on_)                         # power_changed -> update_power here and on every fixture of it
	else:
		_own_power = on_
		update_power()


## The breaker is broken: the power goes off for good (the lever does nothing). take_impact calls it for a hit of
## the class "breaker_box" (PsxImpactPreset: 80 J; B = 1000 J; a thrown prop) and adds the sparks.
func break_power() -> void:
	set_power(false)
	broken = true
	update_power()
	power_broke.emit()


## Receiver (PsxImpact.hit): a hit on this fixture or one of its parts whose class breaks (h.break) breaks the power
## of a power-main fixture (break_power) and throws a spark burst (PsxImpact.sparks: spark_amount, none pristine).
func take_impact(h: Dictionary) -> bool:
	var c: Object = h.get("collider")
	if not (c == self or (c is Node and is_ancestor_of(c as Node))):
		return false
	if broken:
		return false
	if String(h.get("class", "")) == "":          # a part without its own class (the lid): the fixture's class
		h["class"] = impact_class()
		var be := PsxImpact.settings().break_energy(h["class"]) if h["class"] != "" else 0.0
		h["break"] = be > 0.0 and float(h.get("energy", 0.0)) >= be
	if not bool(h.get("break", false)) or String(h.get("class", "")) != "breaker_box":
		return false
	break_power()
	var dir: Vector3 = h.get("dir", Vector3.ZERO)
	PsxImpact.sparks(self, h.get("point", global_position), -dir.normalized() if dir.length() > 0.001 else global_basis.z)
	return true


## The impact class of this fixture (the meta psx_impact_class of its static boxes; "" if none).
func impact_class() -> String:
	for c in get_children(true):
		if c is CollisionShape3D and (c as Node).has_meta("psx_impact_class"):
			return String(c.get_meta("psx_impact_class"))
	return ""


## Gym / Zoo reset: a broken breaker works again (power on).
func restore_power() -> void:
	if not broken:
		return
	broken = false
	set_power(true)
	power_restored.emit()


## Apply lit / powered: lights, tube glow, flicker, dial, lever and rocker. Also on deterioration and preset changes.
func update_power() -> void:
	if visual == null:
		return
	var lp := lights_settings()
	var vis := lit()
	# the dead tube: one roll per fitting against the chance at the current deterioration
	dead_tube = -1
	if lp != null and tubes.size() >= 2 and _roll < lp.f("dead_tube_chance"):
		dead_tube = _roll_tube
	var energy := 1.0
	if lp != null:
		energy = lp.f("light_energy") * (lp.f("dead_tube_energy") if dead_tube >= 0 else 1.0)
	var lit_glows: Array[BaseMaterial3D] = []
	for t in tubes:
		var mats: Array = t["materials"]
		for i in mats.size():
			var m := mats[i] as BaseMaterial3D
			var live := vis and int(t["index"]) != dead_tube
			m.emission_energy_multiplier = _tube_energy(m, float(t["base"][i])) if live else 0.0
			if live:
				lit_glows.append(m)
	# power consumers (the fridge header and strip): their own glow copies, dark without power
	var glow_on := on and powered()
	for m in glows:
		var ge := PsxMaterialLibrary.glow_energy(m)
		m.emission_energy_multiplier = (ge if ge >= 0.0 else 1.0) if glow_on else 0.0
		if glow_on:
			lit_glows.append(m)
	var st := settings()
	for i in lights.size():
		var l := lights[i]
		var fl := flickers[i]
		var strip := light_kinds[i] == "strip"
		var fp := fl.preset as PsxFluorescentPreset
		var shine := glow_on if strip else vis
		l.visible = shine
		if strip:
			l.light_energy = st.f("strip_energy") if st != null else 0.6
			l.omni_range = st.f("strip_range") if st != null else 1.4
			if fp != null:
				l.light_color = PsxTuning.snap(fp.v("light_colour"))
		elif lp != null:
			l.light_energy = energy
			l.omni_range = lp.f("light_range")
			l.light_color = PsxTuning.snap(lp.v("light_colour"))
		var none: Array[BaseMaterial3D] = []
		fl.glow_materials = lit_glows if i == 0 else none
		if fl.is_node_ready():
			fl.capture()
			var steady := fp.steady() if fp != null else (lp == null or lp.steady())
			fl.set_process(shine and not Engine.is_editor_hint() and not steady)
	for p in parts:
		if p.is_power_main() and p.state != powered():
			p.show_state(powered())
	set_process(not Engine.is_editor_hint() and not spinners.is_empty() and powered())


## A tube's glow energy now: the pack material library's emission for its material (neon: 1.0 pristine,
## 0.6 decrepit), else the GLB energy.
func _tube_energy(m: BaseMaterial3D, glb: float) -> float:
	var info := PsxMaterialLibrary.info_of(m)
	if info.is_empty():
		return glb
	var e := float(PsxMaterialLibrary.params(info)["emission"])
	return e if e >= 0.0 else glb


func _process(delta: float) -> void:
	var st := settings()
	var speed := st.f("dial_speed") if st != null else 120.0
	for s in spinners:
		s["angle"] = fmod(float(s["angle"]) + speed * delta, 360.0)
		(s["node"] as Node3D).transform.basis = (s["rest"] as Basis) * Basis(s["axis"], deg_to_rad(s["angle"]))


## The tubes' glow energies now (index -> energy of its first glow material; tests).
func tube_glow() -> Dictionary:
	var out := {}
	for t in tubes:
		out[int(t["index"])] = (t["materials"][0] as BaseMaterial3D).emission_energy_multiplier if not (t["materials"] as Array).is_empty() else 0.0
	return out


## The moving part of a GLB node name (null: none).
func part(node_name: String) -> PsxFixturePart:
	for p in parts:
		if String(p.node.name) == node_name:
			return p
	return null
