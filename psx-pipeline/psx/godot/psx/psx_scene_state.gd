class_name PsxSceneState
extends Node
## The state of a level (psx-pipeline 1.17). Drop one into a scene: Deterioration 0 = pristine, 1 = decrepit.
## Every preset (PsxPreset: bag softness, light flicker, ...) blends between its pristine and decrepit values
## by it, live. No PsxSceneState in a level = pristine.

@export_range(0.0, 1.0, 0.01) var deterioration: float = 0.0:
	set(v):
		deterioration = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			PsxTuning.deterioration = deterioration


func _enter_tree() -> void:
	PsxTuning.deterioration = deterioration


func _exit_tree() -> void:
	PsxTuning.deterioration = 0.0
