@tool
class_name PsxBuilding
extends Node3D
## A building from a grid kit (psx-pipeline, manifest kit type "building": building_kit and its components such as
## building_openings; one building mixes the pieces of ALL of them). Build it in the editor like any scene and save
## it as a .tscn:
## 1. Add a PsxBuilding node. Pick a piece in the Inspector ("Piece to add", every Kit_* root node of the kit GLBs)
##    and press "Add piece": a PsxBuildingPiece (decals: PsxBuildingDecal) is added as a child, next to the last one.
## 2. Move and turn it with the normal gizmo: the pivot snaps to the kit grid (0.25 m, the piece's psx_grid) and the
##    rotation to 5 degree steps about every axis (pitch, yaw, roll; tipping over is allowed; rotation_step(): the
##    pack's grid.rotation_step_deg, else the preset), in the editor and in the running game. Wall pieces have `inside`:
##    interior (Kit_Interior, default) or exterior (the outside render on the inside face too).
##    Mounted pieces (door leaves, noren, window card: off the grid in their GLB, psx_mount_on names the host) click
##    onto the nearest host piece within mount_reach (0.5 m): a leaf into a track of its door frame (the frame's
##    psx_tracks: `track` outer / inner / main), the noren under its doorway, the card behind its window. Away from a
##    host they snap to the grid like the others.
##    Facade pieces that sit off the grid by design (awning roller 0.12 m in front of the wall at 2.85 m, the wall
##    plate on a pillar face) keep a fine `grid_offset` in their own axes (kit default: psx_grid_offset extra).
## 3. Decals stick to the nearest wall face (5 mm off it, facing out), move in 1/16 m steps, `mirror` flips them,
##    and they fade in above their psx_decal_threshold as the deterioration rises (PsxSceneState; a PsxSceneState
##    node in the edited scene drives them in the editor too; threshold 0 = always visible). Floor decals
##    (psx_decal_floor) lie flat on the nearest floor face instead (floor_faces(), 5 mm above it).
## Pieces are MeshInstance3D sharing the GLB's meshes (the mesh is not saved in the scene; `piece` names it); a
## piece's GLB child meshes (glass panes, handles) are internal children of it and move with it.
## In the game the building makes ONE StaticBody3D (`body`): one box per piece, or one per psx_collision_parts
## entry (door frames, doorways: walk through), plus thin glass boxes; decals have no collision. Sliding leaves
## get their own PsxBuildingLeaf body (E / Q), cloth (noren) none (see _register, _make_piece_body).
## Hinged doors (building_storeroom, interim until step 9): the leaves mount on the frame's psx_hinges (left / right),
## swing outward 0..100 deg on E (PsxBuildingLeaf), and stay shut while the frame is `locked` (padlock, B pops it off
## as a loose prop: PsxBuildingPadlock) or the hasp bar is down (E flips it: PsxBuildingHasp). The staple and the
## padlock (root nodes with psx_mount_on a hinged leaf, or on such a fitting) become fittings of that leaf (_absorb).
## Facade (building_facade): sign middles show one row of their sign texture (`row`, psx_cell_axis "v") and carry a
## OmniLight3D at each SOCKET_LIGHT (psx_light "omni"; `lit`, the building's `powered`) with a PsxFlicker
## (step 10a: preset sign_light: pristine steady warm light, decrepit flicker and one dark panel; the panel glow
## flickers with it); awning canvas + valance are tinted per piece (`tint`, default psx_tint_default) and roll up
## with the crank (step 10a: `extended`, PsxBuildingCrank: hold E or the mouse wheel on the crank rod; PsxAwning).
## Sliding doors (step 10a): leaves are pushed by the player and by props along their track; a frame's `locked`
## stops them and flips the open sign (Kit_OpenSign) to 準備中.
## Services (building_services, step 3c interim until step 9): pipes, conduit, hopper and shoe snap with their
## psx_grid_offset (pipe axis 0.07 m, conduit 0.035 m in front of the wall face); static, thin boxes. The tap
## (Kit_Tap) turns its handle 0..90 deg on E and runs a visual water stream with a splash (PsxBuildingTap,
## PsxWaterStream); every SOCKET_anchor* is a PsxCableAnchor (group "psx_cable_anchors") for PsxCable (step 9).
## Idle costs nothing: no process in the game (decals and sign lights follow the deterioration signal and preset
## changes). Later: "bake".

const PRESET_PATH := "res://psx/presets/building.tres"
const MANIFEST := "res://psx_manifest.json"
const PIECE_PREFIX := "Kit_"
const INTERIOR_MAT := "Kit_Interior"      # the inside surface of a wall piece
const EXTERIOR_MAT := "Kit_Render"        # the outside surface; `inside = exterior` puts it on the inside too
const DECAL_SHADER := preload("res://psx/psx_decal.gdshader")
const DECAL_SHADER_UNSHADED := preload("res://psx/psx_decal_unshaded.gdshader")
const DECAL_SHADER_SURFACE := preload("res://psx/psx_decal_surface.gdshader")

## The manifest asset of the kit. Empty: EVERY manifest asset with kit type "building" (core kit + components).
@export var kit_asset: String = "":
	set(v):
		kit_asset = v
		_kit = {}
		notify_property_list_changed()
## Placement settings (grid fallback, decal step, gap and fade). Empty: res://psx/presets/building.tres.
@export var preset: PsxBuildingPreset

@export_group("Editor")
## The piece that "Add piece" adds (every Kit_* root node of the kit GLBs, decals included).
@export var piece_to_add: String = ""
@export_tool_button("Add piece", "Add") var add_piece_button: Callable = _on_add_piece

## The building's one static body (game only; null in the editor and before _ready).
var body: StaticBody3D
## Interactive pieces -> their own body (PsxBuildingLeaf for sliding leaves).
var piece_bodies: Dictionary = {}
## Building power (step 6, S3): false turns every sign light and sign panel glow of this building off, and every
## fixture powered by it (PsxFixture.power_source(): light fittings, wall switches, the meter dial). The breaker box's
## main lever (psx_power_main) calls set_powered(); step 9: the breaker's impact break (PsxFixture.break_power()).
var powered := true

## The building power changed (set_powered). PsxFixture connects to it.
signal power_changed(on: bool)
## A pane (a child mesh with psx_impact_class) broke (PsxImpact: break_pane). restore_glass() puts it back.
signal glass_broken(piece: PsxBuildingPiece, kid: String)
## Game events (physics QA job 1): the padlock of a store-room door was knocked off (B or a hard hit); restore_glass()
## put the panes back.
signal padlock_popped(piece: PsxBuildingPiece)
signal glass_restored()
## The shards of the broken panes and the posters that fell (restore_glass frees them).
var shards: Array[Node] = []

## Every PsxBuilding in the scene (PsxBuilding.power_of looks them up).
const GROUP := "psx_buildings"
var _kit: Dictionary = {}
var _shapes: Dictionary = {}               # PsxBuildingPiece -> [[CollisionShape3D, its transform in the piece], ...]
var _det := -1.0

