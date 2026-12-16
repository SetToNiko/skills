class_name PsxBreakPieces
extends Node
## Pre-cut break pieces (physics QA run B, job 5; agreed design Q6/Q7): a reusable component of a breakable PsxProp
## (Rule 2), built by PsxProp when its form has a node with the glTF extra `psx_pieces` (bottle family:
## Bottle_<Form>_Pieces, hidden until the break: `psx_hidden` true, `psx_hidden_until` "break").
## Contract (modeler / exporter): the pieces node's children are the pieces (`psx_piece_index` 0..n-1, `psx_neighbours`
## = the indices that share an edge), each a closed mesh with inside faces and the ORIGINAL UVs, so the variant's
## label and tint carry over; optional `psx_break_chunks` [min, max] on the pieces node (else the impact preset
## `chunks_min` / `chunks_max`).
## At PROP CREATION the pieces are grouped into min..max random CONNECTED chunks (`plan`, from `seed`: the same prop
## breaks the same way every time, each prop differently; PsxProp.break_seed stores it, 0 = random at creation).
## At the break (PsxProp.shatter): each chunk becomes a loose PsxProp (the pieces' meshes merged, convex-hull
## collision, its share of the empty mass, the prop's atlas cell and tint), plus `bits_min..bits_max` small bits in the
## prop's own glass colour (PsxProp.glass_colour) and the splash; signal PsxProp.broke_into(chunks, bits).
## API: plan (Array of PackedInt32Array), chunk_count(), regroup(seed), piece_count(), break_into(...). Idle: no process.

## The pieces in index order: {"node": MeshInstance3D, "index", "neighbours": PackedInt32Array}.
var pieces: Array = []
## The chunk grouping: an Array of PackedInt32Array (piece indices), connected through psx_neighbours.
var plan: Array = []
## The seed of the grouping (the prop's break_seed).
var seed := 0
var chunk_range := Vector2i(3, 6)
var prop: PsxProp
var root: Node3D        # the pieces node


## True when the node (a prop's visual) has pre-cut pieces.
static func wants(visual: Node) -> bool:
	return PsxBreakPieces.pieces_node(visual) != null


## The node with psx_pieces under `visual` (null if none).
static func pieces_node(visual: Node) -> Node3D:
	if visual == null:
		return null
	for n in visual.find_children("*", "Node3D", true, false):
		if PsxProp.extra(n, "psx_pieces", null) != null:
			return n as Node3D
	return null


func setup(p: PsxProp, seed_value: int) -> void:
	prop = p
	root = PsxBreakPieces.pieces_node(p.visual)
	pieces.clear()
	if root == null:
		return
	root.visible = false                       # hidden until the break (psx_hidden / psx_hidden_until "break")
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var idx = PsxProp.extra(c, "psx_piece_index", null)
		if idx == null:
			continue
		var nb := PackedInt32Array()
		var raw = PsxProp.extra(c, "psx_neighbours", [])
		if raw is Array:
			for k in raw:
				nb.append(int(k))
		pieces.append({"node": c, "index": int(idx), "neighbours": nb})
	pieces.sort_custom(func(a, b): return int(a["index"]) < int(b["index"]))
	var cr = PsxProp.extra(root, "psx_break_chunks", null)
	var st := PsxImpact.settings()
	if cr is Array and (cr as Array).size() >= 2:
		chunk_range = Vector2i(int(cr[0]), int(cr[1]))
	else:
		chunk_range = Vector2i(int(st.f("chunks_min")), int(st.f("chunks_max")))
	regroup(seed_value)


func piece_count() -> int:
	return pieces.size()


func chunk_count() -> int:
	return plan.size()


## Group the pieces again with another seed (0 = a new random seed). Connected chunks: n random start pieces grow
## into their unassigned neighbours one at a time, a random chunk each step.
func regroup(seed_value: int = 0) -> void:
	seed = seed_value if seed_value != 0 else randi_range(1, 0x7fffffff)
	plan.clear()
	var n := pieces.size()
	if n == 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var want := clampi(rng.randi_range(chunk_range.x, chunk_range.y), 1, n)
	var own := PackedInt32Array()
	own.resize(n)
	own.fill(-1)
	var order := range(n)
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]; order[i] = order[j]; order[j] = t
	for c in want:
		own[order[c]] = c
	var left := n - want
	var guard := 0
	while left > 0 and guard < 1000:
		guard += 1
		var c := rng.randi_range(0, want - 1)
		var frontier: Array = []
		for i in n:
			if own[i] != c:
				continue
			for nb in (pieces[i]["neighbours"] as PackedInt32Array):
				if nb >= 0 and nb < n and own[nb] == -1 and not frontier.has(nb):
					frontier.append(nb)
		if frontier.is_empty():
			continue
		own[frontier[rng.randi_range(0, frontier.size() - 1)]] = c
		left -= 1
	for i in n:                                 # pieces no chunk could reach (no neighbour data): their own chunk
		if own[i] == -1:
			own[i] = want
			want += 1
	for c in want:
		var g := PackedInt32Array()
		for i in n:
			if own[i] == c:
				g.append(int(pieces[i]["index"]))
		if not g.is_empty():
			plan.append(g)


