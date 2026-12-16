extends Node3D
## Museum of the asset pack (psx-pipeline): the systems, working, with text and links to the docs.
## "It functionally displays how the systems work." Keys 1 to 7 teleport to the rooms.
## Rooms: 1 lighting modes, 2 texture filtering, 3 collision and drop test, 4 containers and
## backface culling, 5 family atlas and MultiMesh, 6 pixel size, 7 multi systems (step 10b: a small building with
## the breaker -> sign light and fitting, the tap -> bucket, a shop window and a bottle to break, the noren, the awning
## valance and a wire in the wind).

var player: PsxPlayer
var assets: Array = []
var pack: Dictionary = {}
var hud: Label
var orbit_light: OmniLight3D
var drop_props: Array[PsxProp] = []
var drop_origin := Vector3.ZERO
var t := 0.0
const ROOMS := ["1  LIGHTING MODES", "2  TEXTURE FILTERING", "3  COLLISION AND DROP TEST", "4  CONTAINERS AND BACKFACE CULLING",
	"5  FAMILY ATLAS AND MULTIMESH", "6  PIXEL SIZE", "7  MULTI SYSTEMS"]


func _room(i: int) -> Vector3:
	return Vector3(i * 8.0, 0, 0)


func _ready() -> void:
	var m := PsxKit.manifest()
	pack = m.get("pack", {})
	# building kits are buildings (PsxBuilding, shown in the Zoo) and fixtures are static (PsxFixture, Zoo), not
	# props: no drop test or ruler here
	assets = m.get("assets", []).filter(func(a): return str(a.get("kit")) != "building" and not PsxKit.is_pole(a) and not PsxKit.is_fixture(a))
	PsxKit.environment(self, 0.35, 0.7)
	PsxKit.ground(self, 120.0, Vector3(24, 0, 0))
	var docs := "Docs: %s\nPack: %s" % [pack.get("plugin_readme", "?"), pack.get("pack_json", "?")]
	for i in ROOMS.size():
		PsxKit.label(self, String(ROOMS[i]), _room(i) + Vector3(-2.5, 3.2, -2.2), 34, Color(0.35, 0.6, 1.0), false, 0.0, 5.0)
		PsxKit.label(self, docs, _room(i) + Vector3(-2.5, 0.45, -2.2), 11, PsxKit.SIGN, false, 0.0, 5.0)
	if assets.is_empty():
		PsxKit.label(self, "No assets in the manifest yet.", Vector3(-1, 2, 0), 48, PsxKit.RED)
	else:
		_lighting(_room(0)); _filtering(_room(1)); _collision(_room(2)); _containers(_room(3)); _atlas(_room(4)); _pixel_size(_room(5))
		_multi_systems(_room(6))
	player = PsxPlayer.new(); add_child(player)
	_go(0)
	hud = PsxKit.hud(self, "")


func _go(i: int) -> void:
	player.teleport(_room(i) + Vector3(0, 0, 3.0), 0.0, -12.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7].find(event.physical_keycode)
		if i >= 0:
			_go(i)
		if event.physical_keycode == KEY_R:
			_drop()


func _process(delta: float) -> void:
	t += delta
	if orbit_light:
		orbit_light.position = _room(0) + Vector3(cos(t) * 1.6, 1.6, sin(t) * 1.6)
	if hud:
		hud.text = "MUSEUM  |  1-7 rooms  |  R drop test again  |  draw calls: %d  |  Tab hub" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)


func _plinth(pos: Vector3, h: float = 0.9) -> Vector3:
	PsxKit.box(self, Vector3(0.5, h, 0.5), pos + Vector3(0, h / 2.0, 0), Color(0.4, 0.4, 0.44))
	return pos + Vector3(0, h, 0)


func _show(a: Dictionary, pos: Vector3, lighting: String = "", filter: int = -1, interactive: bool = false) -> PsxProp:
	var p := PsxKit.prop(a, true)
	if lighting != "":
		p.lighting = lighting
	p.filter_override = filter
	p.interactive = interactive
	add_child(p)
	p.position = pos
	return p


