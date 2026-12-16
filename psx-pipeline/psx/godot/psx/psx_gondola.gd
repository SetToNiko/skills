class_name PsxGondola
extends Node3D
## Gondola shelving assembled from a modular kit (psx-pipeline 1.15). The kit GLB has one node for each part
## (Gondola_Upright, Gondola_BackPanel, Gondola_Base, Gondola_Shelf, Gondola_PegBar, Gondola_EndCap) and the
## extras psx_gondola: the assembly numbers (Blender coordinates: x, y, z with Z up and the front at -Y) and
## the stock settings. This node builds one run: `bays` bays in a row, single- or double-sided, with end caps
## and peg bays, a static body with one box for each part, and the shelves stocked with can props.
## Stock (psx-pipeline 1.18): every stocked item is tagged (PsxStock.tag: PsxProp.stock, its price from
## _price_of(brand) and its brand title) and stays frozen at no cost until a hit wakes it (PsxStockPreset,
## PsxStoreArea). There are no price labels on the strips: the player sees "<brand>  <price>" when aiming at an
## item (PsxProp.price_text).
## Sizes come from the kit (psx-pipeline 1.19): bay_width (psx_gondola.assembly; the kit of 1.19 has 0.60 m bays)
## sets the run, the usable shelf width (bay - 2 * upright_half - 1 cm) and the end cap places; the peg hooks
## stand at psx_pegbar_hooks_x (Gondola_PegBar extras, metres from the bay centre; old kits without it: 4 hooks).
## Layout and fill (psx-pipeline 1.19): a PsxStoreLayout says how many facings stand side by side and how full
## each is: the `layout` of the PsxStoreArea that contains the run centre (run_centre) when the gondola stocks,
## else res://psx/presets/store_layout.tres (live: saving it restocks the gondolas that use it). Facings: at
## most layout.facings_of(item) (default 5; chip_bag_family 1), fewer if the item is too wide, each in the
## middle of an equal share of the usable width (5 cans: 11 cm apart; 1 item: centred); each facing picks its
## own brand (stock_seed). Rows: ceil(fit * layout.fill_fraction), at least 1 (default 0.5: a 5-row can shelf
## holds 3 rows). Upright rows are spread evenly over the full depth (the front row at the front gap, the last
## row where a full fill ends at the back panel), so a grabbed item does not set the whole shelf colliding.
## Leaning family bags stay packed in rows like books (the back row against the back panel, each row in front
## leaning on the one behind). Peg hooks: ceil(fit * fill_fraction) bags spread along the hook (the first near
## the bar, the last near the tip). stock_depth / hook_depth n > 0 force n (at most fit).
## Later (agreed, not built yet): the layout is the hook for a store's per-item inventory quantities; kits will
## get an asset editor / per-asset dimension parameters (width, height, hook count, shelf count, spacing) in
## place of the fixed numbers of the export.
##   var island := PsxKit.gondola(PsxKit.asset("gondola_kit"), {"bays": 2, "double_sided": true, "end_caps": 2})

