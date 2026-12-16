@tool
class_name PsxRegisterPreset
extends PsxPreset
## The cash register (psx-pipeline batch 7e, PsxRegister): the drawer and how heavy a register the player lifts.
## Default file res://psx/presets/register.tres (shared, live). The screens' glow is the pack material library's
## neon emission (materials.tres), dark without building power.

@export_group("Drawer")
## The cash drawer slides open and shut at this speed (m/s): a spring kicks it out; a worn one sticks.
@export_range(0.05, 5.0, 0.05) var drawer_speed: float = 1.2
@export_range(0.05, 5.0, 0.05) var drawer_speed_decrepit: float = 0.5

@export_group("Carry")
## The player lifts a register up to this mass (kg): the 12 kg register is liftable although it is heavier than the
## player's CARRY_MAX (8 kg) (single value).
@export_range(0.0, 50.0, 0.5) var carry_max: float = 12.0

@export_group("Power")
## A register not inside a PsxBuilding takes its power from the nearest building whose bounds, grown by this many
## metres, contain it (single value).
@export_range(0.0, 10.0, 0.05) var building_reach: float = 1.0
