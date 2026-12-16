@tool
class_name PsxPole
extends Node3D
## A pole of the street furniture (psx-pipeline, pole kit, step 5): a utility pole, telephone pole or street-light post
## assembled from the modules of a pole kit GLB (manifest kit "pole": utility_pole). Add a PsxPole node in the editor
## (or PsxPole.new() in code), set its settings in the Inspector; it rebuilds at once (@tool).
## Settings: `shaft` (concrete / wood / steel), `crossarms` 0-3 (0.6 m apart at the top), `insulators_per_arm` 2-6
## (spread evenly over the crossarm's psx_insulator_span), `side_anchors` (a list of heights, 0-4 shaft brackets for
## service drops, all on the side `side_anchor_angle`), `sign_mounts` 0-4 (PsxPoleSign: height of the board's bottom,
## side angle, atlas cell), switches `sleeve` (guard sleeve sections from the ground to 2 m), `plate` (number plate at
## its psx_mount height, interim: the painted number only), `step_bolts` (from 2.5 m every 0.45 m, alternating
## +90 / -90 degrees). Numbers: the preset res://psx/presets/pole.tres (PsxPolePreset).
## Modules (glTF extras of the kit GLB, any depth, one node per module): psx_module "shaft" (psx_shaft concrete / wood /
## steel, psx_shaft_r [base, top] radius, psx_shaft_h height; pivot base centre), "sleeve", "number_plate",
## "step_bolt", "crossarm" (pivot on the shaft axis, psx_insulator_span), "insulator" (pivot at the pin base, sits on
## the crossarm's top face; the arm turns its psx_out to `crossarm_angle`), "side_anchor", "sign" (psx_cells / psx_cell_axis / psx_cell_names), "sign_strap" (ring on the shaft
## axis). Surface modules (plate, bolt, side bracket, sign) sit with their pivot on the shaft surface: the radius at
## that height (linear taper between psx_shaft_r over psx_shaft_h), facing out along their `out` axis (the extra
## psx_out, a Blender axis such as "-Y"; else the side of the module's box that is one-sided from the pivot). Sleeve
## sections and sign straps scale in x / z to the shaft radius at their height.
## Anchors: every SOCKET_anchor* empty (psx_anchor) of an insulator or side bracket becomes a PsxCableAnchor (group
## "psx_cable_anchors") named anchor_<arm>_<n> (arm 0 = the top arm, n from local -x to +x) or anchor_side_<n>
## (side_anchors order), for PsxCable (step 9). No cables yet.
## Collision (interim until step 9, agreed: fully static): ONE StaticBody3D `body`: a cylinder (base radius, full shaft
## height), one box per crossarm and per sign (their psx_collision box, else the module's box). Nothing breaks or
## comes loose. The pivot snaps to the pack grid (0.25 m) and the rotation to 5 degree steps (pack grid rule), like
## the building kit pieces. Modules, anchors and the body are internal children (not saved; built again at load).
## Tests use `kit_scene` (a synthetic module set built in code that follows the contract); empty = the manifest GLB.
## Idle costs nothing: no process.

const GROUP := "psx_poles"
const PRESET_PATH := "res://psx/presets/pole.tres"
const KIT := "pole"
const MAX_ARMS := 3
const MAX_SIDE := 4
const MAX_SIGNS := 4

## The manifest asset of the pole kit. Empty: the first manifest asset with kit "pole" (utility_pole).
@export var kit_asset: String = "":
	set(v):
		kit_asset = v
		_queue()
## The shaft module: concrete (power pole, 10 m), wood (telephone pole, 10 m) or steel (street-light post, 8 m).
@export_enum("concrete", "wood", "steel") var shaft: String = "concrete":
	set(v):
		shaft = v
		_queue()
## Crossarms at the top of the shaft, 0.6 m apart (preset crossarm_top, crossarm_spacing).
@export_range(0, 3) var crossarms: int = 1:
	set(v):
		crossarms = clampi(v, 0, MAX_ARMS)
		_queue()
## The side the crossarms are bolted to, degrees about the shaft (0 = local +z, the street side like the signs at
## angle 0; the arm's psx_out points there). The pivot stays on the shaft axis.
@export_range(-180.0, 180.0, 5.0) var crossarm_angle: float = 0.0:
	set(v):
		crossarm_angle = v
		_queue()
