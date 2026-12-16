extends Node3D
## Zoo of the asset pack (psx-pipeline). Generated from res://psx_manifest.json at each start:
## no manual work. One row for each family (or class), one counter for each asset.
## Scale references: the 1 m floor grid, a 1.75 m person at each row, a 10 cm cube on each counter.
## L changes the lighting setup. Labels show the data of each asset.
## Building kits (manifest kit "building"): the sample shop front (res://zoo/multi_shopfront.tscn, a PsxBuilding mixing
## the core kit, building_openings and building_facade: pillars as own bays, sliding door with 2 leaves, shop window,
## transoms, lit sign box with 3 rows and steady lights, red awning, licence plate, upper windows with cards, the
## padlocked store-room door with the closet and its wall shelf behind it; on the right return the services: downpipe,
## conduit with junction box up to the breaker box, a working tap (E: water stream); the insulator bracket high on the upper front
## with its conduit along under the parapet and down the return), the multi pole at the left corner, every piece of the kit in a row, and a
## deterioration lever (the Zoo's PsxSceneState; [ and ] step it by 0.1): the decals fade in above their thresholds.
## Fixtures (manifest tier "fixture": the wall shelf) stand on the floor as static PsxFixture with their footprint.
## Pole kits (manifest kit "pole": utility_pole) are not props: a pole yard shows configured PsxPoles (the multi pole:
## concrete, 1 arm x 3 insulators, 1 side anchor, sleeve, plate, bolts, 2 signs; a wood pole; a steel post); the
## multi pole also stands at the left corner of the sample shop front (MultiPole in res://zoo/multi_shopfront.tscn).
## Vehicles (glTF extra psx_vehicle, PsxVehicle: the hand trolley, the bicycle) stand on the floor over two places,
## frozen, look only: the trolley on its wheels with a second one folded and standing on its end; the bicycle parked
## on its kickstand at its psx_parked_lean_deg. Grab and push them in the Gym, station 12.
## Batch 7d: the sample shop front sways in the shared wind (PsxWind: the awning valance, the service drop and the 2
## street wires, PsxCable), its hose coil hangs on the services hook and two umbrellas on the store-room leaves.
## Screenshot check (needs a window): godot --path <project> res://zoo/zoo.tscn -- --zoo-shots
##   It saves one screenshot for each lighting setup in user://zoo_shots/<date>/ and prints how
##   many pixels changed since the last run.

const COUNTER_H := 0.9
const HANG_Y := 2.2                    # ceiling fixtures (fluorescent fitting) hang at this height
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
var buildings: Array = []      # manifest assets with kit type "building" (shown in their own yard)
var poles: Array = []          # manifest assets with kit type "pole" (PsxPole modules, shown in the pole yard)
var state: PsxSceneState      # the Zoo's deterioration (the lever, [ and ])
var lever: Node3D
var state_label: Label3D