@export var kit_scene: PackedScene
@export_range(1, 12) var bays: int = 2
## true: an island with shelves on both sides. false: a wall unit (shelves on the front, -Y in Blender).
@export var double_sided: bool = true
## 0, 1 (at the start of the run) or 2 (both ends).
@export_range(0, 2) var end_caps: int = 0
## Shelf tops in metres; empty = the kit default.
@export var shelf_heights: PackedFloat32Array = PackedFloat32Array()
## Bays (0 = first) with peg bars in place of the shelves above peg_above metres.
@export var peg_bays: PackedInt32Array = PackedInt32Array()
@export var peg_above: float = 1.0
@export_group("Stock")
@export var stock: bool = true
## Rows deep behind each front facing: 0 = the layout's fill_fraction of the rows that fit (default), n = exactly n rows (at
## most the rows that fit), spread front to back. Leaning bags: rows of leaning bags (packed).
@export_range(0, 12) var stock_depth: int = 0
@export var stock_seed: int = 1
## What the shelves and decks hold: manifest asset names; each shelf level picks one of them (empty: the kit's
## stock family, plus chip_bag_family when the pack has it).
@export var shelf_stock: PackedStringArray = PackedStringArray()
## Per level (step 10b, liquor shop): what each shelf level holds, from the bottom (0 = the base deck, 1 = the lowest
## shelf, ...; the end caps by the same heights); an empty or missing entry uses shelf_stock. Entries like shelf_stock
## items: a manifest asset name, or "asset/Form" for one form of a multi-form family (the bottle sizes: "bottle/Bottle_Large"
## takes only the variants on that mesh), e.g. [["bottle/Bottle_Large"], ["bottle/Bottle_Beer"], ["bottle/Bottle_Small", "kubleys"]].
@export var level_stock: Array[PackedStringArray] = []
## What hangs on the peg hooks (a soft bag with a hang hole); empty = none.
@export var hook_stock: String = "chip_bag_small"
## Bags on each peg hook, one behind the other: 0 = the layout's fill_fraction of the bags that fit (default), n = exactly n
## (at most the bags that fit), spread along the hook.
@export_range(0, 12) var hook_depth: int = 0
## The player can take the cans (E). False for zoo exhibits.
@export var interactive: bool = true
## Look-only shelf stock (PsxLookStock: MultiMesh, no bodies; physics QA run B): also on when the level's
## PsxSceneState has look_only_stock. Hook bags stay real frozen props.
@export var look_only: bool = false
@export_group("Prices")
@export var prices: Dictionary = {}
@export var price_default: int = -1
@export_group("")
@export_enum("hybrid", "painted", "engine") var lighting: String = "hybrid"

var kit: Dictionary = {}          # psx_gondola extras
var parts: Dictionary = {}        # part name -> MeshInstance3D (the template from the GLB)
var body: StaticBody3D
var cans: Array[PsxProp] = []
## The look-only shelf stock (null with real frozen stock).
var look: PsxLookStock
var can_asset: Dictionary = {}
var _src: Node3D
## The PsxStoreLayout this gondola stocked with (layout_at(run_centre()) at stock time).
var layout: PsxStoreLayout
## True once the shelves are stocked (restock() rebuilds the stock).
var stocked := false

const GROUP := "psx_gondolas"
const DEFAULT_LAYOUT := "res://psx/presets/store_layout.tres"
static var _fallback_layout: PsxStoreLayout


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if kit_scene != null and body == null:
		build()


## Blender (x, y, z) -> Godot (x, z, -y).
static func b2g(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y)


func build() -> void:
	_src = kit_scene.instantiate() as Node3D
	PsxProp.fix_materials(_src, lighting)
	for mi in _src.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		for key in ["Gondola_Upright", "Gondola_BackPanel", "Gondola_Base", "Gondola_Shelf", "Gondola_PegBar", "Gondola_EndCap"]:
			if n.begins_with(key):
				parts[key] = mi
	var k = PsxVending.extras_key(_src, "psx_gondola")
	kit = k if k is Dictionary else {}
	if kit.is_empty():
		push_warning("PsxGondola: no psx_gondola extras in the kit GLB")
	body = StaticBody3D.new()
	body.name = "Body"
	add_child(body)
	_assemble()
	if stock:
		_stock()
		stocked = true


## The layout at a world position: the first PsxStoreArea with a layout that contains it, else the default
## store_layout.tres (shared, live).
static func layout_at(world_pos: Vector3) -> PsxStoreLayout:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for n in tree.get_nodes_in_group(PsxStoreArea.GROUP):
			var a := n as PsxStoreArea
			if a != null and a.layout != null and a.is_inside_tree() and a.contains(world_pos):
				return a.layout
	var p := PsxTuning.live(DEFAULT_LAYOUT) as PsxStoreLayout
	if p != null:
		return p
	if _fallback_layout == null:
		_fallback_layout = PsxStoreLayout.new()
	return _fallback_layout


## The point that decides the store area of this run: the middle of the bays, 0.8 m up (world).
func run_centre() -> Vector3:
	var local := PsxGondola.b2g(bays * float(_a("bay_width", 1.0)) / 2.0, 0, 0.8)
	return global_transform * local if is_inside_tree() else transform * local