# 1: the same asset in the three lighting modes, under a light that circles.
func _lighting(o: Vector3) -> void:
	var a: Dictionary = assets[0]
	var modes := [["painted", "PAINTED: unshaded. The light is in the texture.\nIt does not react to the circling light."],
		["hybrid", "HYBRID (pack default): per-vertex light from\nthe engine, light-independent AO in the texture."],
		["engine", "ENGINE: per-vertex light, no shading in the\ntexture. (Same texture here: code:ao is in it.)"]]
	for i in modes.size():
		var x := -1.6 + i * 1.6
		_show(a, _plinth(o + Vector3(x, 0, 0)), String(modes[i][0]))
		PsxKit.label(self, String(modes[i][1]), o + Vector3(x - 0.75, 1.8, 0.3), 17, PsxKit.SIGN, false, 0.0, 1.5)
	orbit_light = OmniLight3D.new(); orbit_light.omni_range = 3.0; orbit_light.light_energy = 2.0; orbit_light.shadow_enabled = false
	add_child(orbit_light)
	PsxKit.label(self, "Objects that move or roll use HYBRID: a painted light would turn with the object.\nPack mode: %s. Texture layers: code:ao (on), code:light (only in painted)." % pack.get("lighting", "?"),
		o + Vector3(-2.5, 2.75, -2.2), 20, PsxKit.SIGN, false, 0.0, 5.0)


# 2: rows at 1, 2, 4, 8, 16 m with three texture filters. Walk back and forth: see the shimmer.
func _filtering(o: Vector3) -> void:
	var a: Dictionary = assets[0]
	var filters := [[BaseMaterial3D.TEXTURE_FILTER_NEAREST, "NEAREST (no mipmaps): sharp, shimmers far away"],
		[BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "NEAREST MIPMAP (pack default): sharp, calm far away"],
		[BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "LINEAR MIPMAP: blurry pixels, not PS1"]]
	for i in filters.size():
		var x := -1.2 + i * 1.2
		for d in [1.0, 2.0, 4.0, 8.0, 16.0]:
			_show(a, o + Vector3(x, 0, -d), "", int(filters[i][0]))
		PsxKit.label(self, String(filters[i][1]), o + Vector3(x - 0.5, 0.8, 0.2), 12, PsxKit.SIGN, true, 0.0, 1.1)
	PsxKit.label(self, "Import: Lossless, mipmaps on. Material: Nearest Mipmap.", o + Vector3(-2.5, 2.75, -2.2), 20, PsxKit.SIGN, false, 0.0, 5.0)


# 3: drop test. The props fall from 1 m, with their collision shapes visible (green). R repeats it.
func _collision(o: Vector3) -> void:
	drop_origin = o
	var a: Dictionary = assets[0]
	var inst := (load(String(a["glb"])) as PackedScene).instantiate()
	var info := PsxProp.collision_meta(inst)
	inst.free()
	PsxKit.label(self, "Collision from the glTF extras: %s\nPrimitive shapes are cheaper and more stable than convex hulls.\nSmoke test (headless): psx-godot.sh check <pack folder>" % str(info),
		o + Vector3(-2.5, 2.75, -2.2), 20, PsxKit.SIGN, false, 0.0, 5.0)
	_drop()


func _drop() -> void:
	for p in drop_props:
		if is_instance_valid(p):
			p.queue_free()
	drop_props.clear()
	for i in assets.size() * 2:
		var p := PsxKit.prop(assets[i % assets.size()])
		p.show_collision = true
		add_child(p)
		p.position = drop_origin + Vector3(-1.5 + (i % 6) * 0.6, 1.0 + (i / 6) * 0.4, -0.5)
		p.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		drop_props.append(p)


# 4: a container with the cap off, at eye height. Backface culling is on, as in the game.
func _containers(o: Vector3) -> void:
	var a: Dictionary = assets[0]
	var top := _plinth(o, 1.3)
	var p := _show(a, top, "", -1, true)
	for c in p.visual.find_children("*Cap*", "MeshInstance3D", true, false):
		c.position.y += 0.06
	PsxKit.label(self, "Engines cull back faces. So an opaque container with an opening gets:\n- an inside wall over the full neck height (welded to the mouth)\n- a dark interior disc at the base of the neck\n- a cap liner that faces down\nLook into the neck: nothing is see-through.\nAim at the bottle and press Q: the cap twists off (PsxProp.open_part).",
		o + Vector3(-2.5, 2.75, -2.2), 20, PsxKit.SIGN, false, 0.0, 5.0)