func _ready() -> void:
	var e := PsxKit.environment(self)
	env = e[0]; sun = e[1]
	state = PsxSceneState.new()
	state.name = "SceneState"
	state.look_only_stock = true        # the stock model (physics QA run B): shelf stock, fridge lanes, crate bottles look-only
	add_child(state)
	var assets := PsxKit.assets()
	for a in assets:
		if str(a.get("kit")) == "building":
			buildings.append(a)
			continue
		if PsxKit.is_pole(a):
			poles.append(a)
			continue
		var key := "Family: %s" % PsxKit.family_name(a) if PsxKit.family_name(a) != "" else "Class: %s" % a.get("class", "other")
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
			if PsxKit.is_counter(a):              # a counter kit: an L-run of its modules over three places
				_counter_exhibit(a, Vector3(i * SPACING, 0, z))
				i += 3
				continue
			if PsxKit.is_vehicle(a):              # long (a bike 1.8 m): on the floor over two places
				_vehicle_exhibit(a, Vector3(i * SPACING, 0, z))
				i += 2
				continue
			var vs := PsxKit.variant_names(a)
			if a.get("skins") is Dictionary:          # a machine with skins: one exhibit for each look
				vs = ["plain"] + (a["skins"] as Dictionary).keys()
			if vs.is_empty():
				_exhibit(a, Vector3(i * SPACING, 0, z))
				i += 1
			# a multi-form family whose variants name no mesh (cardboard boxes: every size has every label): each form
			# with each variant
			var forms := PsxProp.forms_of(load(String(a["glb"])) as PackedScene) if not a.get("skins") is Dictionary else PackedStringArray()
			if forms.size() >= 2 and not vs.is_empty() and PsxKit.variant_entry_at(a, 0)[1] == "":
				for f in forms:
					for v in vs:
						_exhibit(a, Vector3(i * SPACING, 0, z), String(v), f)
						i += 1
				continue
			for k in vs.size():
				# multi-form families (bottle, crate): each manifest variant on its own mesh (names can repeat per mesh)
				var vf: String = PsxKit.variant_entry_at(a, k)[1] if not a.get("skins") is Dictionary else ""
				_exhibit(a, Vector3(i * SPACING, 0, z), String(vs[k]), vf)
				i += 1
		var fl := OmniLight3D.new(); fl.position = Vector3(i * SPACING / 2.0, 2.6, z + 0.6)
		fl.omni_range = 4.0 + i * SPACING; fl.light_color = Color(0.8, 0.9, 1.0); fl.light_energy = 1.2
		fl.shadow_enabled = false; fl.visible = false
		add_child(fl); night_lights.append(fl)
		r += 1
	for a in buildings:
		_building_yard(a, -r * ROW_GAP - 2.0)
		r += 4
	for a in poles:
		_pole_yard(a, -r * ROW_GAP - 2.0)
		r += 3
	_materials_exhibit(Vector3(-9.0, 0, 0.5))
	if assets.is_empty():
		PsxKit.label(self, "No assets in the manifest yet. Export an asset, then run psx-godot.sh sync.", Vector3(-1, 2, 0), 48, PsxKit.RED)
	# the walkable floor fits everything placed (physics QA A6 / Q8): 2 m margin, kerbs, invisible walls; the
	# reflection probe over it (A4 / Q5: metal reflects the Zoo)
	var fr := PsxKit.auto_floor(self, PsxKit.content_rect(self).merge(Rect2(-2.0, -1.0, 4.0, 4.0)), 2.0)
	PsxKit.reflection_probe(self, Vector3(fr.get_center().x, 3.0, fr.get_center().y), Vector3(fr.size.x, 6.0, fr.size.y))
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


func _exhibit(a: Dictionary, pos: Vector3, variant: String = "", form: String = "") -> void:
	if PsxKit.is_fixture(a):
		_fixture_exhibit(a, pos)
		return
	var machine := bool(a.get("vending", false))     # machines stand on the floor, full of cans, look only
	var base_h := 0.0 if machine else COUNTER_H
	if not machine:
		PsxKit.box(self, Vector3(0.6, COUNTER_H, 0.6), pos + Vector3(0, COUNTER_H / 2.0, 0), Color(0.42, 0.4, 0.38), true, "tpl_stand_metal_64")
	var p := PsxKit.prop(a, true, variant, form)      # frozen: the zoo shows, the gym tests
	p.interactive = false
	add_child(p)
	p.position = pos + Vector3(0, base_h + _hang_lift(p), 0)     # an asset hanging below its origin (umbrella, hose coil)
	if machine:
		PsxKit.label(self, "Vending machine, full stock (look only).\nBuy, break the glass and take cans in the Gym, station 7.", pos + Vector3(-0.7, 2.25, 0.6), 16, PsxKit.ORANGE, false, 0.0, 1.8)
	var cube := PsxKit.box(self, Vector3(0.1, 0.1, 0.1), pos + Vector3(0.7 if machine else 0.2, base_h + 0.05, 0.18), Color(0.9, 0.9, 0.9), false)
	PsxKit.label(self, "10 cm", cube.position + Vector3(-0.05, 0.1, 0), 12, PsxKit.SIGN, true, 0.0, 0.3)
	var t := "%s\nclass %s   %s tris\n%s px/m   lighting %s" % [a["name"] if variant == "" else "%s: %s" % [a["name"], variant], a.get("size_class", "?"), str(int(a.get("tris", 0))),
		str(int(a.get("density", 0))), a.get("lighting", "?")]
	if form != "" and PsxKit.variant_form(a, variant) == "":
		t += "\nform %s" % form
	t += _behaviour_text(p)
	if not p.split_bodies.is_empty():        # a multi-body asset: one exhibit, its bodies at their GLB positions
		var names: Array = []
		for b in p.bodies():
			names.append(b.body_name)
		t += "\n%d bodies: %s" % [names.size(), ", ".join(names)]
	PsxKit.label(self, t, pos + Vector3(-0.28, base_h + (2.05 if machine else 0.5), 0), 14, PsxKit.SIGN, true, 0.0, 0.9)


