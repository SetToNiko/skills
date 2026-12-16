extends RefCounted
## Synthetic bottle and crate GLBs (tests only, psx-pipeline batch 7a): PackedScenes built in code that follow the
## contracts of consumable/s/bottle/job/plan.json and prop/s/bottle_crate/job/plan.json (and the modeler's notes)
## until the real GLBs exist. Node names, pivots and glTF extras (node metadata "extras", as Godot imports them)
## as in the contracts. Godot axes: Blender (x, y, z) -> (x, z, -y).
## - bottle(): root "bottle" with three family forms Bottle_Small (60 x 200 mm), Bottle_Beer (77 x 290), Bottle_Large
##   (105 x 400): 8-sided lathes, pivot base centre, 3 surfaces (glass, label, cap) with one atlas texture; extras
##   psx_family "bottle", psx_variants (cells of the 256 atlas), psx_variant_titles, psx_mass_full / psx_mass_empty,
##   psx_full true, psx_impact_class "bottle_glass", psx_liquid_colour and psx_hover_name per variant, a collision
##   cylinder.
## - crate(): root "bottle_crate" with Crate_TallBeer (0.46 x 0.372 x 0.33, 20 slots 5 x 4, Bottle_Beer), Crate_TallGreen
##   (0.46 x 0.30 x 0.38, 6 slots 3 x 2, Bottle_Large), Crate_LowSoda (0.46 x 0.33 x 0.21, 24 slots 6 x 4, Bottle_Small):
##   12 mm walls, a 10 mm base over an 11 mm recess, psx_collision_parts as a JSON STRING (base + 4 walls, open top),
##   psx_stack_pitch 0.32 / 0.37 / 0.20, psx_stack_rim 0.01, psx_stack_recess 0.011, SOCKET_slot_<i> empties at each
##   cell's bottle base (on the base top) with psx_slot_bottle, psx_mass_empty 1.8 / 1.5 / 1.2, psx_variants,
##   psx_tint_default, psx_hover_name.
## Usage: const Kit := preload("res://tests/impact_test_kit.gd"); crate.asset_scene = Kit.crate(); crate.bottle_scene = Kit.bottle()

const BOTTLES := {
	"Bottle_Small": {"d": 0.06, "h": 0.2, "full": 0.5, "empty": 0.2, "variants": {"kooka_kola": [0.0, 0.0], "hoppun": [0.5, 0.0]},
		"titles": {"kooka_kola": "Kooka Kola", "hoppun": "Hoppun"},
		"liquid": {"kooka_kola": [0.16, 0.06, 0.03], "hoppun": [0.85, 0.6, 0.2]}},
	"Bottle_Beer": {"d": 0.077, "h": 0.29, "full": 1.0, "empty": 0.45, "variants": {"hoshino": [0.0, 0.5]},
		"titles": {"hoshino": "Hoshino Beer"}, "liquid": {"hoshino": [0.85, 0.6, 0.2]}},
	"Bottle_Large": {"d": 0.105, "h": 0.4, "full": 3.2, "empty": 0.9, "variants": {"maruya_junmai": [0.5, 0.5], "maruya_junmai_brown": [0.25, 0.5]},
		"titles": {"maruya_junmai": "Maruya Junmai Sake", "maruya_junmai_brown": "Maruya Junmai Sake"},
		"liquid": {"maruya_junmai": [0.9, 0.9, 0.82], "maruya_junmai_brown": [0.9, 0.9, 0.82]}},
}

