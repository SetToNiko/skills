class_name PsxCrate
extends PsxProp
## A bottle crate (psx-pipeline batch 7a, bottle_crate family; contract prop/s/bottle_crate/job/plan.json).
## - Collision: psx_collision_parts (an Array or a JSON string of boxes {name, size, offset}, Blender axes, relative to
##   the crate origin = base centre): the base and 4 walls, open top, so bottles sit inside. Stacking interlock from
##   psx_stack_pitch (the height the next crate sits at), psx_stack_rim (rim height proud of the pitch, 0.01) and
##   psx_stack_recess (recess depth under the base, 0.011): every wall runs from 0 to the pitch (the skirt), the base
##   starts at the recess, and the engine adds a thin rim box inside each wall from the pitch up by the rim
##   (crate_rim_thickness into the cells, crate_rim_gap from the wall face). The crate above stands on the wall tops
##   with the rim inside its skirt: it cannot slide off; a hard push topples the stack.
## - Bottles: one per SOCKET_slot_<i> empty (the bottle base position in the cell; psx_slot_bottle on the socket or
##   the crate names the bottle: a manifest asset name, or a form = top-level node of the bottle family GLB such as
##   "Bottle_Beer"). `fill` per instance: -1 full, 0 empty, n = the first n slots. They are real bottle props, FROZEN
##   kinematic children of the crate (like the vending lanes; collision exception with the crate): they move with it,
##   cannot break, and the player can take them out one by one (E: release()). They wake and spill (spill()) when the
##   crate tips past crate_spill_tilt (45 deg) or a hit on the crate or on a bottle in it reaches crate_spill_energy.
## - Mass = psx_mass_empty + the bottles in it (update_mass). At crate_carry_max (8 kg) or more it is pushed, not carried.
## Preset: PsxImpactPreset "Crates" (res://psx/presets/impact.tres).

signal spilled(count: int)
## Game event (physics QA job 1): one bottle taken out (E).
signal bottle_taken(bottle: PsxProp)

## Bottles at the start: -1 = full (every slot), 0 = empty, n = the first n slots.
@export var fill: int = -1
## The bottle variant ("" = the first variant of the bottle's form).
@export var bottle_variant: String = ""
## The bottles hold drink (full) or are empties.
@export var bottles_full: bool = true
## Look-only bottles (physics QA run B): the bottles are a PsxLookStock child (MultiMesh, no bodies) that moves with the
## crate; E promotes one (the player takes it), a spill promotes all (with the crate's velocity), a hit on the crate
## below the spill energy goes to the stock's impact rule (disturb_energy). Also on when the level's PsxSceneState has
## look_only_stock.
@export var look_only: bool = false
## The look-only bottles (null with real frozen bottles).
var look: PsxLookStock
## Tests and code: the bottle GLB to use instead of the manifest lookup (null = PsxCrate.bottle_source).
var bottle_scene: PackedScene
## The slots: [{"name", "xf" (body space), "bottle" (PsxProp or null), "kind" (psx_slot_bottle)}].
var slots: Array = []
var mass_empty := 1.0
## The underside of the collision base above the crate's bottom (m; raised to psx_stack_recess so the rim fits).
var base_bottom := 0.0
## Interlock numbers read from the extras (pitch, rim, recess; metres).
var stack := {}


func _init() -> void:
	interactive = true


func build() -> void:
	super.build()
	mass_empty = float(PsxProp.extras_value(visual, "psx_mass_empty", prop_mass))
	_build_collision()
	_find_slots()
	update_mass()
	_fill_slots.call_deferred()        # at the end of the frame: the caller may place the crate after add_child


## Put the bottles in their slots (deferred from build: frozen kinematic bottles made before the crate is placed
## would sweep from the old place to the new one in the first physics step and hit everything on the way).
func _fill_slots() -> void:
	if not is_inside_tree():
		return
	_stock()
	update_mass()
	var cl := stack_clearance()
	if not is_nan(cl) and cl < 0.0:
		push_warning("PsxCrate %s (%s): full, it cannot carry a crate on top: the bottles stand %.1f mm above the next crate's base (pitch %.3f + base %.3f)" % [name, form, -cl * 1000.0, stack.get("pitch", 0.0), base_bottom])
	if not sleeping_state_changed.is_connected(_on_sleep):
		sleeping_state_changed.connect(_on_sleep)
	set_physics_process(has_bottles())


