extends SceneTree
## Smoke test of the asset pack (psx-pipeline). Headless:
##   godot --headless --path <project> -s res://tests/smoke.gd
## For each asset in the manifest, and each body of a multi-body asset (psx_body = "separate", named "asset/Node"):
## it loads, it has a collision shape from the glTF extras (a separate body also its psx_mass), its materials
## have the pack settings, and it settles on the floor after a drop from 1 m.
## A building kit (manifest kit "building") is built as a PsxBuilding with every piece: each piece has its boxes in
## the one static body (sliding leaves their own body, cloth none, glass panes thin boxes), each decal a
## deterioration threshold, pack materials, meshes shared with the GLB. Hinged leaves (store-room doors) have their
## own body too, with their fittings' bodies (hasp bar, padlock with psx_impact_class); a tap (a child with
## psx_interact "tap") its own PsxBuildingTap body; every SOCKET_anchor* a PsxCableAnchor in "psx_cable_anchors".
## A pole kit (manifest kit "pole", PsxKit.is_pole) is built as a full PsxPole (3 arms x 6 insulators, 4 side brackets,
## 4 signs, sleeve, plate, bolts): every module of the contract present (3 shafts with psx_shaft_r / psx_shaft_h,
## psx_kit "pole"), a SOCKET_anchor on the insulator and the side bracket (22 named cable anchors), crossarm and sign
## psx_collision boxes, one static body (cylinder + boxes, no RigidBody3D), the sign cells, pack materials; no drop test.
## A fixture (manifest tier "fixture", PsxKit.is_fixture) is a static PsxFixture: no RigidBody3D, one box per
## psx_collision_parts entry (else its psx_collision box), pack materials, a grid footprint; no drop test.
## Batch 7e: lane sockets all stocked with frozen look-only props of manifest families, a self-closing door with a
## pane box per psx_impact_class mesh under it, one strip light per psx_light "strip" (its preset file exists), power
## glows, basket holders. A counter kit (kit "counter") is a PsxCounter run of every module: chained exactly through
## each psx_chain_end socket, boxes per collision part (rot_z turned) and basket, a holder per basket, static. The cash
## register (psx_shop_hook, PsxRegister): the drawer slides to its limit and back, compartments, body + drawer boxes,
## screen glow copies, liftable.
## A vehicle (glTF extra psx_vehicle: the hand trolley, the bicycle; PsxVehicle) has no loose or openable parts: its
## wheels, castors, fork, handle, kickstand and bell turn in place. It is dropped in its own lane; then built again
## on its wheels: it stands on its wheels (a bike on its kickstand, leaning toward it), never through the floor; the
## wheels spin when it rolls; swivel castors swivel (fixed ones do not), each pivot kept; a fork steers about its own
## axis and stops at psx_min / psx_max; a fold handle folds to psx_max and back; a kickstand goes up and down; grip
## sockets, a bell, a basket container where the extras say so.
## Batch 7d: cloth pieces (the noren) and psx_wind children (the awning valance) sway in the shared wind
## (PsxClothWind); a soft sack has its skin (UV2), its knot in the wind and its hang point at the knot; a drape lies
## flat on a flat floor; an umbrella swaps folded / open with its box; a hose uncoils into its segments and coils
## back; psx_collision_parts props (the drain grate) have one box per part.
## Exit code 0 = all pass, 1 = a failure. One line for each check: PASS or FAIL.

