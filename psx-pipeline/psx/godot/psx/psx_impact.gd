class_name PsxImpact
extends RefCounted
## The impact system (psx-pipeline S1). Every break in the game goes through one path:
## 1. MEASURE. A loose prop (PsxProp, awake) notes each NEW contact in _integrate_forces and measures it with its
##    velocity from the step before the contact: E = 1/2 * m * v_n^2, v_n = the relative velocity along the contact
##    normal (a glancing hit counts less); m = its own mass against a fixed target (static, frozen, kinematic), the
##    reduced mass m1*m2/(m1+m2) against another loose body. The player's B key is a SYNTHETIC hit of
##    synthetic_energy (1000 J) at the aimed point (PsxImpact.synthetic), the same path.
## 2. CLASSIFY. The hit part's class: the meta psx_impact_class of the CollisionShape3D hit (building glass boxes,
##    the padlock box, breaker box, vending glass), else of the body (a PsxProp's impact_class from its glTF extras:
##    bottles). PsxImpactPreset (res://psx/presets/impact.tres, live) gives break and damage energy per class,
##    pristine / decrepit. h.break = E >= break energy; with a damage energy > 0, hits between the two add up on the
##    shape (meta psx_damage) and h.damage is set (later: holes in vehicle glass); the sum breaks it.
## 3. ROUTE. PsxImpact.hit(h) offers the hit to the hit body and its ancestors, nearest first: the first
##    take_impact(h) that returns true handles it (PsxBuilding: its pane; PsxBuildingPadlock: pop_padlock;
##    PsxFixture: break_power + sparks; PsxVending: its glass; PsxProp: shatter; PsxCrate: spill). A receiver may
##    use a hit without a class (a crate spills on any hard hit; B on a vending button breaks the glass).
## The hit Dictionary: collider (Object), shape (CollisionShape3D or null), point (global), normal (global, out of the
## hit part toward the hitter), dir (the hitter's travel direction, global), energy (J), source (the hitter or the
## player), synthetic (bool), class, break, damage. Shards: shatter_box(); splash(); sparks(). Shards lie on physics
## layer 3 (SHARD_LAYER, the aim ray and the player ignore them), group "psx_glass_shards" (glass classes) and
## "psx_shards" (all), meta psx_surface "glass" / the class.
## Bullets (G2): h.source "bullet" (PsxBallistics) -> PsxBallistics.glass_rule decides panes by class (holes,
## shatter, never) instead of by energy; every other class keeps the energy rule with the bullet's 1/2 m v^2.

## Physics layer of shards (layer 3, bit value 4); they collide with layer 1 (floor, props).
const SHARD_LAYER := 4
const PRESET := "res://psx/presets/impact.tres"
## Contacts below this energy are not routed (resting, sliding props), except synthetic hits.
const MIN_ENERGY := 0.25
## Pane classes: shard counts are per square metre of pane (at least 3); other classes: per prop.
const PANES := ["float_pane", "tempered", "vending_acrylic"]
const GLASS := ["float_pane", "tempered", "vending_acrylic", "bottle_glass"]

## The last routed hits (newest last, at most 64): tests and debugging read it.
static var log: Array = []
static var _preset: PsxImpactPreset
static var _mats: Dictionary = {}


## The live impact preset (a default instance if the file is missing).
static func settings() -> PsxImpactPreset:
	if _preset == null:
		_preset = PsxTuning.live(PRESET) as PsxImpactPreset
		if _preset == null:
			_preset = PsxImpactPreset.new()
	return _preset


## Kinetic energy along the normal: 1/2 * m * (v . n)^2.
static func energy(mass: float, rel_velocity: Vector3, normal: Vector3) -> float:
	var vn := rel_velocity.dot(normal.normalized())
	return 0.5 * mass * vn * vn


static func reduced_mass(m1: float, m2: float) -> float:
	return m1 * m2 / maxf(m1 + m2, 0.0001)