## Insulators on each crossarm, spread evenly over its psx_insulator_span (1.6 m).
@export_range(2, 6) var insulators_per_arm: int = 3:
	set(v):
		insulators_per_arm = clampi(v, 2, 6)
		_queue()
## Side brackets for service drops: one per height (metres, the bracket's pivot), at most 4.
@export var side_anchors: PackedFloat32Array = PackedFloat32Array([5.0]):
	set(v):
		side_anchors = v
		_queue()
## The side of the side brackets in degrees about the shaft (0 = local +z, the pole's front; 90 = local +x).
@export_range(-180.0, 180.0, 5.0) var side_anchor_angle: float = 90.0:
	set(v):
		side_anchor_angle = v
		_queue()
## Sign boards with two straps each (PsxPoleSign: height of the bottom edge, side angle, cell), at most 4.
@export var sign_mounts: Array[PsxPoleSign] = []:
	set(v):
		for s in sign_mounts:
			if s != null and s.changed.is_connected(_queue):
				s.changed.disconnect(_queue)
		sign_mounts = v
		for s in sign_mounts:
			if s != null and not s.changed.is_connected(_queue):
				s.changed.connect(_queue)
		_queue()

@export_group("Switches")
## The yellow / black guard sleeve from the ground to the preset's sleeve_height (2 sections of 1 m).
@export var sleeve: bool = true:
	set(v):
		sleeve = v
		_queue()
## The number plate at its psx_mount height (3.5 m). Interim: the painted number only (no text slot yet).
@export var plate: bool = true:
	set(v):
		plate = v
		_queue()
## The side the plate faces, degrees about the shaft (0 = local +z).
@export_range(-180.0, 180.0, 5.0) var plate_angle: float = 0.0:
	set(v):
		plate_angle = v
		_queue()
## Step bolts from 2.5 m every 0.45 m, alternating +90 / -90 degrees about the shaft (out of reach from the ground).
@export var step_bolts: bool = true:
	set(v):
		step_bolts = v
		_queue()

@export_group("Placement")
## Snap the pivot (base centre) to the grid and the rotation to 5 degree steps whenever the pole moves.
@export var snap_to_grid: bool = true
## Placement numbers. Empty: res://psx/presets/pole.tres.
@export var preset: PsxPolePreset:
	set(v):
		if preset != null and preset.changed.is_connected(_queue):
			preset.changed.disconnect(_queue)
		preset = v
		_queue()
## A module set to use instead of the manifest GLB (tests: a synthetic set that follows the contract). Empty: the
## manifest asset (`kit_asset`).
@export var kit_scene: PackedScene:
	set(v):
		kit_scene = v
		_queue()

## The static body (cylinder + crossarm and sign boxes).
var body: StaticBody3D
## The kit in use: {"modules": {key: info}, "plain_mats": {...}}; {} when there is none.
var kit: Dictionary = {}
var lighting := "hybrid"
var _parts: Dictionary = {}                  # module kind -> Array of Node3D
var _anchors: Array[PsxCableAnchor] = []
var _snapping := false
var _queued := false
var _preset_live: PsxPolePreset

static var _kits: Dictionary = {}            # key (glb path / scene id) -> kit
static var _warned: Dictionary = {}


func _init() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	set_notify_local_transform(true)
	var st := settings()
	if st != null and not st.changed.is_connected(_queue):
		st.changed.connect(_queue)
	build()
	snap()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and not _snapping:
		snap()


func _queue() -> void:
	if not is_node_ready() or _queued:
		return
	_queued = true
	_deferred_build.call_deferred()


func _deferred_build() -> void:
	_queued = false
	if is_inside_tree():
		build()


# ------------------------------------------------------------------ kit
## The manifest asset of a pole kit (asset name, or "" = the first with kit "pole"); {} if none.
static func manifest_asset(asset_name: String = "") -> Dictionary:
	for a in PsxKit.assets():
		if asset_name != "" and String(a.get("name", "")) == asset_name:
			return a
		if asset_name == "" and str(a.get("kit")) == KIT:
			return a
	return {}


