class_name PsxStoreArea
extends Node3D
## A store area (psx-pipeline 1.18): stocked items (PsxStock) whose position is inside this box use
## `stock_preset` to decide how easily they wake; stock outside every area uses the default
## res://psx/presets/stock_physics.tres. The box is centred on this node (its rotation and scale apply).
## Membership is decided when something hits the item (wake time), so areas can be added or moved at any
## time, also after the shelves are stocked. Overlapping areas: the first one found wins.
## Layout (psx-pipeline 1.19): `layout` (PsxStoreLayout: facings, fill) rules the gondolas whose run centre
## (PsxGondola.run_centre: the middle of the bays, 0.8 m up) is inside the box when they stock; empty = the
## default res://psx/presets/store_layout.tres. A gondola looks the areas up by group when it builds (an area
## added before it applies at once). An area that enters the tree after a gondola (or is moved in the same
## frame) restocks, at the end of that frame, the stocked gondolas inside it whose layout differs.
## A BOX FOR NOW: real store areas may need complex shapes (L-shaped aisles, several boxes, polygons); this
## node will change then. No physics body: an area costs nothing.

const GROUP := "psx_store_areas"

## Size of the box (metres), centred on the node.
@export var size: Vector3 = Vector3(4, 3, 4)
## How easily the stock in this area wakes. Empty: the default stock_physics.tres.
@export var stock_preset: PsxStockPreset
## How the gondolas in this area are stocked (facings, fill). Empty: the default store_layout.tres. Several
## areas may share one layout file.
@export var layout: PsxStoreLayout


func _enter_tree() -> void:
	add_to_group(GROUP)
	_claim.call_deferred()


## Restock the gondolas stocked before this area existed (or moved here) whose layout is no longer the one
## at their run centre.
func _claim() -> void:
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group(PsxGondola.GROUP):
		var g := n as PsxGondola
		if g != null and g.stocked and contains(g.run_centre()) and g.layout != PsxGondola.layout_at(g.run_centre()):
			g.restock()


## True if a world position is inside the box.
func contains(world_pos: Vector3) -> bool:
	var p := global_transform.affine_inverse() * world_pos
	var h := size / 2.0
	return absf(p.x) <= h.x and absf(p.y) <= h.y and absf(p.z) <= h.z
