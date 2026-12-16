extends RefCounted
## A synthetic pole kit (tests only, psx-pipeline step 5): a PackedScene built in code that follows the contract of
## modular/xl/utility_pole/job/plan.json until the utility_pole GLB exists. Root children named like the GLB
## objects (Pole_Shaft_Concrete, ...), each a MeshInstance3D with the glTF extras as node metadata "extras" (as
## Godot imports them), pivots as in the plan, modules spread along x in the layout (PsxPole ignores the layout),
## SOCKET_anchor empties (psx_anchor true) under the insulator and the side bracket. Materials "Pole" and "PoleSign"
## (the sign's own material: its cells). Godot axes: Blender (x, y, z) -> (x, z, -y); Blender -Y (front) = Godot +z.
## Usage: const PoleTestKit := preload("res://tests/pole_test_kit.gd"); pole.kit_scene = PoleTestKit.make()


static func make() -> PackedScene:
	var root := Node3D.new()
	root.name = "utility_pole"
	var pole := _mat("Pole", Color(0.6, 0.6, 0.58))
	var sign := _mat("PoleSign", Color(0.95, 0.95, 0.92))
	var i := 0
	# shafts: tapered 8-sided cylinders, pivot base centre
	_mod(root, i, "Pole_Shaft_Concrete", _cyl(0.175, 0.125, 10.0, Vector3(0, 5.0, 0), pole),
		{"psx_module": "shaft", "psx_shaft": "concrete", "psx_shaft_r": [0.175, 0.125], "psx_shaft_h": 10.0, "psx_collision": "cylinder"}); i += 1
	_mod(root, i, "Pole_Shaft_Wood", _cyl(0.15, 0.15, 10.0, Vector3(0, 5.0, 0), pole),
		{"psx_module": "shaft", "psx_shaft": "wood", "psx_shaft_r": [0.15, 0.15], "psx_shaft_h": 10.0, "psx_collision": "cylinder"}); i += 1
	_mod(root, i, "Pole_Shaft_Steel", _cyl(0.1, 0.07, 8.0, Vector3(0, 4.0, 0), pole),
		{"psx_module": "shaft", "psx_shaft": "steel", "psx_shaft_r": [0.1, 0.07], "psx_shaft_h": 8.0, "psx_collision": "cylinder"}); i += 1
	# sleeve: one 1 m section, outer 0.19, pivot base centre
	_mod(root, i, "Pole_Sleeve", _cyl(0.19, 0.19, 1.0, Vector3(0, 0.5, 0), pole), {"psx_module": "sleeve", "psx_switch": "sleeve"}); i += 1
	# number plate 0.1 x 0.012 x 0.35, pivot back centre on the shaft surface, face to Blender -Y (Godot +z)
	_mod(root, i, "Pole_NumberPlate", _box(Vector3(0.1, 0.35, 0.012), Vector3(0, 0, 0.006), pole),
		{"psx_module": "number_plate", "psx_switch": "plate", "psx_mount": "shaft@3.5", "psx_text_slot": true}); i += 1
	# step bolt 0.22 out along Blender +Y (Godot -z), pivot at the shaft surface
	_mod(root, i, "Pole_StepBolt", _box(Vector3(0.03, 0.03, 0.22), Vector3(0, 0, -0.11), pole),
		{"psx_module": "step_bolt", "psx_switch": "step_bolts", "psx_repeat": "from 2.5 m up every 0.45 m, alternating ±90°"}); i += 1
	# crossarm 1.8 x 0.09 x 0.09, pivot on the shaft axis, bolted to the street side Blender +Y (Godot -z) like the
	# exported GLB (psx_out "+Y"), box collision
	_mod(root, i, "Pole_Crossarm", _box(Vector3(1.8, 0.09, 0.09), Vector3(0, 0, -0.175), pole),
		{"psx_module": "crossarm", "psx_mount": "top, 0.6 m apart for 2–3 arms", "psx_insulator_span": 1.6, "psx_out": "+Y",
		"psx_collision": "box", "psx_collision_size": [1.8, 0.09, 0.09], "psx_collision_offset": [0, 0.175, 0]}); i += 1
	# insulator: pin base pivot, 0.14 tall, anchor in the top groove
	var ins := _mod(root, i, "Pole_Insulator", _cyl(0.045, 0.045, 0.14, Vector3(0, 0.07, 0), pole), {"psx_module": "insulator"}); i += 1
	_socket(ins, "SOCKET_anchor", Vector3(0, 0.12, 0))
	# side bracket: 0.35 arm out along Blender +X, insulator at the tip
	var sb := _mod(root, i, "Pole_SideBracket", _box(Vector3(0.35, 0.15, 0.06), Vector3(0.175, 0, 0), pole),
		{"psx_module": "side_anchor", "psx_mount": "shaft heights set by PsxPole side_anchors 0–4"}); i += 1
	_socket(sb, "SOCKET_anchor_side", Vector3(0.3, 0.075, 0))
	# sign board 0.25 x 0.02 x 1.25, pivot back centre on the shaft surface, the board 0.02 off it (Godot +z)
	_mod(root, i, "Pole_SignBoard", _box(Vector3(0.25, 1.25, 0.02), Vector3(0, 0, 0.03), sign),
		{"psx_module": "sign", "psx_cells": 2, "psx_cell_axis": "u", "psx_cell_names": "izakaya_hanako,koryori_sakura",
		"psx_collision": "box", "psx_collision_size": [0.25, 0.02, 1.25], "psx_collision_offset": [0, -0.03, 0]}); i += 1
	# sign strap: 8-sided ring 0.3 across, 0.03 tall, centre on the shaft axis
	_mod(root, i, "Pole_SignStrap", _cyl(0.15, 0.15, 0.03, Vector3.ZERO, pole), {"psx_module": "sign_strap", "psx_scale_to_shaft": true}); i += 1
	for c in root.find_children("*", "", true, false):
		c.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


static func _mod(root: Node3D, i: int, n: String, mesh: Mesh, ex: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	ex["psx_kit"] = "pole"
	mi.set_meta("extras", ex)
	mi.position = Vector3(i * 1.0, 0, 0)          # the GLB layout: modules side by side
	root.add_child(mi)
	return mi


static func _socket(parent: Node3D, n: String, pos: Vector3) -> void:
	var e := Node3D.new()
	e.name = n
	e.position = pos
	e.set_meta("extras", {"psx_anchor": true})
	parent.add_child(e)


static func _mat(n: String, c: Color) -> StandardMaterial3D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(c)
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.albedo_texture = ImageTexture.create_from_image(img)
	return m


static func _shift(pm: PrimitiveMesh, off: Vector3, mat: Material) -> ArrayMesh:
	var arr := pm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for k in v.size():
		v[k] += off
	arr[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	return am


static func _cyl(r0: float, r1: float, h: float, off: Vector3, mat: Material) -> ArrayMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return _shift(c, off, mat)


static func _box(size: Vector3, off: Vector3, mat: Material) -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = size
	return _shift(b, off, mat)
