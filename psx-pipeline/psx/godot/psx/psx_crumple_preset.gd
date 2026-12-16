@tool
class_name PsxCrumplePreset
extends PsxPreset
## Crumple zones (physics QA pass job 3, agreed design Q1-Q3; PsxCrumple): cardboard boxes, the beer keg, soda cans.
## Each face (box) or ring x 120 deg sector (cylinder) is split into zones (`zones` per side: a live setting).
## GATED (playtest 1, I019): 3 stages per zone (1 dented, 2 crushed, 3 pancaked / flattened), each with a LOAD
## threshold (kg per m^2 of contact) and an IMPACT threshold (J per m^2 of contact), scaled by the prop's size
## ((size_ref / largest size)^size_exp: a small box is stiffer). Below the next threshold nothing changes; crossing it
## snaps the zone to that stage in snap_s (0.1 s). Each impact over the next threshold moves the hit zones ONE stage;
## a load sets the zones under it to the highest stage it passes. JAGGED (I020): every stage step adds a seeded fold
## pattern (sharp alternating creases, fold depth by stage), crumpled faces are flat shaded. The collision hull follows.
## Profiles: "box" (cardboard boxes: light, pancakes), "keg" (thin steel: about 10x the box thresholds, dents only,
## never pancakes: keg_max_stage < stages), "can" (aluminium: flattens; a FULL can is full_factor x stiffer).
## Thresholds are per m^2 of CONTACT (the hitter's or the load's footprint, at most the zone's face): a small heavy
## thing crumples more than a large light one. Pristine / decrepit values (an old box gives sooner).
## Default file res://psx/presets/crumple.tres (shared, live).

@export_group("Zones")
## Zones per side of a face (box: n x n per face; cylinder: n rings in the band x 3 sectors of 120 deg). Live: the
## damage map is resampled when it changes.
@export_range(1, 6, 1) var zones: int = 3
@export_range(1, 6, 1) var zones_decrepit: int = 3
## The number of stages (gated: 3 = dented, crushed, pancaked / flattened; the thresholds are t1..t3).
@export_range(3, 3, 1) var stages: int = 3
@export_range(3, 3, 1) var stages_decrepit: int = 3
## Crossing a threshold snaps the zone to the next stage in this time (s).
@export_range(0.01, 1.0, 0.01) var snap_s: float = 0.1
@export_range(0.01, 1.0, 0.01) var snap_s_decrepit: float = 0.1
## Under a LOAD a box gives way at most this fast (m/s of its height) while it snaps to the next stage.
@export_range(0.05, 5.0, 0.05) var collapse_speed: float = 0.2
@export_range(0.05, 5.0, 0.05) var collapse_speed_decrepit: float = 0.2
## Thresholds scale with the prop size: x (size_ref of the profile / the largest size) ^ size_exp.
@export_range(0.0, 2.0, 0.05) var size_exp: float = 0.5
@export_range(0.0, 2.0, 0.05) var size_exp_decrepit: float = 0.5
## Fold creases per zone width (the box export: 2 quads per zone; the crease spacing follows the mesh).
@export_range(0.5, 8.0, 0.5) var fold_creases: float = 2.0
@export_range(0.5, 8.0, 0.5) var fold_creases_decrepit: float = 2.0
## A load spreads to the neighbouring zones by this share (the walls carry it: a crate on part of the top crushes the
## whole box).
@export_range(0.0, 1.0, 0.05) var load_spread: float = 0.75
@export_range(0.0, 1.0, 0.05) var load_spread_decrepit: float = 0.8
## Jolt holds a light prop under a heavy load badly (it sinks into the floor): while loaded, a crumpling prop weighs at
## least load / this ratio in the solver (its real mass comes back when the load is gone).
@export_range(0.25, 50.0, 0.25) var load_mass_ratio: float = 1.0
@export_range(0.25, 50.0, 0.25) var load_mass_ratio_decrepit: float = 1.0
## The player standing on a prop: his weight (kg) over his foot area (m^2).
@export_range(10.0, 200.0, 1.0) var player_kg: float = 75.0
@export_range(10.0, 200.0, 1.0) var player_kg_decrepit: float = 75.0
@export_range(0.005, 0.5, 0.005) var foot_area: float = 0.05
@export_range(0.005, 0.5, 0.005) var foot_area_decrepit: float = 0.05
## A B key hit (synthetic) or a hitter without a size: this contact area (m^2).
@export_range(0.001, 0.5, 0.001) var default_area: float = 0.02
@export_range(0.001, 0.5, 0.001) var default_area_decrepit: float = 0.02
## Crumpling props do not bounce (physics material) and grip (friction).
@export_range(0.0, 1.0, 0.05) var bounce: float = 0.0
@export_range(0.0, 1.0, 0.05) var bounce_decrepit: float = 0.0
@export_range(0.0, 2.0, 0.05) var friction: float = 0.9
@export_range(0.0, 2.0, 0.05) var friction_decrepit: float = 0.9