const SETTLE_FRAMES := 360        # 6 s at 60 physics frames per second


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var assets := PsxKit.assets()
	var fails := 0
	var lines: Array[String] = []
	if assets.is_empty():
		print("FAIL manifest: no assets in res://psx_manifest.json")
		quit(1)
		return
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(160, 0.2, 160)   # 1 m per asset both ways
	cs.shape = bs; cs.position = Vector3(0, -0.1, 0); ground.add_child(cs)
	root.add_child(ground)
	var props: Array = []
	var i := 0
	var vlane := 0
	for a in assets:
		var ps := load(String(a["glb"])) as PackedScene
		if ps == null:
			lines.append("FAIL %s: cannot load %s" % [a["name"], a["glb"]]); fails += 1
			continue
		if str(a.get("kit")) == "gondola":
			var g := PsxKit.gondola(a, {"bays": 2, "double_sided": true, "end_caps": 2, "peg_bays": PackedInt32Array([1])})
			g.position = Vector3(i * 1.0 + 20.0, 0, 0)
			root.add_child(g)
			var shapes := g.body.get_child_count()
			var gbad: Array = []
			if g.parts.size() != 6:
				gbad.append("kit parts %d/6 (%s)" % [g.parts.size(), ", ".join(g.parts.keys())])
			if g.kit.is_empty():
				gbad.append("no psx_gondola extras")
			if g.cans.is_empty():
				gbad.append("no stock")
			if shapes == 0:
				gbad.append("no collision")
			if gbad.is_empty():
				lines.append("PASS %s: kit assembled (island 2 bays, 2 end caps, 1 peg bay): %d collision boxes, %d cans" % [a["name"], shapes, g.cans.size()])
			else:
				lines.append("FAIL %s: kit %s" % [a["name"], gbad]); fails += 1
			i += 1
			continue
		if str(a.get("kit")) == "building":     # a building kit: a PsxBuilding with every piece, not a prop
			_check_building(a, lines)
			fails += lines.filter(func(l: String) -> bool: return l.begins_with("FAIL %s:" % a["name"])).size()
			i += 1
			continue
		if PsxKit.is_pole(a):                   # a pole kit: PsxPole modules, not props (no drop test)
			fails += await _check_pole(a, Vector3(i * 1.0 + 60.0, 0, -6.0), lines)
			i += 1
			continue
		if PsxKit.is_counter(a):                # a counter kit: a PsxCounter run of every module (no drop test)
			fails += await _check_counter(a, Vector3(roundf(i * 1.0 + 40.0), 0, -12.0), lines)
			i += 1
			continue
		if PsxKit.is_fixture(a):                # a fixture: static, not a prop (no drop test)
			fails += await _check_fixture(a, Vector3(i * 1.0 + 40.0, 0, 6.0), lines)
			i += 1
			continue
		var p := PsxKit.prop(a)
		if p is PsxCrate:
			(p as PsxCrate).fill = 0          # the crate itself (its bottles have their own entry)
		root.add_child(p)
		# a breakable prop (impact class that shatters: bottles) drops from below its break energy (70 %), else 1 m
		# (every body of a multi-body asset counts: the lowest drop of them, pot_and_bowl: the bowl and the pot)
		var drop := 1.0
		for bb in p.bodies():
			var be := PsxImpact.settings().break_energy(bb.impact_class) if PsxImpactPreset.SHATTER.has(bb.impact_class) else 0.0
			if be > 0.0 and 0.7 * be / (bb.mass * 9.8) < drop:
				drop = minf(1.0, 0.7 * be / (bb.mass * 9.8))
				lines.append("PASS %s: impact class %s (%.0f J): drop test from %.2f m" % [_body_label(a, bb), bb.impact_class, be, drop])
		p.position = Vector3(i * 1.0, drop, 0)
		if p.vehicle != null:                   # long (a bike 1.8 m): its own lane, clear of the other props
			p.position = Vector3(i * 1.0, drop, -6.0 - 3.0 * vlane)
			vlane += 1
		p.rotation = Vector3(0.7, 0.3, 0.5)
		i += 1
		# every body of the asset (multi-body assets, psx_body = "separate": one line each, "asset/Node")
		var want := BaseMaterial3D.SHADING_MODE_UNSHADED if String(a.get("lighting", "hybrid")) == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
		for b in p.bodies():
			var bn := _body_label(a, b)
			props.append([bn, b])
			if b.collision_info.is_empty():
				lines.append("FAIL %s: no psx_collision in the glTF extras" % bn); fails += 1
			else:
				lines.append("PASS %s: collision %s" % [bn, _collision_text(b.collision_info)])
			if b.body_name != "":
				var src := b._split_node if b != p else b.visual.find_child(b.body_name, false, false)
				if src == null or PsxProp.extra(src, "psx_mass", null) == null:
					lines.append("FAIL %s: no psx_mass in the glTF extras of a separate body" % bn); fails += 1
				else:
					lines.append("PASS %s: mass %.3f kg (psx_mass)" % [bn, b.mass])
			var bad := _bad_materials(b.visual, want)
			if bad.is_empty():
				lines.append("PASS %s: materials (shading %d, Nearest Mipmap, cull back)" % [bn, want])
			else:
				lines.append("FAIL %s: materials %s" % [bn, bad]); fails += 1
		var vnames := PsxKit.variant_names(a)
		if not vnames.is_empty():
			var fm := PsxProp.family_meta(p.visual)
			var vbad: Array = []
			if fm.is_empty():
				vbad.append("no psx_variants in the glTF extras")
			for vi in vnames.size():
				var v: String = vnames[vi]
				# multi-form families (variants {name, mesh}): each variant on a prop of its own mesh
				var vf: String = PsxKit.variant_entry_at(a, vi)[1]
				var q: PsxProp = p
				if vf != "" and vf != p.form:
					q = PsxKit.prop(a, true, v, vf)
					q.build()
				var qfm := PsxProp.family_meta(q.visual)
				if q.form != vf and vf != "":
					vbad.append("%s: form %s, want %s" % [v, q.form, vf])
				if not q.set_variant(v):
					vbad.append("%s: unknown" % v)
				else:
					var want_off = PsxProp.variant_offset(qfm, v)
					for mi in q.visual.find_children("*", "MeshInstance3D", true, false):
						if (mi as MeshInstance3D).get_instance_shader_parameter("cell_offset") != want_off:
							vbad.append("%s: offset not set on %s" % [v, mi.name])
				if q != p:
					q.free()
			if vbad.is_empty():
				lines.append("PASS %s: %d variants, one mesh, offsets %s" % [a["name"], vnames.size(), ", ".join(vnames)])
			else:
				lines.append("FAIL %s: variants %s" % [a["name"], vbad]); fails += 1
	for f in SETTLE_FRAMES:
		await physics_frame
	for pair in props:
		var bn: String = pair[0]; var p: PsxProp = pair[1]
		if not p.is_inside_tree():
			lines.append("FAIL %s: the body was not added to the scene" % bn); fails += 1
			continue
		var y := p.global_position.y
		if y < -0.05:
			lines.append("FAIL %s: fell through the floor (y %.3f)" % [bn, y]); fails += 1
		elif not p.sleeping and p.linear_velocity.length() > 0.05:
			lines.append("FAIL %s: did not settle in %d frames (speed %.3f m/s)" % [bn, SETTLE_FRAMES, p.linear_velocity.length()]); fails += 1
		else:
			lines.append("PASS %s: settled at y %.3f" % [bn, y])
	# Moving parts: open each asset that has one (PsxProp.open_part). A detached part must land and settle.
	var x := -3.0
	var vx := -3.0
	for a in assets:
		if str(a.get("kit")) == "building" or PsxKit.is_pole(a) or PsxKit.is_fixture(a):
			continue
		if PsxKit.is_vehicle(a):
			fails += await _check_vehicle(a, Vector3(vx, 0.0, 10.0), lines)
			vx -= 3.0
			continue
		var p := PsxKit.prop(a)
		root.add_child(p)
		p.position = Vector3(x, 0.0, 3.0)
		x -= 1.0
		for f in 2:
			await physics_frame
		if p is PsxVending:
			var vm := p as PsxVending
			var rows := int(vm.vend.get("rows", 0)); var cols := int(vm.vend.get("cols", 0)); var depth := int(vm.vend.get("depth", 0))
			var full := vm.total()
			var vbad: Array = []
			if full != rows * cols * depth:
				vbad.append("stock %d, expected %d" % [full, rows * cols * depth])
			if int(vm.collision_info.get("buttons", 0)) != rows * cols:
				vbad.append("buttons %d, expected %d" % [vm.collision_info.get("buttons", 0), rows * cols])
			var got := 0
			for k in depth + 1:
				if vm.dispense(0, 0) != null:
					got += 1
			if got != depth:
				vbad.append("lane 0,0 gave %d cans, expected %d then empty" % [got, depth])
			vm.break_glass()
			await physics_frame
			var free := 0
			for r in rows:
				for c in cols:
					for can in vm.lane_cans(r, c):
						if (can as PsxProp).interactive:
							free += 1
			if free != full - depth:
				vbad.append("after break: %d cans free, expected %d" % [free, full - depth])
			for sk in vm.skins:
				vm.skin = String(sk)
				var got_tex := false
				for m in vm._body_mats:
					got_tex = got_tex or (m.albedo_texture != null and m.albedo_texture.resource_path == String(vm.skins[sk]))
				if not got_tex:
					vbad.append("skin %s not applied" % sk)
			vm.skin = ""
			if vbad.is_empty():
				lines.append("PASS %s: %d skins %s" % [a["name"], vm.skins.size(), ", ".join(vm.skin_names())])
				lines.append("PASS %s: %d cans in %dx%d lanes, %d buttons, lane 0,0 sold out after %d, glass breaks" % [a["name"], full, rows, cols, rows * cols, depth])
			else:
				lines.append("FAIL %s: vending %s" % [a["name"], vbad]); fails += 1
			continue
		if p.register != null:                  # the cash register (batch 7e): drawer, compartments, screens
			fails += await _check_register(a, p, lines)
			continue
		fails += await _check_7d(a, p, lines)
		var lifts := p.parts_with_role("lift")
		var swivels := p.parts_with_role("swivel")
		var casters := p.parts_with_role("caster")
		if not lifts.is_empty():
			var m := PsxProp.part_meta(lifts[0])
			p.adjust_lift(10.0)
			var top := PsxProp.part_value(lifts[0])
			p.adjust_lift(-10.0)
			var low := PsxProp.part_value(lifts[0])
			if is_equal_approx(top, float(m.get("psx_max", 0.0))) and is_equal_approx(low, float(m.get("psx_min", 0.0))):
				lines.append("PASS %s: lift %s moves %.2f to %.2f m" % [a["name"], lifts[0].name, low, top])
			else:
				lines.append("FAIL %s: lift %s stopped at %.3f / %.3f" % [a["name"], lifts[0].name, low, top]); fails += 1
		if not swivels.is_empty():
			p.turn_swivel(90.0)
			if is_equal_approx(PsxProp.part_value(swivels[0]), 90.0):
				lines.append("PASS %s: swivel %s turns" % [a["name"], swivels[0].name])
			else:
				lines.append("FAIL %s: swivel %s did not turn" % [a["name"], swivels[0].name]); fails += 1
			p.turn_swivel(-90.0)
		if not casters.is_empty():
			var c0: Vector3 = casters[0].position
			var b0: Basis = casters[0].transform.basis
			p.apply_central_impulse(Vector3(1.0, 0, 0) * p.mass)
			for f in 40:
				await physics_frame
			var moved: bool = not casters[0].transform.basis.is_equal_approx(b0)
			if casters[0].position.is_equal_approx(c0) and moved:
				lines.append("PASS %s: %d casters trail the motion" % [a["name"], casters.size()])
			else:
				lines.append("FAIL %s: casters did not turn in place (turned %s, pivot kept %s)" % [a["name"], moved, casters[0].position.is_equal_approx(c0)]); fails += 1
		if p.closed_parts().is_empty():
			if lifts.is_empty() and swivels.is_empty() and casters.is_empty():
				lines.append("PASS %s: no moving parts" % a["name"])
			continue
		for f in 30:
			await physics_frame
		var parts := p.closed_parts().size()
		var loose: RigidBody3D = await p.open_part()
		if p.closed_parts().size() != parts - 1:
			lines.append("FAIL %s: open_part did not open a part" % a["name"]); fails += 1
			continue
		if loose == null:
			lines.append("PASS %s: part opened (hinge or slide)" % a["name"])
			continue
		for f in SETTLE_FRAMES:
			await physics_frame
		var y := loose.global_position.y
		if y < -0.05:
			lines.append("FAIL %s: the loose part %s fell through the floor (y %.3f)" % [a["name"], loose.name, y]); fails += 1
		elif not loose.sleeping and loose.linear_velocity.length() > 0.05:
			lines.append("FAIL %s: the loose part %s did not settle" % [a["name"], loose.name]); fails += 1
		else:
			lines.append("PASS %s: open_part detached %s, it settled at y %.3f" % [a["name"], loose.name, y])
	for l in lines:
		print(l)
	print("SMOKE TEST: %s (%d failures, %d assets)" % ["PASS" if fails == 0 else "FAIL", fails, assets.size()])
	quit(1 if fails > 0 else 0)