func _wants_impacts() -> bool:
	return true


# ------------------------------------------------------------------ collision and interlock
## The collision boxes of psx_collision_parts: an Array of {name, size, offset}, or a Dictionary
## {name: [cx, cy, cz, sx, sy, sz]} (the bottle_crate export), either as a JSON string. Blender axes.
static func parts_of(v) -> Array:
	if v is String:
		v = JSON.parse_string(v)
	if v is Dictionary:
		var out: Array = []
		for k in v:
			var a = v[k]
			if a is Array and (a as Array).size() >= 6:
				out.append({"name": String(k), "offset": [a[0], a[1], a[2]], "size": [a[3], a[4], a[5]]})
		return out
	return v if v is Array else []


func _build_collision() -> void:
	var parts := PsxCrate.parts_of(PsxProp.extras_value(visual, "psx_collision_parts", []))
	if parts.is_empty():
		return                                   # the psx_collision box of PsxProp stays
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.free()
	var st := PsxImpact.settings()
	var top := 0.0
	for p in parts:
		top = maxf(top, float(p["offset"][2]) + float(p["size"][2]) / 2.0)
	var pitch := float(PsxProp.extras_value(visual, "psx_stack_pitch", top))
	var rim := float(PsxProp.extras_value(visual, "psx_stack_rim", 0.0))
	if rim > 0.05:
		rim = rim - pitch                        # given as an absolute height
	var recess := float(PsxProp.extras_value(visual, "psx_stack_recess", 0.0))
	if rim > 0.0 and recess > 0.0 and rim > recess - 0.0002:
		push_warning("PsxCrate %s: rim %.3f not below the recess %.3f: rim lowered" % [name, rim, recess])
		rim = recess - 0.001
	stack = {"pitch": pitch, "rim": rim, "recess": recess}
	var boxes: Array = []
	for p in parts:
		var s := [float(p["size"][0]), float(p["size"][1]), float(p["size"][2])]
		var o := [float(p["offset"][0]), float(p["offset"][1]), float(p["offset"][2])]
		var pname := String(p.get("name", "part")).to_lower()
		var is_base := pname.contains("base") or pname.contains("bottom") or pname.contains("floor")
		if is_base:
			var z0 := maxf(o[2] - s[2] / 2.0, recess)
			var z1 := maxf(o[2] + s[2] / 2.0, z0 + 0.004)
			s[2] = z1 - z0; o[2] = (z0 + z1) / 2.0
			base_bottom = z0
		elif stack.has("pitch") and (PsxProp.extras_value(visual, "psx_stack_pitch", null) != null):
			s[2] = pitch; o[2] = pitch / 2.0     # the wall runs from the floor (skirt) to the pitch
		boxes.append({"name": pname, "size": s, "offset": o, "base": is_base, "basis": PsxFixture.part_basis(p)})
	if rim > 0.0:
		var rt := st.f("crate_rim_thickness")
		var gap := st.f("crate_rim_gap")
		for b in boxes.duplicate():
			if b["base"]:
				continue
			var s: Array = b["size"]; var o: Array = b["offset"]
			var along := 0 if s[0] >= s[1] else 1     # the wall runs along x (long side) or y
			var across := 1 - along
			var sg := 1.0 if o[across] >= 0.0 else -1.0
			var inner: float = o[across] - sg * s[across] / 2.0
			var rs := [0.0, 0.0, rim]
			var ro := [0.0, 0.0, pitch + rim / 2.0]
			rs[along] = maxf(0.01, s[along] - 2.0 * 0.03)
			ro[along] = o[along]
			rs[across] = rt
			ro[across] = inner - sg * (gap + rt / 2.0)
			boxes.append({"name": "rim_" + String(b["name"]), "size": rs, "offset": ro, "base": false})
	for b in boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(b["size"][0], b["size"][2], b["size"][1])
		cs.shape = bs
		cs.transform = Transform3D(b.get("basis", Basis()), PsxVending.b2g(b["offset"]))
		cs.name = "Collision_%s" % b["name"]
		add_child(cs)
	collision_info = {"shape": "parts", "count": boxes.size(), "stack": stack}