static var _kits: Dictionary = {}          # "glb|glb..." -> kit (the union of those assets)
static var _glbs: Dictionary = {}          # glb path -> {names, pieces} of one GLB (shared meshes, extras)
static var _mats: Dictionary = {}
static var _rot_step := -1.0               # the manifest's pack.grid.rotation_step_deg (0 = none), read once          # "<material name>|<mode>|<inside of>|<2 sided>" -> the fixed material


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(true)                  # editor only: follow a PsxSceneState slider (no signal there)
		return
	PsxEventBus.forward(self)              # power_changed, glass_broken, padlock_popped on PsxEvents (QA job 1)
	set_process(false)
	body = StaticBody3D.new()
	body.name = "Body"
	add_child(body, false, Node.INTERNAL_MODE_BACK)
	for p in pieces():
		_register(p)
	var w := PsxTuning.watcher()
	if w != null and not w.deterioration_changed.is_connected(_on_deterioration):
		w.deterioration_changed.connect(_on_deterioration)
	var st := settings()
	if st != null and not st.changed.is_connected(update_lights):
		st.changed.connect(update_lights)              # the preset file saved: the sign lights follow
	for r in [PsxBuildingPiece.sign_settings(), PsxMaterialLibrary.lib()]:
		if r != null and not r.changed.is_connected(update_lights):
			r.changed.connect(update_lights)           # sign_light.tres or the library saved: lights and panel glow
	update_decals()
	update_lights()


func _process(_delta: float) -> void:
	if PsxTuning.deterioration != _det:
		update_decals()
		update_lights()


func _on_deterioration(_v: float) -> void:
	update_decals()
	update_lights()


## The sign lights of this building (OmniLight3D at the SOCKET_LIGHT sockets of its pieces).
func sign_lights() -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for p in pieces():
		out.append_array(p.lights())
	return out


## The cable anchors of this building (PsxCableAnchor at the SOCKET_anchor* sockets of its pieces: pipe and conduit
## clamps, the junction box, the insulator bracket). Every anchor in the scene is also in the group
## PsxCableAnchor.GROUP ("psx_cable_anchors") for PsxCable (step 9).
func cable_anchors() -> Array[PsxCableAnchor]:
	var out: Array[PsxCableAnchor] = []
	for p in pieces():
		out.append_array(p.anchors())
	return out


## The water taps of this building (PsxBuildingTap bodies, game only). HOOK (step 9): containers and the hose
## connect to their water_toggled signal (also in the group PsxBuildingTap.GROUP).
func taps() -> Array[PsxBuildingTap]:
	var out: Array[PsxBuildingTap] = []
	for b in piece_bodies.values():
		if b is PsxBuildingTap:
			out.append(b)
	return out


## Set every sign light and panel glow from the sign light preset (res://psx/presets/sign_light.tres: energy,
## range, colour, panel glow at the current deterioration), lit / powered and the dark panel (dark_sign()); each
## light's PsxFlicker takes them as its base and runs only when the preset is not steady (decrepit).
func update_lights() -> void:
	for p in pieces():
		p.update_lights()


## Building power: switch the building's sign lights and panel glow on or off, and tell the fixtures it powers
## (signal power_changed: light fittings, wall switches, the meter dial).
## API (physics QA job 1): the building has power.
func is_powered() -> bool:
	return powered


func set_powered(on: bool) -> void:
	powered = on
	for p in pieces():
		p._apply()
	power_changed.emit(on)


## The building that powers node `n` (step 6): the PsxBuilding it is placed in (an ancestor), else the nearest
## PsxBuilding (group GROUP) whose bounds() grown by `reach` metres contain n's position (a breaker box or a fitting
## next to a building, not under it). null: none (the node has its own power).
static func power_of(n: Node3D, reach: float) -> PsxBuilding:
	var a := PsxBuilding.of(n)
	if a != null:
		return a
	if not n.is_inside_tree():
		return null
	var best: PsxBuilding = null
	var bd := INF
	var pos := n.global_position
	for b in n.get_tree().get_nodes_in_group(GROUP):
		var bb := (b as PsxBuilding).bounds()
		if bb.size == Vector3.ZERO or not bb.grow(reach).has_point(pos):
			continue
		var d := pos.distance_to(bb.get_center())
		if d < bd:
			bd = d
			best = b
	return best


## The world-space box around every piece of this building (zero size: no pieces).
func bounds() -> AABB:
	var out := AABB()
	var first := true
	for p in pieces():
		if p.mesh == null:
			continue
		var bb := p.global_transform * p.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


## Every piece (and decal) of this building, also inside groups and added at run time.
func pieces() -> Array[PsxBuildingPiece]:
	var out: Array[PsxBuildingPiece] = []
	_collect(self, out)
	return out


func _collect(n: Node, out: Array[PsxBuildingPiece]) -> void:
	for c in n.get_children():
		if c is PsxBuildingPiece:
			out.append(c)
		if not c is PsxBuilding:
			_collect(c, out)


## The decals of this building.
func decals() -> Array[PsxBuildingDecal]:
	var out: Array[PsxBuildingDecal] = []
	for p in pieces():
		if p is PsxBuildingDecal:
			out.append(p)
	return out


## Set every decal's fade from the current deterioration (PsxTuning.deterioration).
func update_decals() -> void:
	_det = PsxTuning.deterioration
	for d in decals():
		d.update_fade(_det)


## Add a piece of the kit as a child: `piece_name` (Kit_*), `rel` its transform in the building (it snaps).
## A decal piece becomes a PsxBuildingDecal (`mirror` flips it). Returns the piece (null for an unknown name).
func add_piece(piece_name: String, rel: Transform3D = Transform3D.IDENTITY, mirror: bool = false) -> PsxBuildingPiece:
	var info := piece_info(piece_name)
	if info.is_empty():
		push_warning("PsxBuilding %s: no piece '%s' in the kit" % [name, piece_name])
		return null
	var p: PsxBuildingPiece
	if info["decal"]:
		var d := PsxBuildingDecal.new()
		d.mirror = mirror
		p = d
	else:
		p = PsxBuildingPiece.new()
	p.piece = piece_name
	p.grid_offset = PsxBuilding.grid_offset_of(info["extras"])
	p.name = piece_name
	p.transform = rel
	add_child(p, true)
	return p


## The kit's fine offset off the grid of a piece (psx_grid_offset extra, Blender axes -> Godot; else zero).
static func grid_offset_of(ex: Dictionary) -> Vector3:
	var go = ex.get("psx_grid_offset")
	return PsxBuilding.b2g(go) if go is Array and (go as Array).size() >= 3 else Vector3.ZERO


func _on_add_piece() -> void:
	if piece_to_add == "":
		push_warning("PsxBuilding: pick a piece in 'Piece to add' first")
		return
	var rel := Transform3D(Basis(), _next_slot())
	var p := add_piece(piece_to_add, rel)
	if p == null or not is_inside_tree():
		return
	var root := get_tree().edited_scene_root
	if root != null:
		p.owner = root
	var ei = Engine.get_singleton("EditorInterface") if Engine.has_singleton("EditorInterface") else null
	if ei != null:
		ei.get_selection().clear()
		ei.get_selection().add_node(p)


## Where "Add piece" puts the next piece: to the right of the last piece (its collision width), else the origin.
func _next_slot() -> Vector3:
	var ps := pieces()
	if ps.is_empty():
		return Vector3.ZERO
	var last: PsxBuildingPiece = ps[-1]
	var rel := relative(last)
	var w := 1.0
	var box := last.box()
	if not box.is_empty():
		w = box["size"].x
	return rel.origin + rel.basis.x * w