@export_group("Box (cardboard)")
## Size the thresholds are given for (m, the largest size); fold depth at stage 3 (share of the half size).
@export_range(0.01, 2.0, 0.01) var box_size_ref: float = 0.4
@export_range(0.01, 2.0, 0.01) var box_size_ref_decrepit: float = 0.4
@export_range(0.0, 0.5, 0.005) var box_fold: float = 0.12
@export_range(0.0, 0.5, 0.005) var box_fold_decrepit: float = 0.12
## Load thresholds (kg per m^2 of contact) for stage 1 (dented), 2 (crushed), 3 (pancaked / flattened).
@export_range(1.0, 500000.0, 1.0) var box_load_t1: float = 25
@export_range(1.0, 500000.0, 1.0) var box_load_t1_decrepit: float = 15
@export_range(1.0, 500000.0, 1.0) var box_load_t2: float = 55
@export_range(1.0, 500000.0, 1.0) var box_load_t2_decrepit: float = 33
@export_range(1.0, 500000.0, 1.0) var box_load_t3: float = 120
@export_range(1.0, 500000.0, 1.0) var box_load_t3_decrepit: float = 72
## Impact thresholds (J per m^2 of contact): an impact at or over the NEXT stage's threshold moves the hit zones one stage.
@export_range(1.0, 5000000.0, 1.0) var box_impact_t1: float = 140
@export_range(1.0, 5000000.0, 1.0) var box_impact_t1_decrepit: float = 84
@export_range(1.0, 5000000.0, 1.0) var box_impact_t2: float = 530
@export_range(1.0, 5000000.0, 1.0) var box_impact_t2_decrepit: float = 318
@export_range(1.0, 5000000.0, 1.0) var box_impact_t3: float = 2000
@export_range(1.0, 5000000.0, 1.0) var box_impact_t3_decrepit: float = 1200
## The highest stage it reaches.
@export_range(1, 3, 1) var box_max_stage: int = 3
@export_range(1, 3, 1) var box_max_stage_decrepit: int = 3
## A FULL box (psx_full / fill_state) is this many times stiffer (the contents bear the load).
@export_range(1.0, 20.0, 0.5) var box_full_factor: float = 5.0
@export_range(1.0, 20.0, 0.5) var box_full_factor_decrepit: float = 3.0
## At the last stage: the height lost (share) and how far a side zone dents in (share of the half size).
@export_range(0.0, 0.95, 0.01) var box_squash: float = 0.85
@export_range(0.0, 0.95, 0.01) var box_squash_decrepit: float = 0.88
@export_range(0.0, 0.95, 0.01) var box_dent: float = 0.6
@export_range(0.0, 0.95, 0.01) var box_dent_decrepit: float = 0.7