# ------------------------------------------------------------------ slots and bottles
func _find_slots() -> void:
	slots.clear()
	var root_kind := String(PsxProp.extras_value(visual, "psx_slot_bottle", ""))
	var found: Array = []
	for n in visual.find_children("SOCKET_slot_*", "Node3D", true, false):
		found.append(n)
	found.sort_custom(func(a, b): return String(a.name).naturalnocasecmp_to(String(b.name)) < 0)
	for n in found:
		var xf := Transform3D.IDENTITY
		var c: Node = n
		while c != null and c != self:
			if c is Node3D:
				xf = (c as Node3D).transform * xf
			c = c.get_parent()
		var ex = (n as Node).get_meta("extras", {})
		var kind := String(ex.get("psx_slot_bottle", root_kind)) if ex is Dictionary else root_kind
		slots.append({"name": String(n.name), "xf": Transform3D(Basis(), xf.origin), "bottle": null, "kind": kind})


func _stock() -> void:
	var n := slots.size() if fill < 0 else mini(fill, slots.size())
	if PsxLookStock.wanted(look_only) and bottle_scene == null and n > 0:
		look = PsxLookStock.new()
		look.name = "LookBottles"
		look.wake_area = false               # the bottles move with the crate; the crate spills them itself
		add_child(look)
		look.promote_parent = get_parent()
		look.set_holder(self)
		for i in n:
			var src := PsxCrate.bottle_source(String(slots[i]["kind"]))
			if src.is_empty():
				continue
			look.add_item(src["asset"], bottle_variant, String(src["form"]), slots[i]["xf"], {"fill_state": 1 if bottles_full else 0})
		look.build()
		look.slide_out_local = Vector3(0, _slot_lift(), 0)      # up out of the slot (playtest 1)
		look.promoted.connect(_on_look_promoted)
		return
	for i in n:
		var b := _make_bottle(slots[i])
		if b != null:
			slots[i]["bottle"] = b


func _make_bottle(slot: Dictionary) -> PsxProp:
	var b := PsxProp.new()
	if bottle_scene != null:
		b.asset_scene = bottle_scene
		if PsxProp.forms_of(bottle_scene).has(String(slot["kind"])):
			b.form = String(slot["kind"])
		b.lighting = lighting
	else:
		var src := PsxCrate.bottle_source(String(slot["kind"]))
		if src.is_empty():
			push_warning("PsxCrate %s: no bottle asset for '%s'" % [name, slot["kind"]])
			return null
		var a: Dictionary = src["asset"]
		b.asset_scene = load(String(a["glb"])) as PackedScene
		b.lighting = String(a.get("lighting", "hybrid"))
		b.form = String(src["form"])
		b.prop_mass = PsxKit.mass_of(a, b.form)
	b.variant = bottle_variant
	b.fill_state = 1 if bottles_full else 0
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.freeze = true
	b.crate = self
	b.name = "Bottle_%s" % String(slot["name"]).trim_prefix("SOCKET_slot_")
	b.transform = slot["xf"]
	add_child(b)
	add_collision_exception_with(b)
	b.add_collision_exception_with(self)
	return b


## The manifest bottle for a slot's psx_slot_bottle: {"asset", "form"} ({} if none). An asset named like it
## ("bottle_beer" for "Bottle_Beer"), else a bottle family GLB with a top-level node of that name (its form).
static func bottle_source(kind: String) -> Dictionary:
	var assets := PsxKit.assets()
	for a in assets:
		if String(a["name"]) == kind or String(a["name"]) == kind.to_lower():
			return {"asset": a, "form": ""}
	for a in assets:
		if PsxKit.is_crate(a):
			continue
		var fam := PsxKit.family_name(a)
		if fam == "bottle" or String(a["name"]).begins_with("bottle"):
			var ps := load(String(a["glb"])) as PackedScene
			if kind == "" or PsxProp.forms_of(ps).has(kind):
				return {"asset": a, "form": kind}
	return {}


