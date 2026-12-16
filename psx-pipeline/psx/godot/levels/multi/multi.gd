extends Node3D
## The "multi" level (psx-pipeline step 10b): the Japanese liquor-shop front 丸屋酒店 at dusk, a walk-in shop and the
## street, assembled from the pack's kits and props (environment/xl/multi/job/plan.json, jobs.10b_assembly).
## The building (`Building`, res://levels/multi/multi_building.tscn, a PsxBuilding saved by multi_building_gen.gd): the
## 6.5 x 6 m shell (shop front from the Zoo sample, side returns, back wall with the 0.9 m doorway + noren + dark stub,
## upper storey with 3 windows, parapet, flat roof), the closet behind the padlocked store doors, the vending niche,
## floor / ceiling tiles, skirting, the services, the pole + service drop + 2 street wires, the ground kit (pavement +
## road 10 m past each side, lines, manhole, wear decals, the drain under the downpipe shoe), and the interior fixtures
## (4 fittings, wall switch, fridge, L-counter): all children of the building, so they share its power (the breaker).
## This script adds what the manifest drives at run time: the gondola runs (stocked liquor-shop style: large / beer
## bottles low, small bottles, cans and Kubleys higher, chips on top) inside a PsxStoreArea, the vending machine
## (skin kooka_kola_jp), the props placed like the reference photo (full crate stacks, sack, boxes, kegs, trolley,
## umbrellas, buckets nested under the tap, bowl + pot, doormat, bike, grate), the closet contents, the register,
## the hose coil, dusk lighting and the player on the pavement. PsxSceneState deterioration 0.4 (in the scene).
## Keys: Tab hub, [ / ] deterioration 0.1, the usual player keys.

const SHOP_AREA := AABB(Vector3(0.2, 0.0, -5.8), Vector3(6.1, 3.0, 5.6))
## Gondola shelf tops (m) for bottles: base deck 0.15 holds the 1.8 L bottles (0.40 m), 0.62 the beer bottles, then
## small bottles / cans / Kubleys, chips on top.
const SHELF_HEIGHTS := [0.62, 0.97, 1.23, 1.48]
const LEVEL_STOCK := [["bottle/Bottle_Large"], ["bottle/Bottle_Beer"], ["bottle/Bottle_Small", "kubleys"],
	["soda_can_330", "bottle/Bottle_Small"], ["chip_bag_family", "kubleys", "soda_can_330"]]
## The player's start on the pavement in front of the door (yaw 0 = looking at the shop).
const SPAWN := Vector3(2.1, 0.0, 3.2)

## The shop's ambient fill (ReflectionProbe, interior) with the power on / off.
const PROBE_AMBIENT := 0.3
const PROBE_AMBIENT_DARK := 0.04

var shop: PsxBuilding
var shop_probe: ReflectionProbe
var state: PsxSceneState
var player: PsxPlayer
var sun: DirectionalLight3D
var env: Environment
var gondolas: Array[PsxGondola] = []
var store_area: PsxStoreArea
## The crate stacks in front of the shop, bottom first (the test checks they still stand).
var crate_stacks: Array = []
## Every loose prop this script placed (the test checks none falls through the floor).
var props: Array[PsxProp] = []
var vending: PsxVending
var register: PsxProp
var buckets: Array[PsxProp] = []
var hud_label: Label
## Set when the dressing that needs the building's bodies (register, hose, umbrellas) is done.
var ready_done := false
signal dressed


func _ready() -> void:
	shop = get_node("Building") as PsxBuilding
	state = get_node_or_null("SceneState") as PsxSceneState
	_lighting()
	_bounds()
	_interior()
	_vending_machine()
	player = PsxPlayer.new()
	add_child(player)
	player.teleport(to_global(SPAWN), rad_to_deg(global_rotation.y), -4.0)
	hud_label = PsxKit.hud(self, "")
	_dress.call_deferred()


