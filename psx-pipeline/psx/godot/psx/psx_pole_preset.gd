@tool
class_name PsxPolePreset
extends PsxPreset
## Where a PsxPole puts its modules (psx-pipeline, pole kit, step 5). Placement settings: single values, NOT blended
## by deterioration (no _decrepit twins), like the building preset's grid group: a pole is fully static for now
## (user 2026-12-16; no lean, no sway, nothing breaks). Default file res://psx/presets/pole.tres (shared, live:
## PsxTuning.live in the game; loaded in the editor). A pole can use its own (`preset`). Saving the file rebuilds
## the poles that use it.

@export_group("Grid")
## The grid of the pole's pivot (base centre) in metres; the pack's grid.unit_m (manifest pack.grid) wins.
@export_range(0.05, 1.0, 0.05) var grid: float = 0.25

@export_group("Crossarms")
## The top crossarm sits this far under the top of the shaft (metres, at the arm's pivot).
@export_range(0.0, 2.0, 0.05) var crossarm_top: float = 0.3
## The distance between crossarms (agreed: 0.6 m).
@export_range(0.2, 2.0, 0.05) var crossarm_spacing: float = 0.6

@export_group("Step bolts")
## The first step bolt (metres above the base; agreed: 2.5 m, out of reach from the pavement).
@export_range(0.5, 5.0, 0.05) var step_bolt_start: float = 2.5
## The distance between step bolts (agreed: 0.45 m); they alternate +90 / -90 degrees about the shaft.
@export_range(0.2, 1.0, 0.05) var step_bolt_spacing: float = 0.45
## No step bolt above (shaft height - this) ...
@export_range(0.0, 3.0, 0.05) var step_bolt_top_gap: float = 1.0
## ... nor closer than this under the lowest crossarm.
@export_range(0.0, 2.0, 0.05) var step_bolt_arm_gap: float = 0.3

@export_group("Sleeve and straps")
## The guard sleeve covers the shaft from the ground to this height (sections of the sleeve module stacked;
## agreed: 2 sections, 0 - 2 m).
@export_range(0.5, 4.0, 0.25) var sleeve_height: float = 2.0
## The sleeve's outer radius = the shaft radius at the middle of each section + this (it fits any shaft).
@export_range(0.0, 0.1, 0.001) var sleeve_clearance: float = 0.02
## A sign strap's outer radius = the shaft radius at its height + this (the band thickness).
@export_range(0.0, 0.03, 0.001) var strap_band: float = 0.006
## The two straps of a sign sit this far inside its bottom and top edges.
@export_range(0.0, 0.6, 0.01) var strap_inset: float = 0.2

@export_group("Number plate")
## The plate's pivot height when the plate module has no psx_mount "shaft@<height>" extra.
@export_range(1.0, 8.0, 0.05) var plate_height: float = 3.5
