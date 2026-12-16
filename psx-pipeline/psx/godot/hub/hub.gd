extends Node3D
## Hub of the asset pack project (psx-pipeline). Doors: Zoo, Gym, Museum, and the assembled levels (step 10b: multi).
## Idea from "Gyms, Zoos, and Museums: your documentation should be in-game" (Robin-Yann Storm):
## https://rystorm.com/blog/gyms-zoos-museums-your-documentation-should-be-in-game
## Walk into a door, or press 1 (Zoo), 2 (Gym), 3 (Museum), 4 (multi). Tab returns here from each level.

const DOORS := [
	["ZOO", "res://zoo/zoo.tscn", Color(0.3, 0.9, 0.35),
		"Every asset of the pack, generated from the manifest.\n\"This is for 3D art assets, items, and NPCs, for VFX, audio, materials, for vignettes, and art directors.\""],
	["GYM", "res://gym/gym.tscn", Color(1.0, 0.6, 0.15),
		"How the player handles the props: reach, pickup distance, throws.\n\"This is for character controllers, for player movement, and for character animation.\""],
	["MUSEUM", "res://museum/museum.tscn", Color(0.35, 0.6, 1.0),
		"How the systems of the pack work, with links to the docs.\n\"This is for technology & systems, for shaders & rendering, and for physics & prefabs.\""],
	["MULTI", "res://levels/multi/multi.tscn", Color(0.95, 0.35, 0.4),
		"The assembled level: the liquor shop 丸屋酒店 at dusk, its street and the walk-in shop\n(every kit and prop of the multi scene, working)."],
]

var player: PsxPlayer


func _ready() -> void:
	PsxKit.environment(self)
	PsxKit.ground(self, 20.0)
	PsxKit.reflection_probe(self, Vector3(0, 3, 0), Vector3(20, 6, 20))     # metal reads by reflection (QA A4)
	var m := PsxKit.manifest()
	var pack: Dictionary = m.get("pack", {})
	var assets: Array = m.get("assets", [])
	for i in DOORS.size():
		var d: Array = DOORS[i]
		var x := -1.5 * (DOORS.size() - 1) + i * 3.0
		PsxKit.box(self, Vector3(1.6, 2.4, 0.2), Vector3(x, 1.2, -4.0), (d[2] as Color).darkened(0.3), false, "tpl_board_wood_64", true)
		var area := Area3D.new()
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.4, 2.2, 0.6)
		cs.shape = bs; area.add_child(cs); area.position = Vector3(x, 1.1, -3.7)
		area.body_entered.connect(_on_door.bind(String(d[1])))
		add_child(area)
		PsxKit.label(self, "%d  %s" % [i + 1, d[0]], Vector3(x - 0.75, 3.1, -3.78), 64, d[2])
		PsxKit.label(self, String(d[3]), Vector3(x - 0.75, 2.3, -3.78), 30, PsxKit.SIGN, false, 0.0, 1.5)
	var info := "PACK: %s\n%s\n\nAssets: %d\nLighting: %s   Pixel size: %s px/m\nColour limit: %s\n\nSource: %s\nPlugin docs: %s\n\nUpdate this project: psx-godot.sh sync <pack folder>" % [
		pack.get("name", "?"), pack.get("description", ""), assets.size(), pack.get("lighting", "?"),
		str(pack.get("texel_density", "?")), str(pack.get("colors", "?")), pack.get("pack_json", "?"), pack.get("plugin_readme", "?")]
	PsxKit.label(self, info, Vector3(-4.6, 2.4, 3.0), 22, PsxKit.SIGN, false, 90.0, 3.5)
	player = PsxPlayer.new()
	add_child(player)
	player.teleport(Vector3(0, 0, 1.5))
	PsxKit.hud(self, "HUB  |  1 Zoo  2 Gym  3 Museum  4 Multi  |  WASD move, click mouse look, Esc release, F fly, P resolution (full / 640 / 320)")


func _on_door(body: Node3D, scene: String) -> void:
	if body == player:
		get_tree().call_deferred("change_scene_to_file", scene)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4].find(event.physical_keycode)
		if i >= 0 and i < DOORS.size() and ResourceLoader.exists(String(DOORS[i][1])):
			get_tree().call_deferred("change_scene_to_file", String(DOORS[i][1]))
