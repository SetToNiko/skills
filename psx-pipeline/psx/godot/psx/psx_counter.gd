@tool
class_name PsxCounter
extends Node3D
## A shop counter run (psx-pipeline batch 7e; manifest kit "counter": shop_counter). The kit GLB has one root node
## per module (Counter_Straight_100, Counter_Straight_150, Counter_Corner45, Counter_Basket_150; psx_kit "counter",
## psx_variant, fixture extras) and in each module an empty SOCKET_end (psx_chain_end) at the right end of its
## customer face (the corner's turns 90 deg). The counter is 0.6 m deep, so the run after the 45 deg corner starts
## 0.1 m off the 0.25 m grid: the modules do NOT snap to the grid, they CHAIN: module i + 1 stands with its origin and
## rotation on module i's SOCKET_end (chain_xf(i)). Only this node (= the first module's pivot, bottom-left of its
## customer face) snaps: its origin to the grid (x, z; height free) and its rotation to the pack's rotation steps
## (5 deg about every axis, PsxBuildingPiece.snap_basis), like the building kit pieces and fixtures.
## Each module is a static PsxFixture (internal child; root_node = its GLB node, snap off): one box per
## psx_collision_parts entry (worktop, panels, base, each shelf; the corner's boxes turned 45 deg about the vertical
## by their rot_z), the baskets' 5 boxes each (bottom + 4 walls: props sit in them) and a PsxHolder per basket
## (psx_container: holders(), contents()). The worktop is flat for the register; props rest on the open shelves on
## the staff side. Customers stand on the +z side of a straight module (Blender -Y), staff on the -z side; the
## corner turns the run LEFT (seen from above), so the staff area is inside the L.
## Edit `modules` (variant names in run order, e.g. ["Straight_100", "Basket_150", "Corner45", "Straight_100"]) in
## the Inspector or code: the run rebuilds at once (also in the editor). Code: PsxKit.counter(asset, modules).

const KIT := "counter"
const DEFAULT_ASSET := "shop_counter"

## The manifest asset (a kit "counter"). Empty: the first manifest asset with kit "counter".
@export var asset: String = "":
	set(v):
		asset = v
		_queue_build()
## The modules in run order: psx_variant names (Straight_100, Straight_150, Corner45, Basket_150) or GLB node names.
@export var modules: PackedStringArray = PackedStringArray(["Straight_100", "Basket_150", "Corner45", "Straight_100"]):
	set(v):
		modules = v
		_queue_build()
## Snap this node (the first module's pivot) to the grid and the rotation to rotation steps.
@export var snap_to_grid: bool = true
## The grid in metres (the pack's unit_m).
@export_range(0.05, 1.0, 0.05) var grid: float = 0.25

## Tests: the GLB scene to use. Null: the manifest asset's GLB.
var asset_scene: PackedScene
## The module fixtures in run order.
var fixtures: Array[PsxFixture] = []
var _queued := false
var _snapping := false


func _ready() -> void:
	if fixtures.is_empty():
		build()
	set_notify_local_transform(true)
	snap()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and not _snapping:
		snap()


func _queue_build() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	(func() -> void:
		_queued = false
		build()).call_deferred()


## The manifest asset name of the counter kit.
func asset_name() -> String:
	if asset != "":
		return asset
	for a in PsxKit.assets():
		if str(a.get("kit")) == KIT:
			return String(a["name"])
	return DEFAULT_ASSET


## The GLB root node of a module name: "Corner45" -> "Counter_Corner45" (a node whose psx_variant matches, or the name).
func node_name(module: String) -> String:
	for r in PsxCounter.module_names(asset_name(), asset_scene):
		if r == module or r.ends_with("_" + module):
			return r
	return module


## The module root node names of a counter kit GLB (root nodes with psx_kit "counter"), in GLB order.
static func module_names(a_name: String, scene: PackedScene = null) -> PackedStringArray:
	var out := PackedStringArray()
	var ps := scene
	if ps == null:
		var a := PsxKit.asset(a_name)
		if a.is_empty():
			return out
		ps = load(String(a["glb"])) as PackedScene
	if ps == null:
		return out
	var st := ps.get_state()
	for i in st.get_node_count():
		if String(st.get_node_path(i)).count("/") != 1:
			continue
		for k in st.get_node_property_count(i):
			if st.get_node_property_name(i, k) == &"metadata/extras":
				var e = st.get_node_property_value(i, k)
				if e is Dictionary and String((e as Dictionary).get("psx_kit", "")) == KIT:
					out.append(String(st.get_node_name(i)))
	return out


## Build the run: one PsxFixture per module, each on the previous module's SOCKET_end.
func build() -> void:
	for f in fixtures:
		if is_instance_valid(f):
			remove_child(f)
			f.queue_free()
	fixtures.clear()
	var an := asset_name()
	var xf := Transform3D.IDENTITY
	for i in modules.size():
		var f := PsxFixture.new()
		f.asset = an
		f.asset_scene = asset_scene
		f.root_node = node_name(String(modules[i]))
		f.snap_to_grid = false
		f.name = "M%d_%s" % [i, modules[i]]
		f.build()
		if f.visual == null:
			f.free()
			continue
		f.transform = xf
		add_child(f, false, Node.INTERNAL_MODE_BACK)
		fixtures.append(f)
		xf = xf * f.chain_end()


## The transform (counter space) where module i + 1 stands: module i's SOCKET_end.
func chain_xf(i: int) -> Transform3D:
	var f := fixtures[i]
	return f.transform * f.chain_end()


## Every basket holder of the run.
func holders() -> Array[PsxHolder]:
	var out: Array[PsxHolder] = []
	for f in fixtures:
		out.append_array(f.holders)
	return out


## The holder a world point lies in (null: none).
func holder_at(p: Vector3) -> PsxHolder:
	return PsxHolder.at(holders(), p)


## Every collision box of the run.
func boxes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for f in fixtures:
		out.append_array(f.boxes())
	return out


## The worktop top (counter space y) of the first module: where a register stands.
func worktop_y() -> float:
	var top := 0.0
	for f in fixtures:
		for cs in f.boxes():
			if String(cs.name).ends_with("_worktop"):
				top = maxf(top, cs.transform.origin.y + (cs.shape as BoxShape3D).size.y / 2.0)
	return top


## Snap: the origin to the grid in x and z (the parent's space; height free), the rotation to rotation steps.
func snap() -> void:
	if not snap_to_grid or _snapping:
		return
	var b := PsxBuildingPiece.snap_basis(transform.basis, PsxBuilding.rotation_step_of())
	var o := transform.origin
	var want := Vector3(roundf(o.x / grid) * grid, o.y, roundf(o.z / grid) * grid)
	if b.is_equal_approx(transform.basis) and want.is_equal_approx(o):
		return
	_snapping = true
	transform = Transform3D(b, want)
	_snapping = false