func _process(_delta: float) -> void:
	if hud_label != null:
		hud_label.text = "MULTI  丸屋酒店  |  deterioration %.1f ([ / ])  |  E use / pick up, Q open, B break  |  draw calls %d  fps %d  |  Tab hub" % [
			state.deterioration if state else 0.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and state != null:
		if event.physical_keycode == KEY_BRACKETLEFT:
			state.deterioration = clampf(snappedf(state.deterioration - 0.1, 0.1), 0.0, 1.0)
		elif event.physical_keycode == KEY_BRACKETRIGHT:
			state.deterioration = clampf(snappedf(state.deterioration + 0.1, 0.1), 0.0, 1.0)


# ------------------------------------------------------------------------------------------------ lighting
## Dusk: a low warm sun from the top-left (pack light_from "top-left": from the street's left, over the viewer's
## shoulder onto the facade), a dark blue sky colour and a low cool ambient; the sign lights, fittings, fridge strip and
## vending light do the rest. A ReflectionProbe (interior, ambient fill) in the shop gives the counter's chrome
## baskets and the metal something to reflect.
func _lighting() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.14, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.78)
	env.ambient_light_energy = 0.3
	env.sky = PsxKit.reflection_sky(Color(0.22, 0.24, 0.42), Color(0.62, 0.45, 0.38), Color(0.12, 0.12, 0.14))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY     # metal reflects the dusk sky (QA A4 / Q5)
	var we := WorldEnvironment.new()
	we.name = "Dusk"
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "DuskSun"
	sun.light_color = Color(1.0, 0.66, 0.42)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	add_child(sun)
	var d := Vector3(0.62, -0.42, -0.66).normalized()      # travelling right, down, into the facade
	sun.look_at_from_position(to_global(Vector3(3, 10, 6)), to_global(Vector3(3, 10, 6)) + d, Vector3.UP)
	var probe := ReflectionProbe.new()
	probe.name = "ShopReflection"
	probe.size = SHOP_AREA.size + Vector3(0, 0.1, 0)
	probe.position = SHOP_AREA.get_center() + Vector3(0, 0.05, 0)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.72, 0.72, 0.68)
	probe.ambient_color_energy = PROBE_AMBIENT
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 12.0
	add_child(probe)
	shop_probe = probe
	var street := PsxKit.reflection_probe(self, Vector3(4.0, 3.0, 3.0), Vector3(28.0, 6.0, 10.4))
	street.name = "StreetReflection"
	shop.power_changed.connect(_on_power)


## The building's power (the breaker lever): the shop's ambient fill (the bounce of its fittings) and the vending
## machine's light and glow follow it; the sign, fittings, fridge and register follow it themselves.
func _on_power(on: bool) -> void:
	if shop_probe != null:
		shop_probe.ambient_color_energy = PROBE_AMBIENT if on else PROBE_AMBIENT_DARK
	if vending != null and is_instance_valid(vending):
		if not vending.has_meta("psx_lit"):
			vending.set_meta("psx_lit", [vending.light_energy, vending.glow_energy])
		var lit: Array = vending.get_meta("psx_lit")
		vending.light_energy = float(lit[0]) if on else 0.0
		vending.glow_energy = float(lit[1]) if on else 0.0


