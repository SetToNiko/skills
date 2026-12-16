class_name PsxLookStock
extends Node3D
## Look-only stock (physics QA pass B0, 2026-12-16; variant 2 of res://bench/stock_bench.tscn). The STOCK MODEL of the
## levels since physics QA run B (user decision: items stay look-only until picked up or a significant impact hits
## the shelf): PsxGondola shelves, PsxLanes (fridge) and PsxCrate bottles use it when the level's PsxSceneState has
## look_only_stock on (static `level_default`), or their own `look_only` is set.
## Many stock items (shelf stock, crate bottles, fridge lanes) drawn with MultiMesh and NO physics body or node per
## item: one MultiMeshInstance3D per (asset, variant, form) and mesh part, with the template prop's materials and
## instance uniforms (atlas cell_offset, tint_color), so the look is the real prop's. An item is PROMOTED to a real
## PsxProp at exactly its transform (its MultiMesh copy hides) when:
## - the player reaches for it: PsxPlayer finds it on the aim ray (`aim_item(from, to)`, group GROUP) and E calls
##   `promote(i)`, then picks the new prop up;
## - something hits the shelf: one Area3D (`area`, a box per grid cell that holds items) tracks the bodies inside;
##   while one moves faster than its PsxStockPreset wake speed (wake_speed_prop for a prop, wake_speed_player for the
##   player), the items whose bounds it is about to touch are promoted and get a share of its velocity (like PsxStock).
##   Promoted items moving through the area promote their neighbours in turn (a cascade).
## - a SIGNIFICANT IMPACT hits its holder (the impact rule, a first-class system a game mechanic depends on): a hit
##   routed by PsxImpact to the holder (`set_holder`: the gondola, the fridge, the crate; PsxImpact.hit offers it to
##   every look stock registered on the hit body or an ancestor) with energy along the contact normal >=
##   PsxStockPreset disturb_energy (pristine / decrepit) promotes the items within disturb_radius x
##   sqrt(E / disturb_energy) (at most disturb_radius_max) of the hit point AND the items that would fall (stacked on
##   or leaning against a promoted item, again for those), each pushed along the hitter's travel (disturb_push,
##   less with distance). Below the threshold nothing happens.
## Events: stock_disturbed(point, energy, promoted) (only at or above the threshold), promoted(item, index) for every
## promoted item (also the player's E); both on PsxEvents (source = this node).
## API: disturb(point, energy, dir) (the rule, from code: the same path as a hit), promote_area(point, radius, push),
## promote_all(velocity), promote(i), alive_count(), item_at(point), would_fall(indices), threshold(), radius_for(e).
## Use: add_item(asset, variant, form, local_xf, info) for each item (info: price, title, fill_state), then build() (in
## the tree). `promote_parent` gets the promoted props (default: this node's parent). Costs: no physics at all at rest
## (the Area3D sees no static bodies), `_physics_process` only while a body is inside the area. `wake_area` false: no
## area (a crate's bottles move with the crate; the crate spills them itself). `takeable` false: the player cannot
## aim at the items (a shut fridge door).

const GROUP := "psx_look_stock"
## Grid cell (m) of the item lookup and of the wake area boxes.
const CELL := 0.5

## Every item: {"asset", "variant", "form", "xf" (local), "aabb" (local bounds), "group", "slot", "alive"}.
var items: Array = []
## One per (asset, variant, form): {"key", "mmis": [MultiMeshInstance3D], "parts": [Transform3D], "aabb", "meshes"}.
var groups: Array = []
var area: Area3D
var promote_parent: Node
## The stock preset (wake speeds); default res://psx/presets/stock_physics.tres.
var preset: PsxStockPreset
## Microseconds of the last promote() (building the real prop and adding it).
var last_promote_us := 0
var promoted_count := 0
## Game events (physics QA run B, job 7f).
signal promoted(item: PsxProp, index: int)
signal stock_disturbed(point: Vector3, energy: float, promoted: Array)
## Build the wake area (bodies moving into the stock promote what they touch).
var wake_area := true
## The player can aim at the items (E takes one).
var takeable := true
## The body whose routed hits disturb this stock (set_holder).
var holder: Node
## Every promoted item's free way out of its spot (this node's space; PsxProp.slide_out: a crate's bottles up, the
## fridge lanes forward). ZERO = none (open shelves).
var slide_out_local := Vector3.ZERO
## The stock model of the level (PsxSceneState.look_only_stock sets it while the level is in the tree).
static var level_default := false