## The CollisionShape3D of a body's shape index (null if none).
static func shape_of(collider: Object, shape_index: int) -> CollisionShape3D:
	if not collider is CollisionObject3D or shape_index < 0:
		return null
	var co := collider as CollisionObject3D
	var owner_id := co.shape_find_owner(shape_index)
	return co.shape_owner_get_owner(owner_id) as CollisionShape3D


## The impact class of a hit part: the shape's meta psx_impact_class, else the body's (PsxProp.impact_class or meta).
static func class_of(collider: Object, shape: Object) -> String:
	if shape != null and is_instance_valid(shape) and (shape as Object).has_meta("psx_impact_class"):
		return String(shape.get_meta("psx_impact_class"))
	if collider is PsxProp and (collider as PsxProp).impact_class != "":
		return (collider as PsxProp).impact_class
	if collider != null and is_instance_valid(collider) and (collider as Object).has_meta("psx_impact_class"):
		return String(collider.get_meta("psx_impact_class"))
	return ""


## Route one hit (see the class comment). Returns true when a receiver used it.
static func hit(h: Dictionary) -> bool:
	var collider: Object = h.get("collider")
	if collider == null or not is_instance_valid(collider):
		return false
	var e := float(h.get("energy", 0.0))
	var synthetic := bool(h.get("synthetic", false))
	if e < MIN_ENERGY and not synthetic:
		return false
	var cls := class_of(collider, h.get("shape"))
	h["class"] = cls
	var st := settings()
	var be := st.break_energy(cls) if cls != "" else 0.0
	var de := st.damage_energy(cls) if cls != "" else 0.0
	h["break_energy"] = be
	h["break"] = be > 0.0 and e >= be
	h["damage"] = false
	if not h["break"] and de > 0.0 and e >= de:
		var sh: Object = h.get("shape")
		var holder: Object = sh if sh != null and is_instance_valid(sh) else collider
		var sum := float(holder.get_meta("psx_damage", 0.0)) + e
		holder.set_meta("psx_damage", sum)
		var holes: Array = holder.get_meta("psx_holes", [])
		holes.append(h.get("point", Vector3.ZERO))
		holder.set_meta("psx_holes", holes)
		h["damage"] = true
		h["break"] = sum >= be
	if PsxBallistics.is_bullet(h):
		PsxBallistics.glass_rule(h)       # G2: bullets hole / shatter panes by class, not by energy
	if not h.has("dir"):
		h["dir"] = -(h.get("normal", Vector3.FORWARD) as Vector3)
	var used := false
	var n: Node = collider as Node
	while n != null and not used:
		if n.has_method("take_impact"):
			used = bool(n.call("take_impact", h))
		if not used and n.has_meta("psx_look_stocks"):
			# look-only stock held by this node (PsxLookStock.set_holder: a gondola, the fridge, a crate): the
			# impact rule (physics QA run B, job 7f)
			for ls in (n.get_meta("psx_look_stocks") as Array):
				if is_instance_valid(ls) and ls.call("take_impact", h):
					used = true
		n = n.get_parent()
	h["used"] = used
	# game events (physics QA job 1): every classified or used hit, and every break
	if cls != "" or used:
		var node_src: Node = collider as Node
		var data := {"class": cls, "energy": e, "point": h.get("point", Vector3.ZERO), "normal": h.get("normal", Vector3.ZERO),
			"broke": bool(h["break"]) and used, "used": used, "synthetic": synthetic, "source": h.get("source")}
		PsxEventBus.send(&"impacted", node_src, data)       # the receivers emit their own break events
	log.append({"class": cls, "energy": e, "break": h["break"], "used": used, "synthetic": synthetic,
		"collider": str(collider), "point": h.get("point", Vector3.ZERO)})
	if log.size() > 64:
		log.pop_front()
	return used