## Invisible walls at the edges of the street and the side alleys (the player cannot walk off the ground).
func _bounds() -> void:
	var body := StaticBody3D.new()
	body.name = "Bounds"
	add_child(body)
	for b in [[Vector3(28, 4, 0.4), Vector3(4, 2, 8.2)], [Vector3(0.4, 4, 10.4), Vector3(-10.2, 2, 3)],
			[Vector3(0.4, 4, 10.4), Vector3(18.2, 2, 3)], [Vector3(10.2, 4, 0.4), Vector3(-5.1, 2, -2.2)],
			[Vector3(11.5, 4, 0.4), Vector3(12.25, 2, -2.2)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		body.add_child(cs)


# ------------------------------------------------------------------------------------------------ interior
## Two double-sided island runs of 3 bays across the shop (x 1.75..3.59; rows at z -2.25 and -4.25: aisles 1.04 m
## between them, 1.07 m behind, 1.0 m to the wall run, 1.16 m to the counter), a 4-bay wall run on the left wall
## (z -2.0..-4.42, behind the fridge), all in one PsxStoreArea (default stock preset and layout). Placed before
## add_child: the frozen stock is kinematic.
func _interior() -> void:
	var ga := PsxKit.asset("gondola_kit")
	if ga.is_empty():
		return
	store_area = PsxStoreArea.new()
	store_area.name = "ShopStoreArea"
	store_area.size = SHOP_AREA.size
	store_area.position = SHOP_AREA.get_center()
	add_child(store_area)
	var stock: Array[PackedStringArray] = []
	for lv in LEVEL_STOCK:
		stock.append(PackedStringArray(lv))
	var cfg := {"bays": 3, "double_sided": true, "end_caps": 0, "shelf_heights": PackedFloat32Array(SHELF_HEIGHTS),
		"level_stock": stock, "hook_stock": ""}
	var rows := [[Vector3(1.77, 0.1, -2.25), 0.0, 21], [Vector3(1.77, 0.1, -4.25), 0.0, 22]]
	for r in rows:
		var c: Dictionary = cfg.duplicate()
		c["stock_seed"] = r[2]
		var g := PsxKit.gondola(ga, c)
		g.name = "Island%d" % gondolas.size()
		g.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(r[1])), r[0])
		add_child(g)
		gondolas.append(g)
	var w: Dictionary = cfg.duplicate()
	w["bays"] = 4
	w["double_sided"] = false
	w["stock_seed"] = 23
	var wall := PsxKit.gondola(ga, w)
	wall.name = "WallRun"
	wall.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(0.25, 0.1, -1.98))   # front toward +x, runs to -z
	add_child(wall)
	gondolas.append(wall)


func _vending_machine() -> void:
	for a in PsxKit.assets():
		if a.get("vending", false):
			vending = PsxKit.prop(a, true, "kooka_kola_jp") as PsxVending
			vending.stock_seed = 31
			vending.name = "VendingMachine"
			vending.position = Vector3(0.875, 0.1, -0.54)      # in the niche: back against its wall (z -0.95), front -0.03
			add_child(vending)
			return


# ------------------------------------------------------------------------------------------------ props
## A prop placed at `xf` (set before add_child: crates fill their bottles at the end of the frame).
func _prop(asset_name: String, xf: Transform3D, variant: String = "", form: String = "", nm: String = "") -> PsxProp:
	var a := PsxKit.asset(asset_name)
	if a.is_empty():
		return null
	var p := PsxKit.prop(a, false, variant, form)
	if nm != "":
		p.name = nm
	p.transform = xf
	add_child(p)
	props.append(p)
	return p


func _at(x: float, y: float, z: float, yaw_deg: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(x, y, z))


## A stack of full crates, bottom first: [[variant, form], ...] at (x, z) on the pavement; each crate stands on the one
## below at its psx_stack_pitch (+3 mm), so the interlock rims seat.
func _crate_stack(nm: String, x: float, z: float, list: Array) -> Array:
	var stack: Array = []
	var y := 0.002
	for i in list.size():
		var e: Array = list[i]
		var c := _prop("bottle_crate", _at(x, y, z), String(e[0]), String(e[1]), "%s_%d" % [nm, i]) as PsxCrate
		if c == null:
			break
		stack.append(c)
		y += float(PsxProp.extras_value(c.visual, "psx_stack_pitch", 0.3)) + 0.003
	crate_stacks.append(stack)
	return stack