var _keys: Dictionary = {}          # key -> group index
var _grid: Dictionary = {}          # Vector3i -> PackedInt32Array of item indices
var _inside: Dictionary = {}        # instance id -> body
var _hl := -1
var _hl_nodes: Array[Node] = []
const OUTLINE := preload("res://psx/outline.gdshader")


func _ready() -> void:
	add_to_group(GROUP)
	PsxEventBus.forward(self)
	if preset == null:
		preset = PsxTuning.live("res://psx/presets/stock_physics.tres") as PsxStockPreset
	set_physics_process(false)


## Add one item (manifest asset, variant, form, transform in this node's space). Returns its index.
## info (optional): "price" (cents) and "title" (the promoted prop is tagged as stock: the hover price), "fill_state"
## (-1 / 0 / 1: bottles full or empty).
func add_item(a: Dictionary, variant: String, form: String, xf: Transform3D, info: Dictionary = {}) -> int:
	var fill := int(info.get("fill_state", -1))
	var key := "%s|%s|%s|%d" % [a.get("name", ""), variant, form, fill]
	if not _keys.has(key):
		_keys[key] = groups.size()
		groups.append({"key": key, "asset": a, "variant": variant, "form": form, "fill": fill, "xfs": [], "mmis": [], "parts": [], "mass": 0.0})
	var g: int = _keys[key]
	(groups[g]["xfs"] as Array).append(items.size())
	items.append({"asset": a, "variant": variant, "form": form, "xf": xf, "group": g, "info": info,
		"slot": (groups[g]["xfs"] as Array).size() - 1, "alive": true, "aabb": AABB()})
	return items.size() - 1


## Hits routed to `n` (or a child body of it) disturb this stock (PsxImpact.hit asks every look stock in the meta
## psx_look_stocks of the hit body and its ancestors).
func set_holder(n: Node) -> void:
	holder = n
	if n == null:
		return
	var arr: Array = n.get_meta("psx_look_stocks", [])
	if not arr.has(self):
		arr.append(self)
	n.set_meta("psx_look_stocks", arr)


## True when stock in this level is look-only (PsxSceneState.look_only_stock) or `own` asks for it.
static func wanted(own: bool = false) -> bool:
	return own or level_default


## Build the MultiMeshes (one template prop per group, read and freed), the lookup grid and the wake area.
func build() -> void:
	for g in groups.size():
		_build_group(g)
	for i in items.size():
		var it: Dictionary = items[i]
		it["aabb"] = (it["xf"] as Transform3D) * (groups[int(it["group"])]["aabb"] as AABB)
		_grid_add(i)
	_build_area()


