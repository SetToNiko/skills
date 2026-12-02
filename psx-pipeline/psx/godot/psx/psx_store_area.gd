class_name PsxStoreArea
extends Node3D
## A store area (psx-pipeline 1.18): stocked items (PsxStock) whose position is inside this box use
## `stock_preset` to decide how easily they wake; stock outside every area uses the default
## res://psx/presets/stock_physics.tres. The box is centred on this node (its rotation and scale apply).
## Membership is decided when something hits the item (wake time), so areas can be added or moved at any
## time, also after the shelves are stocked. Overlapping areas: the first one found wins.
## A BOX FOR NOW: real store areas may need complex shapes (L-shaped aisles, several boxes, polygons); this
## node will change then. No physics body: an area costs nothing.

const GROUP := "psx_store_areas"

## Size of the box (metres), centred on the node.
@export var size: Vector3 = Vector3(4, 3, 4)
## How easily the stock in this area wakes. Empty: the default stock_physics.tres.
@export var stock_preset: PsxStockPreset


func _enter_tree() -> void:
	add_to_group(GROUP)


## True if a world position is inside the box.
func contains(world_pos: Vector3) -> bool:
	var p := global_transform.affine_inverse() * world_pos
	var h := size / 2.0
	return absf(p.x) <= h.x and absf(p.y) <= h.y and absf(p.z) <= h.z