# 5: a shelf of many copies with MultiMesh: one draw call for each mesh, one shared atlas material.
func _atlas(o: Vector3) -> void:
	var a: Dictionary = assets[0]
	for x in assets:      # prefer a family atlas (soda cans): a shelf of mixed variants
		if not PsxKit.variant_names(x).is_empty():
			a = x
			break
	var mode := String(a.get("lighting", "hybrid"))
	var inst := (load(String(a["glb"])) as PackedScene).instantiate()
	PsxProp.fix_materials(inst, mode)
	var fm := PsxProp.family_meta(inst)
	var vnames := PsxKit.variant_names(a)
	var atlas := not fm.is_empty() and not vnames.is_empty()
	if atlas:
		PsxProp.use_atlas_materials(inst, mode)
	var parts: Array = []
	_collect(inst, Transform3D.IDENTITY, parts)
	var n := 0
	for part in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = atlas      # INSTANCE_CUSTOM.xy = the atlas cell offset of each copy
		mm.mesh = (part[0] as MeshInstance3D).mesh
		mm.instance_count = 120
		for k in 120:
			var row := k / 30; var col := k % 30
			var slot := Transform3D(Basis(), Vector3(-2.1 + col * 0.14, 0.31 + row * 0.42, -1.0))
			mm.set_instance_transform(k, slot * (part[1] as Transform3D))
			if atlas:
				var off: Vector2 = PsxProp.variant_offset(fm, String(vnames[(k + row) % vnames.size()]))
				mm.set_instance_custom_data(k, Color(off.x, off.y, 0.0, 0.0))
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		var mat := (part[0] as MeshInstance3D).get_surface_override_material(0)
		if atlas and mat is ShaderMaterial:
			mat = PsxProp.atlas_material((mat as ShaderMaterial).get_shader_parameter("albedo_tex"), mode, true, mat)
		mmi.material_override = mat
		mmi.position = o
		add_child(mmi)
		n += 1
	inst.free()
	for row in 4:
		PsxKit.box(self, Vector3(4.4, 0.03, 0.35), o + Vector3(0, 0.29 + row * 0.42, -1.0), Color(0.45, 0.42, 0.38))
	var mixed := ("\n%d variants of %s mixed: each copy picks its atlas cell with INSTANCE_CUSTOM (one mesh, one material)." % [vnames.size(), a["name"]]) if atlas else ""
	PsxKit.label(self, ("120 copies with MultiMesh: %d mesh parts = %d draw calls, 1 shared atlas material." % [n, n]) + mixed + "\nThe HUD shows the draw calls of the frame. Use MultiMesh for static stock on shelves,\nand a RigidBody3D only for the props that the player can touch.",
		o + Vector3(-2.5, 2.75, -2.2), 20, PsxKit.SIGN, false, 0.0, 5.0)


func _collect(node: Node, xf: Transform3D, out: Array) -> void:
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		out.append([node, here])
	for c in node.get_children():
		_collect(c, here, out)


# 6: pixel size. A 1 m ruler and the size classes of the pack.
func _pixel_size(o: Vector3) -> void:
	PsxKit.box(self, Vector3(1.0, 0.02, 0.05), o + Vector3(0, 0.9, 0), Color(0.9, 0.9, 0.9), false)
	for k in 11:
		PsxKit.box(self, Vector3(0.005, 0.05, 0.06), o + Vector3(-0.5 + k * 0.1, 0.9, 0), Color(0.1, 0.1, 0.1), false)
	PsxKit.label(self, "1 m", o + Vector3(-0.05, 1.05, 0), 18, PsxKit.SIGN, true, 0.0, 0.4)
	var i := 0
	for a in assets:
		_show(a, o + Vector3(-0.4 + i * 0.25, 0.92, 0.25))
		i += 1
	var d := float(pack.get("texel_density", 256))
	PsxKit.label(self, "One pixel size for the whole pack: %d px/m (1 px = %.1f mm).\nSize classes xs, s: loss x1. m, l: up to x2. xl: up to x4.\nLosses are powers of two, so the pixel grid stays consistent." % [int(d), 1000.0 / d],
		o + Vector3(-2.5, 2.75, -2.2), 20, PsxKit.SIGN, false, 0.0, 5.0)


