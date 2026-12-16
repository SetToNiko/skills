extends Node3D
## Attached automatically to imported FP bundles by fps_post_import.gd.
## Gameplay connects to the signal:
##   $pistol_fp.fps_event.connect(func(n): if n == "fire": spawn_muzzle_flash())

signal fps_event(name: String)

## Called by the Call Method tracks the import script adds to each clip.
func on_fps_event(n: String) -> void:
	fps_event.emit(n)