## True when every chunk of the plan is connected through psx_neighbours (tests).
func plan_connected() -> bool:
	for g in plan:
		var seen := {int(g[0]): true}
		var stack := [int(g[0])]
		while not stack.is_empty():
			var i: int = stack.pop_back()
			for nb in (pieces[i]["neighbours"] as PackedInt32Array):
				if (g as PackedInt32Array).has(nb) and not seen.has(nb):
					seen[nb] = true
					stack.append(nb)
		if seen.size() != (g as PackedInt32Array).size():
			return false
	return true


## The loose chunks of the plan in `parent`, at the prop's place: merged piece meshes (body space), convex-hull
## colliders, mass = empty mass x the chunk's share of the pieces. `push` = the hit's direction away (m/s added).
func break_into(parent: Node, mass_empty: float) -> Array[PsxProp]:
	var out: Array[PsxProp] = []
	if parent == null or plan.is_empty():
		return out
	var st := PsxImpact.settings()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x5bd1e995
	var inv := prop.global_transform.affine_inverse()
	var centre := prop._local_box().get_center()
	var speed := st.f("chunk_speed")
	for g in plan:
		var am := ArrayMesh.new()
		var pts := PackedVector3Array()
		var offs = null
		var tint = null
		var by_mat: Dictionary = {}               # material -> SurfaceTool
		for idx in (g as PackedInt32Array):
			var mi := pieces[idx]["node"] as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			if offs == null:
				offs = mi.get_instance_shader_parameter("cell_offset")
				tint = mi.get_instance_shader_parameter("tint_color")
			var to_body := inv * mi.global_transform
			for si in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(si)
				if not by_mat.has(mat):
					var s0 := SurfaceTool.new()
					s0.begin(Mesh.PRIMITIVE_TRIANGLES)
					by_mat[mat] = s0
				var stl: SurfaceTool = by_mat[mat]
				var arr := mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var nn = arr[Mesh.ARRAY_NORMAL]
				var uv = arr[Mesh.ARRAY_TEX_UV]
				var ix = arr[Mesh.ARRAY_INDEX]
				var idxs: PackedInt32Array = ix if ix != null else PackedInt32Array(range(v.size()))
				for k in idxs:
					if nn != null and (nn as PackedVector3Array).size() > k:
						stl.set_normal((to_body.basis * (nn as PackedVector3Array)[k]).normalized())
					if uv != null and (uv as PackedVector2Array).size() > k:
						stl.set_uv((uv as PackedVector2Array)[k])
					var p := to_body * v[k]
					stl.add_vertex(p)
					pts.append(p)
		for mat in by_mat:
			(by_mat[mat] as SurfaceTool).commit(am)
			am.surface_set_material(am.get_surface_count() - 1, mat)
		if am.get_surface_count() == 0 or pts.size() < 4:
			continue
		var cmi := MeshInstance3D.new()
		cmi.name = "Chunk"
		cmi.mesh = am
		var bb := am.get_aabb()
		var c := bb.get_center()
		cmi.set_meta("extras", {"psx_collision": "box", "psx_collision_size": [maxf(bb.size.x, 0.01), maxf(bb.size.z, 0.01), maxf(bb.size.y, 0.01)],
			"psx_collision_offset": [c.x, -c.z, c.y]})
		var share := float((g as PackedInt32Array).size()) / maxf(1.0, float(pieces.size()))
		var p := PsxProp.from_node(cmi, maxf(0.01, mass_empty * share), prop.lighting)
		p.name = "%s_chunk%d" % [prop.name, out.size()]
		p.impact_class = ""                        # a chunk does not break again
		for ch in p.get_children():                # the hull of the chunk's vertices instead of the bounds box
			if ch is CollisionShape3D:
				var cv := ConvexPolygonShape3D.new()
				cv.points = pts
				(ch as CollisionShape3D).shape = cv
				(ch as CollisionShape3D).transform = Transform3D.IDENTITY
				break
		if offs != null:
			cmi.set_instance_shader_parameter("cell_offset", offs)
		if tint != null:
			cmi.set_instance_shader_parameter("tint_color", tint)
		p.set_meta("psx_chunk_pieces", g)
		p.add_to_group("psx_break_chunks")
		parent.add_child(p)
		p.global_transform = prop.global_transform
		var away := (c - centre)
		away.y = maxf(away.y, 0.0)
		var dir := (prop.global_basis * away).normalized() if away.length() > 0.001 else Vector3.UP
		p.linear_velocity = prop.linear_velocity * 0.3 + dir * speed * rng.randf_range(0.5, 1.0)
		p.angular_velocity = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 4.0
		out.append(p)
	return out