## Point a hit at another part (a receiver that knows better: a leaf's pane inside the leaf's box, the vending glass
## behind its rails): h.shape, h.class, h.break_energy and h.break follow that part.
static func reclassify(h: Dictionary, shape: CollisionShape3D) -> void:
	h["shape"] = shape
	var cls := class_of(h.get("collider"), shape)
	h["class"] = cls
	var be := settings().break_energy(cls) if cls != "" else 0.0
	h["break_energy"] = be
	h["break"] = be > 0.0 and float(h.get("energy", 0.0)) >= be
	if PsxBallistics.is_bullet(h):
		PsxBallistics.glass_rule(h)       # G2: a bullet re-aimed at a pane (rail, leaf box) follows the pane rule


## The box among `shapes` whose face (its two larger axes) contains `point` within `margin` (metres), and within
## `depth` of its plane; null if none. A hit on a leaf's frame box at the pane goes to the pane.
static func box_at(shapes: Array, point: Vector3, margin: float = 0.02, depth: float = 0.08) -> CollisionShape3D:
	for cs in shapes:
		var c := cs as CollisionShape3D
		if c == null or not (c.shape is BoxShape3D) or c.disabled:
			continue
		var lp := c.global_transform.affine_inverse() * point
		var sz := (c.shape as BoxShape3D).size
		var thin := 0
		for k in 3:
			if sz[k] < sz[thin]:
				thin = k
		var ok := true
		for k in 3:
			var lim: float = (depth if k == thin else sz[k] / 2.0 + margin)
			if absf(lp[k]) > lim:
				ok = false
		if ok:
			return c
	return null


## API (physics QA job 1): a hit of `energy` J on `collider` at world `point`, `normal` out of the hit surface
## (`shape`: the CollisionShape3D hit, null = the first box of the collider). The same path as thrown props and the
## player's B: classified, compared with the impact preset, routed to its receivers. True if something used it.
static func apply_impact(collider: Object, energy: float, point: Vector3, normal: Vector3, shape: CollisionShape3D = null, source: Node = null) -> bool:
	if shape == null and collider is Node:
		for c in (collider as Node).get_children():
			if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
				shape = c
				break
	return hit({"collider": collider, "shape": shape, "point": point, "normal": normal.normalized(), "dir": -normal.normalized(),
		"energy": energy, "source": source, "synthetic": energy >= settings().f("synthetic_energy")})


## The player's B: a synthetic hit of synthetic_energy at the aimed point (from a ray: collider, shape index).
static func synthetic(collider: Object, shape_index: int, point: Vector3, normal: Vector3, dir: Vector3, source: Node = null) -> bool:
	return hit({"collider": collider, "shape": shape_of(collider, shape_index), "point": point, "normal": normal,
		"dir": dir.normalized(), "energy": settings().f("synthetic_energy"), "source": source, "synthetic": true})


## A synthetic hit on a given shape (B on a part the caller already knows: PsxBuildingPart.smash).
static func synthetic_on(collider: Object, shape: CollisionShape3D, dir: Vector3, source: Node = null) -> bool:
	var p: Vector3 = shape.global_position if shape != null else (collider as Node3D).global_position
	return hit({"collider": collider, "shape": shape, "point": p, "normal": -dir.normalized(), "dir": dir.normalized(),
		"energy": settings().f("synthetic_energy"), "source": source, "synthetic": true})


