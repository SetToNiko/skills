@tool
class_name PsxDrapePreset
extends PsxPreset
## A cheap drape (soft preset "drape", psx-pipeline batch 7d: multi N4 doormat): a flat rigid body whose mesh bends
## over edges it lies across (a step, a kerb, the drain) from ray height samples under it, not a cloth simulation.
## Pristine and decrepit values. Edit res://psx/presets/drape.tres in the Inspector (live).

@export_group("Drape")
## How steeply an unsupported part hangs down past an edge (deg from flat; 90 = straight down). Limited by the floor
## below it.
@export_range(0.0, 90.0, 1.0) var droop_deg: float = 65.0
@export_range(0.0, 90.0, 1.0) var droop_deg_decrepit: float = 78.0
## A sample counts as supported when the floor is within this gap under the mat (m).
@export_range(0.001, 0.1, 0.001) var support_gap: float = 0.012
@export_range(0.001, 0.1, 0.001) var support_gap_decrepit: float = 0.012
## The deepest the mat bends down (m).
@export_range(0.0, 2.0, 0.01) var max_drop: float = 0.4
@export_range(0.0, 2.0, 0.01) var max_drop_decrepit: float = 0.5
## Height samples across the mat's long side (the short side gets as many per metre).
@export_range(2.0, 32.0, 1.0) var samples: float = 9.0
@export_range(2.0, 32.0, 1.0) var samples_decrepit: float = 9.0
## Physics frames between two drapes while the mat moves (it drapes once more when it comes to rest).
@export_range(1.0, 60.0, 1.0) var recast_frames: float = 10.0
@export_range(1.0, 60.0, 1.0) var recast_frames_decrepit: float = 10.0

@export_group("Slide")
## Friction of the mat (the player pushes it when he walks into it; rubber grips).
@export_range(0.0, 2.0, 0.05) var friction: float = 0.6
@export_range(0.0, 2.0, 0.05) var friction_decrepit: float = 0.5
