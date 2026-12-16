extends RefCounted
## Synthetic fixture GLBs (tests only, psx-pipeline step 6): PackedScenes built in code that follow the contracts of
## prop/l/fluorescent_fitting/job/plan.json and prop/m/breaker_box/job/plan.json until the real GLBs exist. Node
## names, hierarchy, pivots and glTF extras (node metadata "extras", as Godot imports them) as in the contracts;
## boxes and cylinders as meshes. Godot axes: Blender (x, y, z) -> (x, z, -y); Blender -Y (front) = Godot +z.
## - fitting(): FluoBody (pivot top centre, 1.25 x 0.12 x 0.06 channel; fixture extras, one thin collision box) with
##   the children FluoTube_A / FluoTube_B (psx_tube 0 / 1, 6-sided, 26 mm, 1.18 m along x, under the channel) and
##   SOCKET_light (psx_light "omni", 0.1 m under the pivot). ONE material for body and tubes (the real fitting has
##   one texture: painted_metal + plastic + neon, the glow from the emission map), emissive, energy 1.
## - breaker(): BreakerBox (pivot bottom-left on the wall face, 0.5 x 0.5 x 0.15 out of the wall; fixture extras,
##   collision box, psx_impact_class "breaker_box") with BreakerLid (hinge on its left edge, psx_axis Z, 0..110),
##   BreakerMeterDial (psx_spin "meter", psx_axis Y), BreakerLever (toggle, psx_axis X, -30..30, psx_power_main,
##   psx_impact_class); and the separate root WallSwitch (pivot bottom-left on the wall face, toggle,
##   psx_switch_group "lights", collision box) with a WallSwitch_Rocker child, 0.7 m to the right in the layout.
## Usage: const Kit := preload("res://tests/fixture_test_kit.gd"); fixture.asset_scene = Kit.fitting()


static func fitting() -> PackedScene:
	var root := Node3D.new()
	root.name = "fluorescent_fitting"
	var mat := _mat("FluorescentFitting", Color(0.86, 0.86, 0.84), true, ["painted_metal", "plastic", "neon"])
	var body := _mesh(root, "FluoBody", _box(Vector3(1.25, 0.06, 0.12), Vector3(0, -0.03, 0), mat), Vector3.ZERO,
		{"psx_tier": "fixture", "psx_grid_footprint": [1.25, 0.25], "psx_static": true,
		"psx_collision": "box", "psx_collision_size": [1.25, 0.18, 0.1], "psx_collision_offset": [0, 0, -0.05]})
	_mesh(body, "FluoTube_A", _tube(0.013, 1.18, mat), Vector3(0, -0.075, -0.035), {"psx_tube": 0})
	_mesh(body, "FluoTube_B", _tube(0.013, 1.18, mat), Vector3(0, -0.075, 0.035), {"psx_tube": 1})
	_socket(body, "SOCKET_light", Vector3(0, -0.1, 0), {"psx_light": "omni"})
	return _pack(root)


static func breaker() -> PackedScene:
	var root := Node3D.new()
	root.name = "breaker_box"
	var mat := _mat("BreakerBox", Color(0.78, 0.74, 0.62), false, ["painted_metal", "plastic", "paper_label", "glass"])
	var box := _mesh(root, "BreakerBox", _box(Vector3(0.5, 0.5, 0.15), Vector3(0.25, 0.25, 0.075), mat), Vector3.ZERO,
		{"psx_tier": "fixture", "psx_grid_footprint": [0.5, 0.25], "psx_static": true, "psx_impact_class": "breaker_box",
		"psx_collision": "box", "psx_collision_size": [0.5, 0.15, 0.5], "psx_collision_offset": [0.25, -0.075, 0.25]})
	_mesh(box, "BreakerLid", _box(Vector3(0.48, 0.48, 0.02), Vector3(0.24, 0.24, 0.01), mat), Vector3(0.01, 0.01, 0.15),
		{"psx_interact": "hinge", "psx_axis": "Z", "psx_min": 0, "psx_max": 110})
	var disc := CylinderMesh.new()
	disc.top_radius = 0.03; disc.bottom_radius = 0.03; disc.height = 0.005; disc.radial_segments = 8; disc.rings = 1
	_mesh(box, "BreakerMeterDial", _shift(disc, Vector3.ZERO, mat, Basis(Vector3.RIGHT, PI / 2.0)), Vector3(0.25, 0.4, 0.12),
		{"psx_spin": "meter", "psx_axis": "Y"})
	_mesh(box, "BreakerLever", _box(Vector3(0.03, 0.07, 0.04), Vector3(0, 0, 0.02), mat), Vector3(0.25, 0.2, 0.1),
		{"psx_interact": "toggle", "psx_axis": "X", "psx_min": -30, "psx_max": 30, "psx_power_main": true, "psx_impact_class": "breaker_box"})
	var sw := _mesh(root, "WallSwitch", _box(Vector3(0.07, 0.12, 0.015), Vector3(0.035, 0.06, 0.0075), mat), Vector3(0.7, 0, 0),
		{"psx_interact": "toggle", "psx_switch_group": "lights",
		"psx_collision": "box", "psx_collision_size": [0.07, 0.015, 0.12], "psx_collision_offset": [0.035, -0.0075, 0.06]})
	_mesh(sw, "WallSwitch_Rocker", _box(Vector3(0.025, 0.05, 0.01), Vector3(0, 0, 0.005), mat), Vector3(0.035, 0.06, 0.015), {})
	return _pack(root)


static func _pack(root: Node3D) -> PackedScene:
	for c in root.find_children("*", "", true, false):
		c.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


static func _mesh(parent: Node3D, n: String, mesh: Mesh, pos: Vector3, ex: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	if not ex.is_empty():
		mi.set_meta("extras", ex)
	parent.add_child(mi)
	return mi


static func _socket(parent: Node3D, n: String, pos: Vector3, ex: Dictionary) -> void:
	var e := Node3D.new()
	e.name = n
	e.position = pos
	e.set_meta("extras", ex)
	parent.add_child(e)


## A pack-like material: albedo texture, optional emission (texture + energy 1), material extras with its types.
static func _mat(n: String, c: Color, glow: bool, types: Array) -> StandardMaterial3D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(c)
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.albedo_texture = ImageTexture.create_from_image(img)
	if glow:
		var ei := Image.create(8, 8, false, Image.FORMAT_RGB8)
		ei.fill(Color(0.85, 0.95, 1.0))
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_texture = ImageTexture.create_from_image(ei)
		m.emission_energy_multiplier = 1.0
	m.set_meta("extras", {"psx_material_types": types})
	return m


static func _shift(pm: PrimitiveMesh, off: Vector3, mat: Material, rot: Basis = Basis()) -> ArrayMesh:
	var arr := pm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for k in v.size():
		v[k] = rot * v[k] + off
		nn[k] = rot * nn[k]
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	return am


static func _box(size: Vector3, off: Vector3, mat: Material) -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = size
	return _shift(b, off, mat)


## A 6-sided tube along x.
static func _tube(r: float, length: float, mat: Material) -> ArrayMesh:
	var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r; c.height = length; c.radial_segments = 6; c.rings = 1
	return _shift(c, Vector3.ZERO, mat, Basis(Vector3.BACK, PI / 2.0))
