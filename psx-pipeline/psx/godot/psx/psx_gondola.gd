class_name PsxGondola
extends Node3D
## Gondola shelving assembled from a modular kit (psx-pipeline 1.15). The kit GLB has one node for each part
## (Gondola_Upright, Gondola_BackPanel, Gondola_Base, Gondola_Shelf, Gondola_PegBar, Gondola_EndCap) and the
## extras psx_gondola: the assembly numbers (Blender coordinates: x, y, z with Z up and the front at -Y) and
## the stock settings. This node builds one run: `bays` bays in a row, single- or double-sided, with end caps
## and peg bays, a static body with one box for each part, and the shelves stocked with can props.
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
## Cans deep behind each front facing (1 = only the front row).
@export_range(1, 6) var stock_depth: int = 1
@export var stock_seed: int = 1
## What the shelves and decks hold: manifest asset names; each shelf level picks one of them (empty: the kit's
## stock family, plus chip_bag_family when the pack has it).
@export var shelf_stock: PackedStringArray = PackedStringArray()
## What hangs on the peg hooks (a soft bag with a hang hole); empty = none.
@export var hook_stock: String = "chip_bag_small"
## Bags on each peg hook, one behind the other.
@export_range(1, 6) var hook_depth: int = 3
## The player can take the cans (E). False for zoo exhibits.
@export var interactive: bool = true
@export_group("Prices")
@export var prices: Dictionary = {}
@export var price_default: int = -1
@export var price_color: Color = Color(0.12, 0.1, 0.08)
@export_group("")
@export_enum("hybrid", "painted", "engine") var lighting: String = "hybrid"

var kit: Dictionary = {}          # psx_gondola extras
var parts: Dictionary = {}        # part name -> MeshInstance3D (the template from the GLB)
var body: StaticBody3D
var cans: Array[PsxProp] = []
var can_asset: Dictionary = {}
var _src: Node3D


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
		cs.transform = xf * Transform3D(Basis(), Vector3(float(off[0]), float(off[2]), -float(off[1])))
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


## The places where cans stand: [Transform3D of the row origin (Blender terms turned into Godot), width, depth, front gap].
func _surfaces() -> Array:
	var out: Array = []
	var bay := float(_a("bay_width", 1.0))
	var back_y := float(_a("shelf_back_y", -0.04)); var depth := float(_a("shelf_depth", 0.40))
	var base_top := float(_a("base_top", 0.15)); var base_depth := float(_a("base_depth", 0.48))
	var sides: Array = [0.0, 180.0] if double_sided else [0.0]
	for b in bays:
		var x := (b + 0.5) * bay
		for t in sides:
			var rot := Basis(Vector3.UP, deg_to_rad(t))
			# front edge (Blender y), surface height, usable width, end cap, clearance under the level above,
			# back panel (Blender y)
			var levels: Array = [base_top]
			levels.append_array(Array(heights()))
			out.append([x, t, base_top, -base_depth, bay - 0.08, false, _clear(base_top, levels), back_y])
			for h in heights():
				if b in peg_bays and h > peg_above:
					continue
				out.append([x, t, h, back_y - depth, bay - 0.08, false, _clear(h, levels), back_y])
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
	var pool: Array = []
	for nm in (shelf_stock if not shelf_stock.is_empty() else PackedStringArray([String(st.get("family", "soda_can_330")), "chip_bag_family"])):
		var a := PsxKit.asset(String(nm))
		if not a.is_empty():
			pool.append(a)
	if pool.is_empty():
		push_warning("PsxGondola: no stock asset in the manifest")
		return
	can_asset = pool[0]
	var gap := float(st.get("can_front_gap", 0.03))
	var rng := RandomNumberGenerator.new(); rng.seed = stock_seed
	var px := 1.0 / 128.0
	for s in _surfaces():
		var x0 := float(s[0]); var turn := float(s[1]); var top := float(s[2]); var front := float(s[3]); var width := float(s[4])
		var clear := float(s[6]) - CLEARANCE; var back := float(s[7])
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), PsxGondola.b2g(x0, 0, 0))
		# each level: "fit" (only items that stand upright) or "lean" (a tall soft bag tilted back, at most
		# LEAN_MAX, against the back panel); a lean that does not fit falls back to fit
		var lean := rng.randf() < 0.5
		var a: Dictionary = {}
		var sz := Vector3.ZERO
		var tilt := 0.0
		if lean:
			var tall: Array = []
			for c in pool:
				var csz := _size_of(c)
				if bool(c.get("soft", false)) and csz.z > clear and _lean_angle(_verts[String(c.get("name", ""))], clear) >= 0.0:
					tall.append(c)
			if not tall.is_empty():
				a = tall[rng.randi() % tall.size()]
				sz = _size_of(a)
				tilt = _lean_angle(_verts[String(a.get("name", ""))], clear)
		if a.is_empty():
			var fit: Array = []
			for c in pool:
				if _size_of(c).z <= clear:
					fit.append(c)
			if fit.is_empty():
				continue
			a = fit[rng.randi() % fit.size()]
			sz = _size_of(a)
		var names := PsxKit.variant_names(a)
		var pitch := sz.x + (0.0 if sz.x < 0.1 else 0.012)
		var group := 3 if sz.x < 0.1 else 1
		var count := int(floor(width / pitch))
		var start := -(count - 1) * pitch / 2.0
		var brand := ""
		for f in count:
			if f % group == 0:
				brand = String(names[rng.randi() % names.size()]) if not names.is_empty() else ""
				var mid := start + (f + (mini(group, count - f) - 1) / 2.0) * pitch
				# the price on the strip: in front of the tilted orange channel face (base deck: its front edge)
				var lab := PsxPixelText.sprite(str(_price_of(brand)), px, price_color)
				var lip_y := front - float(_a("shelf_lip_front", 0.026))
				lab.transform = xf * Transform3D(Basis(), PsxGondola.b2g(mid, lip_y, top - 0.008))
				add_child(lab)
			if tilt > 0.0:
				# leaning back: the top rests against the back panel; lifted so the lowest point sits on the shelf
				var span := _tilted_span(_verts[String(a.get("name", ""))], tilt)
				var it := _item(a, brand)
				# the end cap's back panel collision sits ~1.5 cm in front of its nominal back line
				var oy := back - (0.02 if bool(s[5]) else 0.005) - span.z
				it.transform = xf * Transform3D(Basis(Vector3.RIGHT, -tilt), PsxGondola.b2g(start + f * pitch, oy, top + 0.002 - span.y))
				cans.append(it)
				continue
			for d in stock_depth:
				var it := _item(a, brand)
				var y := front + gap + sz.y / 2.0 + d * (sz.y + 0.01)
				if y + sz.y / 2.0 > back:
					it.queue_free()
					break
				it.transform = xf * Transform3D(Basis(), PsxGondola.b2g(start + f * pitch, y, top + 0.001))
				cans.append(it)
	_stock_hooks()