func _build_group(g: int) -> void:
	var grp: Dictionary = groups[g]
	var tpl := PsxKit.prop(grp["asset"], true, String(grp["variant"]), String(grp["form"]))
	if int(grp.get("fill", -1)) >= 0:
		tpl.fill_state = int(grp["fill"])
	tpl.process_mode = Node.PROCESS_MODE_DISABLED
	tpl.collision_layer = 0
	tpl.collision_mask = 0
	add_child(tpl)
	var inv := tpl.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	var slots: Array = grp["xfs"]
	for mi in tpl.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var rel := inv * m.global_transform
		var mesh := m.mesh.duplicate() as Mesh            # the active materials go into the copy (MultiMesh draws mesh materials)
		for s in mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat != null and mesh is ArrayMesh:
				(mesh as ArrayMesh).surface_set_material(s, mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = slots.size()
		for k in slots.size():
			mm.set_instance_transform(k, (items[int(slots[k])]["xf"] as Transform3D) * rel)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MM_%d_%d" % [g, (grp["mmis"] as Array).size()]
		mmi.multimesh = mm
		mmi.cast_shadow = m.cast_shadow
		for p in m.get_property_list():
			var pn := String(p["name"])
			if pn.begins_with("instance_shader_parameters/"):
				mmi.set_instance_shader_parameter(pn.trim_prefix("instance_shader_parameters/"), m.get(pn))
		add_child(mmi)
		(grp["mmis"] as Array).append(mmi)
		(grp["parts"] as Array).append(rel)
		var b := rel * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	grp["aabb"] = box
	grp["mass"] = tpl.mass
	remove_child(tpl)
	tpl.free()


func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))


func _grid_add(i: int) -> void:
	var b: AABB = items[i]["aabb"]
	var lo := _cell(b.position)
	var hi := _cell(b.end)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var c := Vector3i(x, y, z)
				if not _grid.has(c):
					_grid[c] = PackedInt32Array()
				var arr: PackedInt32Array = _grid[c]
				arr.append(i)
				_grid[c] = arr


## One Area3D with a box per grid cell that holds items (the items' bounds in that cell + 5 cm).
func _build_area() -> void:
	if not wake_area:
		return
	area = Area3D.new()
	area.name = "WakeArea"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitorable = false
	add_child(area)
	for c in _grid:
		var box := AABB()
		var first := true
		for i in (_grid[c] as PackedInt32Array):
			var cb := AABB(Vector3(c) * CELL, Vector3.ONE * CELL).intersection(items[i]["aabb"])
			box = cb if first else box.merge(cb)
			first = false
		box = box.grow(0.05)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = box.size
		cs.shape = bs
		cs.position = box.get_center()
		area.add_child(cs)
	area.body_entered.connect(_on_enter)
	area.body_exited.connect(_on_exit)


func _on_enter(b: Node) -> void:
	if b is RigidBody3D or b is CharacterBody3D:
		_inside[b.get_instance_id()] = b
		set_physics_process(true)


func _on_exit(b: Node) -> void:
	_inside.erase(b.get_instance_id())


## Items alive.
func alive_count() -> int:
	var n := 0
	for it in items:
		if it["alive"]:
			n += 1
	return n


## The world transform of item i.
func item_xf(i: int) -> Transform3D:
	return global_transform * (items[i]["xf"] as Transform3D)


## The nearest live item whose bounds the segment from -> to (global) crosses: {"index", "distance", "point"} or {}.
func aim_item(from: Vector3, to: Vector3) -> Dictionary:
	var inv := global_transform.affine_inverse()
	var a := inv * from
	var b := inv * to
	var len := a.distance_to(b)
	if not takeable:
		return {}
	var seen: Dictionary = {}
	var best: Dictionary = {}
	var steps := maxi(1, ceili(len / (CELL * 0.5)))
	for s in steps + 1:
		var c := _cell(a.lerp(b, float(s) / steps))
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var cc: Vector3i = c + Vector3i(dx, dy, dz)
					if not _grid.has(cc):
						continue
					for i in (_grid[cc] as PackedInt32Array):
						if seen.has(i) or not items[i]["alive"]:
							continue
						seen[i] = true
						var hit = (items[i]["aabb"] as AABB).intersects_segment(a, b)
						if hit == null:
							continue
						var d := a.distance_to(hit)
						if best.is_empty() or d < float(best["distance"]):
							best = {"index": i, "distance": d, "point": global_transform * (hit as Vector3)}
	return best