## Take the stock still on the shelves away (woken items stay where they are) and stock again with the layout
## at the run centre now. Called when a store area arrives later or the layout file is saved.
func restock() -> void:
	if not stocked:
		return
	for c in cans:
		if is_instance_valid(c) and PsxStock.is_frozen_stock(c):
			remove_child(c)
			c.queue_free()
	cans.clear()
	if look != null and is_instance_valid(look):
		remove_child(look)
		look.queue_free()
		look = null
	_stock()


func _on_layout_changed() -> void:
	if is_inside_tree():
		restock()


## The assembly numbers (psx_gondola.assembly) of a kit asset, read without building: layouts use them to place
## a run before add_child (the frozen stock is kinematic).
static func assembly_of(a: Dictionary) -> Dictionary:
	var ps := load(String(a.get("glb", ""))) as PackedScene
	if ps == null:
		return {}
	var src := ps.instantiate()
	var k = PsxVending.extras_key(src, "psx_gondola")
	src.free()
	if not k is Dictionary:
		return {}
	var asm = (k as Dictionary).get("assembly", k)
	return asm if asm is Dictionary else {}


## The x range (Godot, the run's local frame) of a run of bays: the outer uprights, and the end caps' bases.
static func run_span(asm: Dictionary, n_bays: int, n_end_caps: int) -> Vector2:
	var half := float(asm.get("upright_half", 0.02))
	var ec = asm.get("endcap", {})
	var ec_depth := float(ec.get("base_depth", 0.34)) if ec is Dictionary else 0.34
	var lo := -half - (ec_depth if n_end_caps >= 1 else 0.0)
	var hi := n_bays * float(asm.get("bay_width", 1.0)) + half + (ec_depth if n_end_caps >= 2 else 0.0)
	return Vector2(lo, hi)


func _a(key: String, default):
	var asm = kit.get("assembly", kit)
	return asm.get(key, default) if asm is Dictionary else default


func heights() -> PackedFloat32Array:
	if not shelf_heights.is_empty():
		return shelf_heights
	return PackedFloat32Array(_a("shelf_heights", [0.5, 0.82, 1.14, 1.46]))


## Place a copy of a kit part. pos and the turn angle (degrees about the vertical) are in Blender terms.
func _place(part: String, x: float, y: float, z: float, turn_deg: float = 0.0) -> Node3D:
	var src: MeshInstance3D = parts.get(part)
	if src == null:
		return null
	var mi := src.duplicate() as MeshInstance3D
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(turn_deg)), PsxGondola.b2g(x, y, z))
	mi.transform = xf * src.transform
	add_child(mi)
	_collision_for(src, xf * src.transform)
	return mi


## Boxes from the part's extras (psx_collision, or psx_collision_parts for the end cap), in the placed transform.
func _collision_for(src: Node, xf: Transform3D) -> void:
	var boxes: Array = []
	var parts_list = PsxVending.extras_key(src, "psx_collision_parts")
	if parts_list is Array and not parts_list.is_empty():
		boxes = parts_list
	else:
		var info := PsxProp.collision_meta(src)
		if not info.is_empty():
			boxes = [info]
	for b in boxes:
		var size = b["size"]; var off = b.get("offset", [0, 0, 0])
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(size[0]), float(size[2]), float(size[1]))
		cs.shape = bs
		cs.transform = xf * Transform3D(PsxFixture.part_basis(b), Vector3(float(off[0]), float(off[2]), -float(off[1])))
		body.add_child(cs)


func _assemble() -> void:
	var bay := float(_a("bay_width", 1.0))
	var back_y := float(_a("shelf_back_y", -0.04))
	var sides: Array = [0.0, 180.0] if double_sided else [0.0]
	for i in bays + 1:
		for t in sides:
			_place("Gondola_Upright", i * bay, 0, 0, t)
	for b in bays:
		var x := (b + 0.5) * bay
		_place("Gondola_BackPanel", x, 0, 0)
		for t in sides:
			_place("Gondola_Base", x, 0, 0, t)
			var flip := 1.0 if t == 0.0 else -1.0
			var pegged := false
			for h in heights():
				if b in peg_bays and h > peg_above:
					if not pegged:
						_place("Gondola_PegBar", x, -0.01 * flip, h, t)
						pegged = true
					continue
				_place("Gondola_Shelf", x, back_y * flip, h, t)
	var half := float(_a("upright_half", 0.02))
	if end_caps >= 1:
		_place("Gondola_EndCap", -half, 0, 0, -90.0)
	if end_caps >= 2:
		_place("Gondola_EndCap", bays * bay + half, 0, 0, 90.0)


