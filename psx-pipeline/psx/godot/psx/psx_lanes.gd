class_name PsxLanes
extends Node3D
## Lane stock of a fixture (psx-pipeline batch 7e: the drinks fridge; the vending lane idea for a fixture).
## PsxFixture adds it (internal child "Lanes") when its GLB has SOCKET_lane_<shelf>_<i> empties with the glTF extras
## psx_lane_family (+ psx_lane_form, psx_lane_shelf / _row / _col). Each socket gets ONE real PsxProp of its family at
## the socket (the item's base): soda_can_330 cans, the bottle family by form (Bottle_Small, Bottle_Beer, Bottle_Large:
## the manifest asset whose variants name that mesh). Variants are mixed per item (each its own roll from `seed`).
## The items are FROZEN (like the vending lane cans: no physics, never woken by hits) and children of this node, so
## they cost nothing at rest. Behind the closed door they are not interactive (the player cannot aim at them; the door
## glass box blocks the ray anyway); set_open(true) (the door opens, or its glass breaks) makes them interactive:
## E takes one (the player unfreezes it, PsxPlayer._pickup_or_drop) and it is an ordinary prop from then on.
## set_open(false) (the door is shut again) makes the ones still in their lanes look-only again.
## A family missing from the manifest leaves its sockets empty with a warning.

## Every socket: {"name", "shelf", "row", "col", "family", "form", "xf" (fixture space)}.
var sockets: Array = []
## The stocked items, in socket order (null where a family is missing).
var items: Array = []
## The items can be taken (the door is open or its glass broken).
var open := false
## 0 = random.
var seed := 0
## Look-only lanes (PsxLookStock, physics QA run B): also on when the level's PsxSceneState has look_only_stock.
## The items are MultiMesh instances; the player can aim at them only while open (takeable); a hit on the fridge
## goes to the stock's impact rule.
var look_only := false
var look: PsxLookStock
var _fixture: PsxFixture


## The lane sockets of a fixture's GLB (empties with psx_lane_family), in fixture space.
static func sockets_of(f: PsxFixture) -> Array:
	var out: Array = []
	for n in f.visual.find_children("*", "Node3D", true, false):
		var e = n.get_meta("extras", {})
		if not e is Dictionary or not (e as Dictionary).has("psx_lane_family"):
			continue
		out.append({"name": String(n.name), "shelf": int(e.get("psx_lane_shelf", 0)), "row": int(e.get("psx_lane_row", 0)),
			"col": int(e.get("psx_lane_col", 0)), "family": String(e["psx_lane_family"]), "form": String(e.get("psx_lane_form", "")),
			"xf": f.space_of(n as Node3D)})
	return out


## The manifest asset and form of a lane family: an asset of that name (soda_can_330: one mesh, form ""), else the
## family asset whose variants name that mesh (bottle: "Bottle_Beer"). [{}, ""] if none.
static func family_asset(family: String) -> Array:
	var a := PsxKit.asset(family)
	if not a.is_empty():
		return [a, ""]
	for b in PsxKit.assets():
		var raw = b.get("variants")
		if raw is Array:
			for v in raw:
				if v is Dictionary and String(v.get("mesh", "")) == family:
					return [b, family]
	return [{}, ""]


## The variant names of an asset for a form ("" = all).
static func variants_for(a: Dictionary, form: String) -> Array:
	var out: Array = []
	var raw = a.get("variants")
	if raw is Array:
		for v in raw:
			if v is Dictionary:
				if form == "" or String(v.get("mesh", "")) == form:
					out.append(String(v.get("name", "")))
			else:
				out.append(String(v))
	return out


func setup(f: PsxFixture) -> void:
	_fixture = f
	sockets = PsxLanes.sockets_of(f)


## Fill every socket with a frozen prop of its family (once; call after the fixture has its place: deferred).
func stock() -> void:
	if not items.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	if seed == 0:
		rng.randomize()
	else:
		rng.seed = seed
	var cache := {}
	var missing := {}
	if PsxLookStock.wanted(look_only):
		look = PsxLookStock.new()
		look.name = "LookLanes"
		look.takeable = open
		add_child(look)
		look.promote_parent = _fixture.get_parent() if _fixture != null and _fixture.get_parent() != null else get_parent()
		look.set_holder(_fixture if _fixture != null else self)
		look.slide_out_local = Vector3(0, 0.01, 0.18)          # forward out of the lane first (playtest 1)
	for s in sockets:
		var fam := String(s["family"])
		if not cache.has(fam):
			cache[fam] = PsxLanes.family_asset(fam)
		var a: Dictionary = cache[fam][0]
		var form: String = cache[fam][1]
		if a.is_empty():
			missing[fam] = true
			items.append(null)
			continue
		var vs := PsxLanes.variants_for(a, form)
		var vname := String(vs[rng.randi() % vs.size()]) if not vs.is_empty() else ""
		if look != null:
			look.add_item(a, vname, form, Transform3D(Basis(), (s["xf"] as Transform3D).origin + Vector3(0, 0.001, 0)))
			items.append(null)
			continue
		var p := PsxKit.prop(a, true, vname, form)
		p.interactive = open
		p.name = "Lane_%s_%d_%d_%d" % [vname if vname != "" else fam, int(s["shelf"]), int(s["row"]), int(s["col"])]
		p.transform = Transform3D(Basis(), (s["xf"] as Transform3D).origin + Vector3(0, 0.001, 0))
		add_child(p)
		items.append(p)
	if look != null:
		look.build()
	for fam in missing:
		push_warning("PsxLanes %s: the lane family '%s' is not in the manifest (its sockets stay empty)" % [_fixture.name if _fixture != null else name, fam])


## The items still in their lanes (frozen, not taken).
func in_lanes() -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	for p in items:
		if is_instance_valid(p) and (p as PsxProp).freeze and (p as PsxProp).get_parent() == self:
			out.append(p)
	return out


## The items of one shelf still in their lanes.
func shelf_items(shelf: int) -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	for i in items.size():
		var p = items[i]
		if is_instance_valid(p) and int(sockets[i]["shelf"]) == shelf and (p as PsxProp).freeze:
			out.append(p)
	return out


## The door opened (or its glass broke): the stock can be taken. Closed again: the items still in their lanes are
## look-only again.
func set_open(on: bool) -> void:
	if on != open:
		PsxEventBus.send(&"lanes_opened" if on else &"lanes_closed", self, {"items": stock_count()})
	open = on
	for p in in_lanes():
		p.interactive = on
	if look != null:
		look.takeable = on


## Items still in their lanes: real frozen ones + live look-only ones.
func stock_count() -> int:
	return in_lanes().size() + (look.alive_count() if look != null else 0)