## Show the yellow border on item i (-1 = none): copies of its mesh parts with the outline overlay.
func highlight(i: int) -> void:
	if i == _hl:
		return
	_hl = i
	for n in _hl_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_hl_nodes.clear()
	if i < 0 or i >= items.size() or not items[i]["alive"]:
		return
	var grp: Dictionary = groups[int(items[i]["group"])]
	for k in (grp["mmis"] as Array).size():
		var mm := ((grp["mmis"] as Array)[k] as MultiMeshInstance3D).multimesh
		var mi := MeshInstance3D.new()
		mi.mesh = mm.mesh
		mi.transform = (items[i]["xf"] as Transform3D) * ((grp["parts"] as Array)[k] as Transform3D)
		var aabb := mm.mesh.get_aabb()
		var sm := ShaderMaterial.new()
		sm.shader = OUTLINE
		sm.set_shader_parameter("center", aabb.get_center())
		var g := func(sz: float) -> float: return 1.0 + min(2.0 * 0.006 / max(sz, 0.001), 0.3)
		sm.set_shader_parameter("grow", Vector3(g.call(aabb.size.x), g.call(aabb.size.y), g.call(aabb.size.z)))
		mi.material_override = sm
		add_child(mi)
		_hl_nodes.append(mi)


## Replace item i by a real PsxProp at its transform (in promote_parent, else this node's parent); its MultiMesh
## copy hides. Returns the prop (null if it was promoted before). last_promote_us measures the cost.
func promote(i: int) -> PsxProp:
	if i < 0 or i >= items.size() or not items[i]["alive"]:
		return null
	var t0 := Time.get_ticks_usec()
	var it: Dictionary = items[i]
	it["alive"] = false
	if i == _hl:
		highlight(-1)
	var grp: Dictionary = groups[int(it["group"])]
	var hide := Transform3D(Basis().scaled(Vector3.ZERO), (it["xf"] as Transform3D).origin)
	for mmi in grp["mmis"]:
		(mmi as MultiMeshInstance3D).multimesh.set_instance_transform(int(it["slot"]), hide)
	var p := PsxKit.prop(it["asset"], false, String(it["variant"]), String(it["form"]))
	var info: Dictionary = it.get("info", {})
	if int(info.get("fill_state", -1)) >= 0:
		p.fill_state = int(info["fill_state"])
	if info.has("price"):
		p.stock = true                     # tagged stock (its hover price), an ordinary loose prop now
		p.price = int(info["price"])
		p.price_title = String(info.get("title", ""))
	if info.has("slide_out"):
		p.slide_out = global_basis * (info["slide_out"] as Vector3)     # out of a tight spot first (pick-up)
	elif slide_out_local != Vector3.ZERO:
		p.slide_out = global_basis * slide_out_local
	var par := promote_parent if promote_parent != null and is_instance_valid(promote_parent) else get_parent()
	p.transform = (par as Node3D).global_transform.affine_inverse() * item_xf(i) if par is Node3D else item_xf(i)
	par.add_child(p)
	last_promote_us = Time.get_ticks_usec() - t0
	promoted_count += 1
	promoted.emit(p, i)
	return p


## The mass of item i (kg; its prop's mass, full or empty).
func item_mass(i: int) -> float:
	return float(groups[int(items[i]["group"])].get("mass", 0.0))


## The mass of the items still look-only (kg).
func alive_mass() -> float:
	var m := 0.0
	for i in items.size():
		if items[i]["alive"]:
			m += item_mass(i)
	return m


## The price line of item i ("Talkers  $1.20"; "" without a price): the player's hover line.
func price_text(i: int) -> String:
	if i < 0 or i >= items.size():
		return ""
	var info: Dictionary = items[i].get("info", {})
	if not info.has("price") or int(info["price"]) < 0:
		return ""
	return "%s  %s" % [info.get("title", ""), PsxStock.money(int(info["price"]))]


## The impact threshold now (J along the normal; the preset blended by deterioration).
func threshold() -> float:
	return preset.f("disturb_energy") if preset != null else 4.0