# ------------------------------------------------------------------ kit data (shared, from the GLBs)
## The kit: {"glbs", "lighting", "names" (every Kit_* root node, GLB order, core kit first), "pieces": {name: info}}.
## Empty `kit_asset`: the union of EVERY manifest asset with kit type "building" (core kit + components such as
## building_openings), so one building mixes their pieces. Info: {"mesh", "extras", "decal", "asset",
## "children" (the GLB child meshes: glass panes, handles; see _kids_of), "mount" ({} or see _mounts)}.
func kit() -> Dictionary:
	if _kit.is_empty():
		_kit = PsxBuilding.load_kit(kit_asset)
	return _kit


## The data of one piece ({} if the kit has no such piece).
func piece_info(piece_name: String) -> Dictionary:
	return kit().get("pieces", {}).get(piece_name, {})


## The piece names of the kit (decals: only decals / only non-decals / all with decals = -1).
func piece_names(decals_only: int = -1) -> PackedStringArray:
	var out := PackedStringArray()
	var k := kit()
	for n in k.get("names", []):
		if decals_only == -1 or bool(k["pieces"][n]["decal"]) == (decals_only == 1):
			out.append(n)
	return out


func lighting() -> String:
	return String(kit().get("lighting", "hybrid"))


static func _manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var m = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return m if m is Dictionary else {}


## The manifest asset of a building kit (asset name, or "" = the first with kit type "building").
static func manifest_asset(asset_name: String = "") -> Dictionary:
	for a in _manifest().get("assets", []):
		if asset_name != "" and String(a.get("name", "")) == asset_name:
			return a
		if asset_name == "" and str(a.get("kit")) == "building":
			return a
	return {}


## Every manifest asset with kit type "building", manifest order.
static func manifest_assets() -> Array:
	var out: Array = []
	for a in _manifest().get("assets", []):
		if str(a.get("kit")) == "building":
			out.append(a)
	return out


## The kit of one asset (`asset_name`) or of all building assets ("" = the union). Cached per asset set.
static func load_kit(asset_name: String = "") -> Dictionary:
	var list: Array = []
	if asset_name != "":
		var a := PsxBuilding.manifest_asset(asset_name)
		if not a.is_empty():
			list.append(a)
	else:
		list = PsxBuilding.manifest_assets()
	if list.is_empty():
		return {}
	var key := "|".join(list.map(func(a): return String(a["glb"])))
	if _kits.has(key):
		return _kits[key]
	var pieces := {}
	var names: Array[String] = []
	var glbs: Array[String] = []
	for a in list:
		var g := PsxBuilding._load_glb(a)
		if g.is_empty():
			continue
		glbs.append(String(a["glb"]))
		for n in g["names"]:
			if pieces.has(n):
				push_warning("PsxBuilding: piece %s is in %s and %s; the first is used" % [n, pieces[n]["asset"], a["name"]])
				continue
			pieces[n] = g["pieces"][n]
			names.append(n)
	if names.is_empty():
		return {}
	var k := {"glbs": glbs, "glb": glbs[0], "name": String(list[0]["name"]), "lighting": String(list[0].get("lighting", "hybrid")),
		"names": names, "pieces": pieces}
	_kits[key] = k
	return k


## One GLB: its Kit_* root nodes with their child meshes and mounts. Cached per GLB path.
static func _load_glb(a: Dictionary) -> Dictionary:
	var glb := String(a["glb"])
	if _glbs.has(glb):
		return _glbs[glb]
	var ps := load(glb) as PackedScene
	if ps == null:
		return {}
	var v := ps.instantiate()
	var pieces := {}
	var names: Array[String] = []
	var layout := {}                            # name -> [transform in the GLB, mesh AABB]
	for c in v.get_children():
		if c is MeshInstance3D and String(c.name).begins_with(PIECE_PREFIX):
			var mi := c as MeshInstance3D
			var ex := PsxBuilding._extras(mi)
			pieces[String(c.name)] = {"mesh": mi.mesh, "extras": ex, "decal": bool(ex.get("psx_decal", false)),
				"asset": String(a["name"]), "children": PsxBuilding._kids_of(mi, Transform3D.IDENTITY, PsxBuilding._side_of(ex)),
				"sockets": PsxBuilding._sockets_of(mi, Transform3D.IDENTITY), "mount": {}}
			names.append(String(c.name))
			layout[String(c.name)] = [mi.transform, mi.mesh.get_aabb()]
	v.free()
	PsxBuilding._absorb(pieces, names, layout)
	PsxBuilding._mounts(pieces, layout)
	var g := {"names": names, "pieces": pieces}
	_glbs[glb] = g
	return g


static func _extras(n: Object) -> Dictionary:
	var e = n.get_meta("extras", {})
	return e if e is Dictionary else {}


## The child meshes of a GLB piece (any depth): [{"name", "mesh", "xf" (in the piece's space), "extras", "side"}].
## They belong to the piece (glass panes, door handles, hasp): they move and snap with it; no picker entries.
## "side" ("left" / "right" / ""): a hinged leaf shows the fittings of its own side only (psx_mount_side, else
## "left" / "right" in psx_mount_note; inherited by the children of a fitting).
static func _kids_of(n: Node, base: Transform3D, parent_side: String = "") -> Array:
	var out: Array = []
	for c in n.get_children():
		if not c is Node3D:
			continue
		var xf := base * (c as Node3D).transform
		var ex := PsxBuilding._extras(c)
		var side := PsxBuilding._side_of(ex)
		if side == "":
			side = parent_side
		if c is MeshInstance3D:
			out.append({"name": String(c.name), "mesh": (c as MeshInstance3D).mesh, "xf": xf, "extras": ex, "side": side})
		out.append_array(PsxBuilding._kids_of(c, xf, side))
	return out


## The leaf side of a fitting: psx_mount_side, else "left" / "right" in psx_mount_note ("left leaf (rotY 180)"); "".
static func _side_of(ex: Dictionary) -> String:
	var s := String(ex.get("psx_mount_side", "")).to_lower()
	if s == "left" or s == "right":
		return s
	var m := RegEx.create_from_string("\\b(left|right)\\b").search(String(ex.get("psx_mount_note", "")).to_lower())
	return m.get_string(1) if m != null else ""


## A Blender euler rotation in degrees (XYZ, glTF extras with Blender axes) as a Godot basis.
static func b2g_basis(deg) -> Basis:
	var r := Vector3.ZERO
	if deg is Array and (deg as Array).size() >= 3:
		r = Vector3(deg_to_rad(float(deg[0])), deg_to_rad(float(deg[1])), deg_to_rad(float(deg[2])))
	var rb := Basis(Vector3(0, 0, 1), r.z) * Basis(Vector3(0, 1, 0), r.y) * Basis(Vector3(1, 0, 0), r.x)
	var c := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))     # Blender axes -> Godot axes
	return c * rb * c.inverse()


## One psx_hinges entry as the leaf's transform in its frame (position + rotation_deg, Blender axes).
static func hinge_xf(h: Dictionary) -> Transform3D:
	return Transform3D(PsxBuilding.b2g_basis(h.get("rotation_deg")), PsxBuilding.b2g(h.get("position", [0, 0, 0])))


