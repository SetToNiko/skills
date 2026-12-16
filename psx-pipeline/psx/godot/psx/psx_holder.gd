class_name PsxHolder
extends Node3D
## A static holder (psx-pipeline batch 7e): a box that knows what lies in it. The counter's wire baskets
## (psx_container on a basket node), the drinks fridge's cavity and the register drawer's compartments
## (psx_compartment_boxes: coin cups, note slots) are holders. Props rest in them by plain physics (the holder's
## owner has the collision boxes); the holder only answers which bodies are in it: contents() = the rigid bodies
## whose collision centre (PsxContainer.centre_of) lies inside the box `size` around this node's origin (its own
## axes). Nothing runs at rest: it is a query (a physics shape query when asked), no process.
## Unlike PsxContainer (a container PROP: water, ride-along while carried, nesting) a holder never moves by itself;
## it moves with its parent (the register drawer slides, the coins stay in their cups by friction).
## `kind`: what it is for ("basket", "cavity", "coin", "note"; later the shop system fills coins and notes).

const GROUP := "psx_holders"

## The box (metres, this node's axes) around its origin.
@export var size := Vector3(0.3, 0.2, 0.3)
## What the holder is for (basket, cavity, coin, note).
@export var kind := ""


func _enter_tree() -> void:
	add_to_group(GROUP)


## True if a world point lies inside the box.
func has_point(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	var h := size / 2.0
	return absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z


## The rigid bodies whose collision centre lies in the box. `frozen`: also frozen ones (the fridge's lane stock).
func contents(frozen: bool = false) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	if not is_inside_tree():
		return out
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	q.shape = bs
	q.transform = global_transform
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var seen := {}
	for r in get_world_3d().direct_space_state.intersect_shape(q, 128):
		var b = r.get("collider")
		if not is_instance_valid(b) or not b is RigidBody3D or seen.has(b):
			continue
		seen[b] = true
		var rb := b as RigidBody3D
		if rb.freeze and not frozen:
			continue
		if rb is PsxFixturePart or rb is PsxBuildingPart:
			continue
		if has_point(PsxContainer.centre_of(rb)):
			out.append(rb)
	return out


## The holder a world point lies in, among `holders` (null: none).
static func at(holders: Array, p: Vector3) -> PsxHolder:
	for h in holders:
		if is_instance_valid(h) and (h as PsxHolder).has_point(p):
			return h
	return null
