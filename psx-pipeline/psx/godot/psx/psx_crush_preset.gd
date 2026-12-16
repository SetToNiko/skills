@tool
class_name PsxCrushPreset
extends PsxPreset
## Lasting crush of box-shaped props (psx-pipeline batch 7b, PsxCrush: cardboard boxes, glTF extra psx_crush true).
## A heavy load on top squashes the box for good (it stacks lower); a hard hit leaves a lasting dent. Pristine and
## decrepit values (blended by PsxTuning.deterioration: an old box crushes sooner). Default file
## res://psx/presets/crush.tres (shared, live).

@export_group("Load on top")
## An EMPTY box starts to squash under this much weight on its top (kg: the masses resting on it, a stack counts).
@export_range(0.5, 200.0, 0.5) var load_start_kg: float = 12.0
@export_range(0.5, 200.0, 0.5) var load_start_kg_decrepit: float = 6.0
## ... and is squashed the most (squash_max) at this weight (kg).
@export_range(1.0, 400.0, 0.5) var load_full_kg: float = 30.0
@export_range(1.0, 400.0, 0.5) var load_full_kg_decrepit: float = 15.0
## The most a load squashes a box (fraction of its height; lasting).
@export_range(0.0, 0.9, 0.01) var squash_max: float = 0.35
@export_range(0.0, 0.9, 0.01) var squash_max_decrepit: float = 0.5
## A FULL box (psx_full / fill_state) carries this many times more before it squashes (the contents bear the load).
@export_range(1.0, 20.0, 0.5) var full_factor: float = 5.0
@export_range(1.0, 20.0, 0.5) var full_factor_decrepit: float = 3.0
## Seconds the squash takes to reach its depth.
@export_range(0.02, 3.0, 0.02) var squash_time: float = 0.3
@export_range(0.02, 3.0, 0.02) var squash_time_decrepit: float = 0.3

@export_group("Dent")
## A hit with at least this energy (J, the impact measure 1/2 m v_n^2) leaves a lasting dent ...
@export_range(0.1, 200.0, 0.1) var dent_energy: float = 5.0
@export_range(0.1, 200.0, 0.1) var dent_energy_decrepit: float = 3.0
## ... as deep as dent_max at this energy (J) and above.
@export_range(0.5, 500.0, 0.5) var dent_full_energy: float = 25.0
@export_range(0.5, 500.0, 0.5) var dent_full_energy_decrepit: float = 15.0
## The deepest dent (m) and its radius on the face (m). Dents at the same place add up to 1.5 x dent_max.
@export_range(0.0, 0.3, 0.005) var dent_max: float = 0.05
@export_range(0.0, 0.3, 0.005) var dent_max_decrepit: float = 0.07
@export_range(0.02, 0.5, 0.005) var dent_radius: float = 0.12
@export_range(0.02, 0.5, 0.005) var dent_radius_decrepit: float = 0.14
