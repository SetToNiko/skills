class_name PsxLookStock
extends Node3D
## Look-only stock (physics QA pass B0, 2026-12-16; variant 2 of res://bench/stock_bench.tscn). NOT used by the levels
## yet: the lead and the user choose the stock model from the benchmark numbers.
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
## Use: add_item(asset, variant, form, local_xf) for each item, then build() (in the tree). `promote_parent` gets
## the promoted props (default: this node's parent). Costs: no physics at all at rest (the Area3D sees no static
## bodies), `_physics_process` only while a body is inside the area.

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
signal promoted(index: int, prop: PsxProp)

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
func add_item(a: Dictionary, variant: String, form: String, xf: Transform3D) -> int:
	var key := "%s|%s|%s" % [a.get("name", ""), variant, form]
	if not _keys.has(key):
		_keys[key] = groups.size()
		groups.append({"key": key, "asset": a, "variant": variant, "form": form, "xfs": [], "mmis": [], "parts": []})
	var g: int = _keys[key]
	(groups[g]["xfs"] as Array).append(items.size())
	items.append({"asset": a, "variant": variant, "form": form, "xf": xf, "group": g,
		"slot": (groups[g]["xfs"] as Array).size() - 1, "alive": true, "aabb": AABB()})
	return items.size() - 1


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
	var par := promote_parent if promote_parent != null and is_instance_valid(promote_parent) else get_parent()
	p.transform = (par as Node3D).global_transform.affine_inverse() * item_xf(i) if par is Node3D else item_xf(i)
	par.add_child(p)
	last_promote_us = Time.get_ticks_usec() - t0
	promoted_count += 1
	promoted.emit(i, p)
	return p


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
