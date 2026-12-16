@tool
extends EditorScenePostImport
## Godot 4.x. Set as the "Import Script" of <item>_fp.glb (Import dock > Scene > Import Script).
## Reads <item>_events.json next to the .glb:
##  - sets loop mode per clip
##  - adds a Call Method track that calls on_fps_event(name) on the scene root at each event time
##  - attaches fps_event_relay.gd to the root so gameplay code can connect to `fps_event`

const RELAY := preload("res://addons/fps_anim/fps_event_relay.gd")

func _post_import(scene: Node) -> Object:
	var src: String = get_source_file()
	var item := src.get_file().get_basename().trim_suffix("_fp")
	var manifest := src.get_base_dir().path_join(item + "_events.json")
	if not FileAccess.file_exists(manifest):
		push_warning("fps_post_import: no manifest " + manifest)
		return scene
	var data = JSON.parse_string(FileAccess.get_file_as_string(manifest))
	var player := _find_player(scene)
	if player == null:
		push_warning("fps_post_import: no AnimationPlayer")
		return scene
	scene.set_script(RELAY)
	for c in data["clips"]:
		var anim_name: String = c["clip"]
		var anim: Animation = null
		for n in [anim_name, anim_name + "_loop"]:
			if player.has_animation(n):
				anim = player.get_animation(n)
				break
		if anim == null:
			push_warning("fps_post_import: clip not found " + anim_name)
			continue
		anim.loop_mode = Animation.LOOP_LINEAR if c.get("loop", false) else Animation.LOOP_NONE
		if c.get("events", []).is_empty():
			continue
		var t := anim.add_track(Animation.TYPE_METHOD)
		# path is relative to AnimationPlayer.root_node (the imported scene root by default)
		anim.track_set_path(t, NodePath("."))
		for e in c["events"]:
			anim.track_insert_key(t, float(e["time"]), {"method": "on_fps_event", "args": [e["name"]]})
	return scene

func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for ch in n.get_children():
		var p := _find_player(ch)
		if p:
			return p
	return null