const CRATES := {
	"Crate_TallBeer": {"size": [0.46, 0.372, 0.33], "pitch": 0.32, "grid": [5, 4], "bottle": "Bottle_Beer", "empty": 1.8,
		"variants": {"hoshino_cream": [0.0, 0.0], "hoshino_red": [0.5, 0.0], "black": [0.0, 0.5]}, "name": "Hoshino Beer crate",
		"tint": {"hoshino_cream": [0.8, 0.75, 0.6], "hoshino_red": [0.6, 0.05, 0.04], "black": [0.03, 0.03, 0.03]}},
	"Crate_TallGreen": {"size": [0.46, 0.3, 0.38], "pitch": 0.37, "grid": [3, 2], "bottle": "Bottle_Large", "empty": 1.5,
		"variants": {"kyotsu_green": [0.0, 0.0], "plain_green": [0.5, 0.0]}, "name": "Bottle crate",
		"tint": {"kyotsu_green": [0.05, 0.3, 0.1], "plain_green": [0.05, 0.3, 0.1]}},
	"Crate_LowSoda": {"size": [0.46, 0.33, 0.21], "pitch": 0.2, "grid": [6, 4], "bottle": "Bottle_Small", "empty": 1.2,
		"variants": {"kooka_red": [0.0, 0.0], "hoppun_yellow": [0.5, 0.0], "orange": [0.0, 0.5], "black": [0.5, 0.5]}, "name": "Kooka Kola crate",
		"tint": {"kooka_red": [0.6, 0.05, 0.04], "hoppun_yellow": [0.8, 0.6, 0.05], "orange": [0.8, 0.3, 0.05], "black": [0.03, 0.03, 0.03]}},
}

const WALL := 0.012
const BASE := 0.01
const RECESS := 0.011
const RIM := 0.01


static func bottle() -> PackedScene:
	var root := Node3D.new()
	root.name = "bottle"
	var tex := _tex(Color(0.45, 0.28, 0.12))
	var mats := [_mat("bottle_glass", tex, ["glass"]), _mat("bottle_label", tex, ["paper_label"]), _mat("bottle_cap", tex, ["bare_metal"])]
	for n in BOTTLES:
		var d: Dictionary = BOTTLES[n]
		var r := float(d["d"]) / 2.0
		var h := float(d["h"])
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = _lathe(r, h, mats)
		mi.set_meta("extras", {"psx_family": "bottle", "psx_atlas_px": 256, "psx_cell_px": 128,
			"psx_variants": d["variants"], "psx_variant_titles": d["titles"], "psx_mass_full": d["full"], "psx_mass_empty": d["empty"],
			"psx_full": true, "psx_impact_class": "bottle_glass", "psx_liquid_colour": d["liquid"], "psx_hover_name": d["titles"],
			"psx_collision": "cylinder", "psx_collision_size": [r, h], "psx_collision_offset": [0.0, 0.0, h / 2.0]})
		root.add_child(mi)
	return _pack(root)


static func crate() -> PackedScene:
	var root := Node3D.new()
	root.name = "bottle_crate"
	var tex := _tex(Color(0.75, 0.75, 0.75))
	var mat := _mat("bottle_crate", tex, ["plastic", "paper_label"])
	for n in CRATES:
		var c: Dictionary = CRATES[n]
		var sx := float(c["size"][0]); var sy := float(c["size"][1]); var sz := float(c["size"][2])
		var pitch := float(c["pitch"])
		var parts := [
			{"name": "base", "size": [sx - 2 * WALL, sy - 2 * WALL, BASE], "offset": [0, 0, RECESS + BASE / 2.0]},
			{"name": "wall_front", "size": [sx, WALL, pitch], "offset": [0, -sy / 2.0 + WALL / 2.0, pitch / 2.0]},
			{"name": "wall_back", "size": [sx, WALL, pitch], "offset": [0, sy / 2.0 - WALL / 2.0, pitch / 2.0]},
			{"name": "wall_left", "size": [WALL, sy - 2 * WALL, pitch], "offset": [-sx / 2.0 + WALL / 2.0, 0, pitch / 2.0]},
			{"name": "wall_right", "size": [WALL, sy - 2 * WALL, pitch], "offset": [sx / 2.0 - WALL / 2.0, 0, pitch / 2.0]}]
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = _crate_mesh(sx, sy, sz, mat)
		mi.set_meta("extras", {"psx_family": "bottle_crate", "psx_atlas_px": 256, "psx_cell_px": 128, "psx_variants": c["variants"],
			"psx_mass_empty": c["empty"], "psx_collision_parts": JSON.stringify(parts), "psx_stack_pitch": pitch,
			"psx_stack_rim": RIM, "psx_stack_recess": RECESS, "psx_slot_bottle": c["bottle"], "psx_tint_default": c["tint"],
			"psx_hover_name": c["name"]})
		root.add_child(mi)
		var gx := int(c["grid"][0]); var gy := int(c["grid"][1])
		var cw := (sx - 2 * WALL) / gx; var cd := (sy - 2 * WALL) / gy
		var i := 0
		for row in gy:
			for col in gx:
				var e := Node3D.new()
				e.name = "SOCKET_slot_%d" % i
				var bx := -sx / 2.0 + WALL + cw * (col + 0.5)
				var by := -sy / 2.0 + WALL + cd * (row + 0.5)
				e.position = Vector3(bx, RECESS + BASE, -by)
				e.set_meta("extras", {"psx_slot_bottle": c["bottle"]})
				mi.add_child(e)
				i += 1
	return _pack(root)