## The street props, laid out like the reference photo (left to right): the Hoppun stack in front of the vending
## machine (the sack on top), the shop door left clear, the green column + the soda lows + the Hoshino column at the
## shop window, the boxes right of them with the kegs behind on the step, the trolley by the store doors, the doormat
## at the right end of the step, the buckets (one nested) under the tap, the bowl and pot by it, the bike by the pole.
func _street_props() -> void:
	var tall := "Crate_TallBeer"; var green := "Crate_TallGreen"; var low := "Crate_LowSoda"
	var l := _crate_stack("Stack_Hoppun", 1.27, 0.5, [["yellow_hoppun", low], ["yellow_hoppun", low], ["black", tall]])
	_crate_stack("Stack_Green", 3.52, 0.5, [["green_kyotsu", green], ["green_kyotsu", green], ["green_plain", green], ["green_kyotsu", green]])
	_crate_stack("Stack_Soda", 4.01, 0.5, [["yellow_hoppun", low], ["red_kooka", low]])
	_crate_stack("Stack_Hoshino", 4.5, 0.5, [["hoshino_cream", tall], ["hoshino_cream", tall], ["hoshino_cream", tall], ["hoshino_cream", tall], ["hoshino_red", tall]])
	if not l.is_empty():
		var top := 0.002
		for c in l:
			top += float(PsxProp.extras_value((c as PsxCrate).visual, "psx_stack_pitch", 0.3)) + 0.003
		var last := l[l.size() - 1] as PsxCrate
		var h := float(PsxProp.extras_value(last.visual, "psx_stack_rim", 0.01))
		_prop("plastic_sack", _at(1.27, top + h + 0.02, 0.5, 8.0), "", "", "Sack")
	# boxes: Large + Medium + Small stacked, the kegs behind them on the step
	var bx := 5.12
	_prop("cardboard_box", _at(bx, 0.002, 0.55), "hoshino", "Box_Large", "Box_Large")
	_prop("cardboard_box", _at(bx, 0.405, 0.55, -4.0), "kooka", "Box_Medium", "Box_Medium")
	_prop("cardboard_box", _at(bx + 0.03, 0.71, 0.55, 6.0), "plain", "Box_Small", "Box_Small")
	_prop("beer_keg", _at(4.97, 0.101, 0.13), "", "", "Keg_Full")
	var ek := _prop("beer_keg", _at(5.3, 0.101, 0.13), "", "", "Keg_Empty")
	if ek != null:
		ek.fill_state = 0
	_prop("hand_trolley", _at(5.75, 0.002, 1.15, 90.0), "", "", "Trolley")
	_prop("doormat", _at(6.0, 0.102, 0.25), "", "", "Doormat")
	# buckets: one under the tap's spout (x 6.645, z -0.25), the second nested in it (it snaps in at 0.14 m)
	var b1 := _prop("plastic_bucket", _at(6.67, 0.002, -0.25), "", "", "Bucket")
	var b2 := _prop("plastic_bucket", _at(6.67, 0.16, -0.25, 25.0), "", "", "BucketNested")
	for bk in [b1, b2]:
		if bk != null:
			buckets.append(bk)
	_prop("pot_and_bowl", _at(6.75, 0.002, 0.42), "", "", "PotAndBowl")
	# the bike on its kickstand by the pole, along the kerb
	var bike := _prop("city_bicycle", _at(-1.45, 0.0, 1.05), "", "", "Bicycle")
	if bike != null and bike.vehicle != null:
		var lean := deg_to_rad(float(PsxProp.extra(bike.vehicle.root_node, "psx_parked_lean_deg", 5.0)))
		bike.transform = Transform3D(Basis(Vector3.RIGHT, lean * bike.vehicle._stand_side()), Vector3(-1.45, 0.0, 1.05))
	# the grate in the drain under the downpipe shoe, flush with the ground
	var drain := shop.get_node_or_null("Street_Drain") as Node3D
	if drain != null:
		_prop("drain_grate", Transform3D(Basis(), to_local(drain.global_transform * Vector3(0.25, -0.03 + 0.003, -0.25))), "", "", "Grate")