## How far below its origin a prop's shown meshes reach (umbrella: from the J-handle; hose coil: from the hook point),
## so it stands on the counter instead of in it.
func _hang_lift(p: PsxProp) -> float:
	var low := 0.0
	for m in p.visual.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.is_visible_in_tree():
			low = minf(low, (p.body_xf(mi) * mi.mesh.get_aabb()).position.y)
	return -low


## Batch 7d on the sample shop front: the hose coil on the services hook under the tap (E on it: take the hose; the
## tap's water then leaves the nozzle; E at the hook coils it back) and two umbrellas hanging on the store-room leaves
## (they swing when a leaf opens; E takes one, E opens it). Interactive (the rest of the Zoo is look only).
func _dress_shop(shop: Node3D) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for a in PsxKit.assets():
		var gi := PsxKit.glb_info(a)
		if bool(gi.get("hose", false)):
			var hook := shop.get_node_or_null("Svc_HoseHook") as Node3D
			if hook != null:
				var h := PsxKit.prop(a)
				shop.add_child(h)
				h.global_transform = hook.global_transform * Transform3D(Basis(), Vector3(0, 0.05, 0))
		if bool(gi.get("umbrella", false)) and shop is PsxBuilding:
			var k := 0
			for leaf_name in ["StoreRoom_Leaf_left", "StoreRoom_Leaf_right"]:
				var piece := shop.get_node_or_null(leaf_name) as PsxBuildingPiece
				var body: PhysicsBody3D = (shop as PsxBuilding).piece_bodies.get(piece) if piece != null else null
				if body == null:
					continue
				var c := PsxContainer.centre_of(body)
				var u := PsxKit.prop(a) as PsxUmbrella
				shop.add_child(u)
				u.hang_on(body, c + Vector3(0.12 if k == 0 else -0.12, 0.6, 0) + shop.global_basis.z * 0.08)
				k += 1


## Batch 7e on the sample shop front (a first interior preview; step 10 places the interior for good): the cash
## register on the L-counter's worktop (Shop_Counter, the Basket_150 module), its drawer toward the staff side; E on
## the drawer opens it, E on the body lifts it; the screens follow the building power (the breaker box lever).
func _dress_interior(shop: Node3D) -> void:
	await get_tree().physics_frame
	var c := shop.get_node_or_null("Shop_Counter") as PsxCounter
	var a := PsxKit.asset("cash_register")
	if c == null or a.is_empty() or c.fixtures.size() < 2:
		return
	var reg := PsxKit.prop(a)
	reg.name = "Shop_Register"
	shop.add_child(reg)
	# counter space: the middle of module 1's worktop; the register's operator side (+z) toward the staff (-z)
	var at := c.fixtures[1].transform * Vector3(0.75, 0, -0.3)
	reg.global_transform = c.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(at.x, c.worktop_y() + 0.005, at.z))


