class_name PsxClothChain
extends Node
## A cloth panel as a chain (physics QA run B, job 6; agreed design Q9): a reusable component, child of the panel's
## MeshInstance3D (Rule 2). Contract (glTF extras on the panel): `psx_cloth` "chain", `psx_chain_segments` (4),
## `psx_chain_rows_z` (the Blender z of the row edges, top 0 down to -0.9: Godot local y), the panel hanging in its
## local x / y plane from y = 0 (its top edge). The noren of building_openings: 3 panels (Kit_Noren_090_Panel_0..2).
## - The chain: one swing angle per segment about the panel's local x axis (+ = the hem toward local +z) and a
##   sideways part per row. Each row of vertices follows its chain node (vertices between rows interpolate), so the
##   panel bends like cloth; the CPU writes the panel's own ArrayMesh only while it moves. The shared wind sway stays
##   on the GPU (PsxClothWind, not partable), on top of it.
## - Push AWAY (never pulled in): an Area3D around the panel notices the player and loose props. Each body is a
##   vertical capsule (its collision bounds). A row it reaches is pushed to its far side ALONG ITS TRAVEL (local z
##   velocity; standing still: away from where it stands), so a row is always ahead of the body; once the body's back
##   has passed a row that cannot swing further (max_angle_deg), the row swings back behind it, away from the body.
##   The cloth has no collision: it never stops, moves or slows the player.
## - Back: a damped spring toward hanging straight (stiffness, coupling to the row above, damping); idle at rest.
## Preset PsxClothPreset (res://psx/presets/cloth.tres, live, pristine / decrepit).
## Events: pushed(by, amount) when a body starts to push it, settled() when it hangs still again (also on PsxEvents,
## source = the panel mesh). API: push(point, velocity, radius, height) (the same path as a body), hem_offset(),
## node_offset(k), is_moving(), reset().

signal pushed(by: Object, amount: float)
signal settled()

var mesh: MeshInstance3D
var preset: PsxClothPreset
var area: Area3D
## Row heights (local y), top first: rows[0] = the top edge.
var rows: PackedFloat32Array = PackedFloat32Array()
## Segment angles (rad, about local x) and their rates; sideways part per node (m, local x).
var theta: PackedFloat32Array = PackedFloat32Array()
var omega: PackedFloat32Array = PackedFloat32Array()
var side: PackedFloat32Array = PackedFloat32Array()
var side_v: PackedFloat32Array = PackedFloat32Array()
var half_width := 0.145
var _base: Array = []           # the original surface arrays (one entry per surface)
var _mats: Array = []
var _own: ArrayMesh
var _pushing: Dictionary = {}   # instance id -> true while a body pushes
var _moving := false
var _extra_push: Array = []     # code pushes this frame: [point (global), velocity, radius, height]


static func attach(mi: MeshInstance3D) -> PsxClothChain:
	if mi == null or Engine.is_editor_hint():
		return null
	for c in mi.get_children(true):
		if c is PsxClothChain:
			return c
	var cc := PsxClothChain.new()
	cc.name = "ClothChain"
	mi.add_child(cc, false, Node.INTERNAL_MODE_BACK)
	return cc


func _ready() -> void:
	mesh = get_parent() as MeshInstance3D
	if preset == null:
		preset = PsxTuning.live("res://psx/presets/cloth.tres") as PsxClothPreset
		if preset == null:
			preset = PsxClothPreset.new()
	PsxEventBus.forward(self, [], mesh)
	_setup()
	set_physics_process(false)


func _setup() -> void:
	if mesh == null or mesh.mesh == null:
		return
	var rz = PsxProp.extra(mesh, "psx_chain_rows_z", null)
	var ys: Array = []
	if rz is Array and (rz as Array).size() >= 2:
		for z in rz:
			ys.append(float(z))
	else:
		var aabb := mesh.mesh.get_aabb()
		var n := int(PsxProp.extra(mesh, "psx_chain_segments", 4))
		for k in n + 1:
			ys.append(aabb.end.y - aabb.size.y * k / float(n))
	ys.sort()
	ys.reverse()                                 # top first
	rows = PackedFloat32Array(ys)
	var ns := rows.size() - 1
	theta.resize(ns); omega.resize(ns); side.resize(ns + 1); side_v.resize(ns + 1)
	theta.fill(0.0); omega.fill(0.0); side.fill(0.0); side_v.fill(0.0)
	half_width = mesh.mesh.get_aabb().size.x / 2.0
	var src := mesh.mesh
	_base.clear(); _mats.clear()
	for s in src.get_surface_count():
		_base.append(src.surface_get_arrays(s))
		_mats.append(src.surface_get_material(s))
	_own = ArrayMesh.new()
	_write()
	mesh.mesh = _own
	_make_area()


