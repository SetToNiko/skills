@tool
class_name PsxCrumplePreset
extends PsxPreset
## Crumple zones (physics QA pass job 3, agreed design Q1-Q3; PsxCrumple): cardboard boxes, the beer keg, soda cans.
## Each face (box) or ring x 120 deg sector (cylinder) is split into zones (`zones` per side: a live setting); the
## LOAD resting on a zone (kg per m^2 of contact) or the IMPACT that hit it (J per m^2 of contact) picks a zone
## STAGE (1 .. stages; the last stage = pancaked / flattened); impacts add up, a load holds its stage. The stage
## deforms the mesh vertices directly and the collision hull follows.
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
## The number of stages; the last one is pancaked (box) / flattened (can).
@export_range(2, 8, 1) var stages: int = 4
@export_range(2, 8, 1) var stages_decrepit: int = 4
## A load spreads to the neighbouring zones by this share (the walls carry it: a crate on part of the top crushes the
## whole box).
@export_range(0.0, 1.0, 0.05) var load_spread: float = 0.75
@export_range(0.0, 1.0, 0.05) var load_spread_decrepit: float = 0.8
## Stages per second a load crushes at (no jump: what rests on it sinks with it, no bounce).
@export_range(0.5, 40.0, 0.5) var crush_rate: float = 5.0
@export_range(0.5, 40.0, 0.5) var crush_rate_decrepit: float = 8.0
## Jolt holds a light prop under a heavy load badly (it sinks into the floor): while loaded, a crumpling prop weighs at
## least load / this ratio in the solver (its real mass comes back when the load is gone).
@export_range(1.0, 50.0, 0.5) var load_mass_ratio: float = 2.0
@export_range(1.0, 50.0, 0.5) var load_mass_ratio_decrepit: float = 2.0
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
## Load (kg per m^2 of contact) for stage 1 and for the last stage (pancaked); the stages between are spaced evenly
## on a log scale.
@export_range(1.0, 5000.0, 1.0) var box_load_stage1: float = 25.0
@export_range(1.0, 5000.0, 1.0) var box_load_stage1_decrepit: float = 15.0
@export_range(1.0, 50000.0, 1.0) var box_load_pancake: float = 120.0
@export_range(1.0, 50000.0, 1.0) var box_load_pancake_decrepit: float = 70.0
## Impact (J per m^2 of contact) for stage 1 and the last stage, per hit (hits add up).
@export_range(1.0, 50000.0, 1.0) var box_impact_stage1: float = 140.0
@export_range(1.0, 50000.0, 1.0) var box_impact_stage1_decrepit: float = 90.0
@export_range(1.0, 500000.0, 1.0) var box_impact_pancake: float = 2000.0
@export_range(1.0, 500000.0, 1.0) var box_impact_pancake_decrepit: float = 1300.0
## The highest stage it reaches (= stages: it pancakes).
@export_range(1, 8, 1) var box_max_stage: int = 4
@export_range(1, 8, 1) var box_max_stage_decrepit: int = 4
## A FULL box (psx_full / fill_state) is this many times stiffer (the contents bear the load).
@export_range(1.0, 20.0, 0.5) var box_full_factor: float = 5.0
@export_range(1.0, 20.0, 0.5) var box_full_factor_decrepit: float = 3.0
## At the last stage: the height lost (share) and how far a side zone dents in (share of the half size).
@export_range(0.0, 0.95, 0.01) var box_squash: float = 0.85
@export_range(0.0, 0.95, 0.01) var box_squash_decrepit: float = 0.88
@export_range(0.0, 0.95, 0.01) var box_dent: float = 0.6
@export_range(0.0, 0.95, 0.01) var box_dent_decrepit: float = 0.7

@export_group("Keg (steel)")
@export_range(1.0, 50000.0, 1.0) var keg_load_stage1: float = 250.0
@export_range(1.0, 50000.0, 1.0) var keg_load_stage1_decrepit: float = 150.0
@export_range(1.0, 500000.0, 1.0) var keg_load_pancake: float = 1200.0
@export_range(1.0, 500000.0, 1.0) var keg_load_pancake_decrepit: float = 700.0
@export_range(1.0, 500000.0, 1.0) var keg_impact_stage1: float = 250.0
@export_range(1.0, 500000.0, 1.0) var keg_impact_stage1_decrepit: float = 150.0
@export_range(1.0, 5000000.0, 1.0) var keg_impact_pancake: float = 4000.0
@export_range(1.0, 5000000.0, 1.0) var keg_impact_pancake_decrepit: float = 2500.0
## Never pancakes: it stops at this stage (dents only).
@export_range(1, 8, 1) var keg_max_stage: int = 2
@export_range(1, 8, 1) var keg_max_stage_decrepit: int = 2
## A FULL keg (beer inside) is this many times stiffer.
@export_range(1.0, 50.0, 0.5) var keg_full_factor: float = 10.0
@export_range(1.0, 50.0, 0.5) var keg_full_factor_decrepit: float = 6.0
## At the last stage (if it got there): height lost and the radial dent (share of the radius).
@export_range(0.0, 0.95, 0.01) var keg_squash: float = 0.25
@export_range(0.0, 0.95, 0.01) var keg_squash_decrepit: float = 0.25
@export_range(0.0, 0.95, 0.01) var keg_dent: float = 0.3
@export_range(0.0, 0.95, 0.01) var keg_dent_decrepit: float = 0.3

@export_group("Can (aluminium)")
@export_range(1.0, 500000.0, 1.0) var can_load_stage1: float = 1000.0
@export_range(1.0, 500000.0, 1.0) var can_load_stage1_decrepit: float = 700.0
@export_range(1.0, 5000000.0, 1.0) var can_load_pancake: float = 4000.0
@export_range(1.0, 5000000.0, 1.0) var can_load_pancake_decrepit: float = 2800.0
@export_range(1.0, 500000.0, 1.0) var can_impact_stage1: float = 400.0
@export_range(1.0, 500000.0, 1.0) var can_impact_stage1_decrepit: float = 250.0
@export_range(1.0, 5000000.0, 1.0) var can_impact_pancake: float = 6000.0
@export_range(1.0, 5000000.0, 1.0) var can_impact_pancake_decrepit: float = 4000.0
@export_range(1, 8, 1) var can_max_stage: int = 4
@export_range(1, 8, 1) var can_max_stage_decrepit: int = 4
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
