@tool
class_name PsxReliefPreset
extends PsxPreset
## Material relief of the surfaces made in code (user rule 2026-12-16, psx-pipeline:detailing "Material relief"):
## how deep the mortar, joints and chamfers are cut INTO a box (the outer faces and the bounds stay on the box, the
## collision stays the plain box). Read when a relief mesh is built: PsxBrickWall rebuilds on a preset change and on
## a deterioration change; the level floors, kerbs, stands and the ramp plate are built once with the values of that
## moment. Pristine / decrepit (old mortar is eroded deeper, slabs and bricks sit less even, edges are worn rounder).
## Default file res://psx/presets/relief.tres (shared, live).

## Off: PsxKit.box and the floors build plain boxes again (the material and the collision are the same).
@export var enabled := true

@export_group("Bricks and blocks")
## How deep the mortar joints are cut into the wall face (m): 8-10 mm.
@export_range(0.0, 0.03, 0.0005) var mortar_depth: float = 0.008
@export_range(0.0, 0.03, 0.0005) var mortar_depth_decrepit: float = 0.01
## Each brick sits up to this much proud of or behind the mean brick face (m, seeded per wall): 1-2 mm. The mean
## face is this far behind the box face, so no brick passes the box.
@export_range(0.0, 0.005, 0.0001) var brick_variation: float = 0.001
@export_range(0.0, 0.005, 0.0001) var brick_variation_decrepit: float = 0.002
## The width of a cut joint (m); 0 = the mortar width painted in the texture (1 px = 15.6 mm at 64 px/m).
@export_range(0.0, 0.03, 0.0005) var joint_width: float = 0.0
@export_range(0.0, 0.03, 0.0005) var joint_width_decrepit: float = 0.0

@export_group("Floor slabs")
## The width of the joints between the 1 m floor slabs (m), centred in the texture's joint pixels.
@export_range(0.002, 0.015, 0.0005) var floor_joint_width: float = 0.01
@export_range(0.002, 0.015, 0.0005) var floor_joint_width_decrepit: float = 0.01
## How deep the floor joints are (m).
@export_range(0.0, 0.03, 0.0005) var floor_joint_depth: float = 0.01
@export_range(0.0, 0.03, 0.0005) var floor_joint_depth_decrepit: float = 0.01
## Each slab top sits up to 2 x this below the floor plane (m, seeded per floor): slightly uneven slabs.
@export_range(0.0, 0.005, 0.0001) var slab_variation: float = 0.001
@export_range(0.0, 0.005, 0.0001) var slab_variation_decrepit: float = 0.002

@export_group("Kerbs and stands")
## The chamfer on the two long top edges of a kerb (m): 10-20 mm.
@export_range(0.0, 0.04, 0.0005) var kerb_chamfer: float = 0.015
@export_range(0.0, 0.04, 0.0005) var kerb_chamfer_decrepit: float = 0.02
## The chamfer on every edge of a metal stand, plinth or table (m); at most a quarter of its thinnest side.
@export_range(0.0, 0.03, 0.0005) var stand_chamfer: float = 0.008
@export_range(0.0, 0.03, 0.0005) var stand_chamfer_decrepit: float = 0.01
## The square bolt head (m), its top flush with the stand face, at the bolts painted in the texture.
@export_range(0.004, 0.04, 0.001) var bolt_head: float = 0.014
@export_range(0.004, 0.04, 0.001) var bolt_head_decrepit: float = 0.014
## The square recess around the bolt head (m) and its depth (m): the head stands this high in it.
@export_range(0.006, 0.06, 0.001) var bolt_recess: float = 0.024
@export_range(0.006, 0.06, 0.001) var bolt_recess_decrepit: float = 0.024
@export_range(0.0, 0.01, 0.0005) var bolt_height: float = 0.003
@export_range(0.0, 0.01, 0.0005) var bolt_height_decrepit: float = 0.003

@export_group("Ramp plate")
## The height of the tread ribs of the chequer plate (m): the plate face is this far below the box top, the rib tops
## on it.
@export_range(0.0, 0.01, 0.0005) var rib_height: float = 0.003
@export_range(0.0, 0.01, 0.0005) var rib_height_decrepit: float = 0.002