## A counter kit (PsxCounter): an L-run (Straight_100, Basket_150, the 45 deg corner, Straight_100) over three
## places, customers toward the visitor (+z), static; the baskets are holders, the shelves are on the staff side.
func _counter_exhibit(a: Dictionary, pos: Vector3) -> void:
	var c := PsxKit.counter(a, PackedStringArray(["Straight_100", "Basket_150", "Corner45", "Straight_100"]))
	c.position = (pos + Vector3(-0.3, 0, 0.3)).snapped(Vector3(0.25, 1.0, 0.25))
	add_child(c)
	var t := "%s (counter kit, static)\nmodules: %s\nchained through SOCKET_end (the run after the 45 deg corner is\n0.1 m off the 0.25 m grid); %d boxes, %d baskets (holders);\nshelves on the staff side, flat worktop for the register" % [a["name"],
		", ".join(PsxCounter.module_names(String(a["name"]))).replace("Counter_", ""), c.boxes().size(), c.holders().size()]
	PsxKit.label(self, t, c.position + Vector3(0.2, 1.5, 0.3), 14, PsxKit.SIGN, true, 0.0, 2.2)


## A vehicle on the floor (frozen, look only) over two exhibit places: a trolley flat and one folded on its end, a bike
## parked leaning on its kickstand.
func _vehicle_exhibit(a: Dictionary, pos: Vector3) -> void:
	var p := PsxKit.prop(a, true)
	p.interactive = false
	add_child(p)
	var v := p.vehicle
	var at := pos + Vector3(SPACING / 2.0, 0, 0)
	if v.kickstand != null:
		var lean := deg_to_rad(float(PsxProp.extra(v.root_node, "psx_parked_lean_deg", 5.0)))
		p.global_transform = Transform3D(Basis(Vector3.RIGHT, lean * v._stand_side()), at)    # about the tyre line
	elif v.handle != null:
		p.global_transform = Transform3D(Basis(), pos + Vector3(0.1, 0, 0))
		var s := PsxKit.prop(a, true)
		s.interactive = false
		add_child(s)
		s.global_transform = Transform3D(Basis(), pos + Vector3(SPACING + 0.15, 0, 0))
		s.vehicle.set_stood(true, true)
	else:
		p.global_transform = Transform3D(Basis(), at)
	var t := "%s\nclass %s   %s tris\n%s px/m   lighting %s" % [a["name"], a.get("size_class", "?"), str(int(a.get("tris", 0))),
		str(int(a.get("density", 0))), a.get("lighting", "?")]
	t += _behaviour_text(p)
	PsxKit.label(self, t, pos + Vector3(-0.28, 1.35, 0.35), 14, PsxKit.SIGN, true, 0.0, 0.9)
	var cube := PsxKit.box(self, Vector3(0.1, 0.1, 0.1), pos + Vector3(-0.3, 0.05, 0.45), Color(0.9, 0.9, 0.9), false)
	PsxKit.label(self, "10 cm", cube.position + Vector3(-0.05, 0.1, 0), 12, PsxKit.SIGN, true, 0.0, 0.3)