## The shelf width that stock may use in one bay: between the uprights, 5 mm clear of each.
func usable_width() -> float:
	return float(_a("bay_width", 1.0)) - 2.0 * float(_a("upright_half", 0.02)) - 0.01


## The places where cans stand: [Transform3D of the row origin (Blender terms turned into Godot), width, depth, front gap].
func _surfaces() -> Array:
	var out: Array = []
	var bay := float(_a("bay_width", 1.0))
	var back_y := float(_a("shelf_back_y", -0.04)); var depth := float(_a("shelf_depth", 0.40))
	var base_top := float(_a("base_top", 0.15)); var base_depth := float(_a("base_depth", 0.48))
	var usable := usable_width()
	var sides: Array = [0.0, 180.0] if double_sided else [0.0]
	for b in bays:
		var x := (b + 0.5) * bay
		for t in sides:
			var rot := Basis(Vector3.UP, deg_to_rad(t))
			# front edge (Blender y), surface height, usable width, end cap, clearance under the level above,
			# back panel (Blender y)
			var levels: Array = [base_top]
			levels.append_array(Array(heights()))
			if b in peg_bays:
				# the level under the peg bar ends where the hanging bags end (the lowest bag of a hook)
				levels = levels.filter(func(h): return float(h) <= peg_above)
				for h in heights():
					if h > peg_above:
						levels.append(h - _hook_drop() + float(_a("shelf_thickness", 0.03)))
						break
			out.append([x, t, base_top, -base_depth, usable, false, _clear(base_top, levels), back_y])
			for h in heights():
				if b in peg_bays and h > peg_above:
					continue
				out.append([x, t, h, back_y - depth, usable, false, _clear(h, levels), back_y])
	var ec = _a("endcap", {})
	if ec is Dictionary and not ec.is_empty():
		var half := float(_a("upright_half", 0.02))
		var ends: Array = []
		if end_caps >= 1:
			ends.append([-half, -90.0])
		if end_caps >= 2:
			ends.append([bays * bay + half, 90.0])
		var eb := float(ec.get("base_top", 0.15)); var eback := float(ec.get("shelf_back_y", -0.01))
		var elevels: Array = [eb]
		elevels.append_array(Array(ec.get("shelf_heights", [])))
		for e in ends:
			out.append([e[0], e[1], eb, -float(ec.get("base_depth", 0.34)), float(ec.get("shelf_width", 0.9)), true, _clear(eb, elevels), eback])
			for h in ec.get("shelf_heights", []):
				out.append([e[0], e[1], float(h), eback - float(ec.get("shelf_depth", 0.3)), float(ec.get("shelf_width", 0.9)), true, _clear(float(h), elevels), eback])
	return out


## Free height above a level, up to the underside of the next level (the top level: TOP_CLEAR).
const TOP_CLEAR := 0.6
func _clear(top: float, levels: Array) -> float:
	var above := INF
	for h in levels:
		if float(h) > top + 0.01:
			above = minf(above, float(h))
	return TOP_CLEAR if above == INF else above - top - float(_a("shelf_thickness", 0.03))


func _price_of(brand: String) -> int:
	if prices.has(brand):
		return int(prices[brand])
	if price_default >= 0:
		return price_default
	return int(kit.get("stock", {}).get("price_default", 120)) if kit.get("stock") is Dictionary else 120