## The closet behind the store doors: spare crates (empties) on the floor, a full keg, boxes on the wall shelf.
func _closet() -> void:
	var c0 := _prop("bottle_crate", _at(5.55, 0.102, -0.55), "green_plain", "Crate_TallGreen", "Closet_Crate_0") as PsxCrate
	if c0 != null:
		c0.fill = 0
		var p := float(PsxProp.extras_value(c0.visual, "psx_stack_pitch", 0.3))
		var c1 := _prop("bottle_crate", _at(5.55, 0.102 + p + 0.003, -0.55), "orange", "Crate_LowSoda", "Closet_Crate_1") as PsxCrate
		if c1 != null:
			c1.fill = 0
	_prop("beer_keg", _at(5.12, 0.101, -1.3), "", "", "Closet_Keg")
	var shelf := shop.get_node_or_null("Closet_WallShelf") as Node3D
	if shelf == null:
		return
	var space := get_world_3d().direct_space_state
	var k := 0
	for spot in [[5.5, -1.28, "Box_Medium", "hoshino"], [6.0, -1.28, "Box_Medium", "kooka"], [5.75, -1.28, "Box_Small", "plain"]]:
		# the decks: the top of the shelf under a ray from 1.9 m (each spot onto the deck below the last one)
		var from := Vector3(float(spot[0]), 1.95 - k * 0.6, float(spot[1]))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to_global(from), to_global(from + Vector3.DOWN * 2.0)))
		if not hit.is_empty():
			_prop("cardboard_box", _at(from.x, to_local(hit["position"] as Vector3).y + 0.003, from.z), String(spot[3]), String(spot[2]), "Closet_Box_%d" % k)
		k += 1


## What needs the building's bodies and the counter's modules: the props (rays), the register on the counter's
## worktop (drawer toward the staff), the hose coil on its hook, the umbrellas on the store-room leaves.
func _dress() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_street_props()
	_closet()
	var c := shop.get_node_or_null("Shop_Counter") as PsxCounter
	var ra := PsxKit.asset("cash_register")
	if c != null and not ra.is_empty() and not c.fixtures.is_empty():
		register = PsxKit.prop(ra)
		register.name = "Register"
		# the middle of module 0 (Basket_150) worktop; the operator side (+z of the register) toward the staff (-z)
		var at := c.fixtures[0].transform * Vector3(0.75, 0, -0.3)
		register.transform = global_transform.affine_inverse() * c.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(at.x, c.worktop_y() + 0.005, at.z))
		add_child(register)
		props.append(register)
	for a in PsxKit.assets():
		var gi := PsxKit.glb_info(a)
		if bool(gi.get("hose", false)):
			var hook := shop.get_node_or_null("Svc_HoseHook") as Node3D
			if hook != null:
				var h := PsxKit.prop(a)
				h.name = "HoseCoil"
				add_child(h)
				h.global_transform = hook.global_transform * Transform3D(Basis(), Vector3(0, 0.05, 0))
		if bool(gi.get("umbrella", false)):
			var k := 0
			for leaf_name in ["StoreRoom_Leaf_left", "StoreRoom_Leaf_right"]:
				var piece := shop.get_node_or_null(leaf_name) as PsxBuildingPiece
				var body: PhysicsBody3D = shop.piece_bodies.get(piece) if piece != null else null
				if body == null:
					continue
				var ctr := PsxContainer.centre_of(body)
				var u := PsxKit.prop(a) as PsxUmbrella
				u.name = "Umbrella%d" % k
				add_child(u)
				u.hang_on(body, ctr + Vector3(0.12 if k == 0 else -0.12, 0.6, 0) + shop.global_basis.z * 0.08)
				k += 1
	ready_done = true
	dressed.emit()
