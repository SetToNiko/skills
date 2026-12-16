@tool
class_name PsxSoftSackPreset
extends PsxPreset
## How soft a sack is (soft preset "sack": tied plastic bags, later bin bags and rice sacks; psx-pipeline:soft-body,
## agreed 2026-12-15, first asset multi C7 plastic_sack). The middle is rigid (a box); the skin dents in the shader
## and springs back; held by the knot it hangs and swings; the knot ears flutter in the shared wind (the wind preset,
## "Sack ears"). Pristine and decrepit values. Edit res://psx/presets/soft_sack.tres in the Inspector (live).
## Values chosen by engine-dev for batch 7d (the skill: "set when the first sack is built"): review with the user.

@export_group("Dent")
## The deepest dent (fraction of the skin pressed in along the hit). It springs back.
@export_range(0.0, 0.6, 0.01) var dent_max: float = 0.18
@export_range(0.0, 0.6, 0.01) var dent_max_decrepit: float = 0.25
## The change of speed (m/s, a landing or a hit) that gives the deepest dent.
@export_range(0.5, 20.0, 0.1) var dent_full_speed: float = 5.0
@export_range(0.5, 20.0, 0.1) var dent_full_speed_decrepit: float = 5.0
## Seconds for a dent to spring back.
@export_range(0.05, 3.0, 0.05) var dent_spring_s: float = 0.35
@export_range(0.05, 3.0, 0.05) var dent_spring_s_decrepit: float = 0.5
## How much the player brushing past dents a resting sack (fraction of dent_max).
@export_range(0.0, 1.0, 0.05) var brush_dent: float = 0.3
@export_range(0.0, 1.0, 0.05) var brush_dent_decrepit: float = 0.4

@export_group("Held")
## Swing damping of a sack hanging from the hand by its knot (1/s; higher = it settles sooner).
@export_range(0.0, 20.0, 0.05) var swing_damping: float = 1.5
@export_range(0.0, 20.0, 0.05) var swing_damping_decrepit: float = 1.0
## The largest swing from straight down (deg).
@export_range(5.0, 120.0, 1.0) var swing_max_deg: float = 60.0
@export_range(5.0, 120.0, 1.0) var swing_max_deg_decrepit: float = 70.0