## Gap kept between a stocked item and the level above.
const CLEARANCE := 0.02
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


var _sizes: Dictionary = {}
var _verts: Dictionary = {}
func _size_of(a: Dictionary) -> Vector3:
	var key := String(a.get("name", ""))
	if not _sizes.has(key):
		var probe := PsxKit.prop(a, true, "")
		add_child(probe)                 # build() runs in _ready
		_sizes[key] = _item_size(probe)
		var vs := PackedVector3Array()
		for m in probe.visual.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var xf := probe.global_transform.affine_inverse() * mi.global_transform
			for v in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				vs.append(xf * v)
		_verts[key] = vs
		remove_child(probe)
		probe.free()
	return _sizes[key]


func _item(a: Dictionary, brand: String) -> PsxProp:
	var it := PsxKit.prop(a, true, brand)
	it.interactive = interactive
	add_child(it)
	return it


## Width (x), depth (y) and height (z) of an item, Blender terms, from its collision box (a can: 0.066 round).
static func _item_size(p: PsxProp) -> Vector3:
	var ci := p.collision_info
	var size = ci.get("size", [0.033, 0.114])
	if String(ci.get("shape", "")) == "cylinder":
		return Vector3(float(size[0]) * 2.0 + 0.009, float(size[0]) * 2.0, float(size[1]))
	return Vector3(float(size[0]), float(size[1]), float(size[2])) if (size as Array).size() > 2 else Vector3(0.075, 0.066, 0.114)


## Small bags on the peg hooks: hook_depth bags along each rising hook, hung by their hang point.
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
	for b in peg_bays:
		if b < 0 or b >= bays:
			continue
		for t in sides:
			var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t))), PsxGondola.b2g((b + 0.5) * bay, 0, 0))
			for hx in [-0.36, -0.12, 0.12, 0.36]:
				var brand := String(names[rng.randi() % names.size()]) if not names.is_empty() else ""
				for k in hook_depth:
					var bag := _item(a, brand)
					var hp = PsxVending.extras_key(bag.visual, "psx_soft")
					var hang = hp.get("hang_point", [0, 0, 0.18]) if hp is Dictionary else [0, 0, 0.18]
					var along := 0.06 + k * 0.055                     # metres out along the hook
					var hook := Vector3(hx, -0.03 - along, peg_h + 0.03 + along * rise)
					bag.transform = xf * Transform3D(Basis(), PsxGondola.b2g(hook.x - float(hang[0]), hook.y - float(hang[1]), hook.z - float(hang[2])))
					bag.set_meta("psx_on_hook", true)     # hangs through the hook (inside the hooks' collision box)
					cans.append(bag)
				var lab := PsxPixelText.sprite(str(_price_of(brand)), 1.0 / 128.0, price_color)
				lab.transform = xf * Transform3D(Basis(), PsxGondola.b2g(hx, -0.03 - 0.06 - hook_depth * 0.055 - 0.02, peg_h + 0.02))
				add_child(lab)
