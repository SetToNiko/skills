class_name PsxSoftPreset
extends PsxPreset
## How soft a soft prop is (preset "bag", psx-pipeline 1.17). Pristine and decrepit (old, half-deflated) values;
## the scene's deterioration blends them. Edit res://psx/presets/soft_bag.tres in the Inspector.

@export_group("Seals")
## How far the top and bottom seals bend (degrees).
@export_range(0.0, 90.0, 0.5) var seal_max_deg: float = 35.0
@export_range(0.0, 90.0, 0.5) var seal_max_deg_decrepit: float = 45.0
## How fast the seals swing back and forth (swings per second).
@export_range(0.5, 10.0, 0.1) var seal_wobble_hz: float = 3.0
@export_range(0.5, 10.0, 0.1) var seal_wobble_hz_decrepit: float = 2.5
## Seconds until a wobble has died down.
@export_range(0.05, 3.0, 0.05) var seal_settle_s: float = 0.4
@export_range(0.05, 3.0, 0.05) var seal_settle_s_decrepit: float = 0.6
## How strongly moving and turning make the seals flap (1 = default).
@export_range(0.0, 5.0, 0.05) var seal_movement_flap: float = 1.0
@export_range(0.0, 5.0, 0.05) var seal_movement_flap_decrepit: float = 1.3

@export_group("Corners")
## How far the corners pull in (metres).
@export_range(0.0, 0.1, 0.001) var corner_max_m: float = 0.02
@export_range(0.0, 0.1, 0.001) var corner_max_m_decrepit: float = 0.03

@export_group("Dent")
## The deepest dent (fraction of the bag squashed along the hit).
@export_range(0.0, 0.6, 0.01) var dent_max: float = 0.25
@export_range(0.0, 0.6, 0.01) var dent_max_decrepit: float = 0.35
## The impact speed (m/s) that gives the deepest dent.
@export_range(0.5, 20.0, 0.1) var dent_full_speed: float = 6.0
@export_range(0.5, 20.0, 0.1) var dent_full_speed_decrepit: float = 5.0
## Seconds for a dent to spring back.
@export_range(0.05, 3.0, 0.05) var dent_spring_s: float = 0.25
@export_range(0.05, 3.0, 0.05) var dent_spring_s_decrepit: float = 0.35

@export_group("Held")
## The most a held bag swings behind your movement (degrees).
@export_range(0.0, 80.0, 0.5) var hold_sway_max_deg: float = 30.0
@export_range(0.0, 80.0, 0.5) var hold_sway_max_deg_decrepit: float = 40.0
## Sway per walking speed (degrees per m/s), up to the max.
@export_range(0.0, 60.0, 0.5) var hold_sway_per_speed: float = 12.0
@export_range(0.0, 60.0, 0.5) var hold_sway_per_speed_decrepit: float = 16.0
## How quickly the sway follows your movement (higher = snappier).
@export_range(0.5, 30.0, 0.1) var hold_sway_follow: float = 7.0
@export_range(0.5, 30.0, 0.1) var hold_sway_follow_decrepit: float = 5.0
## Overshoot when the sway settles (0 = none, 0.9 = swings a lot).
@export_range(0.0, 0.95, 0.01) var hold_overshoot: float = 0.3
@export_range(0.0, 0.95, 0.01) var hold_overshoot_decrepit: float = 0.45
## How firmly a held bag turns to face you.
@export_range(1.0, 40.0, 0.5) var hold_face_firmness: float = 14.0
@export_range(1.0, 40.0, 0.5) var hold_face_firmness_decrepit: float = 10.0

@export_group("Resting")
## How much a resting bag wobbles when you brush past (1 = default).
@export_range(0.0, 5.0, 0.05) var brush_strength: float = 1.0
@export_range(0.0, 5.0, 0.05) var brush_strength_decrepit: float = 1.3
## A prop hitting a resting (frozen) bag faster than this (m/s) knocks it loose. Only bags that are not shelf or
## hook stock: stock wakes by PsxStockPreset (stock_physics.tres or its PsxStoreArea).
@export_range(0.1, 10.0, 0.1) var knock_speed: float = 2.0
@export_range(0.1, 10.0, 0.1) var knock_speed_decrepit: float = 1.5
