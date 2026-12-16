class_name PsxBuildingHasp
extends PsxBuildingPart
## The hasp bar of a hinged door in a PsxBuilding (psx-pipeline, building kit; interim until step 9): a child mesh of
## a door leaf with psx_interact "hinge" (Kit_Hasp_Bar, 0..170 deg about its own Z) gets this small body, an internal
## child of the leaf piece at the bar's place. E (or Q) flips the bar open (to its psx_max) or back (to 0).
## It does not move while the door's padlock hangs in the staple (the frame's `locked`), and it closes again only
## when every leaf of the door is shut. The leaves open once the bar is at or past the preset's bar_free_angle
## (90 deg). Speed: the preset's hasp_speed (deg/s). The box is grown by PICK on each side so the player can aim at
## the thin bar in front of the leaf's bounds box.

## Pick margin (metres) around the bar's box: it sits inside the leaf's box (umbrella pegs make that box deep).
const PICK := 0.03

var _tw: Tween
var _up := false


func setup(p: PsxBuildingPiece) -> void:
	piece = p
	clear_boxes()
	var kd := p.kid_info(kid_name)
	if kd.is_empty():
		return
	transform = p.kid_transform(kd)
	var b := PsxBuildingPiece.box_of(kd["extras"], kid_name)
	if not b.is_empty():
		add_box(b, PICK)


## The bar's range in degrees (its psx_min .. psx_max).
func bar_range() -> Vector2:
	var e: Dictionary = piece.kid_info(kid_name).get("extras", {})
	return Vector2(float(e.get("psx_min", 0.0)), float(e.get("psx_max", 170.0)))


## The bar is flipped far enough for the leaves to open.
func flipped() -> bool:
	return piece.bar >= piece.bar_free_angle()


func can_close() -> bool:
	for l in piece.door_leaves():
		if l.swing > 0.01 or (piece.building != null and piece.building.piece_bodies.get(l) is PsxBuildingLeaf and (piece.building.piece_bodies[l] as PsxBuildingLeaf).moving()):
			return false
	return true


## Flip the bar open, or back when every leaf is shut. Nothing while the padlock is on.
func use() -> void:
	if piece.padlocked():
		return
	if _up and not can_close():
		return
	_up = not _up
	var target := bar_range().y if _up else bar_range().x
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var speed := 360.0
	if piece.building != null:
		speed = maxf(piece.building.settings().f("hasp_speed"), 1.0)
	var t := absf(target - piece.bar) / speed
	if t <= 0.0:
		piece.set_bar(target)
		return
	_tw = create_tween()
	_tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tw.tween_method(piece.set_bar, piece.bar, target, t)


## Back to 0 at once (restore hooks).
func close_now() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_up = false
	piece.set_bar(bar_range().x)


func moving() -> bool:
	return _tw != null and _tw.is_valid() and _tw.is_running()


func hint() -> String:
	if piece.padlocked():
		return "locked (padlock)"
	if _up:
		return "E close the bar" if can_close() else "close the doors first"
	return "E flip the bar"


func outline_root() -> Node:
	return piece.kid(kid_name)
