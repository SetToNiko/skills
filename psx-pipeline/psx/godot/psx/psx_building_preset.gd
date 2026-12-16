@tool
class_name PsxBuildingPreset
extends PsxPreset
## How a PsxBuilding places its pieces and decals (psx-pipeline, building kit). The placement settings are single
## values, NOT blended by deterioration (no _decrepit twins): a placement grid, not a look. The door, water and awning settings
## ("Doors", "Water", "Awning") have a pristine and a decrepit value (an old door runs slower, an old crank is stiff; the
## padlock numbers are the same in both for now). The sign lights moved to their own preset in step 10a
## (PsxSignLightPreset, res://psx/presets/sign_light.tres: light, panel glow, flicker, dark panel). Default file res://psx/presets/building.tres
## (shared, live: PsxTuning.live in the game; loaded in the editor). A building can use its own (`preset`).
## The fade width is blended by nothing either: the decal's own psx_decal_threshold (glTF extras) decides when it
## shows; deterioration (PsxSceneState) moves past it.

@export_group("Grid")
## The grid of the kit pieces in metres (fallback: each piece's psx_grid glTF extra wins). Pieces snap their
## position (pivot) to it on all three axes.
@export_range(0.05, 1.0, 0.05) var grid: float = 0.25
## The rotation step in degrees: pieces (and fixtures) turn about every axis (pitch, yaw, roll; tipping over is
## allowed) in these steps. The pack's grid.rotation_step_deg (manifest pack.grid) wins over this value.
@export_range(1.0, 90.0, 1.0) var rotation_step: float = 5.0

## Mounted pieces (door leaves, noren, window card) click onto a host piece's mount when they come this close
## (metres, from the mount's origin); farther away they snap to the grid.
@export_range(0.05, 2.0, 0.05) var mount_reach: float = 0.5

@export_group("Decals")
## Decals are not on the grid: they move in these steps along the wall face (1/16 m = 6.25 cm).
@export_range(0.005, 0.25, 0.0025) var decal_step: float = 0.0625
## The gap between a decal and the wall face it sticks to (5 mm), on the outward side of that face.
@export_range(0.0, 0.05, 0.001) var decal_gap: float = 0.005
## A decal fades in over this much deterioration above its threshold: hidden at or below the threshold,
## full at threshold + decal_fade (dithered in the shader, no alpha blending).
@export_range(0.01, 1.0, 0.01) var decal_fade: float = 0.1

@export_group("Doors")
## How fast a sliding leaf (PsxBuildingLeaf) opens and closes, in metres per second.
@export_range(0.1, 5.0, 0.05) var leaf_speed: float = 1.2
## The same for a decrepit building (deterioration 1): sticky tracks.
@export_range(0.1, 5.0, 0.05) var leaf_speed_decrepit: float = 0.5
## How fast a hinged leaf (store-room doors, PsxBuildingLeaf) swings open and shut, in degrees per second
## (0..100 deg in 0.83 s).
@export_range(10.0, 720.0, 5.0) var hinge_speed: float = 120.0
## The same for a decrepit building: stiff, sagging hinges.
@export_range(10.0, 720.0, 5.0) var hinge_speed_decrepit: float = 60.0
## How fast the hasp bar (PsxBuildingHasp) flips, in degrees per second (0..170 deg in 0.47 s).
@export_range(10.0, 1440.0, 10.0) var hasp_speed: float = 360.0
## The same for a decrepit building: a rusty hasp.
@export_range(10.0, 1440.0, 10.0) var hasp_speed_decrepit: float = 180.0
## The hasp bar must be flipped at least this far (degrees) before the leaves open.
@export_range(10.0, 170.0, 5.0) var bar_free_angle: float = 90.0
## The same for a decrepit building.
@export_range(10.0, 170.0, 5.0) var bar_free_angle_decrepit: float = 90.0
## Mass of the loose padlock after it is broken off (kg; PsxBuildingPiece.pop_padlock).
@export_range(0.05, 3.0, 0.05) var padlock_mass: float = 0.3
## The same for a decrepit building.
@export_range(0.05, 3.0, 0.05) var padlock_mass_decrepit: float = 0.3
## The speed the broken padlock pops off with, toward the street (m/s); then it drops.
@export_range(0.0, 5.0, 0.05) var padlock_pop_speed: float = 0.6
## The same for a decrepit building.
@export_range(0.0, 5.0, 0.05) var padlock_pop_speed_decrepit: float = 0.6