func _stock() -> void:
	var st = kit.get("stock", {})
	st = st if st is Dictionary else {}
	var pool := _pool(shelf_stock if not shelf_stock.is_empty() else PackedStringArray([String(st.get("family", "soda_can_330")), "chip_bag_family"]))
	var level_pools: Array = []
	for names in level_stock:
		level_pools.append(_pool(names) if not names.is_empty() else [])
	if pool.is_empty() and level_pools.all(func(lp): return lp.is_empty()):
		push_warning("PsxGondola: no stock asset in the manifest")
		return
	can_asset = pool[0] if not pool.is_empty() else level_pools.filter(func(lp): return not lp.is_empty())[0][0]
	if layout != null and layout.changed.is_connected(_on_layout_changed):
		layout.changed.disconnect(_on_layout_changed)
	layout = PsxGondola.layout_at(run_centre())
	layout.changed.connect(_on_layout_changed, CONNECT_DEFERRED)
	var gap := float(st.get("can_front_gap", 0.03))
	var rng := RandomNumberGenerator.new(); rng.seed = stock_seed
	if PsxLookStock.wanted(look_only):
		look = PsxLookStock.new()
		look.name = "LookStock"
		look.takeable = interactive
		add_child(look)
		look.set_holder(self)
	for s in _surfaces():
		var x0 := float(s[0]); var turn := float(s[1]); var top := float(s[2]); var front := float(s[3]); var width := float(s[4])
		var clear := float(s[6]) - CLEARANCE; var back := float(s[7])
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), PsxGondola.b2g(x0, 0, 0))
		var lvl := level_of(top)
		var here: Array = level_pools[lvl] if lvl < level_pools.size() and not (level_pools[lvl] as Array).is_empty() else pool
		if here.is_empty():
			continue
		# each level: "fit" (only items that stand upright) or "lean" (a tall soft bag tilted back, at most
		# LEAN_MAX, against the back panel); a lean that does not fit falls back to fit
		var lean := rng.randf() < 0.5
		var a: Dictionary = {}
		var sz := Vector3.ZERO
		var tilt := 0.0
		if lean:
			var tall: Array = []
			for c in here:
				var csz := _size_of(c)
				if bool(c.get("soft", false)) and csz.z > clear and _lean_angle(_verts[PsxGondola.key_of(c)], clear) >= 0.0:
					tall.append(c)
			if not tall.is_empty():
				a = tall[rng.randi() % tall.size()]
				sz = _size_of(a)
				tilt = _lean_angle(_verts[PsxGondola.key_of(a)], clear)
		if a.is_empty():
			var fit: Array = []
			for c in here:
				if _size_of(c).z <= clear:
					fit.append(c)
			if fit.is_empty():
				continue
			a = fit[rng.randi() % fit.size()]
			sz = _size_of(a)
		var names: Array = a.get("_variants", PsxKit.variant_names(a))
		# the facings: at most the layout's facings of this item, at most as many as fit side by side (a can's
		# size.x already holds its 9 mm gap, other items keep 12 mm), each in the middle of an equal share of
		# the width (5 cans in 0.55 m: 11 cm apart; one item: centred)
		var pitch := sz.x + (0.0 if sz.x < 0.1 else 0.012)
		var count := mini(layout.facings_of(String(a.get("name", ""))), int(floor((width + 0.009) / pitch)))
		if count <= 0:
			continue
		var cell := width / float(count)
		var start := -width / 2.0 + cell / 2.0
		for f in count:
			# each facing its own brand (seeded)
			var brand := String(names[rng.randi() % names.size()]) if not names.is_empty() else ""
			if tilt > 0.0:
				# leaning back: the back row's top rests against the back panel; lifted so the lowest point
				# sits on the shelf. The rows in front lean on the row behind (like books): same tilt, moved
				# forward by the bag's thickness across its face, until the front row reaches the front gap.
				var vs: PackedVector3Array = _verts[PsxGondola.key_of(a)]
				var span := _tilted_span(vs, tilt)
				var reach := _tilted_front(vs, tilt)
				var step := (maxf(_thickness(vs), sz.y) + LEAN_GAP) / cos(tilt)
				# the end cap's back panel collision sits ~1.5 cm in front of its nominal back line
				var oy := back - (0.02 if bool(s[5]) else 0.005) - span.z
				var fit := 0
				while fit < MAX_ROWS and oy - fit * step - reach >= front + gap:
					fit += 1
				for r in rows_of(fit, stock_depth):
					_put(a, brand, xf * Transform3D(Basis(Vector3.RIGHT, -tilt), PsxGondola.b2g(start + f * cell, oy - r * step, top + 0.002 - span.y)))
				continue
			# upright rows from the front gap to the back panel (stock_depth 0) or at most stock_depth rows; the
			# end cap's back panel collision sits ~1.5 cm in front of its nominal back line
			var back_in := back - (0.015 if bool(s[5]) else 0.0)
			# the rows that fit packed at ROW_GAP; the stocked rows are spread from the first to the last of them
			var y0 := front + gap + sz.y / 2.0
			var fit := 0
			while fit < MAX_ROWS and y0 + fit * (sz.y + ROW_GAP) + sz.y / 2.0 <= back_in:
				fit += 1
			var n := rows_of(fit, stock_depth)
			for d in n:
				var y := y0 + spread(d, n, fit) * (sz.y + ROW_GAP)
				_put(a, brand, xf * Transform3D(Basis(), PsxGondola.b2g(start + f * cell, y, top + 0.001)))
	if look != null:
		look.build()
	_stock_hooks()


