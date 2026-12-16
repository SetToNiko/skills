class_name PsxRegister
extends Node
## The cash register behaviour (psx-pipeline batch 7e): a component that drives its parent PsxProp. PsxProp adds it
## (internal child "Register") when a node of the asset has the glTF extra psx_shop_hook.
## - BODY: the register is an ordinary prop (psx_mass 12 kg) resting on the counter's flat worktop; the player lifts
##   it (E) up to the preset's carry_max (12 kg: PsxProp.carry_max). Its boxes: the body's psx_collision_parts
##   (housing with the drawer cavity open, hump, display) and the drawer's psx_collision_parts, which slide with the
##   drawer (the psx_collision box and PsxContainer's drawer-only boxes are not used).
## - DRAWER (psx_interact "slide", psx_axis "Y", psx_min -0.3, psx_max 0): E on the drawer (or Q anywhere on the
##   register) toggles it: open = psx_min (-0.3 along Blender Y: out toward the operator, Godot +z), shut = psx_rest,
##   at the preset's drawer_speed (physics-process tween). Each toggle emits `beeped` (sound hook) and
##   `drawer_toggled(open)`.
## - COMPARTMENTS: each psx_compartment_boxes entry ({name, offset, size, kind coin | note}, drawer space) is a
##   PsxHolder child of the drawer (it slides with it): compartments, compartment(name), contents (coins and note
##   bundles later).
## - SCREENS: psx_power_consumer: the emissive material gets an own copy (PsxMaterialLibrary.own_emissive) glowing at
##   the library's neon energy (the ¥0 on both screens is in the texture) while powered, 0 without power. Power =
##   the building of what it stands on (a ray 0.5 m down: the counter, a child of the shop's PsxBuilding), else the
##   building it stands in or near (PsxBuilding.power_of, preset building_reach); re-checked when it falls asleep
##   (put down); its `power_changed`; no building: powered.
## - SHOP HOOK (psx_shop_hook, later: the shop system): show_price(cents) (signal price_shown; the display keeps its
##   fixed ¥0 texture for now), sale(cents) (shows the price, opens the drawer, signal sale_made).
## Preset: PsxRegisterPreset (res://psx/presets/register.tres, live).

const PRESET_PATH := "res://psx/presets/register.tres"

signal beeped
signal drawer_toggled(open: bool)
signal price_shown(cents: int)
signal sale_made(cents: int)

@export var preset: PsxRegisterPreset
var prop: PsxProp
## The drawer node (psx_interact slide) and its slide range (Godot local axis; metres along it).
var drawer: Node3D
var axis := Vector3.FORWARD
var open_at := -0.3
var shut_at := 0.0
## The drawer's slide now (metres along axis from its GLB rest).
var slide := 0.0
var drawer_open := false
## The compartments (PsxHolder children of the drawer).
var compartments: Array[PsxHolder] = []
## The screen glow materials (own copies).
var glows: Array[BaseMaterial3D] = []
## The last price shown (cents; -1: none).
var price := -1
var building: PsxBuilding
var _rest := Vector3.ZERO
var _drawer_boxes: Array = []           # [CollisionShape3D, Transform3D in drawer space]
var _tw: Tween


func settings() -> PsxRegisterPreset:
	if preset == null:
		preset = PsxTuning.live(PRESET_PATH) as PsxRegisterPreset
		if preset == null:
			preset = PsxRegisterPreset.new()
	return preset


## A register asset: a node with psx_shop_hook.
static func is_register(v: Node) -> bool:
	return PsxProp.node_with(v, "psx_shop_hook") != null