static func _pack(root: Node3D) -> PackedScene:
	for c in root.find_children("*", "", true, false):
		c.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


static func _tex(c: Color) -> Texture2D:
	var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


static func _mat(n: String, tex: Texture2D, types: Array) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.albedo_texture = tex
	m.set_meta("extras", {"psx_material_types": types})
	return m


## An 8-sided bottle: body to 0.55 h, shoulder to the neck (0.35 r) at 0.75 h, neck to 0.94 h, crown cap to h.
## Surfaces: 0 glass, 1 label ring (0.18..0.5 h), 2 cap.
static func _lathe(r: float, h: float, mats: Array) -> ArrayMesh:
	var prof := [[0.0, 0.0, 0], [r, 0.0, 0], [r, 0.18 * h, 0], [r, 0.5 * h, 1], [r, 0.55 * h, 0], [0.35 * r, 0.75 * h, 0],
		[0.35 * r, 0.94 * h, 0], [0.4 * r, 0.94 * h, 2], [0.4 * r, h, 2], [0.0, h, 2]]
	var am := ArrayMesh.new()
	for surf in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for k in prof.size() - 1:
			var a: Array = prof[k]; var b: Array = prof[k + 1]
			if int(b[2]) != surf:
				continue
			any = true
			for s in 8:
				var t0 := TAU * s / 8.0; var t1 := TAU * (s + 1) / 8.0
				var p00 := Vector3(cos(t0) * a[0], a[1], sin(t0) * a[0]); var p01 := Vector3(cos(t1) * a[0], a[1], sin(t1) * a[0])
				var p10 := Vector3(cos(t0) * b[0], b[1], sin(t0) * b[0]); var p11 := Vector3(cos(t1) * b[0], b[1], sin(t1) * b[0])
				for v in [p00, p10, p11, p00, p11, p01]:
					st.set_uv(Vector2(0.1 + 0.3 * s / 8.0, 0.1 + 0.3 * (v as Vector3).y / h))
					st.add_vertex(v)
		if not any:
			continue
		st.generate_normals()
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mats[surf])
	return am


## An open-top box (walls and base) as one surface.
static func _crate_mesh(sx: float, sy: float, sz: float, mat: Material) -> ArrayMesh:
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in [[Vector3(sx, RECESS + BASE, sy), Vector3(0, (RECESS + BASE) / 2.0, 0)],
			[Vector3(sx, sz, WALL), Vector3(0, sz / 2.0, sy / 2.0 - WALL / 2.0)], [Vector3(sx, sz, WALL), Vector3(0, sz / 2.0, -sy / 2.0 + WALL / 2.0)],
			[Vector3(WALL, sz, sy), Vector3(sx / 2.0 - WALL / 2.0, sz / 2.0, 0)], [Vector3(WALL, sz, sy), Vector3(-sx / 2.0 + WALL / 2.0, sz / 2.0, 0)]]:
		var bm := BoxMesh.new()
		bm.size = b[0]
		st.append_from(bm, 0, Transform3D(Basis(), b[1]))
	st.commit(am)
	am.surface_set_material(0, mat)
	return am
