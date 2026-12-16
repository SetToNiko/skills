class_name PsxBuildingPadlock
extends PsxBuildingPart
## The padlock of a hinged door in a PsxBuilding (psx-pipeline, building kit; interim until step 9). The kit's
## Kit_Padlock (psx_body "separate", psx_impact_class "padlock", psx_mount_on the staple on a leaf) is a fitting of
## that leaf (PsxBuilding._absorb); it gets this small body, an internal child of the leaf piece. It is there while
## the door frame's `locked` is on (default true).
## A hit of its class "padlock" (PsxImpactPreset: 150 J; B = a synthetic 1000 J hit) pops it off: PsxBuildingPiece.pop_padlock() puts a
## loose PsxProp padlock (preset padlock_mass, 0.3 kg) in its place, which drops; the frame's `locked` turns off.
## PsxBuilding.restore_padlocks() / PsxBuildingPiece.restore_padlock() put it back (Gym, Zoo).
## The box carries the meta psx_impact_class ("padlock") and is grown by PICK so the player can aim at it.

const PICK := 0.03


func setup(p: PsxBuildingPiece) -> void:
	piece = p
	clear_boxes()
	var kd := p.kid_info(kid_name)
	if kd.is_empty():
		return
	transform = p.kid_transform(kd)
	var b := PsxBuildingPiece.box_of(kd["extras"], kid_name)
	if not b.is_empty():
		b["impact_class"] = impact_class()
		add_box(b, PICK)
	sync()


## The impact class for step 9 (psx_impact_class, "padlock").
func impact_class() -> String:
	return String(piece.kid_info(kid_name).get("extras", {}).get("psx_impact_class", "padlock"))


## Collision on while the padlock hangs on the door.
func sync() -> void:
	var on := piece.padlocked()
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not on


## Receiver (PsxImpact.hit): a hit of the padlock class (150 J, the player's B = 1000 J, a thrown prop) pops the
## padlock off (a loose prop drops). False if it is already gone or the hit is too weak.
func take_impact(h: Dictionary) -> bool:
	if h.get("collider") != self or not bool(h.get("break", false)):
		return false
	return piece.pop_padlock() != null


func hint() -> String:
	return "B break the padlock" if piece.padlocked() else ""


func outline_root() -> Node:
	return piece.kid(kid_name)