## Fittings of hinged leaves: a root node with psx_mount_on a hinged leaf (psx_interact "hinge"), or on another such
## fitting (the padlock on the staple), is not a piece of its own: it becomes a child mesh of that leaf, on the side
## from its psx_mount_note / psx_mount_side (else its host fitting's side), placed relative to that side's leaf
## (the frame's psx_hinges entry). Its own GLB children go with it.
static func _absorb(pieces: Dictionary, names: Array[String], layout: Dictionary) -> void:
	var done := {}                              # fitting name -> [leaf name, side]
	var changed := true
	while changed:
		changed = false
		for n in names.duplicate():
			var ex: Dictionary = pieces[n]["extras"]
			var on := String(ex.get("psx_mount_on", ""))
			var leaf := ""
			var side := PsxBuilding._side_of(ex)
			if done.has(on):
				leaf = done[on][0]
				if side == "":
					side = done[on][1]
			elif pieces.has(on) and String(pieces[on]["extras"].get("psx_interact", "")) == "hinge" and not pieces[n]["decal"]:
				leaf = on
			if leaf == "":
				continue
			var lx := PsxBuilding._leaf_layout(pieces, layout, leaf, side)
			var xf: Transform3D = lx.affine_inverse() * (layout[n][0] as Transform3D)
			var kids: Array = pieces[leaf]["children"]
			kids.append({"name": n, "mesh": pieces[n]["mesh"], "xf": xf, "extras": ex, "side": side, "fitting": true})
			for kd in pieces[n]["children"]:
				var k2: Dictionary = (kd as Dictionary).duplicate()
				k2["xf"] = xf * (kd["xf"] as Transform3D)
				if String(k2.get("side", "")) == "":
					k2["side"] = side
				kids.append(k2)
			done[n] = [leaf, side]
			pieces.erase(n)
			names.erase(n)
			layout.erase(n)
			changed = true


## Where a hinged leaf of `side` sits in the GLB layout: its frame (psx_mount_on) x that side's psx_hinges entry;
## else the leaf's own layout transform.
static func _leaf_layout(pieces: Dictionary, layout: Dictionary, leaf: String, side: String) -> Transform3D:
	var host := String(pieces[leaf]["extras"].get("psx_mount_on", ""))
	if side != "" and pieces.has(host) and layout.has(host):
		var hs = pieces[host]["extras"].get("psx_hinges")
		if hs is Array:
			for h in hs:
				if h is Dictionary and String(h.get("leaf", leaf)) == leaf and String(h.get("side", "")) == side:
					return (layout[host][0] as Transform3D) * PsxBuilding.hinge_xf(h)
	return layout[leaf][0]


## The sockets of a GLB piece (any depth; empties, not meshes): [{"name", "xf" (in the piece's space), "kind",
## "extras"}]. Kinds: the psx_light value ("omni"; also empties named SOCKET_LIGHT*: sign lights), "anchor"
## (psx_anchor or named SOCKET_anchor*: cable anchors for PsxCable, step 9), "emitter" (psx_emitter: the tap's
## water, "emitter" = the psx_emitter value in "extras"), "hose" (psx_hose_start: where a hose attaches, step 9).
static func _sockets_of(n: Node, base: Transform3D) -> Array:
	var out: Array = []
	for c in n.get_children():
		if not c is Node3D:
			continue
		var xf := base * (c as Node3D).transform
		var ex := PsxBuilding._extras(c)
		var cn := String(c.name)
		if not c is MeshInstance3D:
			var kind := ""
			if ex.has("psx_light") or cn.begins_with("SOCKET_LIGHT"):
				kind = String(ex.get("psx_light", "omni"))
			elif bool(ex.get("psx_anchor", false)) or cn.begins_with("SOCKET_anchor"):
				kind = "anchor"
			elif ex.has("psx_emitter"):
				kind = "emitter"
			elif bool(ex.get("psx_hose_start", false)):
				kind = "hose"
			if kind != "":
				out.append({"name": cn, "xf": xf, "kind": kind, "extras": ex})
		out.append_array(PsxBuilding._sockets_of(c, xf))
	return out


## A Blender-axes vector (glTF extras with "axes": "blender") in Godot axes: (x, z, -y).
static func b2g(v) -> Vector3:
	return Vector3(float(v[0]), float(v[2]), -float(v[1]))


## Mounted pieces: an accessory piece (psx_mount_on, psx_body "separate", psx_interact or psx_cells) whose GLB layout
## origin is OFF its grid (door leaves, the noren, the window card) is placed relative to a host piece: the piece named
## by its psx_mount_on, else its nearest on-grid piece in the same GLB layout (by distance to the host's mesh box).
## "mount" = {"host": name, "tracks": {track name: transform in the host's space}, "track_info": {track name:
## {"slide": Vector2 or null, "handle_side": "street" / "shop"}}}.
## Tracks come from the host's psx_tracks (each {name, y, axes "blender", handle_side, leaf, closed_offset, slide}:
## the entries whose leaf is this piece; closed_offset = the leaf origin in the host, Blender axes). Without them
## the GLB layout gives one track "outer" (noren, card), and old exports fall back to the free-text psx_track_y on
## the leaf: an inner track shifted along the slide axis by -psx_slide_inner[0] and deeper ("outer 0.06 ... inner 0.11").
static func _mounts(pieces: Dictionary, layout: Dictionary) -> void:
	var hosts: Array = []
	for n in layout:
		if not pieces[n]["decal"] and PsxBuilding._on_grid(layout[n][0].origin, PsxBuilding._grid_of(pieces[n]["extras"])):
			hosts.append(n)
	for n in layout:
		var info: Dictionary = pieces[n]
		var ex: Dictionary = info["extras"]
		if info["decal"] or hosts.has(n) or not PsxBuilding._accessory(ex):
			continue
		var o: Vector3 = layout[n][0].origin
		var best := String(ex.get("psx_mount_on", ""))
		if not hosts.has(best):
			best = ""
			var bd := INF
			for h in hosts:
				var box: AABB = (layout[h][0] as Transform3D) * (layout[h][1] as AABB)
				var d := o.distance_to(o.clamp(box.position, box.end))
				if d < bd:
					bd = d
					best = h
		if best == "":
			continue
		var outer: Transform3D = (layout[best][0] as Transform3D).affine_inverse() * (layout[n][0] as Transform3D)
		var tracks := {}
		var tinfo := {}
		var ht = pieces[best]["extras"].get("psx_tracks")
		if ht is Array:
			for t in ht:
				if not t is Dictionary or String(t.get("leaf", n)) != n:
					continue
				var tn := String(t.get("name", "main"))
				var xf := outer
				var co = t.get("closed_offset")
				if co is Array and (co as Array).size() >= 3:
					var at: Vector3 = PsxBuilding.b2g(co) if String(t.get("axes", "blender")) == "blender" else Vector3(float(co[0]), float(co[1]), float(co[2]))
					xf = Transform3D(outer.basis, at)
				tracks[tn] = xf
				var sl = t.get("slide")
				tinfo[tn] = {"slide": Vector2(float(sl[0]), float(sl[1])) if sl is Array and (sl as Array).size() >= 2 else null,
					"handle_side": String(t.get("handle_side", "street"))}
		var hh = pieces[best]["extras"].get("psx_hinges")
		if hh is Array:                          # hinged leaves: one track per psx_hinges entry ("left", "right")
			for h in hh:
				if not h is Dictionary or String(h.get("leaf", n)) != n:
					continue
				var hn := String(h.get("side", "main"))
				tracks[hn] = PsxBuilding.hinge_xf(h)
				tinfo[hn] = {"slide": null, "handle_side": "street", "hinge": {"axis": String(h.get("axis", ex.get("psx_axis", "Z"))),
					"min": float(h.get("min", ex.get("psx_min", 0.0))), "max": float(h.get("max", ex.get("psx_max", 90.0))),
					"swing": String(h.get("swing", ex.get("psx_swing", "outward")))}}
		if tracks.is_empty():
			tracks["outer"] = outer
			# fallback for old exports: the free-text psx_track_y on the leaf
			var ty := String(ex.get("psx_track_y", ""))
			var mo := RegEx.create_from_string("outer\\s+([0-9.]+)").search(ty)
			var mi := RegEx.create_from_string("inner\\s+([0-9.]+)").search(ty)
			if ex.get("psx_slide_inner") is Array and mo != null and mi != null:
				var axis := PsxProp.blender_axis(String(ex.get("psx_axis", "X")))
				var shift := axis * -float(ex["psx_slide_inner"][0]) + Vector3(0, 0, -(float(mi.get_string(1)) - float(mo.get_string(1))))
				tracks["inner"] = outer * Transform3D(Basis(), shift)
				tinfo["inner"] = {"slide": null, "handle_side": "shop"}
		info["mount"] = {"host": best, "tracks": tracks, "track_info": tinfo}