## The kit of a module scene (cached per GLB path or scene). Modules: every node with the extra psx_module (shafts
## keyed "shaft_<psx_shaft>"); the first of a key wins.
static func kit_of(ps: PackedScene) -> Dictionary:
	if ps == null:
		return {}
	var key := ps.resource_path if ps.resource_path != "" else "scene:%d" % ps.get_instance_id()
	if _kits.has(key):
		return _kits[key]
	var root := ps.instantiate()
	var mods := {}
	PsxPole._find_modules(root, mods)
	root.free()
	var plain := {}                          # material names of modules without cells (the sign's own material is not)
	for k in mods:
		if int(mods[k]["extras"].get("psx_cells", 0)) > 1:
			continue
		for m in PsxPole._meshes_of(mods[k]):
			for s in (m as Mesh).get_surface_count():
				var sm := (m as Mesh).surface_get_material(s)
				if sm != null:
					plain[sm.resource_name] = true
	var kt := {"modules": mods, "plain_mats": plain}
	_kits[key] = kt
	return kt


static func _find_modules(n: Node, mods: Dictionary) -> void:
	for c in n.get_children():
		var ex := PsxBuilding._extras(c)
		if ex.has("psx_module") and c is Node3D:
			var k := String(ex["psx_module"])
			if k == "shaft":
				k = "shaft_%s" % String(ex.get("psx_shaft", "concrete")).to_lower()
			if mods.has(k):
				push_warning("PsxPole: module %s twice (%s); the first is used" % [k, c.name])
				continue
			var mesh: Mesh = (c as MeshInstance3D).mesh if c is MeshInstance3D else null
			var info := {"name": String(c.name), "key": k, "mesh": mesh, "extras": ex,
				"kids": PsxBuilding._kids_of(c, Transform3D.IDENTITY),
				"sockets": PsxBuilding._sockets_of(c, Transform3D.IDENTITY)}
			info["aabb"] = PsxPole._aabb_of(info)
			info["out"] = PsxPole._out_of(info)
			mods[k] = info
			continue
		PsxPole._find_modules(c, mods)


static func _meshes_of(info: Dictionary) -> Array:
	var out: Array = []
	if info["mesh"] != null:
		out.append(info["mesh"])
	for kd in info["kids"]:
		if kd["mesh"] != null:
			out.append(kd["mesh"])
	return out


## The box of a module in its own space (its mesh and child meshes).
static func _aabb_of(info: Dictionary) -> AABB:
	var bb := AABB()
	var first := true
	if info["mesh"] != null:
		bb = (info["mesh"] as Mesh).get_aabb()
		first = false
	for kd in info["kids"]:
		if kd["mesh"] == null:
			continue
		var b: AABB = (kd["xf"] as Transform3D) * (kd["mesh"] as Mesh).get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb


## The direction a surface module sticks out of the shaft, in its own space (horizontal unit vector): the extra
## psx_out (Blender axis "+X", "-Y", ...: Blender -> Godot), else the horizontal side of its box that is one-sided
## from the pivot (step bolt: 0 .. 0.22 m along one axis), the largest reach first.
static func _out_of(info: Dictionary) -> Vector3:
	var o := String(info["extras"].get("psx_out", "")).strip_edges().to_upper()
	if o != "":
		var sgn := -1.0 if o.begins_with("-") else 1.0
		match o.trim_prefix("-").trim_prefix("+"):
			"X": return Vector3(sgn, 0, 0)
			"Y": return Vector3(0, 0, -sgn)      # Blender +Y = Godot -z
	var bb: AABB = info["aabb"]
	var best := Vector3(0, 0, 1)
	var best_score := INF
	for axis in [0, 2]:
		var hi := maxf(bb.end[axis], 0.0)
		var lo := maxf(-bb.position[axis], 0.0)
		var big := maxf(hi, lo)
		if big < 1e-6:
			continue
		var score := minf(hi, lo) / big - big * 1e-3          # one-sided first, then the longer reach
		if score < best_score:
			best_score = score
			best = Vector3.ZERO
			best[axis] = 1.0 if hi >= lo else -1.0
	return best