## Data-driven stack rule: the gap (m) between the highest bottle top in the slots and the underside of the base of
## a crate stacked on this one (psx_stack_pitch + base_bottom). < 0: a full crate cannot carry another (warned at
## build). NAN without bottles or stacking data.
func stack_clearance() -> float:
	if not stack.has("pitch"):
		return NAN
	var top := -INF
	for s in slots:
		var b = s["bottle"]
		if b != null and is_instance_valid(b):
			top = maxf(top, (s["xf"] as Transform3D).origin.y + (b as PsxProp)._local_box().end.y)
	if look != null:
		for it in look.items:
			top = maxf(top, (it["aabb"] as AABB).end.y)
	if top == -INF:
		return NAN
	return float(stack["pitch"]) + base_bottom - top


## The bottles still frozen in their slots.
func bottles() -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	for s in slots:
		var b = s["bottle"]
		if b != null and is_instance_valid(b) and (b as PsxProp).crate == self:
			out.append(b)
	return out


func has_bottles() -> bool:
	return bottle_count() > 0


## Bottles in the crate: real frozen ones + look-only ones.
func bottle_count() -> int:
	return bottles().size() + (look.alive_count() if look != null else 0)


## Mass = empty + the bottles in the slots.
func update_mass() -> void:
	var m := mass_empty
	for b in bottles():
		m += b.mass
	if look != null:
		m += look.alive_mass()
	mass = maxf(m, 0.01)


## A look-only bottle became a real prop (the player took it, or a disturb): it is out of the crate.
func _on_look_promoted(p: PsxProp, _i: int) -> void:
	add_collision_exception_with(p)            # it starts inside the crate's cell: no kick from the walls
	p.add_collision_exception_with(self)
	get_tree().create_timer(0.8).timeout.connect(_unexcept.bind(p))
	if not _spilling:
		bottle_taken.emit(p)
	update_mass()


## Not carried at crate_carry_max or more (player hook).
func carryable() -> bool:
	return mass < PsxImpact.settings().f("crate_carry_max")


func hover_name() -> String:
	var base := super.hover_name()
	if base == "":
		return ""
	var n := bottle_count()
	return "%s  (%d bottle%s)" % [base, n, "" if n == 1 else "s"] if n > 0 else "%s  (empty)" % base


## Free one bottle from its slot (the player took it: E). It joins the crate's parent where it is.
func release(b: PsxProp) -> void:
	if b.held and b.slide_out == Vector3.ZERO:
		b.slide_out = global_basis.y.normalized() * _slot_lift()     # up out of the slot first (playtest 1)
		b._slide_from = b.global_position
		b._slide_t0 = Time.get_ticks_msec()
		get_tree().create_timer(0.8).timeout.connect(_unexcept.bind(b))     # no kick from the walls on the way out
	bottle_taken.emit(b)
	_free(b, false)
	update_mass()
	set_physics_process(has_bottles() and not sleeping)


func _free(b: PsxProp, wake: bool) -> void:
	for s in slots:
		if s["bottle"] == b:
			s["bottle"] = null
	b.crate = null
	var gx := b.global_transform
	if wake or not b.held:
		remove_collision_exception_with(b)
		b.remove_collision_exception_with(self)
	for e in b.get_collision_exceptions():       # the stacked crates it was excepted from (_except_foreign_bottles)
		if e is PsxCrate:
			b.remove_collision_exception_with(e)
			(e as PsxCrate).remove_collision_exception_with(b)
	var par := get_parent()
	if par != null:
		b.reparent(par, true)
		b.global_transform = gx
	if wake:
		b.freeze = false
		b.linear_velocity = linear_velocity + angular_velocity.cross(gx.origin - global_position)
		b.sleeping = false