@export_group("Water")
## How fast a tap handle (PsxBuildingTap, Kit_TapHandle) turns, in degrees per second (0..90 deg in 0.5 s).
@export_range(10.0, 1440.0, 10.0) var tap_speed: float = 180.0
## The same for a decrepit building: a stiff, crusted tap.
@export_range(10.0, 1440.0, 10.0) var tap_speed_decrepit: float = 90.0
## Drops in the tap's water stream at once (PsxWaterStream; more = a fuller stream).
@export_range(1.0, 200.0, 1.0) var water_amount: float = 40.0
## The same for a decrepit building: a weak trickle.
@export_range(1.0, 200.0, 1.0) var water_amount_decrepit: float = 16.0
## The speed the water leaves the tap with, straight down (m/s); then it falls.
@export_range(0.0, 3.0, 0.05) var water_speed: float = 0.5
## The same for a decrepit building: low pressure.
@export_range(0.0, 3.0, 0.05) var water_speed_decrepit: float = 0.2
## The longest stream in metres: the floor ray reaches this far down; no floor within it = the stream falls this far
## and has no splash.
@export_range(0.1, 10.0, 0.1) var water_stream_length: float = 3.0
## The same for a decrepit building.
@export_range(0.1, 10.0, 0.1) var water_stream_length_decrepit: float = 3.0
## Drops in the splash where the stream hits the floor.
@export_range(0.0, 64.0, 1.0) var water_splash_amount: float = 12.0
## The same for a decrepit building.
@export_range(0.0, 64.0, 1.0) var water_splash_amount_decrepit: float = 6.0
## The size of one water drop (an unshaded cube, metres).
@export_range(0.002, 0.05, 0.001) var water_drop_size: float = 0.012
## The same for a decrepit building.
@export_range(0.002, 0.05, 0.001) var water_drop_size_decrepit: float = 0.012
## The water colour (light blue; snapped to the pack palette: "water").
@export var water_colour: Color = Color(0.66, 0.8, 0.9)
## The same for a decrepit building (snapped to the pack palette: "water").
@export var water_colour_decrepit: Color = Color(0.66, 0.8, 0.9)
## Litres per second the stream pours into a container it lands in (PsxContainer: buckets, bowls; batch 7b).
@export_range(0.0, 5.0, 0.01) var water_flow: float = 0.25
## The same for a decrepit building: low pressure.
@export_range(0.0, 5.0, 0.01) var water_flow_decrepit: float = 0.1

@export_group("Awning")
## How fast the awning crank (PsxBuildingCrank, E held) rolls the awning in or out: the fraction of the full
## extension per second (0.25 = 4 s from fully out to rolled up).
@export_range(0.02, 2.0, 0.01) var crank_speed: float = 0.25
## The same for a decrepit building: a stiff, rusty crank (10 s).
@export_range(0.02, 2.0, 0.01) var crank_speed_decrepit: float = 0.1
## One mouse-wheel step on the crank (fraction of the full extension; wheel up rolls the awning up).
@export_range(0.01, 0.5, 0.01) var crank_wheel_step: float = 0.05
## The same for a decrepit building.
@export_range(0.01, 0.5, 0.01) var crank_wheel_step_decrepit: float = 0.05
## Turns of the crank rod from fully out to rolled up (the rod turns as the awning moves; a look only).
@export_range(1.0, 60.0, 1.0) var crank_turns: float = 12.0
## The same for a decrepit building.
@export_range(1.0, 60.0, 1.0) var crank_turns_decrepit: float = 12.0