## The kit in use (the `kit_scene`, else the manifest asset's GLB).
func load_kit() -> Dictionary:
	if kit_scene != null:
		lighting = "hybrid"
		var a0 := PsxPole.manifest_asset(kit_asset)
		if not a0.is_empty():
			lighting = String(a0.get("lighting", "hybrid"))
		return PsxPole.kit_of(kit_scene)
	var a := PsxPole.manifest_asset(kit_asset)
	if a.is_empty():
		_warn_once("no_kit", "PsxPole %s: no pole kit in the manifest (kit \"pole\"); nothing to build" % name)
		return {}
	lighting = String(a.get("lighting", "hybrid"))
	return PsxPole.kit_of(load(String(a["glb"])) as PackedScene)


func _warn_once(key: String, text: String) -> void:
	if not _warned.has(key):
		_warned[key] = true
		push_warning(text)


## The module info of a kind ("shaft" = the chosen shaft); {} if the kit has none.
func module_info(kind: String) -> Dictionary:
	var mods: Dictionary = kit.get("modules", {})
	if kind == "shaft":
		if mods.has("shaft_%s" % shaft):
			return mods["shaft_%s" % shaft]
		for k in mods:
			if String(k).begins_with("shaft_"):
				return mods[k]
		return {}
	return mods.get(kind, {})


func settings() -> PsxPolePreset:
	if preset != null:
		return preset
	if _preset_live == null:
		_preset_live = (load(PRESET_PATH) if Engine.is_editor_hint() else PsxTuning.live(PRESET_PATH)) as PsxPolePreset
		if _preset_live == null:
			_preset_live = PsxPolePreset.new()
	return _preset_live


# ------------------------------------------------------------------ shaft
## The shaft height (psx_shaft_h, else its box top).
func shaft_height() -> float:
	var info := module_info("shaft")
	if info.is_empty():
		return 0.0
	var h = info["extras"].get("psx_shaft_h")
	return float(h) if h != null else (info["aabb"] as AABB).end.y


## The shaft radius at height h: linear taper from psx_shaft_r[0] (base) to psx_shaft_r[1] (top) over the height
## (else half the box width, no taper).
func shaft_radius(h: float) -> float:
	var info := module_info("shaft")
	if info.is_empty():
		return 0.0
	var r = info["extras"].get("psx_shaft_r")
	var r0: float
	var r1: float
	if r is Array and (r as Array).size() >= 2:
		r0 = float(r[0]); r1 = float(r[1])
	else:
		var bb: AABB = info["aabb"]
		r0 = maxf(bb.size.x, bb.size.z) / 2.0; r1 = r0
	var hh := shaft_height()
	return lerpf(r0, r1, clampf(h / hh, 0.0, 1.0)) if hh > 0.0 else r0