func _make_area() -> void:
	area = Area3D.new()
	area.name = "ChainPushArea"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var h := rows[0] - rows[rows.size() - 1]
	bs.size = Vector3(half_width * 2.0 + 0.5, h + 0.1, 1.6)
	cs.shape = bs
	cs.position = Vector3(0, (rows[0] + rows[rows.size() - 1]) / 2.0, 0)
	area.add_child(cs)
	mesh.add_child.call_deferred(area, false, Node.INTERNAL_MODE_BACK)
	area.body_entered.connect(func(_b: Node) -> void: set_physics_process(true))


## Node k position (local y, z) relative to the top; k = 0 is the top edge.
func _node(k: int) -> Vector2:
	var y := rows[0]
	var z := 0.0
	for j in k:
		var l := rows[j] - rows[j + 1]
		y -= l * cos(theta[j])
		z += l * sin(theta[j])
	return Vector2(y, z)


## How far node k (0 = top .. segments = hem) is from hanging straight (m).
func node_offset(k: int) -> float:
	var p := _node(k)
	return Vector2(p.y, p.x - rows[k]).length() + absf(side[k])


## How far the hem is from hanging straight (m).
func hem_offset() -> float:
	return node_offset(rows.size() - 1)


## The hem's local z (signed: + = toward the panel's local +z).
func hem_z() -> float:
	return _node(rows.size() - 1).y


func is_moving() -> bool:
	return _moving


## Hang straight at once.
func reset() -> void:
	theta.fill(0.0); omega.fill(0.0); side.fill(0.0); side_v.fill(0.0)
	_write()
	_moving = false


## Push the panel from code the way a body does: a vertical capsule at `point` (global centre) moving with `velocity`,
## `radius` and `height` (m). Takes effect in the next physics frame.
func push(point: Vector3, velocity: Vector3, radius: float = 0.3, height: float = 1.75) -> void:
	_extra_push.append([point, velocity, radius, height])
	set_physics_process(true)


## The bodies pushing through now (the player, loose props).
func pushers() -> Array:
	var out: Array = []
	if area == null or not area.is_inside_tree():
		return out
	for b in area.get_overlapping_bodies():
		if b is CharacterBody3D or (b is RigidBody3D and not (b as RigidBody3D).freeze):
			out.append(b)
	return out


