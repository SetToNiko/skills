class_name PsxSoftCapPreset
extends PsxPreset
## How soft a cap is (soft preset "cap": unstructured caps and soft hats, psx-pipeline:soft-body). Only the crown
## deforms (shader); the brim, strap and buckle never bend. Pristine and decrepit (old, worn) values; the scene's
## deterioration blends them. Edit res://psx/presets/soft_cap.tres in the Inspector (live while the game runs).
## Defaults agreed with the user (2026-12-04).

@export_group("Dent")
## The deepest dent from a hit (fraction of the crown squashed along the hit). It springs back.
@export_range(0.0, 0.6, 0.01) var dent_max: float = 0.15
@export_range(0.0, 0.6, 0.01) var dent_max_decrepit: float = 0.2
## The impact speed (m/s) that gives the deepest dent.
@export_range(0.5, 20.0, 0.1) var dent_full_speed: float = 6.0
@export_range(0.5, 20.0, 0.1) var dent_full_speed_decrepit: float = 6.0
## Seconds for a dent to spring back.
@export_range(0.05, 3.0, 0.05) var dent_spring_s: float = 0.25
@export_range(0.05, 3.0, 0.05) var dent_spring_s_decrepit: float = 0.25

@export_group("Wobble")
## How far the crown top sways behind movement, turning, landing, holding and brushing past (metres).
@export_range(0.0, 0.05, 0.001) var wobble_max_m: float = 0.01
@export_range(0.0, 0.05, 0.001) var wobble_max_m_decrepit: float = 0.01
## Seconds until a wobble has died down.
@export_range(0.05, 3.0, 0.05) var wobble_settle_s: float = 0.5
@export_range(0.05, 3.0, 0.05) var wobble_settle_s_decrepit: float = 0.75
## How fast the crown swings back and forth (swings per second).
@export_range(0.5, 10.0, 0.1) var wobble_hz: float = 3.0
@export_range(0.5, 10.0, 0.1) var wobble_hz_decrepit: float = 2.5
## How strongly movement shakes the crown (1 = as a real mass on a spring would).
@export_range(0.0, 5.0, 0.05) var wobble_gain: float = 1.0
@export_range(0.0, 5.0, 0.05) var wobble_gain_decrepit: float = 1.0
## How much brushing past a resting cap shakes the crown (1 = default).
@export_range(0.0, 5.0, 0.05) var brush_strength: float = 1.0
@export_range(0.0, 5.0, 0.05) var brush_strength_decrepit: float = 1.0

@export_group("Squash")
## The weight resting on the crown (kg) where it starts to flatten.
@export_range(0.0, 10.0, 0.05) var squash_start_kg: float = 0.1
@export_range(0.0, 10.0, 0.05) var squash_start_kg_decrepit: float = 0.1
## The weight (kg) that flattens it fully. The player standing on the cap counts as this weight.
@export_range(0.1, 50.0, 0.1) var squash_full_kg: float = 2.0
@export_range(0.1, 50.0, 0.1) var squash_full_kg_decrepit: float = 2.0
## Fully flattened: the crown top drops by this fraction of the crown height.
@export_range(0.0, 0.8, 0.01) var squash_full: float = 0.4
@export_range(0.0, 0.8, 0.01) var squash_full_decrepit: float = 0.3
## Seconds to flatten under a new weight.
@export_range(0.02, 2.0, 0.01) var squash_press_s: float = 0.15
@export_range(0.02, 2.0, 0.01) var squash_press_s_decrepit: float = 0.15
## Seconds to spring back after the weight is taken off.
@export_range(0.05, 3.0, 0.05) var squash_spring_s: float = 0.5
@export_range(0.05, 3.0, 0.05) var squash_spring_s_decrepit: float = 0.5

@export_group("Crush")
## Only a hit faster than this (m/s) crushes the crown for good (a drop from hand height lands at about 5.4 m/s).
@export_range(0.5, 30.0, 0.1) var crush_min_speed: float = 6.5
@export_range(0.5, 30.0, 0.1) var crush_min_speed_decrepit: float = 6.5
## The impact speed (m/s) at which one hit adds the whole crush_max (slower hits above crush_min_speed add less).
@export_range(0.5, 40.0, 0.1) var crush_full_speed: float = 12.0
@export_range(0.5, 40.0, 0.1) var crush_full_speed_decrepit: float = 12.0
## The deepest lasting crush, added up over several hits (fraction along the hit direction).
@export_range(0.0, 0.6, 0.01) var crush_max: float = 0.25
@export_range(0.0, 0.6, 0.01) var crush_max_decrepit: float = 0.35
## Seconds for the crush to pop out when the player picks the cap up.
@export_range(0.05, 3.0, 0.05) var crush_pop_s: float = 0.3
@export_range(0.05, 3.0, 0.05) var crush_pop_s_decrepit: float = 0.3

@export_group("Held")
## How firmly a held cap turns upright with its logo towards you.
@export_range(1.0, 40.0, 0.5) var hold_face_firmness: float = 14.0
@export_range(1.0, 40.0, 0.5) var hold_face_firmness_decrepit: float = 14.0

@export_group("Resting")
## A prop hitting a resting (frozen) cap faster than this (m/s) knocks it loose. Shelf stock: PsxStockPreset.
@export_range(0.1, 10.0, 0.1) var knock_speed: float = 2.0
@export_range(0.1, 10.0, 0.1) var knock_speed_decrepit: float = 2.0