## "kubleys" for a one-body asset, "shoe_pair/Shoe_R" for each body of a multi-body asset.
func _body_label(a: Dictionary, b: PsxProp) -> String:
	return String(a["name"]) if b.body_name == "" else "%s/%s" % [a["name"], b.body_name]


## The collision extras without the node transform (a multi-body body adds "origin").
func _collision_text(info: Dictionary) -> String:
	var d := info.duplicate()
	d.erase("origin")
	return str(d)


func _bad_materials(n: Node, shading: int, two_sided_ok: bool = false) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var am := mi.get_active_material(s)
			var lbl := "%s/%d" % [mi.name, s]
			if am is ShaderMaterial:
				var info: Dictionary = am.get_meta(PsxMaterialLibrary.META, {})
				var sh := (am as ShaderMaterial).shader
				var ok_sh := PsxProp.ATLAS_SHADER_UNSHADED if shading == BaseMaterial3D.SHADING_MODE_UNSHADED \
					else (PsxProp.ATLAS_SHADER_SURFACE if PsxMaterialLibrary.per_pixel(info, "hybrid") else PsxProp.ATLAS_SHADER)
				# an alpha MASK GLB material uses the code-made alpha-scissor variant of the same shader
				var clip_ok := sh == PsxProp.clip_shader(ok_sh) and float(am.get_shader_parameter("alpha_clip")) > 0.0
				# cloth in the wind (PsxClothWind: valance, noren): the double-sided variant of the same shader, registered
				# with PsxWind, only on a material that was double-sided in the pack
				if am.get_meta("psx_two_sided", false) and am.has_meta("psx_wind_src"):
					var two_ok := sh == PsxWind.two_sided_shader(ok_sh) or sh == PsxWind.two_sided_shader(PsxProp.clip_shader(ok_sh))
					if not two_ok or not PsxWind.materials().has(am):
						out.append("%s: wind cloth shader %s not the double-sided %s or not registered" % [lbl, sh.resource_path, ok_sh.resource_path])
					elif ok_sh == PsxProp.ATLAS_SHADER_SURFACE:
						out.append_array(_bad_surface_shader(am as ShaderMaterial, info, lbl))
					continue
				if sh != ok_sh and not clip_ok:
					out.append("%s: atlas shader %s, expected %s" % [lbl, sh.resource_path if sh.resource_path != "" else "(code-made)", ok_sh.resource_path])
				elif ok_sh == PsxProp.ATLAS_SHADER_SURFACE:
					out.append_array(_bad_surface_shader(am as ShaderMaterial, info, lbl))
				continue
			var m := am as BaseMaterial3D
			if m == null:
				out.append("%s: no material" % lbl)
				continue
			out.append_array(_bad_surface(m, shading, lbl))
			if m.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS \
					or not (m.cull_mode == BaseMaterial3D.CULL_BACK or ((two_sided_ok or m.get_meta("psx_two_sided", false)) and m.cull_mode == BaseMaterial3D.CULL_DISABLED)):
				out.append("%s: filter %d cull %d" % [lbl, m.texture_filter, m.cull_mode])
	for c in n.get_children(true):         # internal children too (a building piece's glass panes and handles)
		out.append_array(_bad_materials(c, shading, two_sided_ok))
	return out


## Surface layers (PsxMaterialLibrary) on a pack StandardMaterial3D copy: per pixel exactly when it has a normal map
## (lit modes; else `shading`), the normal map on with the library normal_scale, the ORM map bound (G roughness,
## B metallic) for mixed materials, the library values for one-type materials, the emissive map kept.
func _bad_surface(m: BaseMaterial3D, shading: int, lbl: String) -> Array:
	var out: Array = []
	var info: Dictionary = m.get_meta(PsxMaterialLibrary.META, {})
	var lit := shading != BaseMaterial3D.SHADING_MODE_UNSHADED
	var want := BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit and PsxMaterialLibrary.per_pixel(info, "hybrid") else shading
	if m.shading_mode != want:
		out.append("%s: shading %d, expected %d" % [lbl, m.shading_mode, want])
	if info.is_empty():
		return out
	var p := PsxMaterialLibrary.params(info)
	if info.get("normal") != null and (not m.normal_enabled or m.normal_texture != info["normal"] or not is_equal_approx(m.normal_scale, p["normal_scale"])):
		out.append("%s: normal map %s scale %.3f, expected %.3f" % [lbl, m.normal_enabled, m.normal_scale, p["normal_scale"]])
	if String(info.get("single", "")) == "":
		if info.get("orm") != null and (m.roughness_texture != info["orm"] or m.roughness_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				or m.metallic_texture != info["orm"] or m.metallic_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_BLUE):
			out.append("%s: ORM map not bound (G roughness, B metallic)" % lbl)
	if not is_equal_approx(m.roughness, p["roughness"]) or not is_equal_approx(m.metallic, p["metallic"]) or not is_equal_approx(m.metallic_specular, p["specular"]):
		out.append("%s: roughness %.2f metallic %.2f specular %.2f, library %.2f %.2f %.2f" % [lbl, m.roughness, m.metallic, m.metallic_specular, p["roughness"], p["metallic"], p["specular"]])
	if info.get("emission") != null and m.emission_enabled and m.emission_texture != info["emission"]:
		out.append("%s: emissive map lost" % lbl)
	return out


