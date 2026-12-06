extends Node3D
## Zoo of the asset pack (psx-pipeline). Generated from res://psx_manifest.json at each start:
## no manual work. One row for each family (or class), one counter for each asset.
## Scale references: the 1 m floor grid, a 1.75 m person at each row, a 10 cm cube on each counter.
## L changes the lighting setup. Labels show the data of each asset.
## Screenshot check (needs a window): godot --path <project> res://zoo/zoo.tscn -- --zoo-shots
##   It saves one screenshot for each lighting setup in user://zoo_shots/<date>/ and prints how
##   many pixels changed since the last run.

const COUNTER_H := 0.9
const SPACING := 1.2
const ROW_GAP := 3.0

var presets: Array = []
var preset_i := 0
var sun: DirectionalLight3D
var env: Environment
var night_lights: Array[Light3D] = []
var back_light: OmniLight3D
var hud: Label
var player: PsxPlayer
var rows := {}


func _ready() -> void:
	var e := PsxKit.environment(self)
	env = e[0]; sun = e[1]
	PsxKit.ground(self, 60.0)
	var assets := PsxKit.assets()
	for a in assets:
		var key := "Family: %s" % a["family"] if a.get("family") else "Class: %s" % a.get("class", "other")
		if not rows.has(key):
			rows[key] = []
		rows[key].append(a)
	var r := 0
	for key in rows:
		var z := -r * ROW_GAP
		PsxKit.label(self, String(key), Vector3(-1.6, 2.4, z), 40, PsxKit.GREEN, false, 0.0, 3.0)
		PsxKit.person(self, Vector3(-1.6, 0, z - 0.4))
		var i := 0
		for a in rows[key]:
			if str(a.get("kit")) == "gondola":   # a kit: show one small assembled island, stocked, look only
				var g := PsxKit.gondola(a, {"bays": 1, "double_sided": true, "end_caps": 1, "interactive": false, "stock_seed": 3})
				# centred in its two exhibit places from the kit's sizes (bay_width, end cap)
				var span := PsxGondola.run_span(PsxGondola.assembly_of(a), 1, 1)
				g.position = Vector3(i * SPACING + SPACING / 2.0 - (span.x + span.y) / 2.0, 0, z)     # before add_child: the frozen stock is kinematic
				add_child(g)
				PsxKit.label(self, "%s (kit)\nGym station 8: the full set" % a["name"], Vector3(i * SPACING, 2.1, z + 0.6), 14, PsxKit.SIGN, true, 0.0, 1.2)
				i += 2
				continue
			var vs := PsxKit.variant_names(a)
			if a.get("skins") is Dictionary:          # a machine with skins: one exhibit for each look
				vs = ["plain"] + (a["skins"] as Dictionary).keys()
			if vs.is_empty():
				_exhibit(a, Vector3(i * SPACING, 0, z))
				i += 1
			for v in vs:
				_exhibit(a, Vector3(i * SPACING, 0, z), String(v))
				i += 1
		var fl := OmniLight3D.new(); fl.position = Vector3(i * SPACING / 2.0, 2.6, z + 0.6)
		fl.omni_range = 4.0 + i * SPACING; fl.light_color = Color(0.8, 0.9, 1.0); fl.light_energy = 1.2
		fl.shadow_enabled = false; fl.visible = false
		add_child(fl); night_lights.append(fl)
		r += 1
	if assets.is_empty():
		PsxKit.label(self, "No assets in the manifest yet. Export an asset, then run psx-godot.sh sync.", Vector3(-1, 2, 0), 48, PsxKit.RED)
	back_light = OmniLight3D.new(); back_light.position = Vector3(1, 1.8, 1.5); back_light.omni_range = 5
	back_light.light_color = Color(1.0, 0.8, 0.55); back_light.shadow_enabled = false; back_light.visible = false
	add_child(back_light)
	presets = ["Store, day", "Store, night (fluorescent)", "Back room (one warm bulb)"]
	player = PsxPlayer.new()
	add_child(player)
	player.teleport(Vector3(0.1, 0, 1.5), 0.0, -24.0)
	hud = PsxKit.hud(self, "")
	_apply_preset(0)
	if "--zoo-shots" in OS.get_cmdline_user_args():
		_screenshots()