## Every bottle wakes and falls out (tip or hard hit). Returns how many.
func spill() -> int:
	var bs := bottles()
	for b in bs:
		_free(b, true)
	var n := bs.size()
	if look != null:
		_spilling = true
		for p in look.promote_all(linear_velocity):
			p.angular_velocity = angular_velocity
			n += 1
		_spilling = false
	update_mass()
	set_physics_process(false)
	if n > 0:
		spilled.emit(n)
	return n


var _spilling := false


## Tilted past crate_spill_tilt (deg from upright).
## Below these speeds for STILL_FRAMES physics frames the crate counts as standing still (its bottles sleep).
const STILL_SPEED := 0.01
const STILL_SPIN := 0.02
const STILL_FRAMES := 10
var _still := 0


func tilt_deg() -> float:
	return rad_to_deg(acos(clampf(global_basis.y.normalized().dot(Vector3.UP), -1.0, 1.0)))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not has_bottles():
		return
	if tilt_deg() > PsxImpact.settings().f("crate_spill_tilt"):
		spill()
		return
	if bottles().is_empty():
		return                                  # look-only bottles: nothing to re-place
	# keep the frozen bottles exactly in their slots (a kinematic child's synced state lags its moving parent).
	# Step 10b: Jolt keeps a dynamic body awake while it touches an awake kinematic body (the frozen bottles are
	# awake from creation), so a stack of full crates (each touching its neighbour's bottles) never slept and
	# re-placed 20 bottles per crate every frame. Once the crate stands still (STILL_FRAMES): the bottles of OTHER
	# crates it touches get a collision exception with it (stacked crates bear on their walls and rims, not on the
	# bottles below), and its own bottles are put to sleep and left alone.
	var still := linear_velocity.length() < STILL_SPEED and angular_velocity.length() < STILL_SPIN
	_still = _still + 1 if still else 0
	if _still > STILL_FRAMES:
		if _still == STILL_FRAMES + 1:
			_except_foreign_bottles()
		for b in bottles():
			if not b.sleeping:
				b.sleeping = true
		return
	for s in slots:
		var b = s["bottle"]
		if b != null and is_instance_valid(b) and (b as PsxProp).crate == self and not (b as PsxProp).transform.is_equal_approx(s["xf"]):
			(b as PsxProp).transform = s["xf"]


## Collision exceptions between this crate and the frozen bottles of other crates it touches (a stack).
func _except_foreign_bottles() -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null:
		return
	for i in st.get_contact_count():
		var o = st.get_contact_collider_object(i)
		if o is PsxProp and is_instance_valid(o) and (o as PsxProp).crate != null and (o as PsxProp).crate != self:
			add_collision_exception_with(o)


func _on_sleep() -> void:
	if not sleeping:
		_still = 0                              # woken (a push, a hit): count the still frames again
	set_physics_process((not sleeping and has_bottles()) or not _casters.is_empty())


## Receiver: a hit on the crate or on a bottle frozen in it spills the bottles when it reaches crate_spill_energy
## (or is synthetic: B).
func take_impact(h: Dictionary) -> bool:
	var c: Object = h.get("collider")
	if c != self and not (c is PsxProp and (c as PsxProp).crate == self):
		return false
	if not has_bottles():
		return false
	if bool(h.get("synthetic", false)) or float(h.get("energy", 0.0)) >= PsxImpact.settings().f("crate_spill_energy"):
		spill.call_deferred()
		return true
	return false


## How far a bottle lifts to clear its slot: the wall top (stack pitch) above the slot base + 2 cm.
func _slot_lift() -> float:
	var pitch := float(stack.get("pitch", 0.3))
	var base := 0.0
	if not slots.is_empty():
		base = (slots[0]["xf"] as Transform3D).origin.y
	return maxf(0.05, pitch - base + 0.02)


## The collision exception of a bottle on its way out of a slot ends (a method: a timer outliving the crate is dropped).
func _unexcept(b) -> void:
	if is_instance_valid(b):
		(b as PhysicsBody3D).remove_collision_exception_with(self)
		remove_collision_exception_with(b)