## The same for the surface shaders (atlas, decal): maps bound and the library numbers in the uniforms.
func _bad_surface_shader(sm: ShaderMaterial, info: Dictionary, lbl: String) -> Array:
	var p := PsxMaterialLibrary.params(info)
	if sm.get_shader_parameter("use_normal") != true or sm.get_shader_parameter("normal_tex") != info.get("normal") \
			or not is_equal_approx(float(sm.get_shader_parameter("normal_scale")), p["normal_scale"]) \
			or sm.get_shader_parameter("orm_tex") != info.get("orm") or sm.get_shader_parameter("use_orm") != p["uses_orm"]:
		return ["%s: surface shader maps / normal_scale %s (expected %.3f)" % [lbl, sm.get_shader_parameter("normal_scale"), p["normal_scale"]]]
	return []


## A building kit: every piece in a PsxBuilding row. One static body; each ordinary piece its boxes in it (one per
## psx_collision_parts entry, else the psx_collision box); each child glass pane (psx_impact_class) a thin box;
## interactive pieces (psx_body "separate") by the interim rules: a sliding leaf (psx_interact "slide") its own
## PsxBuildingLeaf body with boxes and NO box in the static body, a tap its PsxBuildingTap body with boxes, cloth
## (psx_cloth) no collision at all; every anchor socket a PsxCableAnchor in the group; any other
## separate piece FAILS (no handler). Decals without collision and with psx_decal_threshold, pack materials (child
## meshes too; cloth and tinted awning pieces may stay double-sided, glass alpha blended), meshes shared with the GLB.
func _check_building(a: Dictionary, lines: Array[String]) -> void:
	var an := String(a["name"])
	var b := PsxBuilding.new()
	b.kit_asset = an
	b.position = Vector3(-20.0, 0, -15.0)
	root.add_child(b)
	if b.kit().is_empty():
		lines.append("FAIL %s: building kit has no Kit_* pieces (or cannot load %s)" % [an, a["glb"]])
		return
	b.add_kit_row()
	var winds := 0
	var pieces := 0; var decals := 0; var boxes := 0; var leaves := 0; var glass := 0; var cloth := 0; var fittings := 0; var taps := 0; var anchors := 0; var cranks := 0
	var bad: Array = []
	var want := BaseMaterial3D.SHADING_MODE_UNSHADED if String(a.get("lighting", "hybrid")) == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var unlit := want == BaseMaterial3D.SHADING_MODE_UNSHADED
	for p in b.pieces():
		if p.mesh != b.piece_info(p.piece)["mesh"]:
			bad.append("%s: mesh not shared with the GLB" % p.piece)
		if p is PsxBuildingDecal:
			decals += 1
			if not p.extras().has("psx_decal_threshold"):
				bad.append("%s: no psx_decal_threshold" % p.piece)
			if b.shape_of(p) != null:
				bad.append("%s: a decal with collision" % p.piece)
			var dm := p.get_active_material(0) as ShaderMaterial
			var dinfo: Dictionary = dm.get_meta(PsxMaterialLibrary.META, {}) if dm != null else {}
			var dshader := PsxBuilding.DECAL_SHADER_UNSHADED if unlit else (PsxBuilding.DECAL_SHADER_SURFACE if PsxMaterialLibrary.per_pixel(dinfo, "hybrid") else PsxBuilding.DECAL_SHADER)
			if dm == null or dm.shader != dshader:
				bad.append("%s: not the decal shader (%s)" % [p.piece, dshader.resource_path.get_file()])
			elif dshader == PsxBuilding.DECAL_SHADER_SURFACE:
				bad.append_array(_bad_surface_shader(dm, dinfo, String(p.piece)))
			continue
		pieces += 1
		var own: Node = b.piece_bodies.get(p)
		if p.own_body():
			if b.shape_of(p) != null:
				bad.append("%s: psx_body separate but a box in the static body" % p.piece)
			if p.is_slide() or p.is_hinge():
				var n := 0
				if own is PsxBuildingLeaf:
					n = own.get_children().filter(func(c): return c is CollisionShape3D).size()
					for at in (own as PsxBuildingLeaf).attachments:
						if at.get_children().filter(func(c): return c is CollisionShape3D).is_empty():
							bad.append("%s: fitting %s without boxes" % [p.piece, at.kid_name])
						fittings += 1
				if n == 0:
					bad.append("%s: %s leaf without its own body and boxes" % [p.piece, "hinged" if p.is_hinge() else "sliding"])
				else:
					leaves += 1
			elif p.is_tap():
				if not own is PsxBuildingTap or own.get_children().filter(func(c): return c is CollisionShape3D).is_empty():
					bad.append("%s: tap without its own body and boxes" % p.piece)
				else:
					taps += 1
			elif p.is_cloth():
				var solid := p.find_children("*", "CollisionObject3D", true, false).filter(func(x): return not (x is Area3D and (x as Area3D).collision_layer == 0))
				if own != null or not solid.is_empty():
					bad.append("%s: cloth must have no collision" % p.piece)
				# in the shared wind and parting when pushed (PsxClothWind, batch 7d)
				# QA re-export: a rod with 3 panel children (psx_cloth "chain"): every panel sways and parts
				var cloths: Array = p.kids().filter(func(k): return String(k.name).contains("Panel"))
				if cloths.is_empty():
					cloths = [p]
				var cw := _cloth_wind(cloths[0])
				# physics QA run B: each panel a cloth chain (PsxClothChain, pushed away) + the wind sway (not partable)
				var chained := cloths.all(func(k): return k != p and (k as Node).get_children(true).any(func(c): return c is PsxClothChain))
				if cw == null or cw.kind != "noren" or not (cw.partable or chained) or not cloths.all(func(k): return _sways(k)):
					bad.append("%s: cloth not in the wind (PsxClothWind noren + PsxClothChain per panel, a swaying material)" % p.piece)
				cloth += 1
			else:
				bad.append("%s: psx_body separate without a handler (no collision)" % p.piece)
		else:
			var want_n := p.boxes().size() + p.kid_boxes().size()
			var got := b.shapes_of(p).size()
			if got == 0:
				bad.append("%s: no psx_collision box" % p.piece)
			elif got != want_n:
				bad.append("%s: %d boxes, expected %d (parts + child boxes)" % [p.piece, got, want_n])
			else:
				boxes += got
			if p.crank_kid() != "":                  # step 10a: the awning crank rod has its own body
				if not own is PsxBuildingCrank or own.get_children().filter(func(c): return c is CollisionShape3D).is_empty():
					bad.append("%s: crank without its own body and box" % p.piece)
				else:
					cranks += 1
		# every child glass pane (psx_impact_class): a thin box (static body or the leaf's body)
		var panes := 0
		for kd in p.kid_infos():
			if (kd["extras"] as Dictionary).has("psx_impact_class"):
				panes += 1
		var gl := b.glass_of(p)
		if gl.size() != panes:
			bad.append("%s: %d glass panes, %d glass boxes" % [p.piece, panes, gl.size()])
		for cs in gl:
			var sz := (cs.shape as BoxShape3D).size
			if String(cs.get_meta("psx_impact_class")) == "padlock":
				continue                             # a padlock, not a pane (its box has a pick margin)
			if minf(sz.x, minf(sz.y, sz.z)) > 0.02:
				bad.append("%s: glass box %s not thin" % [p.piece, sz])
		glass += gl.size()
		# every SOCKET_anchor* socket: a PsxCableAnchor in the group psx_cable_anchors
		var want_a := (b.piece_info(p.piece).get("sockets", []) as Array).filter(func(sk): return String(sk["kind"]) == "anchor").size()
		if p.anchors().size() != want_a or not p.anchors().all(func(an_): return an_.is_in_group(PsxCableAnchor.GROUP)):
			bad.append("%s: %d anchor sockets, %d cable anchors" % [p.piece, want_a, p.anchors().size()])
		anchors += p.anchors().size()
		# every psx_wind child mesh (the awning valance) sways in the shared wind (PsxClothWind, batch 7d)
		for k in p.kids():
			if bool(PsxProp.extra(k, "psx_wind", false)) or bool((b.piece_info(p.piece).get("children", []) as Array).any(func(kd): return String(kd["name"]) == String(k.name) and bool(kd["extras"].get("psx_wind", false)))):
				var kw := _cloth_wind(k)
				if kw == null or kw.kind != "valance" or not _sways(k) or (k.get_instance_shader_parameter("wind_span") as Vector4).x != 1.0:
					bad.append("%s/%s: psx_wind child not in the wind (PsxClothWind valance, mode 1)" % [p.piece, k.name])
				else:
					winds += 1
		bad.append_array(_bad_materials(p, want, p.is_cloth() or p.is_tinted()))   # cloth, awning canvas + valance: double-sided
	var bodies := b.find_children("*", "CollisionObject3D", true, false)
	if bodies.size() != 1 + leaves + fittings + taps + cranks:
		bad.append("%d collision objects, expected one StaticBody3D + %d leaf bodies + %d fitting bodies + %d tap bodies + %d crank bodies" % [bodies.size(), leaves, fittings, taps, cranks])
	if bad.is_empty():
		lines.append("PASS %s: building kit, %d pieces -> %d boxes in one static body (%d glass / impact), %d leaves (sliding or hinged) with own body, %d fitting bodies, %d taps with own body, %d awning cranks with own body, %d cable anchors, %d cloth without collision (in the wind, parting), %d valances in the wind, %d decals (thresholds, no collision), materials, shared meshes" % [an, pieces, boxes, glass, leaves, fittings, taps, cranks, anchors, cloth, winds, decals])
	else:
		lines.append("FAIL %s: building %s" % [an, bad])