func _exhibit(a: Dictionary, pos: Vector3, variant: String = "") -> void:
	var machine := bool(a.get("vending", false))     # machines stand on the floor, full of cans, look only
	var base_h := 0.0 if machine else COUNTER_H
	if not machine:
		PsxKit.box(self, Vector3(0.6, COUNTER_H, 0.6), pos + Vector3(0, COUNTER_H / 2.0, 0), Color(0.42, 0.4, 0.38))
	var p := PsxKit.prop(a, true, variant)      # frozen: the zoo shows, the gym tests
	p.interactive = false
	add_child(p)
	p.position = pos + Vector3(0, base_h, 0)
	if machine:
		PsxKit.label(self, "Vending machine, full stock (look only).\nBuy, break the glass and take cans in the Gym, station 7.", pos + Vector3(-0.7, 2.25, 0.6), 16, PsxKit.ORANGE, false, 0.0, 1.8)
	var cube := PsxKit.box(self, Vector3(0.1, 0.1, 0.1), pos + Vector3(0.7 if machine else 0.2, base_h + 0.05, 0.18), Color(0.9, 0.9, 0.9), false)
	PsxKit.label(self, "10 cm", cube.position + Vector3(-0.05, 0.1, 0), 12, PsxKit.SIGN, true, 0.0, 0.3)
	var t := "%s\nclass %s   %s tris\n%s px/m   lighting %s" % [a["name"] if variant == "" else "%s: %s" % [a["name"], variant], a.get("size_class", "?"), str(int(a.get("tris", 0))),
		str(int(a.get("density", 0))), a.get("lighting", "?")]
	if not p.split_bodies.is_empty():        # a multi-body asset: one exhibit, its bodies at their GLB positions
		var names: Array = []
		for b in p.bodies():
			names.append(b.body_name)
		t += "\n%d bodies: %s" % [names.size(), ", ".join(names)]
	PsxKit.label(self, t, pos + Vector3(-0.28, base_h + (2.05 if machine else 0.5), 0), 14, PsxKit.SIGN, true, 0.0, 0.9)


func _apply_preset(i: int) -> void:
	preset_i = i % presets.size()
	sun.visible = preset_i == 0
	for l in night_lights:
		l.visible = preset_i == 1
	back_light.visible = preset_i == 2
	env.ambient_light_energy = [0.45, 0.15, 0.05][preset_i]
	hud.text = "ZOO  |  lighting: %s (L)  |  %d assets  |  Tab hub, F fly, P resolution" % [presets[preset_i], PsxKit.assets().size()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_L:
		_apply_preset(preset_i + 1)


func _screenshots() -> void:
	player.teleport(Vector3(0.1, 0, 1.5), 0.0, -24.0)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var dir := "user://zoo_shots/%s" % stamp
	DirAccess.make_dir_recursive_absolute(dir)
	var prev := _previous_dir(stamp)
	for i in presets.size():
		_apply_preset(i)
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := "%s/%d.png" % [dir, i]
		img.save_png(path)
		var line := "zoo shot %s: %s" % [presets[i], ProjectSettings.globalize_path(path)]
		if prev != "" and FileAccess.file_exists("%s/%d.png" % [prev, i]):
			var old := Image.load_from_file("%s/%d.png" % [prev, i])
			line += "  | changed: %.2f %% of pixels since %s" % [_changed(old, img), prev.get_file()]
		print(line)
	get_tree().quit()


func _previous_dir(current: String) -> String:
	var d := DirAccess.open("user://zoo_shots")
	if d == null:
		return ""
	var names := Array(d.get_directories())
	names.sort()
	names.erase(current)
	return "" if names.is_empty() else "user://zoo_shots/%s" % names[-1]


func _changed(a: Image, b: Image) -> float:
	if a.get_size() != b.get_size():
		return 100.0
	var n := 0
	var w := a.get_width(); var h := a.get_height()
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var ca := a.get_pixel(x, y); var cb := b.get_pixel(x, y)
			if abs(ca.r - cb.r) + abs(ca.g - cb.g) + abs(ca.b - cb.b) > 0.06:
				n += 1
	return 100.0 * n / float((w / 2) * (h / 2))