## The promotion radius of a hit of `energy` (m; 0 below the threshold).
func radius_for(energy: float) -> float:
	var th := threshold()
	if energy < th:
		return 0.0
	var r0 := preset.f("disturb_radius") if preset != null else 0.15
	var rmax := preset.f("disturb_radius_max") if preset != null else 0.6
	return minf(r0 * sqrt(energy / th), rmax)


## The impact rule: a hit of `energy` (J along the contact normal) at `point` (global), the hitter travelling `dir`.
## At or above threshold(): promotes the items within radius_for(energy) and the ones that would fall, pushes them
## along `dir`, emits stock_disturbed. Returns the promoted props (empty below the threshold).
func disturb(point: Vector3, energy: float, dir: Vector3 = Vector3.ZERO) -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	var r := radius_for(energy)
	if r <= 0.0:
		return out
	var push := (dir.normalized() if dir.length() > 0.001 else Vector3.ZERO) * (preset.f("disturb_push") if preset != null else 0.6)
	out = promote_area(point, r, push)
	stock_disturbed.emit(point, energy, out)
	return out


## Receiver (PsxImpact.hit, through the holder's meta psx_look_stocks): the impact rule. True when it promoted items.
func take_impact(h: Dictionary) -> bool:
	var got := disturb(h.get("point", global_position), float(h.get("energy", 0.0)), h.get("dir", Vector3.ZERO))
	return not got.is_empty()


## Promote every live item whose bounds come within `radius` of `point` (global), then the ones that would fall
## (would_fall). Each gets `push` (m/s, global) scaled by 1 - its distance / radius. Returns the props.
func promote_area(point: Vector3, radius: float, push: Vector3 = Vector3.ZERO) -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	var lp := global_transform.affine_inverse() * point
	var hit: Array = []
	var dist := {}
	for i in items.size():
		if not items[i]["alive"]:
			continue
		var b: AABB = items[i]["aabb"]
		var q := lp.clamp(b.position, b.end)
		var d := q.distance_to(lp)
		if d <= radius:
			hit.append(i)
			dist[i] = d
	for i in would_fall(hit):
		if not hit.has(i):
			hit.append(i)
			dist[i] = radius
	for i in hit:
		var p := promote(i)
		if p == null:
			continue
		if push != Vector3.ZERO:
			p.linear_velocity = push * clampf(1.0 - float(dist[i]) / maxf(radius, 0.001), 0.2, 1.0)
		out.append(p)
	return out


## Promote every live item (a crate spills, a shelf collapses); each gets `velocity` (global). Returns the props.
func promote_all(velocity: Vector3 = Vector3.ZERO) -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	for i in items.size():
		if items[i]["alive"]:
			var p := promote(i)
			if p != null:
				p.linear_velocity = velocity
				out.append(p)
	return out


## The live items that would fall when the items `gone` (indices) are taken away: an item standing on one of them
## (its bottom within 2 cm above that item's top, footprints overlapping) or leaning (tilted more than 5 deg) against
## one (bounds within 1 cm); repeated for those. Never the items in `gone`.
func would_fall(gone: Array) -> Array:
	var out: Array = []
	var queue := gone.duplicate()
	var seen := {}
	for g in gone:
		seen[g] = true
	while not queue.is_empty():
		var j: int = queue.pop_back()
		var bj: AABB = items[j]["aabb"]
		var lo := _cell(bj.position - Vector3.ONE * 0.05)
		var hi := _cell(bj.end + Vector3.ONE * 0.05)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var c := Vector3i(x, y, z)
					if not _grid.has(c):
						continue
					for i in (_grid[c] as PackedInt32Array):
						if seen.has(i) or not items[i]["alive"]:
							continue
						var bi: AABB = items[i]["aabb"]
						var on_top := bi.position.y >= bj.end.y - 0.02 and bi.position.y <= bj.end.y + 0.02 \
							and _overlap_xz(bi, bj) > 0.3
						var up := (items[i]["xf"] as Transform3D).basis.y.normalized()
						var leaning := up.dot(Vector3.UP) < cos(deg_to_rad(5.0)) and bi.grow(0.01).intersects(bj) \
							and bi.get_center().y > bj.position.y and _overlap_x(bi, bj) > 0.5
						if on_top or leaning:
							seen[i] = true
							out.append(i)
							queue.append(i)
	return out