func _cloth_wind(n: Node) -> PsxClothWind:
	for c in n.get_children(true):
		if c is PsxClothWind:
			return c
	return null


## A mesh with a surface in the shared wind (PsxWind.sways, registered).
func _sways(mi: MeshInstance3D) -> bool:
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if PsxWind.sways(m) and PsxWind.materials().has(m):
			return true
	return false


## The 7d behaviour classes (batch 7d): PsxSoftSack, PsxDrape, PsxUmbrella, PsxHose, and assets with collision parts
## (the drain grate). Returns the number of FAIL lines. Called with the prop resting on the floor.
func _check_7d(a: Dictionary, p: PsxProp, lines: Array[String]) -> int:
	var n := String(a["name"])
	var bad: Array = []
	var what := ""
	if String(p.collision_info.get("shape", "")) == "parts" and p.container == null:
		var want := int(p.collision_info.get("count", 0))
		var got := p.get_children().filter(func(c): return c is CollisionShape3D).size()
		if got != want or want == 0:
			bad.append("%d collision parts, %d boxes" % [want, got])
		what += "%d collision parts (boxes), " % got
	if p is PsxSoftSack:
		var sk := p as PsxSoftSack
		var uv2 = sk.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] if sk.skin != null else null
		if sk.skin == null or uv2 == null:
			bad.append("sack: no skin mesh with the UV2 soft map")
		if sk.knot == null or (sk.knot.get_instance_shader_parameter("wind_span") as Vector4).x != 3.0 or not _sways(sk.knot):
			bad.append("sack: no knot in the wind (psx_wind / psx_hold node, mode 3)")
		elif not (sk.knot.global_transform * sk.knot.mesh.get_aabb().grow(0.02)).has_point(sk.hang_point()):
			bad.append("sack: the hang point %s is not at the knot" % sk.hang_point())
		if sk.bail == null:
			bad.append("sack: not held by the knot (no hang)")
		what += "soft sack (skin dents, held by the knot %s, ears in the wind), " % sk.hang_local
	if p is PsxDrape:
		var dp := p as PsxDrape
		dp.drape()
		if dp.mesh_node == null or dp.grid_x.size() < 2 or dp.grid_z.size() < 2:
			bad.append("drape: no mesh or sample grid")
		elif dp.max_drop_now() > 0.002:
			bad.append("drape: bent %.3f m lying on the flat floor" % dp.max_drop_now())
		what += "drape (%d x %d height samples, flat on the floor), " % [dp.grid_x.size(), dp.grid_z.size()]
	if p is PsxUmbrella:
		var u := p as PsxUmbrella
		var sz0 := (u._shape.shape as BoxShape3D).size if u._shape != null and u._shape.shape is BoxShape3D else Vector3.ZERO
		u.use_held(null)
		var sz1 := (u._shape.shape as BoxShape3D).size if u._shape != null and u._shape.shape is BoxShape3D else Vector3.ZERO
		var opened := u.is_open and u.open_node.visible and not u.folded_node.visible
		u.use_held(null)
		if u.folded_node == null or u.open_node == null or not opened or u.is_open or sz1.x <= sz0.x or u.drag_area <= 0.0 or not u.is_tool():
			bad.append("umbrella: forms %s / %s, opens %s, box %s -> %s, drag area %.2f, tool %s" % [u.folded_node, u.open_node, opened, sz0, sz1, u.drag_area, u.is_tool()])
		what += "umbrella (swaps folded / open, box %s -> %s, drag %.2f m^2, tool), " % [sz0, sz1, u.drag_area]
	if p is PsxHose:
		var h := p as PsxHose
		if h.coil == null or h.nozzle_node == null or h.segment_node == null or h.hose_length <= 0.0 or h.part_role(h.nozzle_node) != "grab":
			bad.append("hose: coil %s, nozzle %s, segment %s, length %.1f" % [h.coil, h.nozzle_node, h.segment_node, h.hose_length])
		else:
			var nz := h.uncoil()
			for f in 3:
				await physics_frame
			var segs := h.cable.bodies.size() if h.cable != null else 0
			if nz == null or segs != int(h.preset.f("hose_segments")):
				bad.append("hose: uncoiled into %d segments" % segs)
			h.coil_back()
			await physics_frame
			if h.uncoiled or not h.coil.visible:
				bad.append("hose: did not coil back")
			what += "hose %.0f m (uncoils into %d physical segments, coils back), " % [h.hose_length, segs]
	if what == "":
		return 0
	if bad.is_empty():
		lines.append("PASS %s: %s" % [n, what.trim_suffix(", ")])
		return 0
	lines.append("FAIL %s: 7d %s" % [n, bad])
	return 1


