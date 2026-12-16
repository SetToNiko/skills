class_name PsxDrape
extends PsxProp
## Soft prop, preset "drape" (psx-pipeline batch 7d, new: multi N4 doormat; glTF extra psx_soft_preset "drape"). A
## cheap drape, not cloth: the body is the flat psx_collision box (thin), so the mat is picked up (E), slides when the
## player walks into it and rests flat where it is supported; its MESH bends down over edges it lies across.
## How: rays straight down from a grid of samples over the mat (preset `samples` along the long side) find the floor
## under each; a sample is supported when the floor is within support_gap; an unsupported sample hangs down by its
## distance to the nearest supported sample x tan(droop_deg), at most down to the floor under it and max_drop; each
## vertex takes the bilinear drop of the grid (y lowered in mesh space). One mesh copy per mat.
## When: every recast_frames physics frames while the mat moves, once when it comes to rest (sleeps), never while
## held (flat) or when it lies tipped (> 25 deg: flat). Asleep it costs nothing.
## Numbers: res://psx/presets/drape.tres (PsxDrapePreset, live).

const DEFAULT_PRESET := "res://psx/presets/drape.tres"

@export var preset: PsxDrapePreset

var held := false
var mesh_node: MeshInstance3D
## The grid (mesh space x / z of the samples) and the last drops (m) per sample, row-major (x fastest).
var grid_x := PackedFloat32Array()
var grid_z := PackedFloat32Array()
var drops := PackedFloat32Array()
var _base: Array = []                 # the original surface arrays
var _frame := 0
var _box := AABB()                    # the flat mesh bounds


func build() -> void:
	super.build()
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxDrapePreset
	if preset == null:
		preset = PsxDrapePreset.new()
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		mesh_node = m as MeshInstance3D
		break
	if mesh_node == null:
		return
	var src := mesh_node.mesh
	_box = src.get_aabb()
	for s in src.get_surface_count():
		_base.append(src.surface_get_arrays(s))
	var pm := PhysicsMaterial.new()
	pm.friction = preset.f("friction")
	physics_material_override = pm
	_make_grid()
	sleeping_state_changed.connect(func() -> void:
		if sleeping:
			drape()
		else:
			set_physics_process(true))
	set_physics_process(not freeze)


func _make_grid() -> void:
	var box := _box
	var n := maxi(2, int(preset.f("samples")))
	var long := maxf(box.size.x, box.size.z)
	var step := long / float(n - 1)
	var nx := maxi(2, int(round(box.size.x / step)) + 1)
	var nz := maxi(2, int(round(box.size.z / step)) + 1)
	grid_x.resize(nx)
	grid_z.resize(nz)
	for i in nx:
		grid_x[i] = box.position.x + box.size.x * float(i) / float(nx - 1)
	for k in nz:
		grid_z[k] = box.position.z + box.size.z * float(k) / float(nz - 1)
	drops.resize(nx * nz)
	drops.fill(0.0)


func on_pickup() -> void:
	held = true
	super.on_pickup()
	flatten()


func on_drop(impulse: Vector3 = Vector3.ZERO) -> void:
	held = false
	super.on_drop(impulse)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if held or mesh_node == null:
		return
	_frame += 1
	if _frame % maxi(1, int(preset.f("recast_frames"))) == 0:
		drape()
	if sleeping or freeze:
		drape()
		set_physics_process(false)


## The mat flat again (held, tipped).
func flatten() -> void:
	drops.fill(0.0)
	_write()


## Sample the floor under the mat and bend the mesh over the edges (see the class comment).
func drape() -> void:
	if mesh_node == null or not is_inside_tree():
		return
	var up := global_basis.y.normalized()
	if held or up.dot(Vector3.UP) < cos(deg_to_rad(25.0)):
		flatten()
		return
	var st := preset
	var box := _box
	var mxf := mesh_node.global_transform
	var space := get_world_3d().direct_space_state
	var nx := grid_x.size()
	var nz := grid_z.size()
	var gap := PackedFloat32Array()
	gap.resize(nx * nz)
	var supported: Array[Vector2] = []
	var max_drop := st.f("max_drop")
	for k in nz:
		for i in nx:
			var under := mxf * Vector3(grid_x[i], box.position.y, grid_z[k])
			var q := PhysicsRayQueryParameters3D.create(under + Vector3.UP * 0.05, under + Vector3.DOWN * (max_drop + 0.05))
			q.exclude = [get_rid()]
			var h := space.intersect_ray(q)
			var g := max_drop
			if not h.is_empty():
				g = clampf(under.y - (h["position"] as Vector3).y, 0.0, max_drop)
			gap[k * nx + i] = g
			if g <= st.f("support_gap"):
				supported.append(Vector2(grid_x[i], grid_z[k]))
	var tn := tan(deg_to_rad(clampf(st.f("droop_deg"), 0.0, 89.0)))
	for k in nz:
		for i in nx:
			var j := k * nx + i
			if supported.is_empty() or gap[j] <= st.f("support_gap"):
				drops[j] = 0.0
				continue
			var p := Vector2(grid_x[i], grid_z[k])
			var d := INF
			for sp in supported:
				d = minf(d, p.distance_to(sp))
			drops[j] = minf(gap[j], d * tn)
	_write()


## The drop (m, down) of the mesh at mesh-space x / z: bilinear over the sample grid.
func drop_at(x: float, z: float) -> float:
	var nx := grid_x.size()
	var nz := grid_z.size()
	if nx < 2 or nz < 2:
		return 0.0
	var fx := clampf(inverse_lerp(grid_x[0], grid_x[nx - 1], x) * float(nx - 1), 0.0, float(nx - 1))
	var fz := clampf(inverse_lerp(grid_z[0], grid_z[nz - 1], z) * float(nz - 1), 0.0, float(nz - 1))
	var i0 := mini(int(fx), nx - 2)
	var k0 := mini(int(fz), nz - 2)
	var tx := fx - float(i0)
	var tz := fz - float(k0)
	var a := lerpf(drops[k0 * nx + i0], drops[k0 * nx + i0 + 1], tx)
	var b := lerpf(drops[(k0 + 1) * nx + i0], drops[(k0 + 1) * nx + i0 + 1], tx)
	return lerpf(a, b, tz)


## The largest drop now (m).
func max_drop_now() -> float:
	var best := 0.0
	for d in drops:
		best = maxf(best, d)
	return best


func _write() -> void:
	if mesh_node == null or _base.is_empty():
		return
	var flat := max_drop_now() <= 0.0
	var m := ArrayMesh.new()
	var src := mesh_node.mesh
	for s in _base.size():
		var arr: Array = (_base[s] as Array).duplicate()
		if not flat:
			var vs: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for i in vs.size():
				vs[i].y -= drop_at(vs[i].x, vs[i].z)
			arr[Mesh.ARRAY_VERTEX] = vs
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(s, src.surface_get_material(s))
	var overrides: Array = []
	for s in mesh_node.get_surface_override_material_count():
		overrides.append(mesh_node.get_surface_override_material(s))
	mesh_node.mesh = m
	for s in overrides.size():
		mesh_node.set_surface_override_material(s, overrides[s])