# ------------------------------------------------------------------ shards, splash, sparks
## Shatter a box-shaped part into shards (class style from the preset): `xf` the box centre (global; its basis gives
## the box axes), `size` the box size. `toward` = the world direction the shards fly (the side the hit came from).
## Pane classes: flat jagged shards (cubes for tempered) spread over the largest face, count per m^2 (at least 3);
## other classes: count per prop, chunks. Adds them under `parent` (top level). Returns the shard bodies.
static func shatter_box(parent: Node, xf: Transform3D, size: Vector3, cls: String, toward: Vector3, seed_value: int = 0, colour = null, count_override: int = -1) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	var st := settings()
	if not PsxImpactPreset.SHATTER.has(cls) or parent == null:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else randi()
	var thin := 0                       # the thinnest box axis: the pane normal
	for k in 3:
		if size[k] < size[thin]:
			thin = k
	var a1 := (thin + 1) % 3
	var a2 := (thin + 2) % 3
	var area := size[a1] * size[a2]
	var count := 0
	var per := st.f(cls + "_shards")
	if PANES.has(cls):
		count = maxi(3, int(round(per * area)))
	else:
		count = maxi(1, int(round(per)))
	if count_override >= 0:
		count = count_override                 # pre-cut pieces: the small bits only (PsxProp.shatter)
	count = mini(count, 400)
	var s0 := st.f(cls + "_shard_size")
	var col: Color = colour if colour is Color else PsxImpactPreset.SHARD_COLOURS.get(cls, Color(0.85, 0.93, 0.97, 0.45))
	var mat := _shard_material(col)
	var cubes := PsxImpactPreset.CUBES.has(cls)
	var pane := PANES.has(cls)
	var tw := toward.normalized() if toward.length() > 0.001 else Vector3.UP
	var speed := st.f("shard_speed")
	var back := st.f("shard_back_fraction")
	var density := st.f("shard_density")
	var thick := clampf(size[thin], 0.004, 0.03)
	for i in count:
		var b := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var mi := MeshInstance3D.new()
		var s := s0 * rng.randf_range(0.6, 1.4)
		var face := 0.0
		if cubes or not pane:
			var bx := Vector3.ONE * s if cubes else Vector3(s, s * rng.randf_range(0.4, 1.0), maxf(thick, s * 0.3))
			var sh := BoxShape3D.new(); sh.size = bx; cs.shape = sh
			var bm := BoxMesh.new(); bm.size = bx; mi.mesh = bm
			face = bx.x * bx.y
		else:
			# a jagged triangle: three random corners around the centre, the pane's thickness
			var pts := PackedVector2Array()
			for k in 3:
				var ang := TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / 3.0
				pts.append(Vector2(cos(ang), sin(ang)) * s * rng.randf_range(0.35, 0.65))
			var m := _prism(pts, thick)
			mi.mesh = m
			var cv := ConvexPolygonShape3D.new()
			cv.points = m.get_faces()
			cs.shape = cv
			face = absf((pts[1] - pts[0]).cross(pts[2] - pts[0])) * 0.5
		mi.material_override = mat
		b.add_child(cs)
		b.add_child(mi)
		b.mass = maxf(0.005, density * face)
		b.collision_layer = SHARD_LAYER
		b.collision_mask = 1
		b.add_to_group("psx_shards")
		if GLASS.has(cls):
			b.add_to_group("psx_glass_shards")
		b.set_meta("psx_surface", "glass" if GLASS.has(cls) else cls)
		b.top_level = true
		parent.add_child(b)
		var local := Vector3.ZERO
		if pane:
			local[a1] = rng.randf_range(-0.45, 0.45) * size[a1]
			local[a2] = rng.randf_range(-0.45, 0.45) * size[a2]
		else:
			local = Vector3(rng.randf_range(-0.4, 0.4) * size.x, rng.randf_range(-0.4, 0.4) * size.y, rng.randf_range(-0.4, 0.4) * size.z)
		var pos := xf * local
		# a flat shard lies in the pane plane: its local z = the pane normal
		var nrm := (xf.basis * _axis(thin)).normalized()
		var bas := Basis.looking_at(nrm, (xf.basis * _axis(a2)).normalized()) if pane and not cubes else Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		if pane and not cubes:
			bas = bas * Basis(Vector3.BACK, rng.randf() * TAU)
		var side := tw if rng.randf() < back else -tw
		b.global_transform = Transform3D(bas, pos + side * (thick + 0.01))
		b.linear_velocity = side * speed * rng.randf_range(0.3, 1.0) + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.4), rng.randf_range(-0.3, 0.3))
		b.angular_velocity = Vector3(rng.randf_range(-6, 6), rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		out.append(b)
	return out


## A round pot breaking (terracotta, batch 7b): large CURVED shards, pieces of its wall. `body_xf` the pot's global
## transform, `box` its mesh bounds in body space (origin at the base centre, upright), `total_mass` shared by the
## pieces. The wall is cut into <class>_shards pieces (2 rows; the rest around), each an arc of the shell with
## jittered edges, wall thickness 1/12 of the radius (8..14 mm); convex collision. Same layer, groups and meta as
## shatter_box. Returns the shard bodies.
static func shell_shards(parent: Node, body_xf: Transform3D, box: AABB, cls: String, toward: Vector3, total_mass: float, seed_value: int = 0) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	if parent == null:
		return out
	var st := settings()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else randi()
	var count := maxi(2, int(round(st.f(cls + "_shards"))))
	var rows := 2 if count >= 4 else 1
	var around := maxi(2, int(ceil(float(count) / rows)))
	var r_top := minf(box.size.x, box.size.z) * 0.5
	var r_bot := r_top * 0.75
	var y0 := box.position.y
	var hgt := box.size.y
	var thick := clampf(r_top / 12.0, 0.008, 0.014)
	var col: Color = PsxImpactPreset.SHARD_COLOURS.get(cls, Color(0.62, 0.32, 0.2, 1.0))
	var mat := _shard_material(col)
	var tw := toward.normalized() if toward.length() > 0.001 else Vector3.UP
	var speed := st.f("shard_speed")
	var each := total_mass / float(rows * around)
	for row in rows:
		for k in around:
			var a0 := TAU * (float(k) + rng.randf_range(-0.12, 0.12)) / around
			var a1 := TAU * (float(k + 1) + rng.randf_range(-0.12, 0.12)) / around
			var h0 := hgt * (float(row) / rows + (rng.randf_range(-0.08, 0.08) if row > 0 else 0.0))
			var h1 := hgt * (float(row + 1) / rows + (rng.randf_range(-0.08, 0.08) if row + 1 < rows else 0.0))
			var pts := PackedVector3Array()
			var stt := SurfaceTool.new()
			stt.begin(Mesh.PRIMITIVE_TRIANGLES)
			var steps := 3
			var grid: Array = []            # [step][edge 0/1][outer 0 / inner 1]
			for i in steps + 1:
				var ang := lerpf(a0, a1, float(i) / steps)
				var dirv := Vector3(cos(ang), 0, sin(ang))
				var e: Array = []
				for hh in [h0, h1]:
					var rr := lerpf(r_bot, r_top, clampf(hh / maxf(hgt, 0.001), 0.0, 1.0))
					var o := dirv * rr + Vector3(0, y0 + hh, 0)
					var inn := dirv * (rr - thick) + Vector3(0, y0 + hh, 0)
					e.append([o, inn])
					pts.append(o)
					pts.append(inn)
				grid.append(e)
			var centre := Vector3.ZERO
			for q in pts:
				centre += q
			centre /= pts.size()
			for i in steps:
				var a: Array = grid[i]
				var b: Array = grid[i + 1]
				for side in 2:        # outer (0) and inner (1) faces
					var p00: Vector3 = a[0][side] - centre
					var p01: Vector3 = a[1][side] - centre
					var p10: Vector3 = b[0][side] - centre
					var p11: Vector3 = b[1][side] - centre
					var quad := [p00, p10, p11, p01] if side == 0 else [p00, p01, p11, p10]
					_quad(stt, quad)
			# the edges (top, bottom and the two ends) close it
			_quad(stt, [grid[0][0][0] - centre, grid[0][1][0] - centre, grid[0][1][1] - centre, grid[0][0][1] - centre])
			_quad(stt, [grid[steps][0][0] - centre, grid[steps][0][1] - centre, grid[steps][1][1] - centre, grid[steps][1][0] - centre])
			for i in steps:
				_quad(stt, [grid[i][1][0] - centre, grid[i + 1][1][0] - centre, grid[i + 1][1][1] - centre, grid[i][1][1] - centre])
				_quad(stt, [grid[i][0][0] - centre, grid[i][0][1] - centre, grid[i + 1][0][1] - centre, grid[i + 1][0][0] - centre])
			var mi := MeshInstance3D.new()
			mi.mesh = stt.commit()
			mi.material_override = mat
			var hull := PackedVector3Array()
			for q in pts:
				hull.append(q - centre)
			var cv := ConvexPolygonShape3D.new()
			cv.points = hull
			var cs := CollisionShape3D.new()
			cs.shape = cv
			var bd := RigidBody3D.new()
			bd.add_child(cs)
			bd.add_child(mi)
			bd.mass = maxf(0.02, each)
			bd.collision_layer = SHARD_LAYER
			bd.collision_mask = 1
			bd.add_to_group("psx_shards")
			bd.set_meta("psx_surface", cls)
			bd.set_meta("psx_curved", true)
			bd.top_level = true
			parent.add_child(bd)
			bd.global_transform = Transform3D(body_xf.basis.orthonormalized(), body_xf * centre)
			var outward := (body_xf.basis * Vector3(centre.x, 0, centre.z)).normalized()
			bd.linear_velocity = (outward * 0.6 + tw * 0.4) * speed * rng.randf_range(0.4, 1.0)
			bd.angular_velocity = Vector3(rng.randf_range(-4, 4), rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			out.append(bd)
	return out


## Two flat-shaded triangles of a quad (corners in order; the normal follows the winding).
static func _quad(stt: SurfaceTool, q: Array) -> void:
	for tri in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
		var nrm: Vector3 = ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).normalized()
		for v in tri:
			stt.set_normal(nrm)
			stt.add_vertex(v)


static func _axis(k: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][k]


## A flat triangle prism (corners in x/y, thickness along z), flat shaded.
static func _prism(pts: PackedVector2Array, t: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := [Vector3(pts[0].x, pts[0].y, t / 2), Vector3(pts[1].x, pts[1].y, t / 2), Vector3(pts[2].x, pts[2].y, t / 2)]
	var bk := [Vector3(pts[0].x, pts[0].y, -t / 2), Vector3(pts[1].x, pts[1].y, -t / 2), Vector3(pts[2].x, pts[2].y, -t / 2)]
	var tris := [[f[0], f[1], f[2]], [bk[0], bk[2], bk[1]]]
	for k in 3:
		var j := (k + 1) % 3
		tris.append([f[k], bk[k], bk[j]])
		tris.append([f[k], bk[j], f[j]])
	for tr in tris:
		var nrm: Vector3 = ((tr[1] - tr[0]) as Vector3).cross(tr[2] - tr[0]).normalized()
		for v in tr:
			st.set_normal(nrm)
			st.add_vertex(v)
	return st.commit()


static func _shard_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		if c.a < 0.99:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


## A one-shot burst of small unshaded cubes (CPUParticles3D, works headless) that frees itself.
static func burst(parent: Node, at: Vector3, colour: Color, amount: int, speed: float, time: float, size: float, up: Vector3 = Vector3.UP, spread: float = 70.0) -> CPUParticles3D:
	if amount <= 0 or parent == null:
		return null
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = time
	p.direction = up
	p.spread = spread
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.8, 0)
	p.local_coords = false
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = colour
	m.material = mat
	p.mesh = m
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## The short splash of a full container breaking, in the drink's colour.
static func splash(parent: Node, at: Vector3, colour: Color) -> CPUParticles3D:
	var st := settings()
	var p := burst(parent, at, colour, int(round(st.f("splash_amount"))), st.f("splash_speed"), st.f("splash_time"), 0.012)
	if p != null:
		p.name = "Splash"
		p.add_to_group("psx_splash")
	return p


## The spark burst of a broken breaker box (none while pristine: spark_amount 0).
static func sparks(parent: Node, at: Vector3, out_dir: Vector3) -> CPUParticles3D:
	var st := settings()
	var p := burst(parent, at, PsxTuning.snap(st.v("spark_colour")), int(round(st.f("spark_amount"))), 2.5, 0.4, 0.008, out_dir, 50.0)
	if p != null:
		p.name = "Sparks"
		p.add_to_group("psx_sparks")
	return p