## One shelf item at `xf` (gondola space): a look-only item (look) or a frozen, tagged real prop (cans).
func _put(a: Dictionary, brand: String, xf: Transform3D) -> void:
	if look != null:
		look.add_item(a, brand, String(a.get("_form", "")), xf, {"price": _price_of(brand), "title": PsxKit.variant_title(a, brand)})
		return
	var it := _item(a, brand)
	it.transform = xf
	cans.append(it)


## Stocked items on the shelves: real frozen props still in place + live look-only items.
func stock_count() -> int:
	var n := 0
	for c in cans:
		if PsxStock.is_frozen_stock(c):
			n += 1
	return n + (look.alive_count() if look != null else 0)


## The stock pool of a list of entries ("asset" or "asset/Form"): manifest asset dictionaries, a form entry a copy
## with "_form" (the mesh), "_key" (asset/Form: sizes and meshes are kept per form) and "_variants" (only the variants on
## that mesh).
static func _pool(names: PackedStringArray) -> Array:
	var out: Array = []
	for nm in names:
		var parts := String(nm).split("/")
		var a := PsxKit.asset(parts[0])
		if a.is_empty():
			continue
		if parts.size() > 1:
			var form := parts[1]
			var e := a.duplicate()
			e["_form"] = form
			e["_key"] = "%s/%s" % [parts[0], form]
			e["_variants"] = PsxKit.variant_names(a).filter(func(v): return PsxKit.variant_form(a, String(v)) == form)
			out.append(e)
		else:
			out.append(a)
	return out


## The size / mesh key of a pool entry: "asset" or "asset/Form".
static func key_of(a: Dictionary) -> String:
	return String(a.get("_key", a.get("name", "")))


## The level index of a stock surface at height `top` (0 = the base deck, 1.. = the shelves from the bottom; the end
## caps by the same heights, their base deck 0).
func level_of(top: float) -> int:
	if top <= float(_a("base_top", 0.15)) + 0.001:
		return 0
	var hs := heights()
	var ec = _a("endcap", {})
	var ech: Array = ec.get("shelf_heights", []) if ec is Dictionary else []
	for i in hs.size():
		if absf(hs[i] - top) < 0.002:
			return i + 1
	for i in ech.size():
		if absf(float(ech[i]) - top) < 0.002:
			return i + 1
	var n := 1
	for h in hs:
		if h < top - 0.002:
			n += 1
	return n


## How many of `fit` rows (or hook places) are stocked: override n > 0 = n, else ceil(fit * layout.fill_fraction);
## at least 1 and at most fit (0 when nothing fits).
func rows_of(fit: int, override: int) -> int:
	if fit <= 0:
		return 0
	var ff := (layout if layout != null else PsxGondola.layout_at(run_centre())).f("fill_fraction")
	var n := override if override > 0 else int(ceil(fit * ff - 0.0001))
	return clampi(n, 1, fit)


## Place (in packed-row units, 0 = front) of stocked row i of n spread evenly over fit packed places: the first
## at 0, the last at fit - 1.
static func spread(i: int, n: int, fit: int) -> float:
	return 0.0 if n <= 1 else float(i) * float(fit - 1) / float(n - 1)