func _physics_process(delta: float) -> void:
	if mesh == null or not is_instance_valid(mesh) or theta.is_empty():
		set_physics_process(false)
		return
	var st := preset
	var ns := theta.size()
	# 1. the swing back: damped springs toward hanging straight, each segment pulled toward the one above
	var k_s := st.f("stiffness"); var k_c := st.f("coupling"); var d := st.f("damping")
	for j in ns:
		var up := theta[j - 1] if j > 0 else 0.0
		var acc := -k_s * theta[j] - k_c * (theta[j] - up) - d * omega[j]
		omega[j] += acc * delta
		theta[j] += omega[j] * delta
	for k in ns + 1:
		side_v[k] += (-k_s * side[k] - d * side_v[k]) * delta
		side[k] += side_v[k] * delta
	# 2. the pushers: every row they reach goes to their far side along their travel
	var inv := mesh.global_transform.affine_inverse()
	var caps: Array = []
	for b in pushers():
		var bb := PsxPlayer.body_aabb(b as CollisionObject3D)
		var vel: Vector3 = (b as CharacterBody3D).velocity if b is CharacterBody3D else (b as RigidBody3D).linear_velocity
		caps.append([b, bb.get_center(), vel, 0.5 * minf(bb.size.x, bb.size.z), bb.size.y])
	for e in _extra_push:
		caps.append([null, e[0], e[1], e[2], e[3]])
	_extra_push.clear()
	var max_a := deg_to_rad(st.f("max_angle_deg"))
	var margin := st.f("push_margin")
	var now: Dictionary = {}
	for c in caps:
		var lc: Vector3 = inv * (c[1] as Vector3)
		var lv: Vector3 = inv.basis * (c[2] as Vector3)
		var r := float(c[3]) + margin
		var hh := float(c[4]) / 2.0
		if absf(lc.x) > half_width + r:
			continue                                   # beside this panel
		var s := 0.0
		if absf(lv.z) > st.f("still_speed"):
			s = signf(lv.z)                            # along its travel
		var touched := 0.0
		for k in range(1, ns + 1):
			var p := _node(k)
			if p.x < lc.y - hh - r or p.x > lc.y + hh + r:
				continue                               # above or below the body
			var sk := s if s != 0.0 else (signf(p.y - lc.z) if absf(p.y - lc.z) > 0.001 else -signf(lc.z) if lc.z != 0.0 else 1.0)
			var front := lc.z + sk * r                 # where the row must be: at the body's far side
			var behind := (p.y - lc.z) * sk < -r * 0.5 # the body's back has passed this row: it swings back freely
			if behind or (p.y - front) * sk >= 0.0:
				continue
			var prev := _node(k - 1)
			var l := rows[k - 1] - rows[k]
			var want := clampf((front - prev.y) / l, -sin(max_a), sin(max_a))
			var a := asin(want)
			if (a - theta[k - 1]) * sk > 0.0:
				omega[k - 1] = clampf((a - theta[k - 1]) / maxf(delta, 0.001), -12.0, 12.0)
				theta[k - 1] = a
				touched = maxf(touched, absf(p.y - front))
				for j in range(k, ns):                 # the rows below hang at least as far out
					if (theta[k - 1] - theta[j]) * sk > 0.0:
						theta[j] = theta[k - 1]
			# sideways: away from the body's centre line
			var sx := -signf(lc.x) if absf(lc.x) > 0.01 else 0.0
			var amt := minf(st.f("side_part_m"), maxf(0.0, half_width + r - absf(lc.x)) * 0.5)
			if absf(side[k]) < amt:
				side[k] = sx * amt
				side_v[k] = 0.0
		if touched > 0.0 and c[0] != null:
			var id := (c[0] as Object).get_instance_id()
			now[id] = true
			if not _pushing.has(id):
				pushed.emit(c[0], touched)
		elif touched > 0.0 and not _pushing.has(0):
			now[0] = true
			pushed.emit(null, touched)
	_pushing = now
	_moving = true
	_write()
	# 3. idle again: every segment back and slow, nobody inside
	var rest := deg_to_rad(st.f("rest_deg"))
	var still := caps.is_empty()
	for j in ns:
		if absf(theta[j]) > rest or absf(omega[j]) > rest:
			still = false
	for k in ns + 1:
		if absf(side[k]) > 0.002 or absf(side_v[k]) > 0.01:
			still = false
	if still:
		reset()
		settled.emit()
		set_physics_process(false)


## Write the panel's mesh from the chain (each vertex follows its row's node, interpolated between rows).
func _write() -> void:
	if _own == null:
		return
	var nodes: Array = []
	for k in rows.size():
		nodes.append(_node(k))
	_own.clear_surfaces()
	for s in _base.size():
		var arr: Array = (_base[s] as Array).duplicate()
		var v: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		for i in v.size():
			var y := v[i].y
			var k := 0
			while k < rows.size() - 2 and y < rows[k + 1]:
				k += 1
			var l := rows[k] - rows[k + 1]
			var t := clampf((rows[k] - y) / maxf(l, 0.0001), 0.0, 1.0)
			var a: Vector2 = nodes[k]; var b: Vector2 = nodes[k + 1]
			var p := a.lerp(b, t)
			var sx := lerpf(side[k], side[k + 1], t)
			v[i] = Vector3(v[i].x + sx, p.x, v[i].z + p.y)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TANGENT] = null
		_own.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if _mats[s] != null:
			_own.surface_set_material(s, _mats[s])
