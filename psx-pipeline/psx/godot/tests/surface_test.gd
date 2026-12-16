extends SceneTree
## Surface layers (pipeline unreleased): the material library (PsxMaterialLibrary, res://psx/presets/materials.tres)
## on synthetic GLB-like materials (normal map, ORM map, emission map, glTF material extras psx_material_type(s)):
## normal map on with the library bump, roughness / metallic from the map times the library scale, single-type
## materials direct, live preset changes, deterioration raises the bump, fallback unchanged, atlas and decal
## shaders. Run: godot --headless --path <project> -s res://tests/surface_test.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", msg])


func _wait(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _tex(c: Color) -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


## A material as the glTF importer makes it: normalTexture, metallicRoughnessTexture (G roughness, B metallic),
## optional emissiveTexture, material extras.
func _glb_mat(extras: Dictionary, maps: bool, emissive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "Synthetic"
	m.albedo_texture = _tex(Color(0.5, 0.5, 0.5))
	m.texture_repeat = true
	if maps:
		var orm := _tex(Color(1.0, 0.35, 1.0))
		m.normal_enabled = true
		m.normal_texture = _tex(Color(0.6, 0.5, 1.0))
		m.normal_scale = 0.4
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic = 1.0
	if emissive:
		m.emission_enabled = true
		m.emission_texture = _tex(Color(1, 0.3, 0.6))
	if not extras.is_empty():
		m.set_meta("extras", extras)
	return m


func _fixed(src: Material, mode: String = "hybrid") -> Material:
	var root3 := Node3D.new()
	root3.position = Vector3(31.0, 0.0, -17.0)        # away from the world origin
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.material = src
	mi.mesh = bm
	root3.add_child(mi)
	root.add_child(root3)
	PsxProp.fix_materials(root3, mode)
	return mi.get_surface_override_material(0)


var lib_file := ""


func _run() -> void:
	# parallel runner: section 7 edits the library FILE; it edits this test's own copy (never the shared preset)
	lib_file = PsxTuning.sandbox(PsxMaterialLibrary.PATH)
	var lib := PsxMaterialLibrary.lib()
	_check(lib != null and ResourceLoader.exists(PsxMaterialLibrary.PATH), "library preset loads (%s)" % PsxMaterialLibrary.PATH)
	var ts := PsxMaterialLibrary.types()
	_check(ts.size() >= 14 and "bare_metal" in ts and "paper_label" in ts and "neon" in ts,
		"library has the pack types from the manifest (%d: %s)" % [ts.size(), ", ".join(ts)])
	if ts.is_empty():
		print("SURFACE TEST: FAIL (%d)" % (fails + 1))
		quit(1)
		return
	var state := PsxSceneState.new(); root.add_child(state)
	state.deterioration = 0.0
	var B := func(t, f, dec := false): return PsxMaterialLibrary.baked(t, f, dec)

	# 1. mixed texture (bare_metal + paper_label) with normal + ORM maps
	# psx_bump = the highest pristine bump of the types (bare_metal 0.4 > paper_label 0.3); here 0.8 to show it is read
	var src := _glb_mat({"psx_material_types": ["bare_metal", "paper_label", "no_such_type"], "psx_bump": 0.8}, true)
	var d := _fixed(src) as StandardMaterial3D
	var bump0 := 0.8
	_check(d != null and d.normal_enabled and d.normal_texture == src.normal_texture and is_equal_approx(d.normal_scale, bump0),
		"mixed: normal map on, normal_scale %.3f = psx_bump %.3f (pristine)" % [d.normal_scale if d else -1.0, bump0])
	_check(d.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "mixed: shaded per pixel (normal map)")
	_check(d.roughness_texture == src.roughness_texture and d.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		and d.metallic_texture == src.metallic_texture and d.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE,
		"mixed: roughness from ORM G, metallic from ORM B")
	_check(is_equal_approx(d.roughness, 1.0) and is_equal_approx(d.metallic, 1.0),
		"mixed, pristine, untuned: roughness scale %.3f, metallic scale %.3f (= the baked map)" % [d.roughness, d.metallic])
	var spec0: float = (B.call("bare_metal", "specular") + B.call("paper_label", "specular")) / 2.0
	_check(is_equal_approx(d.metallic_specular, spec0), "mixed: specular %.3f = mean library specular" % d.metallic_specular)
	_check(d.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS and d.texture_repeat, "mixed: Nearest Mipmap, repeat kept")

	# 2. live: the user makes bare_metal shinier (half the roughness) -> the scale follows at once
	var old_r = lib.get("bare_metal/roughness")
	lib.set("bare_metal/roughness", float(old_r) * 0.5)
	lib.emit_changed()
	var want := (0.5 + 1.0) / 2.0
	_check(is_equal_approx(d.roughness, want), "live edit: bare_metal roughness x0.5 -> mixed roughness scale %.3f (want %.3f)" % [d.roughness, want])
	lib.set("bare_metal/roughness", old_r)
	lib.emit_changed()
	_check(is_equal_approx(d.roughness, 1.0), "live edit reverted: scale %.3f" % d.roughness)

	# 3. deterioration raises the bump and the roughness
	state.deterioration = 1.0
	var bump1: float = 0.8 * B.call("bare_metal", "bump", true) / B.call("bare_metal", "bump")   # max-bump type: bare_metal
	var rs1: float = (B.call("bare_metal", "roughness", true) / B.call("bare_metal", "roughness") + B.call("paper_label", "roughness", true) / B.call("paper_label", "roughness")) / 2.0
	rs1 = minf(rs1, 1.0 / maxf(B.call("bare_metal", "roughness"), B.call("paper_label", "roughness")))
	_check(d.normal_scale > bump0 + 0.01 and is_equal_approx(d.normal_scale, bump1),
		"decrepit: normal_scale %.3f > pristine %.3f (want %.3f)" % [d.normal_scale, bump0, bump1])
	_check(is_equal_approx(d.roughness, rs1) and d.roughness > 1.0,
		"decrepit: roughness scale %.3f (want %.3f, capped so baked 0.8 stays <= 1)" % [d.roughness, rs1])
	state.deterioration = 0.5
	_check(is_equal_approx(d.normal_scale, (bump0 + bump1) / 2.0), "half: normal_scale %.3f = lerp" % d.normal_scale)
	state.deterioration = 0.0

	# 4. one type for the whole material: direct values, no baked ORM
	var s1 := _fixed(_glb_mat({"psx_material_type": "bare_metal"}, true)) as StandardMaterial3D
	_check(s1.roughness_texture == null and s1.metallic_texture == null and is_equal_approx(s1.roughness, B.call("bare_metal", "roughness"))
		and is_equal_approx(s1.metallic, B.call("bare_metal", "metallic")) and is_equal_approx(s1.metallic_specular, B.call("bare_metal", "specular"))
		and is_equal_approx(s1.normal_scale, B.call("bare_metal", "bump")),
		"single bare_metal: roughness %.2f metallic %.2f specular %.2f normal_scale %.2f from the library" % [s1.roughness, s1.metallic, s1.metallic_specular, s1.normal_scale])
	state.deterioration = 1.0
	_check(is_equal_approx(s1.roughness, B.call("bare_metal", "roughness", true)) and is_equal_approx(s1.normal_scale, B.call("bare_metal", "bump", true)),
		"single bare_metal decrepit: roughness %.2f, normal_scale %.2f" % [s1.roughness, s1.normal_scale])
	state.deterioration = 0.0
	var neon := _fixed(_glb_mat({"psx_material_type": "neon"}, true, true)) as StandardMaterial3D
	var e0 := neon.emission_energy_multiplier
	state.deterioration = 1.0
	var e1 := neon.emission_energy_multiplier
	state.deterioration = 0.0
	_check(is_equal_approx(e0, B.call("neon", "emission")) and is_equal_approx(e1, B.call("neon", "emission", true)) and neon.emission_texture != null,
		"neon: emission energy %.2f -> %.2f decrepit, emission map kept" % [e0, e1])

	# 4b. 10a rule: a MIXED material (2+ psx_material_types) that also carries psx_material_type (the exporters wrote
	# the main type there) uses the multi-type model: ORM map kept and scaled, mean specular, glow of its glowing type
	var mx := _fixed(_glb_mat({"psx_material_types": ["bare_metal", "paper_label"], "psx_material_type": "bare_metal", "psx_bump": 0.8}, true)) as StandardMaterial3D
	var mxi := PsxMaterialLibrary.info_of(mx)
	_check(String(mxi.get("single", "?")) == "" and mx.roughness_texture != null and mx.metallic_texture != null
		and is_equal_approx(mx.roughness, 1.0) and is_equal_approx(mx.metallic_specular, spec0) and is_equal_approx(mx.normal_scale, 0.8),
		"mixed + psx_material_type bare_metal: multi-type model (ORM kept, roughness scale %.2f, specular %.3f = mean, normal_scale %.2f), not single bare_metal (roughness %.2f)"
			% [mx.roughness, mx.metallic_specular, mx.normal_scale, B.call("bare_metal", "roughness")])
	var pn := _fixed(_glb_mat({"psx_material_types": ["plastic", "neon"], "psx_material_type": "plastic"}, true, true)) as StandardMaterial3D
	var pn0 := pn.emission_energy_multiplier
	state.deterioration = 1.0
	var pn1 := pn.emission_energy_multiplier
	var want1: float = B.call("neon", "emission", true) / B.call("neon", "emission")
	_check(is_equal_approx(pn1, want1) and is_equal_approx(pn1, PsxMaterialLibrary.glow_energy(pn)), "mixed plastic + neon (type plastic): glow follows neon %.2f -> %.2f decrepit (= glow_energy)" % [pn0, pn1])
	state.deterioration = 0.0
	_check(is_equal_approx(pn.emission_energy_multiplier, 1.0), "mixed plastic + neon pristine: glow %.2f = the exported energy" % pn.emission_energy_multiplier)

	# 5. fallback: no maps, no types -> exactly as before
	var plain := _fixed(_glb_mat({}, false)) as StandardMaterial3D
	_check(is_equal_approx(plain.roughness, 1.0) and is_equal_approx(plain.metallic_specular, 0.0)
		and plain.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX and not plain.normal_enabled and not plain.has_meta(PsxMaterialLibrary.META),
		"fallback: roughness 1, specular 0, per-vertex, not tracked")
	var unshaded := _fixed(_glb_mat({"psx_material_types": ["wood"]}, true), "painted") as StandardMaterial3D
	_check(unshaded.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "painted mode stays unshaded with maps")

	# 6. building kit materials (PsxBuilding._fixed), atlas and decal shaders
	var bsrc := _glb_mat({"psx_material_types": ["render", "concrete"]}, true)
	var bd := PsxBuilding._fixed(bsrc, "hybrid") as StandardMaterial3D
	var bmax: float = maxf(B.call("render", "bump"), B.call("concrete", "bump"))
	_check(bd.normal_enabled and bd.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and is_equal_approx(bd.normal_scale, bmax),
		"building piece without psx_bump: normal_scale %.3f = highest type bump %.3f, per pixel" % [bd.normal_scale, bmax])
	var at := PsxProp.atlas_material(src.albedo_texture, "hybrid", false, d)
	_check(at.shader.resource_path.ends_with("psx_atlas_surface.gdshader") and at.get_shader_parameter("use_normal") == true
		and at.get_shader_parameter("normal_tex") == src.normal_texture and at.get_shader_parameter("use_orm") == true
		and is_equal_approx(float(at.get_shader_parameter("normal_scale")), bump0),
		"atlas: surface shader, normal map, ORM, normal_scale %.3f" % float(at.get_shader_parameter("normal_scale")))
	state.deterioration = 1.0
	_check(is_equal_approx(float(at.get_shader_parameter("normal_scale")), bump1), "atlas decrepit: normal_scale %.3f" % float(at.get_shader_parameter("normal_scale")))
	state.deterioration = 0.0
	var at_plain := PsxProp.atlas_material(src.albedo_texture, "hybrid", false, plain)
	_check(at_plain.shader.resource_path.ends_with("psx_atlas.gdshader"), "atlas without maps: the per-vertex atlas shader")
	var dec := PsxBuilding._decal_material(_glb_mat({"psx_material_types": ["paper_label"]}, true), "hybrid") as ShaderMaterial
	_check(dec.shader.resource_path.ends_with("psx_decal_surface.gdshader") and dec.get_shader_parameter("use_normal") == true
		and is_equal_approx(float(dec.get_shader_parameter("normal_scale")), B.call("paper_label", "bump")),
		"decal: surface shader (dither + alpha scissor), normal_scale %.2f" % float(dec.get_shader_parameter("normal_scale")))
	for sp in ["res://psx/psx_atlas_surface.gdshader", "res://psx/psx_decal_surface.gdshader"]:
		var sh := load(sp) as Shader
		var names := []
		for u in sh.get_shader_uniform_list():
			names.append(u["name"])
		_check(sh != null and "normal_tex" in names and "orm_tex" in names and "emission_tex" in names and "normal_scale" in names,
			"%s compiles with the surface uniforms" % sp.get_file())

	# 7. live reload from the file: a saved edit reaches every material
	var path := lib_file
	var keep := FileAccess.get_file_as_string(path)
	var edited := PsxMaterialLibrary.new()
	edited.set("bare_metal/bump", 2.0)
	await _wait(1.1)
	ResourceSaver.save(edited, path)
	await _wait(1.2)
	_check(is_equal_approx(s1.normal_scale, 2.0) and is_equal_approx(d.normal_scale, 0.8 * 2.0 / B.call("bare_metal", "bump")),
		"file reload: bare_metal bump 2.0 saved -> single %.2f, mixed %.3f" % [s1.normal_scale, d.normal_scale])
	var saved := FileAccess.get_file_as_string(path)
	_check(saved.contains("bare_metal/bump") and not saved.contains("bare_metal/roughness"), "only edited values are stored in the .tres")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(keep)
	f.close()
	await _wait(1.2)
	_check(is_equal_approx(s1.normal_scale, B.call("bare_metal", "bump")), "file restored: normal_scale %.2f" % s1.normal_scale)
	print("tracked materials: %d" % PsxMaterialLibrary.tracked_count())
	print("SURFACE TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