## The share of a's width (this node's x: along a shelf) that b covers: leaning rows like books, one facing.
func _overlap_x(a: AABB, b: AABB) -> float:
	return maxf(0.0, minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)) / maxf(a.size.x, 0.0001)


func _overlap_xz(a: AABB, b: AABB) -> float:
	var ox := maxf(0.0, minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x))
	var oz := maxf(0.0, minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z))
	var area := maxf(a.size.x * a.size.z, 0.000001)
	return ox * oz / area


## The live item whose bounds contain `point` (global; 1 cm margin), -1 if none.
func item_at(point: Vector3) -> int:
	var lp := global_transform.affine_inverse() * point
	var c := _cell(lp)
	if not _grid.has(c):
		return -1
	for i in (_grid[c] as PackedInt32Array):
		if items[i]["alive"] and (items[i]["aabb"] as AABB).grow(0.01).has_point(lp):
			return i
	return -1


## Promote every live item whose world bounds (5 mm smaller) intersect `box` (global AABB) and, with `vel` given,
## that the hitter at `from` approaches at least `min_speed` (m/s along the line between the centres: a prop pulled
## out of a row does not promote its neighbours). Returns the props.
func promote_in(box: AABB, from: Vector3 = Vector3.INF, vel: Vector3 = Vector3.ZERO, min_speed: float = 0.0) -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	var inv := global_transform.affine_inverse()
	var lb := inv * box
	var lo := _cell(lb.position)
	var hi := _cell(lb.end)
	var seen: Dictionary = {}
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var c := Vector3i(x, y, z)
				if not _grid.has(c):
					continue
				for i in (_grid[c] as PackedInt32Array):
					if seen.has(i) or not items[i]["alive"]:
						continue
					seen[i] = true
					var ib: AABB = items[i]["aabb"]
					if not ib.grow(-0.005).intersects(lb):
						continue
					if from != Vector3.INF:
						var d := global_transform * ib.get_center() - from
						if d.length() > 0.001 and vel.dot(d.normalized()) < min_speed:
							continue
					var p := promote(i)
					if p != null:
						out.append(p)
	return out


## Bodies in the wake area moving fast enough promote the items they are about to touch.
func _physics_process(delta: float) -> void:
	if _inside.is_empty():
		set_physics_process(false)
		return
	for id in _inside.keys():
		var b = _inside[id]
		if not is_instance_valid(b):
			_inside.erase(id)
			continue
		var v := Vector3.ZERO
		var lim := preset.f("wake_speed_prop") if preset != null else 0.5
		var grow := 0.02
		if b is CharacterBody3D:
			v = (b as CharacterBody3D).velocity
			lim = preset.f("wake_speed_player") if preset != null else 0.5
			grow = PsxStock.PLAYER_REACH
		else:
			var rb := b as RigidBody3D
			if rb.freeze:
				continue
			v = rb.linear_velocity
		if v.length() < lim:
			continue
		var bb := PsxPlayer.body_aabb(b as CollisionObject3D)
		var box := bb.grow(grow + v.length() * delta)
		var share := 0.3
		if b is RigidBody3D:
			share = 1.0
		for p in promote_in(box, bb.get_center(), v, lim):
			var w := share * (b as RigidBody3D).mass / ((b as RigidBody3D).mass + p.mass) if b is RigidBody3D else share
			p.linear_velocity = v * w