# ------------------------------------------------------------------ build
## Build the pole from its settings (again): modules, anchors, body.
func build() -> void:
	_clear()
	kit = load_kit()
	if module_info("shaft").is_empty():
		if not kit.is_empty():
			_warn_once("no_shaft", "PsxPole %s: the kit has no shaft module" % name)
		return
	var st := settings()
	var hh := shaft_height()
	var sh := _spawn("shaft", Transform3D.IDENTITY, "Shaft")
	if not ("shaft_%s" % shaft) in kit["modules"]:
		_warn_once("shaft_" + shaft, "PsxPole %s: no %s shaft in the kit; %s used" % [name, shaft, module_info("shaft")["key"]])
	body = StaticBody3D.new()
	body.name = "Body"
	add_child(body, false, Node.INTERNAL_MODE_BACK)
	var cyl := CylinderShape3D.new()
	cyl.radius = shaft_radius(0.0)
	cyl.height = hh
	_shape(cyl, Transform3D(Basis(), Vector3(0, hh / 2.0, 0)), "Shaft")
	# guard sleeve: sections stacked from the ground, scaled to the shaft
	var si := module_info("sleeve")
	if sleeve and not si.is_empty():
		var bb: AABB = si["aabb"]
		var w := maxf(bb.size.x, bb.size.z) / 2.0
		var n := maxi(1, ceili(st.sleeve_height / maxf(bb.size.y, 0.01) - 0.001))
		for i in n:
			var y0 := i * bb.size.y
			var k := (shaft_radius(y0 + bb.size.y / 2.0) + st.sleeve_clearance) / maxf(w, 0.001)
			_spawn("sleeve", Transform3D(Basis().scaled(Vector3(k, 1, k)), Vector3(0, y0 - bb.position.y, 0)), "Sleeve%d" % i)
	# crossarms and insulators
	var arm := module_info("crossarm")
	var ins := module_info("insulator")
	var lowest := hh
	if not arm.is_empty():
		var abb: AABB = arm["aabb"]
		var span := float(arm["extras"].get("psx_insulator_span", abb.size.x * 0.9))
		for a in crossarms:
			var y := hh - st.crossarm_top - a * st.crossarm_spacing
			lowest = minf(lowest, y)
			var axf := Transform3D(surface_xf(arm, y, crossarm_angle).basis, Vector3(0, y, 0))     # pivot on the axis
			var am := _spawn("crossarm", axf, "Crossarm%d" % a)
			am.set_meta("psx_arm", a)
			_boxes(arm, axf, "Crossarm%d" % a)
			if ins.is_empty():
				continue
			var top := PsxPole.arm_top(arm)
			var flip := -1.0 if axf.basis.x.x < -0.5 else 1.0       # n runs from the pole's -x to +x
			for j in insulators_per_arm:
				var x := flip * (-span / 2.0 + span * float(j) / float(insulators_per_arm - 1))
				var ixf := axf * Transform3D(Basis(), Vector3(x, top.y, top.z))
				_spawn("insulator", ixf, "Insulator_%d_%d" % [a, j])
				_anchor("anchor_%d_%d" % [a, j], ins, ixf)
	# side brackets (service drops)
	var sb := module_info("side_anchor")
	if not sb.is_empty():
		var n := mini(side_anchors.size(), MAX_SIDE)
		if side_anchors.size() > MAX_SIDE:
			_warn_once("side", "PsxPole %s: %d side anchors, at most %d are built" % [name, side_anchors.size(), MAX_SIDE])
		for k in n:
			var sxf := surface_xf(sb, side_anchors[k], side_anchor_angle)
			_spawn("side_anchor", sxf, "SideAnchor%d" % k)
			_anchor("anchor_side_%d" % k, sb, sxf)
	# number plate
	var pl := module_info("number_plate")
	if plate and not pl.is_empty():
		_spawn("number_plate", surface_xf(pl, plate_height(), plate_angle), "NumberPlate")
	# step bolts
	var bo := module_info("step_bolt")
	if step_bolts and not bo.is_empty():
		for i in bolt_heights().size():
			_spawn("step_bolt", surface_xf(bo, bolt_heights()[i], 90.0 if i % 2 == 0 else -90.0), "StepBolt%d" % i)
	# signs and their straps
	var sg := module_info("sign")
	var stp := module_info("sign_strap")
	if not sg.is_empty():
		if sign_mounts.size() > MAX_SIGNS:
			_warn_once("signs", "PsxPole %s: %d sign mounts, at most %d are built" % [name, sign_mounts.size(), MAX_SIGNS])
		var gbb: AABB = sg["aabb"]
		for i in mini(sign_mounts.size(), MAX_SIGNS):
			var m: PsxPoleSign = sign_mounts[i]
			if m == null:
				continue
			var gxf := surface_xf(sg, m.height - gbb.position.y, m.angle)
			var s := _spawn("sign", gxf, "Sign%d" % i)
			s.set_meta("psx_cell", m.cell)
			_apply_cell(s, sg, m.cell)
			_boxes(sg, gxf, "Sign%d" % i)
			if stp.is_empty():
				continue
			var tbb: AABB = stp["aabb"]
			var w := maxf(tbb.size.x, tbb.size.z) / 2.0
			var ys: Array = [m.height + st.strap_inset, m.height + gbb.size.y - st.strap_inset]
			if st.strap_inset * 2.0 >= gbb.size.y:
				ys = [m.height + gbb.size.y / 2.0]
			for k in ys.size():
				var y: float = ys[k]
				var rk := (shaft_radius(y) + st.strap_band) / maxf(w, 0.001)
				var b := Basis(Vector3.UP, deg_to_rad(m.angle)).scaled(Vector3(rk, 1, rk))
				var t := _spawn("sign_strap", Transform3D(b, Vector3(0, y - tbb.get_center().y, 0)), "SignStrap_%d_%d" % [i, k])
				t.set_meta("psx_radius", w * rk)
				t.set_meta("psx_height", y)