## A fixture (PsxFixture: static, one box per collision part): on the floor, snapped to the grid by its footprint
## box (outlined on the floor). Props can rest on it; the player cannot carry or push it.
## A ceiling fixture (its mesh hangs below its origin: the fluorescent fitting) hangs at HANG_Y with its light on; a
## wall switch of the asset (a GLB root with psx_switch_group, PsxFixture.switch_roots) stands next to it and switches
## it (E; neither is in a building, so they share their own power). The breaker box's lever powers only itself here.
func _fixture_exhibit(a: Dictionary, pos: Vector3) -> void:
	var f := PsxKit.fixture(a)
	add_child(f)
	f.position = pos + Vector3(-0.3, 0, -0.3)
	if f.mesh_bounds().position.y < -0.01:
		f.position.y = HANG_Y
	for sw_name in PsxFixture.switch_roots(a):
		var sw := PsxFixture.new()
		sw.asset = String(a["name"])
		sw.root_node = sw_name
		sw.snap_to_grid = false
		sw.name = "%s_%s" % [a["name"], sw_name]
		sw.position = pos + Vector3(0.45, 1.2, -0.3)
		add_child(sw)
		PsxKit.box(self, Vector3(0.25, 1.4, 0.05), sw.position + Vector3(0.035, -0.5, -0.026), Color(0.42, 0.4, 0.38), true, "tpl_stand_metal_64")
		PsxKit.label(self, "%s (wall switch: E switches the fittings)" % sw_name, sw.position + Vector3(0, 0.35, 0.05), 12, PsxKit.SIGN, true, 0.0, 0.6)
	var fb := f.footprint_box()
	var o := f.position + fb.position
	o.y = 0.0
	for e in [[Vector3(fb.size.x, 0.01, 0.02), Vector3(fb.size.x / 2.0, 0, 0)], [Vector3(fb.size.x, 0.01, 0.02), Vector3(fb.size.x / 2.0, 0, fb.size.z)],
			[Vector3(0.02, 0.01, fb.size.z), Vector3(0, 0, fb.size.z / 2.0)], [Vector3(0.02, 0.01, fb.size.z), Vector3(fb.size.x, 0, fb.size.z / 2.0)]]:
		PsxKit.box(self, e[0], o + e[1] + Vector3(0, 0.005, 0), Color(0.3, 0.55, 0.95), false)
	var t := "%s (fixture, static)\nclass %s   %s tris   %s boxes\nfootprint %.2f x %.2f m (blue), 0.25 m grid" % [a["name"], a.get("size_class", "?"),
		str(int(a.get("tris", 0))), f.boxes().size(), f.grid_footprint.x, f.grid_footprint.y]
	PsxKit.label(self, t, o + Vector3(0, fb.size.y + 0.35, fb.size.z), 14, PsxKit.SIGN, true, 0.0, 1.2)


## A building kit (PsxBuilding): (b) every piece in a row (decals on the widest walls) at z, (a) the sample shop
## front behind it, (c) the deterioration lever. Look only (static bodies: the player walks into the walls).
func _building_yard(a: Dictionary, z: float) -> void:
	var x0 := -1.0
	PsxKit.label(self, "Building kit: %s (PsxBuilding)" % a["name"], Vector3(x0 - 2.6, 2.6, z + 0.4), 40, PsxKit.GREEN, false, 0.0, 3.0)
	PsxKit.person(self, Vector3(x0 - 1.6, 0, z + 0.8))
	var row := PsxBuilding.new()
	row.name = "KitRow_%s" % a["name"]
	row.kit_asset = String(a["name"])
	row.position = Vector3(x0, 0, z)
	add_child(row)
	var placed := row.add_kit_row()
	var span := 0.0
	for n in placed:
		var p: PsxBuildingPiece = placed[n]
		if p is PsxBuildingDecal:
			continue
		var aabb := p.mesh.get_aabb()
		var o := row.relative(p).origin
		span = maxf(span, o.x + aabb.end.x)
		PsxKit.label(self, String(n).trim_prefix("Kit_"), row.position + o + Vector3(aabb.position.x, aabb.end.y + 0.25, 0.3), 12, PsxKit.SIGN, true, 0.0, 0.9)
	PsxKit.label(self, "Every piece of the kit, on the 0.25 m grid. Decals (on the widest walls) show above their\ndeterioration threshold: pull the lever.",
		Vector3(x0, 4.9, z + 0.3), 18, PsxKit.SIGN, false, 0.0, 6.0)
	var path := "res://zoo/multi_shopfront.tscn"
	if ResourceLoader.exists(path) and String(a["name"]) == String(PsxBuilding.manifest_asset().get("name", "")):
		var shop := (load(path) as PackedScene).instantiate() as Node3D
		shop.position = Vector3(x0, 0, z - 6.5)
		add_child(shop)
		_dress_shop.call_deferred(shop)
		_dress_interior.call_deferred(shop)
		PsxKit.label(self, "Sample building (%s): the \"multi\" shop front, 6.5 m.\nGround 4.0 m, pillars as own 0.25 m bays: vending niche 1.25 open to 2.5 m, 1.5 sliding door (2 leaves, E opens)\n+ 1.5 shop window, transoms; store bay 1.25: hinged doors, padlocked (B breaks it, E flips the hasp bar, E opens),\ncloset 1.25 x 1.5 with the wall shelf; WallPart fill to 4.0. Lit sign box 3.0-4.0 m (3 rows, 3 steady\nlights), red awning (roller 2.85 m), licence plate on the pillar. Upper 3.0 m: 3 windows with cards, parapet,\n1 m returns, floor tiles, steps, decals (pull the lever). Right return (services): downpipe from the hopper under
the parapet to the shoe, clamps every 1 m; tap at 0.6 m (E: water) over the hose hook; breaker box on the conduit riser.
Service drop route: insulator bracket at 6.57 m on the upper front near the left end, its conduit down 0.25, along under the
parapet to the right, round the corner and down the return to the breaker box. Left corner: the multi pole (PsxPole: side anchor 7.5 m)." % path,
			Vector3(x0 + 7.9, 3.0, z - 6.2), 16, PsxKit.SIGN, false, 0.0, 4.5)
	if lever == null:                         # one lever for the Zoo (several building assets: the first yard)
		_lever(Vector3(x0 - 2.5, 0, z - 3.0))
	var fl := OmniLight3D.new(); fl.position = Vector3(x0 + span / 2.0, 4.0, z + 1.5)
	fl.omni_range = 6.0 + span / 2.0; fl.light_color = Color(0.8, 0.9, 1.0); fl.light_energy = 1.2
	fl.shadow_enabled = false; fl.visible = false
	add_child(fl); night_lights.append(fl)