## Gap kept between a stocked item and the level above.
const CLEARANCE := 0.02
## Gap between upright rows, between leaning rows (across the bag's face) and between bags on a hook.
const ROW_GAP := 0.01
const LEAN_GAP := 0.004
const HOOK_GAP := 0.006
## Safety limit for the fill loops.
const MAX_ROWS := 32
## The most a tall bag leans back to fit under the level above (user choice: 45 deg, so family bags fit the
## 27 cm gaps of the gondola kit at about 41 deg).
const LEAN_MAX := deg_to_rad(45.0)


## The smallest tilt (radians, top toward the back) at which the item's mesh fits under clear; -1 if none up
## to LEAN_MAX. verts: the mesh in body space (Godot, front +z). A pillow-shaped bag gets lower as it tilts.
static func _lean_angle(verts: PackedVector3Array, clear: float) -> float:
	for deg in range(1, int(rad_to_deg(LEAN_MAX)) + 1):
		var t := deg_to_rad(float(deg))
		if _tilted_span(verts, t).x <= clear:
			return t
	return -1.0


## Tilted by t (top toward -z, the back): x = height, y = lowest y, z = furthest back (-z) extent.
static func _tilted_span(verts: PackedVector3Array, t: float) -> Vector3:
	var b := Basis(Vector3.RIGHT, -t)
	var lo := INF; var hi := -INF; var back := -INF
	for v in verts:
		var r := b * v
		lo = minf(lo, r.y); hi = maxf(hi, r.y); back = maxf(back, -r.z)
	return Vector3(hi - lo, lo, back)


## Tilted by t (top toward -z): the furthest forward (+z) extent of the mesh.
static func _tilted_front(verts: PackedVector3Array, t: float) -> float:
	var b := Basis(Vector3.RIGHT, -t)
	var fwd := -INF
	for v in verts:
		fwd = maxf(fwd, (b * v).z)
	return fwd


## The mesh thickness front to back (z extent, untilted).
static func _thickness(verts: PackedVector3Array) -> float:
	var lo := INF; var hi := -INF
	for v in verts:
		lo = minf(lo, v.z); hi = maxf(hi, v.z)
	return hi - lo if hi >= lo else 0.0


var _sizes: Dictionary = {}
var _verts: Dictionary = {}
var _hang: Dictionary = {}
func _size_of(a: Dictionary) -> Vector3:
	var key := PsxGondola.key_of(a)
	if not _sizes.has(key):
		var probe := PsxKit.prop(a, true, "", String(a.get("_form", "")))
		add_child(probe)                 # build() runs in _ready
		_sizes[key] = _item_size(probe)
		var vs := PackedVector3Array()
		for m in probe.visual.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var xf := probe.global_transform.affine_inverse() * mi.global_transform
			for v in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				vs.append(xf * v)
		_verts[key] = vs
		var sp = PsxVending.extras_key(probe.visual, "psx_soft")
		_hang[key] = sp.get("hang_point", [0, 0, 0.18]) if sp is Dictionary else [0, 0, 0.18]
		remove_child(probe)
		probe.free()
	return _sizes[key]


## One stocked item: frozen, tagged as stock with its price and brand title (PsxStock.tag).
func _item(a: Dictionary, brand: String) -> PsxProp:
	var it := PsxKit.prop(a, true, brand, String(a.get("_form", "")))
	it.interactive = interactive
	add_child(it)
	PsxStock.tag(it, _price_of(brand), PsxKit.variant_title(a, brand))
	return it


## Width (x), depth (y) and height (z) of an item, Blender terms, from its collision box (a can: 0.066 round).
static func _item_size(p: PsxProp) -> Vector3:
	var ci := p.collision_info
	var size = ci.get("size", [0.033, 0.114])
	if String(ci.get("shape", "")) == "cylinder":
		return Vector3(float(size[0]) * 2.0 + 0.009, float(size[0]) * 2.0, float(size[1]))
	return Vector3(float(size[0]), float(size[1]), float(size[2])) if (size as Array).size() > 2 else Vector3(0.075, 0.066, 0.114)


