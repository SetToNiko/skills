class_name PsxBuildingPart
extends RigidBody3D
## Base of the interactive bodies of a PsxBuilding (psx-pipeline, building kit; interim until step 9): door leaves
## (PsxBuildingLeaf: sliding and hinged), the hasp bar (PsxBuildingHasp) and the padlock (PsxBuildingPadlock).
## Frozen kinematic (mass 1000: the player does not carry or push it), an internal child of its piece, so it moves
## with the piece. The player aims at it: E (or Q) calls use(); B is a synthetic hit (PsxImpact) on the aimed box
## (take_impact; smash() does the same without a ray); the hint under the dot is hint();
## the yellow border goes around outline_root().

## The piece this body belongs to.
var piece: PsxBuildingPiece
## A fitting's child mesh in its piece (PsxBuildingPiece.kid()); "" for a leaf (the piece itself).
var kid_name := ""


func _init() -> void:
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	mass = 1000.0               # not carried (PsxPlayer.CARRY_MAX), not pushed (frozen)


## Build the boxes from the piece (again when the piece rebuilds its child meshes).
func setup(p: PsxBuildingPiece) -> void:
	piece = p


## The player's E / Q.
func use() -> void:
	pass


## B on this body without the player's ray: a synthetic hit (PsxImpact, 1000 J) on its first impact-class box
## (else its first box), toward the piece (into its face). True if something used it.
func smash() -> bool:
	var target: CollisionShape3D = null
	for c in get_children():
		if c is CollisionShape3D and (target == null or ((c as Node).has_meta("psx_impact_class") and not target.has_meta("psx_impact_class"))):
			target = c
	if target == null:
		return false
	return PsxImpact.synthetic_on(self, target, -(piece.global_basis * Vector3.BACK).normalized() if piece != null else Vector3.FORWARD)


## Receiver (PsxImpact.hit): a pane of this body (a leaf's glass: meta psx_kid) goes to its building (break_pane).
func take_impact(h: Dictionary) -> bool:
	var sh: Object = h.get("shape")
	if h.get("collider") != self or piece == null or piece.building == null:
		return false
	if sh == null or not (sh as Object).has_meta("psx_kid"):
		# the leaf's own box encloses its pane: a hit at the pane goes to the pane
		var panes: Array = get_children().filter(func(c): return c is CollisionShape3D and (c as Node).has_meta("psx_kid") and (c as Node).has_meta("psx_impact_class"))
		var p := PsxImpact.box_at(panes, h.get("point", global_position))
		if p == null:
			return false
		PsxImpact.reclassify(h, p)
		sh = p
	return piece.building.break_pane(piece, String(sh.get_meta("psx_kid")), h)


## The key hint the player shows when aiming at this body.
func hint() -> String:
	return ""


## The node the player outlines when aiming at this body.
func outline_root() -> Node:
	return piece


## Add one box ({"size", "xf", "name", "impact_class"?} in this body's space) grown by `grow` metres on each side
## (a pick margin for small fittings that sit inside a bigger box).
func add_box(b: Dictionary, grow: float = 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (b["size"] as Vector3) + Vector3.ONE * 2.0 * grow
	cs.shape = bs
	cs.name = "Box_%s" % b["name"]
	cs.transform = b["xf"]
	if b.has("impact_class"):
		cs.set_meta("psx_impact_class", b["impact_class"])
		if piece != null and piece.kid(String(b["name"])) != null:
			cs.set_meta("psx_kid", String(b["name"]))
			cs.disabled = piece.is_kid_broken(String(b["name"]))
	add_child(cs)
	return cs


func clear_boxes() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.queue_free()
