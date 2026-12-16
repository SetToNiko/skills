@tool
class_name PsxPoleSign
extends Resource
## One sign mount of a PsxPole (psx-pipeline, pole kit): the sign board module (psx_module "sign") with its two
## straps. Edit it in the PsxPole's `sign_mounts` list; the pole rebuilds.

## The height of the board's BOTTOM edge above the pole's base, in metres (multi: 2.0 and 3.4).
@export_range(0.0, 12.0, 0.05) var height: float = 2.0:
	set(v):
		height = v
		emit_changed()
## The side of the shaft the board sits on, in degrees about the shaft: 0 = the pole's local +z (its front),
## 90 = local +x. The board faces away from the shaft.
@export_range(-180.0, 180.0, 5.0) var angle: float = 0.0:
	set(v):
		angle = v
		emit_changed()
## The atlas cell of the board (psx_cells along psx_cell_axis "u", like the window cards; names from
## psx_cell_names: 0 izakaya_hanako, 1 koryori_sakura). Out of range: clamped.
@export_range(0, 15) var cell: int = 0:
	set(v):
		cell = v
		emit_changed()


static func make(h: float, deg: float = 0.0, c: int = 0) -> PsxPoleSign:
	var s := PsxPoleSign.new()
	s.height = h
	s.angle = deg
	s.cell = c
	return s