## An accessory piece: it belongs on another piece (leaf, noren, card), not on the grid by itself.
static func _accessory(ex: Dictionary) -> bool:
	return ex.has("psx_mount_on") or String(ex.get("psx_body", "")) == "separate" or ex.has("psx_interact") \
		or int(ex.get("psx_cells", 0)) > 1


static func _grid_of(ex: Dictionary) -> float:
	var g = ex.get("psx_grid", null)
	return float(g) if g != null and float(g) > 0.0 else 0.25


static func _on_grid(o: Vector3, g: float) -> bool:
	return o.distance_to(o.snapped(Vector3(g, g, g))) < 1e-4


## Mount a piece on a host piece of this building: `track` "outer" / "inner" (sliding leaves; "" = outer).
## Returns the piece (null for an unknown name or a piece that does not mount on that host).
func add_mounted(piece_name: String, host: PsxBuildingPiece, track: String = "") -> PsxBuildingPiece:
	var m: Dictionary = piece_info(piece_name).get("mount", {})
	if m.is_empty() or String(m["host"]) != host.piece:
		push_warning("PsxBuilding %s: %s does not mount on %s" % [name, piece_name, host.piece])
		return null
	var t := track if track != "" else String((m["tracks"] as Dictionary).keys()[0])
	if not (m["tracks"] as Dictionary).has(t):
		push_warning("PsxBuilding %s: %s has no %s track" % [name, piece_name, t])
		return null
	return add_piece(piece_name, relative(host) * (m["tracks"][t] as Transform3D))


## The nearest mount of a mounted piece within the preset's mount_reach of `at` (building space):
## [host piece, track, transform in the building] or [] if none is near.
func nearest_mount(piece_name: String, at: Vector3, exclude: Node = null) -> Array:
	var m: Dictionary = piece_info(piece_name).get("mount", {})
	if m.is_empty():
		return []
	var best: Array = []
	var bd := settings().mount_reach
	for h in pieces():
		if h == exclude or h.piece != String(m["host"]):
			continue
		var hr := relative(h)
		for t in m["tracks"]:
			var xf: Transform3D = hr * (m["tracks"][t] as Transform3D)
			var d := xf.origin.distance_to(at)
			if d <= bd:
				bd = d
				best = [h, String(t), xf]
	return best


# ------------------------------------------------------------------ materials (shared, per lighting mode)
## The material of surface `s` of a kit mesh for this building: the pack settings (Nearest Mipmap, back faces
## culled, per-vertex or unshaded), the inside face of a wall in render when `exterior`, the decal shader for decals.
## Materials are shared by NAME across the kits (Kit_Render of the core kit and of building_openings: one material).
## Glass (material extras psx_alpha_mode BLEND, psx_render_priority): alpha blended, that render priority.
## Cut-outs (psx_alpha_mode CLIP: the awning valance): alpha scissor 0.5, double-sided as exported.
## `cloth` (psx_cloth pieces) or a double-sided tinted material (awning canvas, valance): stays double-sided.
## `tint` (alpha > 0) on a material with the extra psx_tint (awning): albedo colour = tint, multiplied over its grey
## texture (one shared copy per tint).
## Surface layers (PsxMaterialLibrary): normal / ORM / emission maps stay (Nearest, GLB repeat) and the numbers come
## live from the material library (glTF material extras psx_material_type(s)); decals with a normal map use
## psx_decal_surface.gdshader (same dither fade and alpha scissor). No maps, no types: as before.
func surface_material(m: Mesh, s: int, exterior: bool, decal: bool, cloth: bool = false, tint: Color = Color(0, 0, 0, 0)) -> Material:
	var src := m.surface_get_material(s)
	var mode := lighting()
	if decal:
		return _decal_material(src, mode)
	if exterior and src != null and src.resource_name == INTERIOR_MAT:
		var ext := _find_material(EXTERIOR_MAT)
		if ext != null:
			return _fixed(ext, mode, src)
	if tint.a > 0.0 and PsxBuilding._extras(src).has("psx_tint"):
		return _fixed(src, mode, null, true, {"tint": tint})
	return _fixed(src, mode, null, cloth)


## The material of a cell surface (psx_cells pieces) showing cell offset `offset` (UV, Godot axes):
## - an emissive material (the sign panel): one shared pack copy per cell with uv1_offset (keeps the emission;
##   `lit` false: the same without emission, for an unlit sign or a building without power);
## - else (the window card): the family atlas shader; the cell is the instance uniform cell_offset (set by the piece).
func cell_material(src: Material, offset: Vector2 = Vector2.ZERO, lit: bool = true) -> Material:
	if src is BaseMaterial3D and (src as BaseMaterial3D).emission_enabled:
		return _fixed(src, lighting(), null, false, {"uv": offset, "dark": not lit})
	if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
		return PsxProp.atlas_material((src as BaseMaterial3D).albedo_texture, lighting(), false, src)
	return src


## Whether surface material `mat` of a psx_cells piece shows the cells: a material that no other (non-cells) piece
## of the kit uses (SignPanel on the sign middles, the card's own material). The shared frame material does not.
func is_cell_surface(mat: Material) -> bool:
	if mat == null:
		return false
	var k := kit()
	if not k.has("plain_mats"):
		var plain := {}
		for n in k.get("names", []):
			var info: Dictionary = k["pieces"][n]
			var cells := int(info["extras"].get("psx_cells", 0)) > 1
			var meshes: Array = [] if cells else [info["mesh"]]
			for kd in info["children"]:
				meshes.append(kd["mesh"])
			for msh in meshes:
				for s in (msh as Mesh).get_surface_count():
					var sm := (msh as Mesh).surface_get_material(s)
					if sm != null:
						plain[sm.resource_name] = true
		k["plain_mats"] = plain
	return not (k["plain_mats"] as Dictionary).has(mat.resource_name)


static func _mat_key(m: Material) -> String:
	if m == null:
		return "-"
	return m.resource_name if m.resource_name != "" else str(m.get_instance_id())