func setup(p: PsxProp) -> void:
	PsxEventBus.forward(self, PackedStringArray(), p)
	prop = p
	settings()
	for n in p.visual.find_children("*", "Node3D", true, false):
		var m := PsxProp.part_meta(n)
		if String(m.get("psx_interact", "")) == "slide":
			drawer = n as Node3D
			break
	if drawer != null:
		var m := PsxProp.part_meta(drawer)
		axis = PsxProp.blender_axis(String(m.get("psx_axis", "Y")))
		var lo := float(m.get("psx_min", -0.3)); var hi := float(m.get("psx_max", 0.0))
		shut_at = float(m.get("psx_rest", 0.0))
		open_at = lo if absf(lo - shut_at) >= absf(hi - shut_at) else hi
		_rest = drawer.position
		slide = shut_at
	_build_collision()
	_build_compartments()
	var skip: Array = []
	glows = PsxMaterialLibrary.own_emissive(p.visual, skip)
	if not Engine.is_editor_hint():
		var w := PsxTuning.watcher()
		if w != null and not w.deterioration_changed.is_connected(_on_det):
			w.deterioration_changed.connect(_on_det)
		var lib := PsxMaterialLibrary.lib()
		if lib != null and not lib.changed.is_connected(update_power):
			lib.changed.connect(update_power)
		p.sleeping_state_changed.connect(_on_sleep)
	update_power()
	_resolve.call_deferred()


func _on_det(_d: float) -> void:
	update_power()


func _on_sleep() -> void:
	if prop.sleeping:
		_resolve()                       # put down somewhere else: maybe another building


## Body boxes (psx_collision_parts of the node with psx_shop_hook / psx_power_consumer, else of the first node with
## parts that is not the drawer) + drawer boxes that slide with it. Replaces PsxProp's psx_collision box.
func _build_collision() -> void:
	var body_node := PsxProp.node_with(prop.visual, "psx_shop_hook")
	var bparts := PsxCrate.parts_of(PsxProp.extra(body_node, "psx_collision_parts", [])) if body_node != null else []
	if bparts.is_empty():
		return                           # keep PsxProp's box
	for c in prop.get_children():
		if c is CollisionShape3D:
			prop.remove_child(c)
			c.free()
	var bxf := prop.body_xf(body_node)
	for b in PsxFixture.parts_boxes(bparts):
		prop.add_child(_box(b, bxf, "Body_%s" % b["name"]))
	if drawer == null:
		return
	var dxf := prop.body_xf(drawer)
	for b in PsxFixture.parts_boxes(PsxProp.extra(drawer, "psx_collision_parts", [])):
		var cs := _box(b, dxf, "Drawer_%s" % b["name"])
		prop.add_child(cs)
		_drawer_boxes.append([cs, b["xf"]])


func _box(b: Dictionary, xf: Transform3D, n: String) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = b["size"]
	cs.shape = bs
	cs.name = n
	cs.transform = xf * (b["xf"] as Transform3D)
	return cs


func _build_compartments() -> void:
	if drawer == null:
		return
	for b in PsxFixture.parts_boxes(PsxProp.extra(drawer, "psx_compartment_boxes", [])):
		var h := PsxHolder.new()
		h.name = "Compartment_%s" % b["name"]
		h.size = b["size"]
		h.transform = b["xf"]
		h.kind = "coin" if String(b["name"]).begins_with("coin") else ("note" if String(b["name"]).begins_with("note") else "")
		drawer.add_child(h, false, Node.INTERNAL_MODE_BACK)
		compartments.append(h)
	# the kind from the extras when given (parts_boxes keeps only the box)
	var raw := PsxCrate.parts_of(PsxProp.extra(drawer, "psx_compartment_boxes", []))
	for i in mini(raw.size(), compartments.size()):
		if raw[i] is Dictionary and (raw[i] as Dictionary).has("kind"):
			compartments[i].kind = String(raw[i]["kind"])


## The compartment of a name (coin_0 .. note_3; null: none).
func compartment(n: String) -> PsxHolder:
	for h in compartments:
		if String(h.name) == "Compartment_" + n:
			return h
	return null