## 7: the systems of the multi level, working, on one small PsxBuilding (the kits of the pack): POWER the breaker box
## (E opens the lid, E on the lever) cuts the lit sign and the fluorescent fitting (both children of the building);
## WATER the tap (E) fills the bucket under it; IMPACT a shop window (float_pane, B or a thrown bottle) and a bottle
## on a plinth (bottle_glass); WIND the noren in the doorway, the awning valance (the crank rolls it up) and a wire
## (PsxCable, sway) move in the shared wind. The blue button restores the glass and the power.
func _multi_systems(o: Vector3) -> void:
	var k := PsxBuilding.load_kit("")
	var have: Dictionary = k.get("pieces", {})
	if have.get("Kit_WallG_200") == null or have.get("Kit_ShopWindow_100") == null:
		PsxKit.label(self, "No building kits (building_kit, building_openings) in the pack yet.", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	var b := PsxBuilding.new()
	b.name = "MultiSystems"
	b.position = o + Vector3(-3.0, 0, -1.8)
	add_child(b)
	b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(0, 0, 0)))
	b.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(2, 0, 0)))
	b.add_piece("Kit_ShopWindow_100", Transform3D(Basis(), Vector3(3, 0, 0)))
	b.add_piece("Kit_WallPart_200_100", Transform3D(Basis(), Vector3(3, 2, 0)))
	b.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(4, 0, 0)))
	if have.get("Kit_DoorwayFrame_100") != null:
		var frame := b.add_piece("Kit_DoorwayFrame_100", Transform3D(Basis(), Vector3(5, 0, 0)))
		b.add_piece("Kit_WallPart_200_100", Transform3D(Basis(), Vector3(5, 2, 0)))
		b.add_mounted("Kit_Noren_090", frame)
	if have.get("Kit_SignMid_100") != null:
		b.add_piece("Kit_SignCap_L", Transform3D(Basis(), Vector3(0, 3, 0)))
		var mid := b.add_piece("Kit_SignMid_100", Transform3D(Basis(), Vector3(0.25, 3, 0)))
		mid.cell = 2
		b.add_piece("Kit_SignCap_R", Transform3D(Basis(), Vector3(1.25, 3, 0)))
		var br := b.add_piece("Kit_AwningBracket_L", Transform3D(Basis(), Vector3(0.15, 2.85, 0)))
		br.grid_offset = Vector3(-0.1, 0.1, 0)
		var cv := b.add_piece("Kit_AwningCanvas_100", Transform3D(Basis(), Vector3(0.25, 2.85, 0.12)))
		cv.grid_offset = Vector3(0, 0.1, 0.12)
		var br2 := b.add_piece("Kit_AwningBracket_R", Transform3D(Basis(), Vector3(1.25, 2.85, 0)))
		br2.grid_offset = Vector3(0, 0.1, 0)
	var tap: PsxBuildingPiece = null
	if have.get("Kit_Tap") != null:
		tap = b.add_piece("Kit_Tap", Transform3D(Basis(), Vector3(4.5, 0.6, 0)))
		tap.grid_offset = Vector3(0, 0.1, 0)
	var fixtures := {"breaker_box": [Vector3(2.0, 1.1, 0), true], "fluorescent_fitting": [Vector3(1.0, 2.5, 0.9), false]}
	for an in fixtures:
		var fa := PsxKit.asset(String(an))
		if fa.is_empty():
			continue
		var f := PsxKit.fixture(fa)
		f.snap_to_grid = false
		f.position = fixtures[an][0]
		b.add_child(f)                      # a child of the building: it uses the building's power
	# the bucket under the tap's spout (0.145 m out, 0.105 m under the tap)
	var bucket_a := PsxKit.asset("plastic_bucket")
	if tap != null and not bucket_a.is_empty():
		var bk := PsxKit.prop(bucket_a)
		bk.name = "MultiBucket"
		bk.position = b.position + Vector3(4.5, 0.002, 0.17)
		add_child(bk)
	# a bottle on a plinth in front of the window
	var bottle_a := PsxKit.asset("bottle")
	if not bottle_a.is_empty():
		var top := _plinth(o + Vector3(0.5, 0, 0.2), 0.9)
		var bt := PsxKit.prop(bottle_a, false, "hoshino")
		bt.position = top
		add_child(bt)
	# a wire across the room, in the wind (PsxCable sway)
	var w := PsxCable.new()
	w.name = "MultiWire"
	add_child(w)
	w.position = o
	w.start_position = Vector3(-3.5, 3.6, 0.6)
	w.end_position = Vector3(3.5, 3.4, 0.6)
	w.slack = 0.4
	var restore := func() -> void:
		b.restore_glass()
		for f in b.get_children():
			if f is PsxFixture:
				(f as PsxFixture).restore_power()
	var btn := PsxButton.make("Restore glass + power", restore, Color(0.2, 0.55, 0.85))
	add_child(btn)
	btn.position = o + Vector3(2.4, 0, 0.6)
	PsxKit.label(self, "Multi systems (the multi level, res://levels/multi/multi.tscn):\nPOWER the breaker box: E opens the lid, E on the lever cuts the sign light and the fitting (PsxBuilding.set_powered).\nWATER the tap: E, the bucket under it fills (water_flow, building.tres).\nIMPACT B or a thrown prop breaks the shop window (float_pane) and the bottle (bottle_glass) - impact.tres.\nWIND the noren, the awning valance and the wire sway (wind.tres); walk through the noren, it parts.\nCrank the awning: hold E on the left bracket's rod.",
		o + Vector3(-3.0, 0.9, 1.6), 13, PsxKit.SIGN, false, 0.0, 5.5)