## A pack copy of a kit material. `inside_of` set: the render material sized for the inside face's UVs
## (same texel density: UV scale = interior texture width / render texture width, bottoms aligned at v = 1).
## `extra`: "tint" (Color: albedo colour), "uv" (Vector2: uv1_offset, a sign row), "dark" (true: no emission).
static func _fixed(src: Material, mode: String, inside_of: Material = null, cloth: bool = false, extra: Dictionary = {}) -> Material:
	if not src is BaseMaterial3D:
		return src
	var b := src as BaseMaterial3D
	var two := cloth and b.cull_mode == BaseMaterial3D.CULL_DISABLED
	var key := "%s|%s|%s|%s|%s" % [_mat_key(src), mode, "" if inside_of == null else _mat_key(inside_of), "2" if two else "", extra]
	if _mats.has(key):
		return _mats[key]
	var d := b.duplicate() as BaseMaterial3D
	d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	d.cull_mode = BaseMaterial3D.CULL_DISABLED if two else BaseMaterial3D.CULL_BACK
	d.roughness = 1.0
	d.metallic_specular = 0.0
	d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if mode == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var mx := PsxBuilding._extras(src)
	if String(mx.get("psx_alpha_mode", "")).to_upper() == "BLEND":
		d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif String(mx.get("psx_alpha_mode", "")).to_upper() == "CLIP":
		d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		d.alpha_scissor_threshold = 0.5
	if extra.has("tint"):
		d.albedo_color = extra["tint"]
		d.resource_name = "%s_tint_%s" % [src.resource_name, (extra["tint"] as Color).to_html(false)]
	if extra.has("uv"):
		d.uv1_offset = Vector3((extra["uv"] as Vector2).x, (extra["uv"] as Vector2).y, 0.0)
		d.resource_name = "%s_cell_%s" % [src.resource_name, extra["uv"]]
	if extra.get("dark", false):
		d.emission_enabled = false
	if mx.has("psx_render_priority"):
		d.render_priority = int(mx["psx_render_priority"])
	if inside_of is BaseMaterial3D:
		var ti := (inside_of as BaseMaterial3D).albedo_texture
		var tr := d.albedo_texture
		if ti != null and tr != null and tr.get_width() > 0:
			var k := float(ti.get_width()) / float(tr.get_width())
			d.uv1_scale = Vector3(k, k, 1.0)
			d.uv1_offset = Vector3(0.0, 1.0 - k, 0.0)
		d.resource_name = "%s_inside" % src.resource_name
	PsxMaterialLibrary.setup(d, src, mode)   # surface layers: maps + live library numbers (else unchanged)
	_mats[key] = d
	return d


static func _decal_material(src: Material, mode: String) -> Material:
	var key := "%s|%s|decal" % [_mat_key(src), mode]
	if _mats.has(key):
		return _mats[key]
	var sm := ShaderMaterial.new()
	var surf := PsxMaterialLibrary.per_pixel(PsxMaterialLibrary.info_of(src), mode)
	sm.shader = DECAL_SHADER_UNSHADED if mode == "painted" else (DECAL_SHADER_SURFACE if surf else DECAL_SHADER)
	if src is BaseMaterial3D:
		sm.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
	if surf:
		PsxMaterialLibrary.setup(sm, src, mode)   # normal / ORM / emission maps, live library numbers
	sm.resource_name = "Kit_Decals_fade"
	_mats[key] = sm
	return sm


## The first material of this name in the kit (every asset of it, pieces and their child meshes).
func _find_material(mat_name: String) -> Material:
	var k := kit()
	for n in k.get("names", []):
		var info: Dictionary = k["pieces"][n]
		var meshes: Array = [info["mesh"]]
		for kd in info["children"]:
			meshes.append(kd["mesh"])
		for m in meshes:
			for s in (m as Mesh).get_surface_count():
				var mat := (m as Mesh).surface_get_material(s)
				if mat != null and mat.resource_name == mat_name:
					return mat
	return null


# ------------------------------------------------------------------ placement
func settings() -> PsxBuildingPreset:
	if preset != null:
		return preset
	if Engine.is_editor_hint():
		return load(PRESET_PATH) as PsxBuildingPreset
	return PsxTuning.live(PRESET_PATH) as PsxBuildingPreset


## The building that contains a node (its nearest PsxBuilding ancestor), else null.
static func of(n: Node) -> PsxBuilding:
	var p := n.get_parent()
	while p != null:
		if p is PsxBuilding:
			return p
		p = p.get_parent()
	return null