# ------------------------------------------------------------------ drawer
## Set the drawer's slide (metres along its axis from the GLB rest) at once; its boxes follow.
func set_slide(v: float) -> void:
	slide = clampf(v, minf(open_at, shut_at), maxf(open_at, shut_at))
	if drawer == null:
		return
	drawer.position = _rest + axis * slide
	var dxf := prop.body_xf(drawer)
	for e in _drawer_boxes:
		(e[0] as CollisionShape3D).transform = dxf * (e[1] as Transform3D)


## Open (true) or shut the drawer at drawer_speed (`now`: at once). Beeps.
func set_open(on: bool, now: bool = false) -> void:
	if drawer == null:
		return
	drawer_open = on
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var target := open_at if on else shut_at
	var t := absf(target - slide) / maxf(settings().f("drawer_speed"), 0.01)
	if now or t <= 0.0 or not prop.is_inside_tree():
		set_slide(target)
	else:
		_tw = prop.create_tween()
		_tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_tw.tween_method(set_slide, slide, target, t)
	prop.sleeping = false
	beeped.emit()
	drawer_toggled.emit(on)


## E / Q: toggle the drawer.
func toggle() -> void:
	set_open(not drawer_open)


func moving() -> bool:
	return _tw != null and _tw.is_valid() and _tw.is_running()


## True if a world point lies on the drawer (its boxes, 2 cm around): E there toggles it instead of lifting.
func on_drawer(p: Vector3) -> bool:
	for e in _drawer_boxes:
		var cs := e[0] as CollisionShape3D
		var l := cs.global_transform.affine_inverse() * p
		var h := (cs.shape as BoxShape3D).size / 2.0 + Vector3.ONE * 0.02
		if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
			return true
	return false


# ------------------------------------------------------------------ power and screens
func _resolve() -> void:
	if prop == null or not prop.is_inside_tree():
		return
	var b := _building_below()
	if b == null:
		b = PsxBuilding.power_of(prop, settings().f("building_reach"))
	if b != building:
		if building != null and is_instance_valid(building) and building.power_changed.is_connected(_on_power):
			building.power_changed.disconnect(_on_power)
		building = b
		if building != null:
			building.power_changed.connect(_on_power)
	update_power()


## The building of what the register stands on (a counter, a fixture or a piece of a building): a ray 0.5 m down
## from its centre. Null: none.
func _building_below() -> PsxBuilding:
	var from := PsxContainer.centre_of(prop)
	var q := PhysicsRayQueryParameters3D.create(from, from - prop.global_basis.y.normalized() * 0.5)
	q.exclude = [prop.get_rid()]
	var hit := prop.get_world_3d().direct_space_state.intersect_ray(q)
	var c = hit.get("collider")
	if c is Node and is_instance_valid(c):
		return PsxBuilding.of(c as Node)
	return null


func _on_power(_on: bool) -> void:
	update_power()


## Powered: its building is powered (no building: yes).
func powered() -> bool:
	return building.powered if building != null and is_instance_valid(building) else true


## The screens glow (library neon energy) while powered, else 0.
func update_power() -> void:
	var on := powered()
	for m in glows:
		var e := PsxMaterialLibrary.glow_energy(m)
		m.emission_energy_multiplier = (e if e >= 0.0 else 1.0) if on else 0.0


## The screens' glow energy now (tests: > 0 lit, 0 dark).
func glow() -> float:
	return glows[0].emission_energy_multiplier if not glows.is_empty() else 0.0


# ------------------------------------------------------------------ shop hook (the shop system, later)
## Show a price on the display (HOOK: the display texture stays ¥0 for now; the shop system draws the digits).
func show_price(cents: int) -> void:
	price = cents
	price_shown.emit(cents)


## A sale: the price shows and the drawer opens (HOOK for the shop system).
func sale(cents: int) -> void:
	show_price(cents)
	set_open(true)
	sale_made.emit(cents)


func hint() -> String:
	return "E close drawer" if drawer_open else "E open drawer"
