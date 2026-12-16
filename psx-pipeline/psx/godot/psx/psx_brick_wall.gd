@tool
class_name PsxBrickWall
extends StaticBody3D
## A brick or block wall made in code with real relief (user rule 2026-12-16, material relief): one box (`size`,
## centred on the node like PsxKit.box) whose two big faces (normal to the thinner horizontal axis) are cut into
## per-brick geometry from the texture's brick layout (PsxRelief.layout_of: course height, brick length, bond offset
## and mortar width read from the texture at 64 px/m). The mortar is cut mortar_depth (8-10 mm) in; each brick sits
## +-brick_variation (seeded) about a face that far behind the box face, so nothing passes the box: the outer faces
## (ends, top, bottom) and the bounds stay on the box, and the collision is the plain box. The UVs follow the texture
## so the mortar pixels sit exactly in the cuts; the normal map stays.
## - `bond`: TEXTURE (the joints where the texture paints them), RUNNING / STACK (synthesized from the painted course
##   height, brick length and mortar width, each brick textured with a whole brick of the texture; `layout_override`
##   {course_px, brick_px, mortar_px, offset_px} changes them).
## - @tool: it builds in the editor and rebuilds on every change (size, seed, bond, surface, the preset).
## - In the game it rebuilds when the relief preset (res://psx/presets/relief.tres) or the deterioration changes
##   (deeper mortar, less even bricks decrepit) and emits `rebuilt` (also on PsxEvents).
## API: size, seed, bond, surface, tint, layout_override; get_layout(), set_layout(d), brick_count(), rebuild(),
## cut_samples() / face_samples() ([local position, uv] of the cut and brick face points), mesh(), box_shape().

## The wall was (re)built: `bricks` brick faces (both faces together).
signal rebuilt(bricks: int)

enum Bond { TEXTURE, RUNNING, STACK }

## The box (m), centred on the node.
@export var size := Vector3(2.0, 1.2, 0.2):
	set(v):
		size = v.max(Vector3(0.01, 0.01, 0.01))
		_queue()
## A template surface with a brick layout (res://textures/surfaces/surfaces.json, relief kind "bricks").
@export var surface := "gym_block_wall":
	set(v):
		surface = v
		_queue()
@export var bond: Bond = Bond.TEXTURE:
	set(v):
		bond = v
		_queue()
## The brick variation seed (0 = a random seed, rolled once per instance).
@export var seed := 1:
	set(v):
		seed = v
		_queue()
## Multiplies the texture (white = the texture's own colour).
@export var tint := Color.WHITE:
	set(v):
		tint = v
		_queue()
## RUNNING / STACK only: course_px, brick_px, mortar_px, offset_px (texture px at 64 px/m); empty = as painted.
@export var layout_override: Dictionary = {}:
	set(v):
		layout_override = v
		_queue()
## The relief values (empty: the shared live res://psx/presets/relief.tres).
@export var preset: PsxReliefPreset:
	set(v):
		if preset != null and preset.changed.is_connected(_queue):
			preset.changed.disconnect(_queue)
		preset = v
		if is_inside_tree() and not settings().changed.is_connected(_queue):
			settings().changed.connect(_queue)
		_queue()

var _mi: MeshInstance3D
var _cs: CollisionShape3D
var _pending := false
var _rolled := 0
var _bricks := 0
var _samples: Dictionary = {}


func _ready() -> void:
	_mi = MeshInstance3D.new()
	_mi.name = "Mesh"
	add_child(_mi, false, Node.INTERNAL_MODE_BACK)
	_cs = CollisionShape3D.new()
	_cs.name = "Box"
	add_child(_cs, false, Node.INTERNAL_MODE_BACK)
	var pr := settings()
	if not pr.changed.is_connected(_queue):
		pr.changed.connect(_queue)
	if not Engine.is_editor_hint():
		PsxTuning.watcher().deterioration_changed.connect(_on_det)
		PsxEventBus.forward(self)
	rebuild()


## The relief preset in use (the node's own, else the shared live one).
func settings() -> PsxReliefPreset:
	return preset if preset != null else PsxRelief.preset()


func _on_det(_v: float) -> void:
	_queue()


func _queue() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	_rebuild_deferred.call_deferred()


func _rebuild_deferred() -> void:
	_pending = false
	rebuild()


## Build the mesh and the collision box now.
func rebuild() -> void:
	if _mi == null:
		return
	var info: Dictionary = PsxKit.surfaces().get(surface, {})
	var tex := String(info.get("res", {}).get("colour", ""))
	var tile_a: Array = info.get("tile_m", [1.0, 1.0])
	var tile := Vector2(float(tile_a[0]), float(tile_a[1]))
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_value()
	var pr := settings()
	var mat := PsxKit.surface_material(surface, tint, "hybrid", false)
	var mesh: ArrayMesh
	if pr.enabled and not PsxRelief.layout_of(tex).is_empty():
		var bond_s := ["texture", "running", "stack"][bond] as String
		var m := PsxRelief.brick_box(size, tex, tile, rng, bond_s, layout_override, pr)
		mesh = m.commit(mat)
		_bricks = m.bricks
		_samples = {"cuts": m.cuts, "faces": m.faces}
	else:
		var m := PsxRelief.Mesher.new()
		for f in PsxRelief._box_faces(size, tile):
			PsxRelief.face(m, f, [], {"d": 0.0, "kind": "plain"})
		mesh = m.commit(mat)
		_bricks = 0
		_samples = {"cuts": [], "faces": []}
	_mi.mesh = mesh
	var bs := BoxShape3D.new()
	bs.size = size
	_cs.shape = bs
	rebuilt.emit(_bricks)


func _seed_value() -> int:
	if seed != 0:
		return seed
	if _rolled == 0:
		_rolled = randi() | 1
	return _rolled


## The layout in use: the texture's (PsxRelief.layout_of), with layout_override over its course_px / brick_px /
## mortar_px / offset_px.
func get_layout() -> Dictionary:
	var info: Dictionary = PsxKit.surfaces().get(surface, {})
	var lay := PsxRelief.layout_of(String(info.get("res", {}).get("colour", ""))).duplicate()
	for k in layout_override:
		lay[k] = layout_override[k]
	return lay


## Override the bond layout (course_px, brick_px, mortar_px, offset_px); switches a TEXTURE bond to RUNNING.
func set_layout(d: Dictionary) -> void:
	if bond == Bond.TEXTURE:
		bond = Bond.RUNNING
	layout_override = d


func brick_count() -> int:
	return _bricks


func cut_samples() -> Array:
	return _samples.get("cuts", [])


func face_samples() -> Array:
	return _samples.get("faces", [])


func mesh() -> ArrayMesh:
	return _mi.mesh as ArrayMesh if _mi != null else null


func box_shape() -> BoxShape3D:
	return _cs.shape as BoxShape3D if _cs != null else null