## Where the insulators of a crossarm stand, in the arm's space: y = the top of its box, z = the middle of the
## arm's top face (its vertices within 1 cm of the top; the braces below do not count). Cached in the info.
static func arm_top(info: Dictionary) -> Vector3:
	if info.has("top"):
		return info["top"]
	var bb: AABB = info["aabb"]
	var lo := INF
	var hi := -INF
	for m in PsxPole._meshes_of(info):
		for v in (m as Mesh).get_faces():
			if v.y >= bb.end.y - 0.01:
				lo = minf(lo, v.z); hi = maxf(hi, v.z)
	var t := Vector3(0, bb.end.y, (lo + hi) / 2.0 if lo <= hi else bb.get_center().z)
	info["top"] = t
	return t


## The transform of a surface module with its pivot on the shaft surface at height h, on side `deg` (degrees about
## the shaft, 0 = local +z), its out axis pointing away from the shaft.
func surface_xf(info: Dictionary, h: float, deg: float) -> Transform3D:
	var a := deg_to_rad(deg)
	var d := Vector3(sin(a), 0.0, cos(a))
	var o: Vector3 = info["out"]
	var yaw := atan2(d.x, d.z) - atan2(o.x, o.z)
	return Transform3D(Basis(Vector3.UP, yaw), d * shaft_radius(h) + Vector3(0, h, 0))


## The heights of the step bolts: from step_bolt_start every step_bolt_spacing, up to step_bolt_top_gap under the
## top of the shaft and step_bolt_arm_gap under the lowest crossarm.
func bolt_heights() -> PackedFloat32Array:
	var st := settings()
	var hh := shaft_height()
	var top := hh - st.step_bolt_top_gap
	if crossarms > 0 and not module_info("crossarm").is_empty():
		top = minf(top, hh - st.crossarm_top - (crossarms - 1) * st.crossarm_spacing - st.step_bolt_arm_gap)
	var out := PackedFloat32Array()
	var y := st.step_bolt_start
	while y <= top + 1e-4:
		out.append(y)
		y += st.step_bolt_spacing
	return out


## The number plate's height: the plate module's psx_mount "shaft@<h>", else the preset's plate_height.
func plate_height() -> float:
	var m := String(module_info("number_plate").get("extras", {}).get("psx_mount", ""))
	var at := m.find("@")
	if at >= 0 and m.substr(at + 1).is_valid_float():
		return m.substr(at + 1).to_float()
	return settings().plate_height


func _spawn(kind: String, xf: Transform3D, label: String) -> Node3D:
	var info := module_info(kind)
	var n: Node3D
	if info["mesh"] != null:
		var mi := MeshInstance3D.new()
		mi.mesh = info["mesh"]
		n = mi
	else:
		n = Node3D.new()
	n.name = label
	n.transform = xf
	n.set_meta("psx_module", kind)
	for kd in info["kids"]:
		if kd["mesh"] == null:
			continue
		var k := MeshInstance3D.new()
		k.name = String(kd["name"])
		k.mesh = kd["mesh"]
		k.transform = kd["xf"]
		n.add_child(k)
	add_child(n, false, Node.INTERNAL_MODE_BACK)
	PsxProp.fix_materials(n, lighting)
	if not _parts.has(kind):
		_parts[kind] = []
	(_parts[kind] as Array).append(n)
	return n


## A sign's atlas cell: the sign's own surfaces (a material no non-cells module uses) get the family atlas material
## and the instance uniform cell_offset = (cell / cells, 0) on axis "u" ((0, cell / cells) on "v"), like the window cards.
func _apply_cell(n: Node3D, info: Dictionary, c: int) -> void:
	if not n is MeshInstance3D:
		return
	var mi := n as MeshInstance3D
	var plain: Dictionary = kit.get("plain_mats", {})
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null and not plain.has(src.resource_name):
			mi.set_surface_override_material(s, PsxProp.atlas_material((src as BaseMaterial3D).albedo_texture, lighting, false, src))
	mi.set_instance_shader_parameter("cell_offset", PsxPole.cell_offset_of(info["extras"], c))