## A fixture: a static PsxFixture, no RigidBody3D, one box per psx_collision_parts entry (else the psx_collision
## box), pack materials, a grid footprint. Returns the number of FAIL lines.
func _check_pole(a: Dictionary, at: Vector3, lines: Array[String]) -> int:
	var an := String(a["name"])
	var signs: Array = [PsxPoleSign.make(1.5, 0, 0), PsxPoleSign.make(3.0, 90, 1), PsxPoleSign.make(4.5, 180, 0), PsxPoleSign.make(6.0, -90, 1)]
	var p := PsxKit.pole(a, {"crossarms": 3, "insulators_per_arm": 6, "side_anchors": PackedFloat32Array([3.0, 4.0, 5.0, 6.0]),
		"sign_mounts": signs, "sleeve": true, "plate": true, "step_bolts": true})
	p.position = at
	root.add_child(p)
	await physics_frame
	var bad: Array = []
	var mods: Dictionary = p.kit.get("modules", {})
	for k in ["shaft_concrete", "shaft_wood", "shaft_steel", "sleeve", "number_plate", "step_bolt", "crossarm", "insulator", "side_anchor", "sign", "sign_strap"]:
		if not mods.has(k):
			bad.append("no module %s (psx_module%s)" % [k, " shaft + psx_shaft" if k.begins_with("shaft_") else ""])
	for k in mods:
		var ex: Dictionary = mods[k]["extras"]
		if str(ex.get("psx_kit")) != "pole":
			bad.append("%s: psx_kit is not \"pole\"" % mods[k]["name"])
		if String(k).begins_with("shaft_") and (not ex.get("psx_shaft_r") is Array or ex.get("psx_shaft_h") == null):
			bad.append("%s: no psx_shaft_r / psx_shaft_h" % mods[k]["name"])
		if (k == "crossarm" or k == "sign") and PsxBuildingPiece.box_of(ex, "x").is_empty():
			bad.append("%s: no psx_collision box" % mods[k]["name"])
		if (k == "insulator" or k == "side_anchor") and not (mods[k]["sockets"] as Array).any(func(s): return String(s["kind"]) == "anchor"):
			bad.append("%s: no SOCKET_anchor (psx_anchor)" % mods[k]["name"])
		if k == "sign" and int(ex.get("psx_cells", 0)) < 2:
			bad.append("%s: no psx_cells" % mods[k]["name"])
	var n_anc := p.anchors().filter(func(x): return x.is_in_group(PsxCableAnchor.GROUP)).size()
	if mods.has("insulator") and mods.has("side_anchor") and n_anc != 3 * 6 + 4:
		bad.append("%d cable anchors, expected 22" % n_anc)
	var shapes: Array = [] if p.body == null else p.body.get_children().filter(func(c): return c is CollisionShape3D)
	var want_shapes := 1 + (3 if mods.has("crossarm") else 0) + (4 if mods.has("sign") else 0)
	if shapes.size() != want_shapes or shapes.is_empty() or not shapes[0].shape is CylinderShape3D:
		bad.append("%d shapes in the static body, expected %d (cylinder first)" % [shapes.size(), want_shapes])
	if not p.find_children("*", "RigidBody3D", true, false).is_empty():
		bad.append("a RigidBody3D in a pole")
	var want := BaseMaterial3D.SHADING_MODE_UNSHADED if String(a.get("lighting", "hybrid")) == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	bad.append_array(_bad_materials(p, want))
	p.queue_free()
	if bad.is_empty():
		lines.append("PASS %s: pole kit, %d modules; full PsxPole: %d parts, %d cable anchors, static body %d shapes, sign cells, materials" % [an, mods.size(),
			p.find_children("*", "MeshInstance3D", true, false).size(), n_anc, shapes.size()])
		return 0
	lines.append("FAIL %s: pole %s" % [an, bad])
	return 1


func _check_fixture(a: Dictionary, at: Vector3, lines: Array[String]) -> int:
	var an := String(a["name"])
	var f := PsxKit.fixture(a)
	f.position = at
	root.add_child(f)
	await physics_frame
	var bad: Array = []
	var want_n := 0
	for mi in f.visual.find_children("*", "MeshInstance3D", true, false):
		if f.under_part(mi):
			continue                           # in its moving part's body (the fridge door glass)
		want_n += PsxFixture.node_boxes(mi).size()
	if not f.find_children("*", "RigidBody3D", true, false).filter(func(x): return not x is PsxFixturePart and not x.get_parent() is PsxLanes).is_empty():
		bad.append("a RigidBody3D in a fixture (other than its moving parts and lane stock)")
	for fp in f.parts:
		if not fp.freeze or fp.freeze_mode != RigidBody3D.FREEZE_MODE_KINEMATIC or fp.boxes_count() == 0:
			bad.append("part %s: not a frozen kinematic body with a box" % fp.node.name)
	if f.visual.find_children("*", "", true, false).any(func(x): return x.has_meta("extras") and x.get_meta("extras") is Dictionary and (x.get_meta("extras") as Dictionary).has("psx_tube")) and f.lights.is_empty():
		bad.append("psx_tube meshes but no SOCKET_light (psx_light omni)")
	for t in f.tubes:
		if (t["materials"] as Array).is_empty():
			bad.append("tube %s: no emissive material" % t["mesh"].name)
	if want_n == 0:
		bad.append("no psx_collision in the glTF extras")
	elif f.boxes().size() != want_n:
		bad.append("%d boxes, expected %d" % [f.boxes().size(), want_n])
	if f.grid_footprint == Vector2.ZERO:
		bad.append("no grid_footprint in the manifest")
	bad.append_array(await _bad_7e_fixture(f))
	var want := BaseMaterial3D.SHADING_MODE_UNSHADED if String(a.get("lighting", "hybrid")) == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	bad.append_array(_bad_materials(f.visual, want))
	f.queue_free()
	if bad.is_empty():
		lines.append("PASS %s: fixture, static body (no RigidBody3D but %d part bodies), %d boxes (collision parts), footprint %s, materials, %d lights, %d tubes" % [an, f.parts.size(), want_n, f.grid_footprint, f.lights.size(), f.tubes.size()])
		if f.lanes != null or f.door() != null or not f.glows.is_empty():
			lines.append("PASS %s: %d lane items frozen behind the door, %d holders, self-closing door with %d pane boxes, %d strip lights, %d power glows" % [an, f.lanes.items.size() if f.lanes != null else 0, f.holders.size(), f.door().panes.size() if f.door() != null else 0, f.light_kinds.count("strip"), f.glows.size()])
		return 0
	lines.append("FAIL %s: fixture %s" % [an, bad])
	return 1