@export_group("Keg (steel)")
## Size the thresholds are given for (m, the largest size); fold depth at stage 3 (share of the half size).
@export_range(0.01, 2.0, 0.01) var keg_size_ref: float = 0.6
@export_range(0.01, 2.0, 0.01) var keg_size_ref_decrepit: float = 0.6
@export_range(0.0, 0.5, 0.005) var keg_fold: float = 0.04
@export_range(0.0, 0.5, 0.005) var keg_fold_decrepit: float = 0.04
## Load thresholds (kg per m^2 of contact) for stage 1 (dented), 2 (crushed), 3 (pancaked / flattened).
@export_range(1.0, 500000.0, 1.0) var keg_load_t1: float = 250
@export_range(1.0, 500000.0, 1.0) var keg_load_t1_decrepit: float = 150
@export_range(1.0, 500000.0, 1.0) var keg_load_t2: float = 550
@export_range(1.0, 500000.0, 1.0) var keg_load_t2_decrepit: float = 330
@export_range(1.0, 500000.0, 1.0) var keg_load_t3: float = 1200
@export_range(1.0, 500000.0, 1.0) var keg_load_t3_decrepit: float = 720
## Impact thresholds (J per m^2 of contact): an impact at or over the NEXT stage's threshold moves the hit zones one stage.
@export_range(1.0, 5000000.0, 1.0) var keg_impact_t1: float = 250
@export_range(1.0, 5000000.0, 1.0) var keg_impact_t1_decrepit: float = 150
@export_range(1.0, 5000000.0, 1.0) var keg_impact_t2: float = 1000
@export_range(1.0, 5000000.0, 1.0) var keg_impact_t2_decrepit: float = 600
@export_range(1.0, 5000000.0, 1.0) var keg_impact_t3: float = 4000
@export_range(1.0, 5000000.0, 1.0) var keg_impact_t3_decrepit: float = 2400
## The highest stage it reaches.
@export_range(1, 3, 1) var keg_max_stage: int = 2
@export_range(1, 3, 1) var keg_max_stage_decrepit: int = 2
## A FULL keg (beer inside) is this many times stiffer.
@export_range(1.0, 50.0, 0.5) var keg_full_factor: float = 10.0
@export_range(1.0, 50.0, 0.5) var keg_full_factor_decrepit: float = 6.0
## At the last stage (if it got there): height lost and the radial dent (share of the radius).
@export_range(0.0, 0.95, 0.01) var keg_squash: float = 0.25
@export_range(0.0, 0.95, 0.01) var keg_squash_decrepit: float = 0.25
@export_range(0.0, 0.95, 0.01) var keg_dent: float = 0.3
@export_range(0.0, 0.95, 0.01) var keg_dent_decrepit: float = 0.3

@export_group("Can (aluminium)")
## Size the thresholds are given for (m, the largest size); fold depth at stage 3 (share of the half size).
@export_range(0.01, 2.0, 0.01) var can_size_ref: float = 0.12
@export_range(0.01, 2.0, 0.01) var can_size_ref_decrepit: float = 0.12
@export_range(0.0, 0.5, 0.005) var can_fold: float = 0.1
@export_range(0.0, 0.5, 0.005) var can_fold_decrepit: float = 0.1
## Load thresholds (kg per m^2 of contact) for stage 1 (dented), 2 (crushed), 3 (pancaked / flattened).
@export_range(1.0, 500000.0, 1.0) var can_load_t1: float = 1000
@export_range(1.0, 500000.0, 1.0) var can_load_t1_decrepit: float = 600
@export_range(1.0, 500000.0, 1.0) var can_load_t2: float = 2000
@export_range(1.0, 500000.0, 1.0) var can_load_t2_decrepit: float = 1200
@export_range(1.0, 500000.0, 1.0) var can_load_t3: float = 4000
@export_range(1.0, 500000.0, 1.0) var can_load_t3_decrepit: float = 2400
## Impact thresholds (J per m^2 of contact): an impact at or over the NEXT stage's threshold moves the hit zones one stage.
@export_range(1.0, 5000000.0, 1.0) var can_impact_t1: float = 400
@export_range(1.0, 5000000.0, 1.0) var can_impact_t1_decrepit: float = 240
@export_range(1.0, 5000000.0, 1.0) var can_impact_t2: float = 1550
@export_range(1.0, 5000000.0, 1.0) var can_impact_t2_decrepit: float = 930
@export_range(1.0, 5000000.0, 1.0) var can_impact_t3: float = 6000
@export_range(1.0, 5000000.0, 1.0) var can_impact_t3_decrepit: float = 3600
## The highest stage it reaches.
@export_range(1, 3, 1) var can_max_stage: int = 3
@export_range(1, 3, 1) var can_max_stage_decrepit: int = 3
## A FULL can is this many times stiffer.
@export_range(1.0, 20.0, 0.5) var can_full_factor: float = 3.0
@export_range(1.0, 20.0, 0.5) var can_full_factor_decrepit: float = 3.0
## Flattened: the band height lost (share) and the radial dent (share of the radius).
@export_range(0.0, 0.95, 0.01) var can_squash: float = 0.8
@export_range(0.0, 0.95, 0.01) var can_squash_decrepit: float = 0.8
@export_range(0.0, 0.95, 0.01) var can_dent: float = 0.8
@export_range(0.0, 0.95, 0.01) var can_dent_decrepit: float = 0.8


## The setting `key` of profile `p` ("box", "keg", "can").
func of(p: String, key: String) -> float:
	return f("%s_%s" % [p, key])