## A pole kit (PsxPole): three configured poles in a row at z, look only (static: the player walks into the shafts).
## 1 the multi pole (plan "multi"), 2 a wood telephone pole, 3 a steel street-light post (no lamp head yet).
func _pole_yard(a: Dictionary, z: float) -> void:
	var x0 := 0.0
	PsxKit.label(self, "Pole kit: %s (PsxPole)" % a["name"], Vector3(x0 - 2.6, 2.6, z + 0.4), 40, PsxKit.GREEN, false, 0.0, 3.0)
	PsxKit.person(self, Vector3(x0 - 1.0, 0, z + 0.8))
	var configs := [
		["multi: concrete 10 m, 1 crossarm x 3 insulators,\n1 side anchor (service drop) at 5 m, sleeve, plate,\nstep bolts, 2 signs (cells 0 / 1)", {"shaft": "concrete", "crossarms": 1,
			"insulators_per_arm": 3, "side_anchors": PackedFloat32Array([5.0]), "side_anchor_angle": 90.0,
			"sign_mounts": [PsxPoleSign.make(2.0, 0.0, 0), PsxPoleSign.make(3.4, 0.0, 1)]}],
		["wood 10 m: 2 crossarms x 4 insulators,\n2 side anchors (6.5 / 7.0 m), plate, step bolts,\nno sleeve, 1 sign on the side", {"shaft": "wood", "crossarms": 2,
			"insulators_per_arm": 4, "side_anchors": PackedFloat32Array([6.5, 7.0]), "side_anchor_angle": -90.0, "sleeve": false,
			"sign_mounts": [PsxPoleSign.make(2.25, 90.0, 1)]}],
		["steel post 8 m: no crossarms, no bolts,\nno sleeve, no plate, 2 signs back to back", {"shaft": "steel", "crossarms": 0,
			"side_anchors": PackedFloat32Array(), "sleeve": false, "plate": false, "step_bolts": false,
			"sign_mounts": [PsxPoleSign.make(2.5, 0.0, 0), PsxPoleSign.make(2.5, 180.0, 1)]}],
	]
	for i in configs.size():
		var p := PsxKit.pole(a, configs[i][1])
		p.name = "Pole%d" % i
		p.position = Vector3(x0 + 1.0 + i * 3.0, 0, z)
		add_child(p)
		PsxKit.label(self, "%s\n%d cable anchors (anchor_<arm>_<n>, anchor_side_<n>)" % [configs[i][0], p.anchors().size()],
			Vector3(x0 + 0.2 + i * 3.0, 1.9, z + 0.6), 14, PsxKit.SIGN, true, 0.0, 2.2)
	var fl := OmniLight3D.new(); fl.position = Vector3(x0 + 4.0, 6.0, z + 3.0)
	fl.omni_range = 12.0; fl.light_color = Color(0.8, 0.9, 1.0); fl.light_energy = 1.2
	fl.shadow_enabled = false; fl.visible = false
	add_child(fl); night_lights.append(fl)