## The transform of a node in this building's space (through any group nodes between them).
func relative(n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c := n
	while c != null and c != self:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## The rotation step of the kit pieces in degrees: the pack's grid.rotation_step_deg (manifest pack.grid), else the
## building preset's rotation_step (5). `st` null: the shared default preset.
static func rotation_step_of(st: PsxBuildingPreset = null) -> float:
	if _rot_step < 0.0:
		_rot_step = 0.0
		var g = _manifest().get("pack", {}).get("grid", {})
		if g is Dictionary and float(g.get("rotation_step_deg", 0.0)) > 0.0:
			_rot_step = float(g["rotation_step_deg"])
	if _rot_step > 0.0:
		return _rot_step
	if st == null:
		st = PsxTuning.live(PRESET_PATH) as PsxBuildingPreset
	return st.rotation_step if st != null else 5.0


## This building's rotation step in degrees (rotation_step_of with its preset).
func rotation_step() -> float:
	return PsxBuilding.rotation_step_of(settings())


## The floor faces floor decals (psx_decal_floor) lie on: the upward face of every flat piece (its bounds box is
## thinnest along one axis, at most half of the other two: floor tiles, steps, later the ground kit) or a piece with
## the extra psx_floor, whose face normal points up (more than 45 degrees from the wall); a wall tipped flat counts
## too. Each {"xf": the face frame in the building (y = the outward normal, origin on the face centre), "hx", "hz":
## half sizes along its x and z}.
func floor_faces() -> Array:
	var out: Array = []
	for p in pieces():
		if p is PsxBuildingDecal or p.is_cloth() or p.own_body():
			continue
		var b := p.box()
		if b.is_empty():
			continue
		var c: Vector3 = b["center"]; var s: Vector3 = b["size"]
		var thin := 0 if s.x <= s.y and s.x <= s.z else (1 if s.y <= s.z else 2)
		var others: Array = [s.x, s.y, s.z]
		others.remove_at(thin)
		if not bool(p.extras().get("psx_floor", false)) and s[thin] > 0.5 * minf(others[0], others[1]):
			continue
		var rel := relative(p)
		var rb := rel.basis.orthonormalized()
		for sg in [1.0, -1.0]:
			var ln := Vector3.ZERO
			ln[thin] = sg
			var n := (rb * ln).normalized()
			if n.y < 0.7071:
				continue
			# a face frame with y = n; x and z along the other two box axes
			var ax := (thin + 1) % 3; var az := (thin + 2) % 3
			var lx := Vector3.ZERO; lx[ax] = 1.0
			var x := (rb * lx).normalized()
			var z := x.cross(n).normalized()
			var hx: float = s[ax] / 2.0; var hz: float = s[az] / 2.0
			var fc := c + ln * (s[thin] / 2.0)
			out.append({"xf": Transform3D(Basis(x, n, z), rel * fc), "hx": hx, "hz": hz})
	return out


## The wall faces decals stick to: both big faces of every wall piece (and the faces of pillars), each
## {"xf": piece transform in the building, "z": plane z in the piece, "n": +1 front / -1 back, "x0", "x1", "y0", "y1"}.
func wall_faces() -> Array:
	var out: Array = []
	for p in pieces():
		if p is PsxBuildingDecal or not (p.is_wall() or p.piece.contains("Pillar")):
			continue
		var b := p.box()
		if b.is_empty():
			continue
		var c: Vector3 = b["center"]; var s: Vector3 = b["size"]
		var xf := relative(p)
		for n in [1.0, -1.0]:
			out.append({"xf": xf, "z": c.z + n * s.z / 2.0, "n": n, "x0": c.x - s.x / 2.0, "x1": c.x + s.x / 2.0,
				"y0": c.y - s.y / 2.0, "y1": c.y + s.y / 2.0})
	return out


# ------------------------------------------------------------------ the static body (game only)
## Collision of a piece (game only):
## - an ordinary piece: one box per psx_collision_parts entry (door frames: jambs, head, threshold, so the opening
##   is free), else its psx_collision bounds box; plus a box for each child mesh with psx_collision (glass panes:
##   thin boxes, tagged with the meta psx_impact_class; handles). All in the building's one StaticBody3D.
## - psx_body "separate" (PsxBuildingPiece.own_body()): no box in the static body. A sliding leaf (psx_interact
##   "slide") gets its own body (PsxBuildingLeaf, _make_piece_body); cloth (psx_cloth, the noren) gets none.
func _register(p: PsxBuildingPiece) -> void:
	if body == null or _shapes.has(p) or piece_bodies.has(p):
		return
	if p is PsxBuildingDecal:
		return
	if p.own_body():
		if p.is_cloth():
			return                          # walk-through (interim: cloth simulation comes later)
		var pb := _make_piece_body(p)
		if pb != null:
			piece_bodies[p] = pb
		return
	var list: Array = []
	for b in p.boxes() + p.kid_boxes():
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b["size"]
		cs.shape = bs
		cs.name = "Box_%s_%s" % [p.name, b["name"]]
		if b.has("impact_class"):
			cs.set_meta("psx_impact_class", b["impact_class"])
			cs.set_meta("psx_kid", String(b["name"]))
			cs.disabled = p.is_kid_broken(String(b["name"]))
		body.add_child(cs)
		list.append([cs, b["xf"]])
	if list.is_empty():
		push_warning("PsxBuilding %s: piece %s has no psx_collision" % [name, p.name])
		return
	_shapes[p] = list
	update_shape(p)
	if p.crank_kid() != "":                         # the awning crank rod: its own body (hold E)
		var ck := PsxBuildingCrank.new()
		ck.name = "Crank"
		ck.setup(p)
		p.add_child(ck, false, Node.INTERNAL_MODE_BACK)
		piece_bodies[p] = ck


func _unregister(p: PsxBuildingPiece) -> void:
	if _shapes.has(p):
		for e in _shapes[p]:
			if is_instance_valid(e[0]):
				(e[0] as Node).queue_free()
		_shapes.erase(p)
	if piece_bodies.has(p):
		var b: Node = piece_bodies[p]
		if is_instance_valid(b):
			b.queue_free()
		piece_bodies.erase(p)


## Move a piece's boxes with the piece (a piece moved in the running game).
func update_shape(p: PsxBuildingPiece) -> void:
	if not _shapes.has(p):
		return
	var rel := relative(p)
	for e in _shapes[p]:
		(e[0] as CollisionShape3D).transform = rel * (e[1] as Transform3D)


## The boxes of a piece changed size (an awning rolling up: PsxBuildingPiece.boxes() follows `extended`): set
## their sizes and places again (same count; else they are made again).
func refresh_boxes(p: PsxBuildingPiece) -> void:
	if not _shapes.has(p):
		return
	var bs: Array = p.boxes() + p.kid_boxes()
	var list: Array = _shapes[p]
	if bs.size() != list.size():
		_unregister(p)
		_register(p)
		return
	for i in bs.size():
		((list[i][0] as CollisionShape3D).shape as BoxShape3D).size = bs[i]["size"]
		list[i][1] = bs[i]["xf"]
	update_shape(p)


## The sign piece whose panel is dark (decrepit sign, S6): of the lit sign pieces (light sockets) the one with the
## lowest roll() is dark when that roll is under the sign preset's dark_panel_chance; null = none. At most one per
## building; a rising deterioration never revives it.
func dark_sign() -> PsxBuildingPiece:
	var best: PsxBuildingPiece = null
	for p in pieces():
		if p.lights().is_empty() or not p.lit:
			continue
		if best == null or p.roll() < best.roll():
			best = p
	if best == null or best.roll() >= PsxBuildingPiece.sign_settings().f("dark_panel_chance"):
		return null
	return best


## The awning cranks of this building (PsxBuildingCrank bodies, game only).
func cranks() -> Array[PsxBuildingCrank]:
	var out: Array[PsxBuildingCrank] = []
	for b in piece_bodies.values():
		if b is PsxBuildingCrank:
			out.append(b)
	return out


## The first box of a piece in the static body (null if none: decals, pieces with their own body, cloth).
func shape_of(p: PsxBuildingPiece) -> CollisionShape3D:
	return _shapes[p][0][0] if _shapes.has(p) else null


## Every box of a piece in the static body (parts and child boxes; empty if none).
func shapes_of(p: PsxBuildingPiece) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for e in _shapes.get(p, []):
		out.append(e[0])
	return out


## The glass boxes of a piece (CollisionShape3D with the meta psx_impact_class), in the static body or in its own
## body (a leaf's pane). For step 9 (breakable glass): the impact class says how it breaks.
func glass_of(p: PsxBuildingPiece) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	var all: Array = shapes_of(p)
	if piece_bodies.has(p):
		all.append_array((piece_bodies[p] as Node).get_children().filter(func(c): return c is CollisionShape3D))
		if piece_bodies[p] is PsxBuildingLeaf:
			for a in (piece_bodies[p] as PsxBuildingLeaf).attachments:
				if is_instance_valid(a):
					all.append_array(a.get_children().filter(func(c): return c is CollisionShape3D))
	for cs in all:
		if (cs as Node).has_meta("psx_impact_class"):
			out.append(cs)
	return out


## Interactive pieces (psx_body "separate"). Interim, until the real systems (step 9):
## - a sliding leaf (psx_interact "slide"): a PsxBuildingLeaf, an internal child of the piece (it moves with the
##   slide), with the leaf's box and its child boxes (glass, handle). E / Q opens and closes it.
## - a hinged leaf (psx_interact "hinge"): a PsxBuildingLeaf too (it swings with the piece), plus the bodies of its
##   fittings (PsxBuildingHasp for the hasp bar, PsxBuildingPadlock for the padlock; leaf.attachments).
## - a water tap (a child mesh with psx_interact "tap": Kit_Tap): a PsxBuildingTap with the tap's boxes; E / Q turns
##   the handle and runs the water stream (PsxWaterStream at the psx_emitter socket).
## - anything else: warns and returns null (no collision).
## HOOK (step 9): push (a leaf the player shoves), locked (PsxBuildingLeaf.locked / can_open), breakable glass
## (glass_of + psx_impact_class), cloth (psx_cloth).
func _make_piece_body(p: PsxBuildingPiece) -> Node3D:
	if p.is_slide() or p.is_hinge():
		var leaf := PsxBuildingLeaf.new()
		leaf.name = "Leaf"
		leaf.setup(p)
		p.add_child(leaf, false, Node.INTERNAL_MODE_BACK)
		return leaf
	if p.is_tap():
		var tap := PsxBuildingTap.new()
		tap.name = "Tap"
		p.add_child(tap, false, Node.INTERNAL_MODE_BACK)
		tap.setup(p)
		return tap
	push_warning("PsxBuilding %s: %s is interactive (psx_body); no handler for it yet" % [name, p.name])
	return null


# ------------------------------------------------------------------ impacts (PsxImpact, S1)
## Receiver (PsxImpact.hit): a hit on a pane box of the static body (meta psx_impact_class, psx_kid) at or above its
## class's break energy breaks that pane (break_pane). A leaf's pane is routed here by PsxBuildingLeaf.
func take_impact(h: Dictionary) -> bool:
	var sh: Object = h.get("shape")
	if h.get("collider") != body or sh == null or not (sh as Object).has_meta("psx_kid"):
		return false
	for p in _shapes:
		for e in _shapes[p]:
			if e[0] == sh:
				return break_pane(p, String(sh.get_meta("psx_kid")), h)
	return false


## Break one pane (a child mesh of `p` with psx_impact_class) when the hit `h` breaks its class (h.break): the mesh
## hides, its boxes (static body and the leaf's body) turn off, shards fall on the side the hit came from, and the
## posters of the piece (child meshes with the extra psx_poster: true or this pane's name; or named *Poster*) fall as
## thin loose props. Each pane breaks on its own. True if it broke.
func break_pane(p: PsxBuildingPiece, kid: String, h: Dictionary = {}) -> bool:
	if p == null or p.is_kid_broken(kid) or not bool(h.get("break", false)):
		return false
	var cls := String(h.get("class", ""))
	if not PsxImpactPreset.SHATTER.has(cls):
		return false
	var boxes: Array[CollisionShape3D] = []
	for cs in glass_of(p):
		if String(cs.get_meta("psx_kid", "")) == kid:
			boxes.append(cs)
	p.broken_kids[kid] = true
	var mi := p.kid(kid)
	if mi != null:
		mi.visible = false
	var dir: Vector3 = h.get("dir", Vector3.ZERO)
	for cs in boxes:
		cs.set_deferred("disabled", true)
		var xf := cs.global_transform
		var nrm := (xf.basis * Vector3.BACK).normalized()
		var bs := (cs.shape as BoxShape3D).size
		var toward := -dir.normalized() if dir.length() > 0.001 else nrm
		for b in PsxImpact.shatter_box(self, xf, bs, cls, toward, hash(p.name + kid)):
			shards.append(b)
	_drop_posters(p, kid)
	glass_broken.emit(p, kid)
	return true


## HOOK: the posters behind a pane fall when it breaks (no poster mesh exists yet: the shop window's price list will
## be a child mesh of the window piece with the extra psx_poster). Thin loose props of PsxImpactPreset.poster_mass.
func _drop_posters(p: PsxBuildingPiece, kid: String) -> void:
	for kd in p.kid_infos():
		var n := String(kd["name"])
		var e: Dictionary = kd.get("extras", {})
		var tag = e.get("psx_poster", null)
		var is_poster: bool = (tag is bool and tag) or (tag is String and String(tag) == kid) or (tag == null and n.contains("Poster"))
		if not is_poster or p.is_kid_broken(n):
			continue
		var mi := p.kid(n)
		if mi == null:
			continue
		p.broken_kids[n] = true
		mi.visible = false
		var src := MeshInstance3D.new()
		src.name = n
		src.mesh = mi.mesh
		for si in mi.get_surface_override_material_count():
			src.set_surface_override_material(si, mi.get_surface_override_material(si))
		var ex := e.duplicate()
		if not ex.has("psx_collision"):
			var bb := mi.mesh.get_aabb()
			var c := bb.get_center()
			ex["psx_collision"] = "box"
			ex["psx_collision_size"] = [maxf(bb.size.x, 0.01), maxf(bb.size.z, 0.004), maxf(bb.size.y, 0.01)]
			ex["psx_collision_offset"] = [c.x, -c.z, c.y]
		src.set_meta("extras", ex)
		var prop := PsxProp.from_node(src, PsxImpact.settings().f("poster_mass"), lighting())
		prop.name = "Loose%s" % n
		add_child(prop)
		prop.global_transform = mi.global_transform
		shards.append(prop)


## HOOK (Gym, Zoo; like PsxVending.restore_glass): every broken pane comes back (mesh and boxes), the shards and
## the fallen posters are removed.
func restore_glass() -> void:
	glass_restored.emit()
	for b in shards:
		if is_instance_valid(b):
			b.queue_free()
	shards.clear()
	for p in pieces():
		if p.broken_kids.is_empty():
			continue
		for kid in p.broken_kids:
			var mi := p.kid(String(kid))
			if mi != null:
				mi.visible = true
		p.broken_kids.clear()
		for cs in glass_of(p):
			cs.set_deferred("disabled", false)
		var own: Object = piece_bodies.get(p)
		if own is PsxBuildingPart:
			for c in (own as Node).get_children():
				if c is CollisionShape3D and (c as Node).has_meta("psx_kid"):
					(c as CollisionShape3D).set_deferred("disabled", false)


## HOOK (Gym, Zoo; like PsxVending.restore_glass): every hinged door of this building gets its padlock back, its
## leaves shut and its hasp bar down.
func restore_padlocks() -> void:
	for p in pieces():
		if p.has_hinges():
			p.restore_padlock()


## The door leaves of this building, sliding and hinged (PsxBuildingLeaf, game only).
func leaves() -> Array[PsxBuildingLeaf]:
	var out: Array[PsxBuildingLeaf] = []
	for b in piece_bodies.values():
		if b is PsxBuildingLeaf:
			out.append(b)
	return out


# ------------------------------------------------------------------ helpers for the Zoo and the smoke test
## Every piece of the kit in one row along +x (0.5 m apart, on the grid; a piece whose mesh reaches below its origin
## is raised by whole grid steps so it stands on the ground), decals on the widest wall pieces.
## Returns {piece name: the piece}.
func add_kit_row(gap: float = 0.5) -> Dictionary:
	var g := settings().grid
	var x := 0.0
	var placed := {}
	var walls: Array = []
	for n in piece_names(0):
		var aabb: AABB = (piece_info(n)["mesh"] as Mesh).get_aabb()
		var ox := ceilf((x - aabb.position.x) / g - 0.001) * g
		var oy := maxf(0.0, ceilf(-aabb.position.y / g - 0.001) * g)     # pieces hanging below their origin (tap, shoe) stand on the ground
		var p := add_piece(n, Transform3D(Basis(), Vector3(ox, oy, 0)))
		placed[n] = p
		if p.is_wall() and n.contains("Wall"):
			walls.append([aabb.size.x, aabb.size.y, ox])
		x = ox + aabb.end.x + gap
	walls.sort_custom(func(a, b): return a[0] > b[0])
	var ds := Array(piece_names(1))
	ds.sort_custom(func(a, b): return (piece_info(a)["mesh"] as Mesh).get_aabb().size.x > (piece_info(b)["mesh"] as Mesh).get_aabb().size.x)
	for i in mini(ds.size(), walls.size()):
		var dn: String = ds[i]
		var y := 0.0 if dn.contains("bottom") else 0.5
		placed[dn] = add_piece(dn, Transform3D(Basis(), Vector3(walls[i][2], y, 0.1)))
	return placed


## This building as a PackedScene (save it with ResourceSaver): kit meshes and materials are not stored, the
## pieces get them back from the kit at load. Pieces must be owned by the building (or set `owner` first).
func pack_scene() -> PackedScene:
	for p in pieces():
		p.strip_for_save()
	var ps := PackedScene.new()
	var err := ps.pack(self)
	for p in pieces():
		p._apply()
	return ps if err == OK else null