## The UV offset of cell c of a psx_cells module (Godot UV axes; clamped to the cells).
static func cell_offset_of(ex: Dictionary, c: int) -> Vector2:
	var n := maxi(1, int(ex.get("psx_cells", 1)))
	var k := float(clampi(c, 0, n - 1)) / float(n)
	return Vector2(0.0, k) if String(ex.get("psx_cell_axis", "u")).to_lower() == "v" else Vector2(k, 0.0)


## The cell names of the sign module (psx_cell_names: "izakaya_hanako,koryori_sakura").
func cell_names() -> PackedStringArray:
	var out := PackedStringArray()
	for s in String(module_info("sign").get("extras", {}).get("psx_cell_names", "")).split(",", false):
		out.append(s.strip_edges())
	return out


func _shape(sh: Shape3D, xf: Transform3D, label: String) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	cs.name = label
	body.add_child(cs)
	return cs


## The boxes of a crossarm or sign: its psx_collision box (Blender axes), else the module's box.
func _boxes(info: Dictionary, xf: Transform3D, label: String) -> void:
	var b := PsxBuildingPiece.box_of(info["extras"], label)
	if b.is_empty():
		var bb: AABB = info["aabb"]
		b = {"size": bb.size, "xf": Transform3D(Basis(), bb.get_center())}
	var bs := BoxShape3D.new()
	bs.size = b["size"]
	_shape(bs, xf * (b["xf"] as Transform3D), label)


## A cable anchor at the module's first anchor socket (else the top centre of its box, with a warning).
func _anchor(anchor_name: String, info: Dictionary, xf: Transform3D) -> void:
	var sk := {}
	for s in info["sockets"]:
		if String(s["kind"]) == "anchor":
			sk = s
			break
	if sk.is_empty():
		_warn_once("sock_" + String(info["key"]), "PsxPole: module %s has no SOCKET_anchor; the anchor sits on its box top" % info["name"])
		var bb: AABB = info["aabb"]
		sk = {"name": "", "xf": Transform3D(Basis(), Vector3(bb.get_center().x, bb.end.y, bb.get_center().z))}
	var a := PsxCableAnchor.new()
	a.piece = self
	a.index = _anchors.size()
	a.socket = String(sk["name"])
	a.name = anchor_name
	a.transform = xf * (sk["xf"] as Transform3D)
	add_child(a, false, Node.INTERNAL_MODE_BACK)
	_anchors.append(a)


func _clear() -> void:
	for c in get_children(true):
		if c is PsxCableAnchor or c == body or c.has_meta("psx_module"):
			remove_child(c)
			c.queue_free()
	body = null
	_parts.clear()
	_anchors.clear()


# ------------------------------------------------------------------ queries
## The built modules of a kind ("shaft", "sleeve", "crossarm", "insulator", "side_anchor", "number_plate",
## "step_bolt", "sign", "sign_strap").
func parts(kind: String) -> Array:
	return _parts.get(kind, [])


## The cable anchors of this pole (anchor_<arm>_<n>, anchor_side_<n>).
func anchors() -> Array[PsxCableAnchor]:
	return _anchors


## The anchor of this name (anchor_0_2, anchor_side_0), else null.
func anchor(anchor_name: String) -> PsxCableAnchor:
	for a in _anchors:
		if String(a.name) == anchor_name:
			return a
	return null


# ------------------------------------------------------------------ placement
## The grid of the pivot: the pack's grid.unit_m (manifest), else the preset.
func grid() -> float:
	var g = PsxKit.manifest().get("pack", {}).get("grid", {})
	if g is Dictionary and float(g.get("unit_m", 0.0)) > 0.0:
		return float(g["unit_m"])
	return settings().grid


## Snap the pivot to the grid (all three axes, in the parent's space) and the rotation to rotation steps about every
## axis (PsxBuildingPiece.snap_basis, the pack's grid.rotation_step_deg).
func snap() -> void:
	if not snap_to_grid or _snapping:
		return
	var g := grid()
	var want := Transform3D(PsxBuildingPiece.snap_basis(transform.basis, PsxBuilding.rotation_step_of()), transform.origin.snapped(Vector3(g, g, g)))
	if want.is_equal_approx(transform):
		return
	_snapping = true
	transform = want
	_snapping = false