## The peg hook places (Blender x, metres from the bay centre): psx_pegbar_hooks_x of the Gondola_PegBar
## extras; a kit without it: the 4 hooks of the 1.0 m kit.
func hooks_x() -> Array:
	var hx = PsxVending.extras_key(parts.get("Gondola_PegBar"), "psx_pegbar_hooks_x")
	if hx is Array and not (hx as Array).is_empty():
		return (hx as Array).map(func(v): return float(v))
	return [-0.36, -0.12, 0.12, 0.36]


## The usable hook length (metres out along the hook from the first bag place): the peg bar's collision depth
## (the hooks' tips) less the bar offset.
func hook_length() -> float:
	var info := PsxProp.collision_meta(parts.get("Gondola_PegBar")) if parts.get("Gondola_PegBar") != null else {}
	return (float(info["size"][1]) if not info.is_empty() else 0.26) - 0.02


## How far the hook bags hang below the peg bar's height (metres; 0 without hook stock): the lowest point of
## the first bag on a hook (closest to the bar, so lowest on the rising hook). Shelf stock under the bar stays
## below it.
func _hook_drop() -> float:
	var a := PsxKit.asset(hook_stock) if hook_stock != "" else {}
	if a.is_empty() or peg_bays.is_empty():
		return 0.0
	var key := String(a.get("name", ""))
	var thick := _size_of(a).y
	var lo := INF
	for v in _verts.get(key, PackedVector3Array()):
		lo = minf(lo, v.y)
	if lo == INF:
		return 0.0
	thick = maxf(thick, _thickness(_verts[key]))
	var first := thick / 2.0 + 0.005
	var hang: Array = _hang.get(key, [0, 0, 0.18])
	return float(hang[2]) - 0.03 - first * tan(deg_to_rad(15.0)) - lo


## Small bags on the peg hooks: along each rising hook, hung by their hang point; of the places at thickness +
## HOOK_GAP from the bar to 1 cm inside the tip, rows_of(places, hook_depth) bags spread from the first to the last.
func _stock_hooks() -> void:
	var a := PsxKit.asset(hook_stock) if hook_stock != "" else {}
	if a.is_empty() or peg_bays.is_empty():
		return
	var names := PsxKit.variant_names(a)
	var rng := RandomNumberGenerator.new(); rng.seed = stock_seed + 7
	var bay := float(_a("bay_width", 1.0))
	var peg_h := -1.0
	for h in heights():
		if h > peg_above:
			peg_h = h
			break
	if peg_h < 0.0:
		return
	var sides: Array = [0.0, 180.0] if double_sided else [0.0]
	var rise := tan(deg_to_rad(15.0))
	var thick := _size_of(a).y
	if _verts.has(String(a.get("name", ""))):
		thick = maxf(thick, _thickness(_verts[String(a.get("name", ""))]))
	var first := thick / 2.0 + 0.005     # the first bag's back just clear of the bar
	var step := thick + HOOK_GAP
	var tip := hook_length() - 0.01      # the last bag's hang hole stays 1 cm inside the tip
	for b in peg_bays:
		if b < 0 or b >= bays:
			continue
		for t in sides:
			var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t))), PsxGondola.b2g((b + 0.5) * bay, 0, 0))
			for hx in hooks_x():
				var brand := String(names[rng.randi() % names.size()]) if not names.is_empty() else ""
				var fit := 0
				while fit < MAX_ROWS and first + fit * step <= tip:
					fit += 1
				var n := rows_of(fit, hook_depth)
				for k in n:
					var along := first + spread(k, n, fit) * step     # metres out along the hook
					var bag := _item(a, brand)
					var hp = PsxVending.extras_key(bag.visual, "psx_soft")
					var hang = hp.get("hang_point", [0, 0, 0.18]) if hp is Dictionary else [0, 0, 0.18]
					var hook := Vector3(hx, -0.03 - along, peg_h + 0.03 + along * rise)
					bag.transform = xf * Transform3D(Basis(), PsxGondola.b2g(hook.x - float(hang[0]), hook.y - float(hang[1]), hook.z - float(hang[2])))
					bag.set_meta("psx_on_hook", true)     # hangs through the hook (inside the hooks' collision box)
					cans.append(bag)