## Surface layers (material library, PsxMaterialLibrary): a wall of sample panels, one per library type, each with
## a code-made normal map (bricks, planks, ribs, weave, ...) and the glTF-style extra psx_material_type, under a
## point light that sweeps across them, to judge the bump. Tune res://psx/presets/materials.tres while it runs;
## the lever (deterioration) raises the bump.
func _materials_exhibit(o: Vector3) -> void:
	var kinds := {"render": "bricks", "concrete": "noise", "wood": "planks", "bare_metal": "ribs",
		"painted_metal": "seams", "cloth": "weave", "asphalt": "noise", "glass": "seams"}
	var cols := {"render": Color(0.78, 0.74, 0.66), "concrete": Color(0.6, 0.6, 0.58), "wood": Color(0.55, 0.38, 0.22),
		"bare_metal": Color(0.75, 0.77, 0.8), "painted_metal": Color(0.25, 0.35, 0.65), "cloth": Color(0.7, 0.2, 0.25),
		"asphalt": Color(0.22, 0.22, 0.24), "glass": Color(0.55, 0.7, 0.75)}
	var i := 0
	for t in kinds:
		if not PsxMaterialLibrary.has_type(t):
			continue
		var holder := Node3D.new()
		holder.name = "Material_%s" % t
		holder.position = o + Vector3(i * 0.9, 0.0, 0.0)
		add_child(holder)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.8, 0.8, 0.05)
		var src := StandardMaterial3D.new()
		src.resource_name = "Sample_%s" % t
		src.albedo_texture = PsxZooSurface.albedo(cols[t], 32)
		src.normal_enabled = true
		src.normal_texture = PsxZooSurface.normal(String(kinds[t]), 32)
		src.texture_repeat = true
		src.set_meta("extras", {"psx_material_type": t})
		bm.material = src
		mi.mesh = bm
		mi.position = Vector3(0, 1.1, 0)
		holder.add_child(mi)
		PsxProp.fix_materials(holder, "hybrid")
		PsxKit.label(self, t, holder.position + Vector3(0, 0.55, 0.05), 12, PsxKit.SIGN, true, 0.0, 0.8)
		i += 1
	PsxKit.label(self, "Material library (surface layers): one panel per type, code-made normal map,
live values from res://psx/presets/materials.tres; the light sweeps; the lever raises the bump.",
		o + Vector3(-0.4, 2.1, 0.05), 16, PsxKit.GREEN, false, 0.0, 6.5)
	var l := OmniLight3D.new()
	l.name = "MaterialsSweep"
	l.omni_range = 2.5; l.light_energy = 1.5; l.light_color = Color(1.0, 0.92, 0.8); l.shadow_enabled = false
	l.position = o + Vector3(-0.4, 1.3, 0.45)
	add_child(l)
	var tw := create_tween().set_loops()
	tw.tween_property(l, "position", o + Vector3(i * 0.9 - 0.5, 0.9, 0.45), 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "position", o + Vector3(-0.4, 1.3, 0.45), 4.0).set_trans(Tween.TRANS_SINE)