## A vehicle (PsxVehicle): standing on its wheels, its parts turning in place (see the header). Returns the failures.
func _check_vehicle(a: Dictionary, at: Vector3, lines: Array[String]) -> int:
	var n := String(a["name"])
	var f := 0
	var p := PsxKit.prop(a)
	root.add_child(p)
	p.global_transform = Transform3D(Basis(), at + Vector3(0, 0.01, 0))
	var v := p.vehicle
	var bad: Array = []
	if not p.closed_parts().is_empty() or not p.parts_with_role("caster").is_empty() or not p.parts_with_role("swivel").is_empty():
		bad.append("loose / openable parts %s" % p.closed_parts().map(func(x: Node) -> String: return String(x.name)))
	if v.wheels.is_empty():
		bad.append("no wheels (psx_spin + psx_wheel_r)")
	if v.grips.is_empty():
		bad.append("no SOCKET_grip")
	if not is_equal_approx(p.mass, float(PsxProp.extra(v.root_node, "psx_mass", p.mass))):
		bad.append("mass %.1f, psx_mass %s" % [p.mass, PsxProp.extra(v.root_node, "psx_mass", "-")])
	if v.basket != null and p.container == null:
		bad.append("psx_container without a PsxContainer")
	if bad.is_empty():
		lines.append("PASS %s: vehicle %s: %d wheels, %d castors, %d grip sockets, mass %.1f kg, no loose parts" % [n, v.kind, v.wheels.size(), v.castors.size(), v.grips.size(), p.mass])
	else:
		lines.append("FAIL %s: vehicle %s" % [n, bad]); f += 1
	for k in 240:
		await physics_frame
	var y := p.global_position.y - at.y
	var stand := ""
	var ok := y > -0.01
	if v.kickstand != null:
		var lean := rad_to_deg(v.roll()) * -v._stand_side()
		var want := float(PsxProp.extra(v.root_node, "psx_parked_lean_deg", 5.0))
		ok = ok and v.is_parked() and absf(lean - want) < 1.0
		stand = ", on its kickstand leaning %.2f deg toward it (psx_parked_lean_deg %.1f)" % [lean, want]
	else:
		ok = ok and v.tilt_deg() < 1.0
		stand = ", upright (tilt %.2f deg)" % v.tilt_deg()
	var wheels_down := v.wheels.all(func(w: Dictionary) -> bool: return w["contact"]) or p.sleeping
	if ok and wheels_down:
		lines.append("PASS %s: stands on its wheels, y %.4f (not through the floor)%s" % [n, y, stand])
	else:
		lines.append("FAIL %s: does not stand on its wheels: y %.4f%s, wheels down %s" % [n, y, stand, wheels_down]); f += 1
	# roll it: the wheels spin, swivel castors swivel, pivots stay
	var pivots := {}
	for c in v.castors:
		pivots[c] = c.position
	var rolled0 := v.rolled_of(0)
	# a stand-in for the player's hands: grab the grip, walk 1 m forward, then pull 1 m back (swivels flip)
	var hands := Node3D.new()
	root.add_child(hands)
	var fwd := v._forward()
	hands.global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), Vector3.ZERO)
	var off := v.grip_target(hands) - hands.global_position
	hands.global_position = v.grip_point() - Vector3(off.x, 0, off.z)
	v.grab(hands)
	for k in 120:
		hands.global_position += fwd * (1.0 if k < 60 else -1.0) / 60.0
		await physics_frame
	v.release()
	hands.queue_free()
	var rolled := v.rolled_of(0) - rolled0
	var sw := 0.0
	var fixed_turned := false
	var moved_pivot := false
	for c in v.castors:
		if String(PsxProp.extra(c, "psx_castor", "")) == "swivel":
			sw = maxf(sw, absf(PsxVehicle.swivel_of(c)))
		elif not c.transform.basis.is_equal_approx((v._rest[c] as Transform3D).basis):
			fixed_turned = true
		if not c.position.is_equal_approx(pivots[c]):
			moved_pivot = true
	var swivel_ok := v.castors.is_empty() or (sw > deg_to_rad(5.0) and not fixed_turned)
	if rolled > 0.2 and swivel_ok and not moved_pivot:
		lines.append("PASS %s: rolled: wheels spin (%.2f m, %.0f deg)%s" % [n, rolled, rad_to_deg(rolled / float(v.wheels[0]["r"])),
			"" if v.castors.is_empty() else ", swivel castors swivel %.0f deg in place, fixed castors fixed" % rad_to_deg(sw)])
	else:
		lines.append("FAIL %s: rolled %.2f m: castors swivel %.0f deg, fixed turned %s, pivot moved %s" % [n, rolled, rad_to_deg(sw), fixed_turned, moved_pivot]); f += 1
	if v.fork != null:
		var b0 := v.fork.global_basis
		var ax := (b0 * (v._axis[v.fork] as Vector3)).normalized()
		v.set_steer(30.0)
		var ang := rad_to_deg(b0.x.normalized().signed_angle_to(v.fork.global_basis.x.normalized(), ax))
		var axis_kept := (v.fork.global_basis * (v._axis[v.fork] as Vector3)).normalized().is_equal_approx(ax)
		v.set_steer(1000.0)
		var hi := v.steer_deg
		v.set_steer(-1000.0)
		var lo := v.steer_deg
		v.set_steer(0.0)
		if absf(absf(ang) - 30.0) < 0.5 and axis_kept and is_equal_approx(hi, v.steer_max) and is_equal_approx(lo, v.steer_min):
			lines.append("PASS %s: the fork steers about its own axis (30 deg turns it %.1f deg), stops at %.0f / %.0f" % [n, ang, lo, hi])
		else:
			lines.append("FAIL %s: fork steer %.1f deg (axis kept %s), limits %.0f / %.0f" % [n, ang, axis_kept, lo, hi]); f += 1
	if v.handle != null:
		var top0 := v.grips[0].global_position if not v.grips.is_empty() else v.handle.global_position
		v.fold(true)
		for k in 60:
			await physics_frame
		var top1 := v.grips[0].global_position if not v.grips.is_empty() else v.handle.global_position
		var folded := v.is_folded() and top1.y < top0.y - 0.5
		v.fold(false)
		for k in 60:
			await physics_frame
		if folded and v.fold_deg == 0.0 and v.handle.position.is_equal_approx((v._rest[v.handle] as Transform3D).origin):
			lines.append("PASS %s: the handle folds in place to %.0f deg (grip %.2f -> %.2f m) and back" % [n, v.fold_max, top0.y - at.y, top1.y - at.y])
		else:
			lines.append("FAIL %s: handle fold (folded %s, back %.0f deg)" % [n, folded, v.fold_deg]); f += 1
	if v.kickstand != null:
		v.put_stand(true)
		for k in 30:
			await physics_frame
		var down := v.is_parked()
		v.put_stand(false)
		for k in 30:
			await physics_frame
		var up := is_equal_approx(v.stand_deg, v.stand_max)
		if down and up and v.bell != null:
			lines.append("PASS %s: kickstand down / up (0 / %.0f deg), bell present" % [n, v.stand_max])
		else:
			lines.append("FAIL %s: kickstand down %s up %s, bell %s" % [n, down, up, v.bell != null]); f += 1
	p.queue_free()
	return f


