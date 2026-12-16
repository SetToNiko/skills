@tool
class_name PsxSceneState
extends Node
## The state of a level (psx-pipeline 1.17). Drop one into a scene: Deterioration 0 = pristine, 1 = decrepit.
## Every preset (PsxPreset: bag softness, light flicker, ...) blends between its pristine and decrepit values
## by it, live. No PsxSceneState in a level = pristine.
## @tool: its slider also works in the editor (PsxBuilding decals follow it there; other presets read it in the game).

@export_range(0.0, 1.0, 0.01) var deterioration: float = 0.0:
	set(v):
		deterioration = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			PsxTuning.deterioration = deterioration


## The stock model of this level (physics QA run B, user decision): shelf stock (PsxGondola), fridge lanes (PsxLanes)
## and crate bottles (PsxCrate) are look-only (PsxLookStock: MultiMesh, no bodies) until picked up or a significant
## impact hits their holder. Off = frozen real props (the tests' default). Read at stock time.
@export var look_only_stock: bool = false:
	set(v):
		look_only_stock = v
		if is_inside_tree() and not Engine.is_editor_hint():
			PsxLookStock.level_default = v


func _enter_tree() -> void:
	PsxTuning.deterioration = deterioration
	if not Engine.is_editor_hint():
		PsxLookStock.level_default = look_only_stock


func _exit_tree() -> void:
	PsxTuning.deterioration = 0.0
	if not Engine.is_editor_hint():
		PsxLookStock.level_default = false