## The deterioration lever: Q on the button steps the Zoo's PsxSceneState 0 -> 0.25 -> ... -> 1 -> 0;
## the handle shows the value ([ and ] step it by 0.1).
func _lever(pos: Vector3) -> void:
	var b := PsxButton.make("Deterioration lever", func() -> void: _set_deterioration(0.0 if state.deterioration >= 0.999 else snappedf(state.deterioration + 0.25, 0.25)), PsxKit.ORANGE)
	b.position = pos
	add_child(b)
	lever = Node3D.new()
	lever.position = pos + Vector3(0.3, 0.6, 0)
	add_child(lever)
	var h := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.05, 0.6, 0.05); h.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = PsxKit.ORANGE
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	h.material_override = mat
	h.position = Vector3(0, 0.3, 0)
	lever.add_child(h)
	state_label = PsxKit.label(self, "", pos + Vector3(-0.4, 1.75, 0), 18, PsxKit.ORANGE, true, 0.0, 1.4)
	_set_deterioration(state.deterioration)


func _set_deterioration(v: float) -> void:
	state.deterioration = v
	if lever != null:
		lever.rotation.z = deg_to_rad(lerpf(50.0, -50.0, state.deterioration))
	if state_label != null:
		state_label.text = "Deterioration %.2f\n(Q lever, [ / ] 0.1)" % state.deterioration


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
	elif event is InputEventKey and event.pressed and (event.physical_keycode == KEY_BRACKETLEFT or event.physical_keycode == KEY_BRACKETRIGHT):
		_set_deterioration(snappedf(state.deterioration + (0.1 if event.physical_keycode == KEY_BRACKETRIGHT else -0.1), 0.1))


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


## One line per batch 7b behaviour of an exhibit (container, crush, bail, deterioration swap, surface, mass).
func _behaviour_text(p: PsxProp) -> String:
	var out := ""
	for b in p.bodies():
		var tag := "" if b.body_name == "" else "%s: " % b.body_name
		if b.container != null:
			out += "\n%scontainer %.0f L, spills past %.0f deg%s" % [tag, b.container.capacity_l, b.container.spill_deg,
				", nests (%.2f m)" % b.container.nest_offset if b.container.nests else ""]
		if b.crumple != null:
			out += "\n%scrumples (%s, %d zones; load, hard hits)" % [tag, b.crumple.profile, b.crumple.zone_count()]
		if b.crush != null:
			out += "\n%scrushes (load, hard hits)  %.1f kg" % [tag, b.mass]
		if b.bail != null:
			out += "\n%scarried by the bail (hangs, swings)" % tag
		if not b.det_nodes.is_empty():
			out += "\n%splant by deterioration (lever)" % tag
		if b.surface != "":
			out += "\n%s%s  %.1f kg%s" % [tag, b.surface, b.mass, "  full" if b.full else ""]
		if b.vehicle != null:
			var vh := b.vehicle
			out += "\n%svehicle %s  %.0f kg: grab and push (Gym 12)\n%d wheels%s%s%s" % [tag, vh.kind, b.mass, vh.wheels.size(),
				", %d castors" % vh.castors.size() if not vh.castors.is_empty() else "",
				", capacity %.0f kg" % vh.capacity_kg if vh.capacity_kg > 0.0 else "",
				", kickstand, steers +-%.0f deg, bell" % vh.steer_max if vh.kickstand != null else (", folds, stands on its end" if vh.handle != null else "")]
		if b is PsxSoftSack:
			out += "\n%ssoft sack: dents, held by the knot, ears in the wind" % tag
		if b is PsxDrape:
			out += "\n%sdrape: bends over edges, slides when pushed" % tag
		if b is PsxUmbrella:
			out += "\n%sumbrella (tool): hangs on a hook, E opens, tumbles open in the wind" % tag
		if b is PsxHose:
			out += "\n%shose %.0f m: uncoils on E (physical cable), water from the nozzle" % [tag, (b as PsxHose).hose_length]
		if String(b.collision_info.get("shape", "")) == "parts" and b.container == null and b.vehicle == null:
			out += "\n%s%d collision parts (small props fall through)" % [tag, int(b.collision_info.get("count", 0))]
		if b.impact_class != "" and b.impact_class != "bottle_glass":
			out += "\n%s%s  breaks at %.0f J" % [tag, b.impact_class, PsxImpact.settings().break_energy(b.impact_class)]
	return out