## Batch 7e fixture extras (the drinks fridge; any fixture with them): lane sockets all stocked with frozen,
## look-only props of manifest families; a self-closing door with a pane box per psx_impact_class mesh under it; a
## strip light per psx_light "strip" mesh (its psx_flicker_preset file exists); power-consumer glows; holders for
## psx_container nodes. Returns the problems.
func _bad_7e_fixture(f: PsxFixture) -> Array:
	var bad: Array = []
	await physics_frame                      # the lanes stock at the end of the first frame
	var socks := PsxLanes.sockets_of(f)
	if not socks.is_empty():
		if f.lanes == null:
			bad.append("lane sockets but no PsxLanes")
		else:
			var missing := {}
			for s in socks:
				if (PsxLanes.family_asset(String(s["family"]))[0] as Dictionary).is_empty():
					missing[s["family"]] = true
			if not missing.is_empty():
				bad.append("lane families not in the manifest: %s" % missing.keys())
			var inl := f.lanes.in_lanes()
			if inl.size() != socks.size():
				bad.append("%d lane items, expected %d" % [inl.size(), socks.size()])
			if f.door() != null and not inl.all(func(p): return p.freeze and not p.interactive):
				bad.append("lane items not frozen / look-only behind the closed door")
	var strips := 0
	var containers := 0
	var panes := 0
	var consumer := false
	for n in f.visual.find_children("*", "Node3D", true, false):
		var e = n.get_meta("extras", {})
		if not e is Dictionary:
			continue
		if String(e.get("psx_light", "")) == "strip":
			strips += 1
			var pn := String(e.get("psx_flicker_preset", ""))
			if pn != "" and not ResourceLoader.exists("res://psx/presets/%s.tres" % pn):
				bad.append("strip light %s: no preset res://psx/presets/%s.tres" % [n.name, pn])
		if bool(e.get("psx_container", false)):
			containers += 1
		if e.has("psx_impact_class") and f.under_part(n):
			panes += 1
		if bool(e.get("psx_power_consumer", false)):
			consumer = true
	if f.light_kinds.count("strip") != strips:
		bad.append("%d strip lights, expected %d" % [f.light_kinds.count("strip"), strips])
	if f.holders.filter(func(h): return h.kind == "basket").size() != containers:
		bad.append("%d basket holders, expected %d (psx_container)" % [f.holders.size(), containers])
	var have := 0
	for p in f.parts:
		have += p.panes.size()
		if p.self_close and p.kind != "hinge":
			bad.append("psx_self_close on a %s part" % p.kind)
	if have != panes:
		bad.append("%d pane boxes, expected %d (psx_impact_class under a part)" % [have, panes])
	if consumer and f.glows.is_empty() and f.visual.find_children("*", "MeshInstance3D", true, false).any(func(m): return _emissive(m)):
		bad.append("psx_power_consumer with emissive materials but no glow copies")
	return bad


func _emissive(m: MeshInstance3D) -> bool:
	for s in m.mesh.get_surface_count():
		var mat := m.get_active_material(s) as BaseMaterial3D
		if mat != null and mat.emission_enabled:
			return true
	return false


## A counter kit (manifest kit "counter", PsxCounter): a run of every module in GLB order; each module has a
## psx_chain_end socket, stands exactly on the previous one, its boxes are its collision parts (rot_z turned) and
## its baskets' parts, a holder per basket, no RigidBody3D, pack materials. Returns the failures.
func _check_counter(a: Dictionary, at: Vector3, lines: Array[String]) -> int:
	var an := String(a["name"])
	var names := PsxCounter.module_names(an)
	var bad: Array = []
	if names.is_empty():
		lines.append("FAIL %s: counter kit without module roots (psx_kit \"counter\")" % an)
		return 1
	var c := PsxKit.counter(a, names)
	c.position = at
	root.add_child(c)
	await physics_frame
	var want_boxes := 0
	var want_holders := 0
	var turned := 0
	for i in c.fixtures.size():
		var f := c.fixtures[i]
		var has_end := false
		for n in f.visual.find_children("*", "Node3D", true, false):
			var e = n.get_meta("extras", {})
			if e is Dictionary and bool((e as Dictionary).get("psx_chain_end", false)):
				has_end = true
			if e is Dictionary and bool((e as Dictionary).get("psx_container", false)):
				want_holders += 1
		if not has_end:
			bad.append("%s: no psx_chain_end socket" % f.root_node)
		for mi in f.visual.find_children("*", "MeshInstance3D", true, false):
			for b in PsxFixture.node_boxes(mi):
				want_boxes += 1
				if b.has("rot_z"):
					turned += 1
		if i > 0:
			var d := c.chain_xf(i - 1).origin.distance_to(f.transform.origin)
			if d > 1e-5:
				bad.append("%s: %.5f m off the previous SOCKET_end" % [f.root_node, d])
	if c.boxes().size() != want_boxes:
		bad.append("%d boxes, expected %d" % [c.boxes().size(), want_boxes])
	var got_turned := c.boxes().filter(func(cs): return absf(cs.transform.basis.x.y) < 1e-4 and absf(cs.transform.basis.x.z) > 0.01).size()
	if got_turned != turned:
		bad.append("%d turned boxes, expected %d (rot_z)" % [got_turned, turned])
	if c.holders().size() != want_holders:
		bad.append("%d holders, expected %d" % [c.holders().size(), want_holders])
	if not c.find_children("*", "RigidBody3D", true, false).is_empty():
		bad.append("a RigidBody3D in the counter")
	var want := BaseMaterial3D.SHADING_MODE_UNSHADED if String(a.get("lighting", "hybrid")) == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	for f in c.fixtures:
		bad.append_array(_bad_materials(f.visual, want))
	c.queue_free()
	if bad.is_empty():
		lines.append("PASS %s: counter run of %d modules (%s) chained through SOCKET_end, %d boxes (%d turned), %d basket holders, static, materials" % [an, names.size(), ", ".join(names), want_boxes, turned, want_holders])
		return 0
	lines.append("FAIL %s: counter %s" % [an, bad])
	return 1


## The cash register (PsxRegister): the drawer slides to its open limit and back, its boxes with it; a holder per
## psx_compartment_boxes entry; the body and drawer boxes from their collision parts; the screens have own glow
## copies (psx_power_consumer) that go dark without power; liftable up to carry_max. Returns the failures.
func _check_register(a: Dictionary, p: PsxProp, lines: Array[String]) -> int:
	var r := p.register
	var bad: Array = []
	if r.drawer == null:
		bad.append("no drawer (psx_interact slide)")
	else:
		var d0 := r.drawer.position
		r.set_open(true)
		for f in int(ceil(absf(r.open_at - r.shut_at) / r.settings().f("drawer_speed") * 60.0)) + 4:
			await physics_frame
		var moved := r.drawer.position.distance_to(d0)
		if absf(moved - absf(r.open_at - r.shut_at)) > 0.001:
			bad.append("drawer moved %.4f m, expected %.4f" % [moved, absf(r.open_at - r.shut_at)])
		r.set_open(false, true)
		if r.drawer.position.distance_to(d0) > 0.001:
			bad.append("drawer did not shut")
		var comp := PsxCrate.parts_of(PsxProp.extra(r.drawer, "psx_compartment_boxes", []))
		if r.compartments.size() != comp.size() or comp.is_empty():
			bad.append("%d compartments, expected %d" % [r.compartments.size(), comp.size()])
	var shapes := p.get_children().filter(func(x): return x is CollisionShape3D).size()
	var body := PsxProp.node_with(p.visual, "psx_shop_hook")
	var want := PsxFixture.parts_boxes(PsxProp.extra(body, "psx_collision_parts", [])).size()
	if r.drawer != null:
		want += PsxFixture.parts_boxes(PsxProp.extra(r.drawer, "psx_collision_parts", [])).size()
	if want > 0 and shapes != want:
		bad.append("%d boxes, expected %d (body + drawer collision parts)" % [shapes, want])
	if PsxProp.node_with(p.visual, "psx_power_consumer") != null:
		if r.glows.is_empty():
			bad.append("psx_power_consumer but no glow copies")
		elif r.glow() <= 0.0:
			bad.append("screens dark while powered")
	if not PsxPlayer.carryable(p):
		bad.append("not liftable (mass %.1f, carry_max %.1f)" % [p.mass, p.carry_max()])
	p.queue_free()
	if bad.is_empty():
		lines.append("PASS %s: register drawer slides %.2f m and back, %d compartments, %d boxes, screens glow %.2f, liftable %.0f kg" % [a["name"], absf(r.open_at - r.shut_at), r.compartments.size(), shapes, r.glow(), p.mass])
		return 0
	lines.append("FAIL %s: register %s" % [a["name"], bad])
	return 1
