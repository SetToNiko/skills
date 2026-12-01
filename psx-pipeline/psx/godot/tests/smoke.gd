extends SceneTree
## Smoke test of the asset pack (psx-pipeline). Headless:
##   godot --headless --path <project> -s res://tests/smoke.gd
## For each asset in the manifest: it loads, it has a collision shape from the glTF extras,
## its materials have the pack settings, and it settles on the floor after a drop from 1 m.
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
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(50, 0.2, 50)
	cs.shape = bs; cs.position = Vector3(0, -0.1, 0); ground.add_child(cs)
	root.add_child(ground)
	var props: Array = []
	var i := 0
	for a in assets:
		var ps := load(String(a["glb"])) as PackedScene
		if ps == null:
			lines.append("FAIL %s: cannot load %s" % [a["name"], a["glb"]]); fails += 1
			continue
		var p := PsxKit.prop(a)
		root.add_child(p)
		p.position = Vector3(i * 1.0, 1.0, 0)
		p.rotation = Vector3(0.7, 0.3, 0.5)
		props.append([a, p])
		i += 1
		if p.collision_info.is_empty():
			lines.append("FAIL %s: no psx_collision in the glTF extras" % a["name"]); fails += 1
		else:
			lines.append("PASS %s: collision %s" % [a["name"], p.collision_info])
		var want := BaseMaterial3D.SHADING_MODE_UNSHADED if String(a.get("lighting", "hybrid")) == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
		var bad := _bad_materials(p.visual, want)
		if bad.is_empty():
			lines.append("PASS %s: materials (shading %d, Nearest Mipmap, cull back)" % [a["name"], want])
		else:
			lines.append("FAIL %s: materials %s" % [a["name"], bad]); fails += 1
	for f in SETTLE_FRAMES:
		await physics_frame
	for pair in props:
		var a: Dictionary = pair[0]; var p: PsxProp = pair[1]
		var y := p.global_position.y
		if y < -0.05:
			lines.append("FAIL %s: fell through the floor (y %.3f)" % [a["name"], y]); fails += 1
		elif not p.sleeping and p.linear_velocity.length() > 0.05:
			lines.append("FAIL %s: did not settle in %d frames (speed %.3f m/s)" % [a["name"], SETTLE_FRAMES, p.linear_velocity.length()]); fails += 1
		else:
			lines.append("PASS %s: settled at y %.3f" % [a["name"], y])
	# Moving parts: open each asset that has one (PsxProp.open_part). A detached part must land and settle.
	var x := -3.0
	for a in assets:
		var p := PsxKit.prop(a)
		root.add_child(p)
		p.position = Vector3(x, 0.0, 3.0)
		x -= 1.0
		for f in 2:
			await physics_frame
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


func _bad_materials(n: Node, shading: int) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m == null:
				out.append("%s/%d: no material" % [mi.name, s])
			elif m.shading_mode != shading or m.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS or m.cull_mode != BaseMaterial3D.CULL_BACK:
				out.append("%s/%d: shading %d filter %d cull %d" % [mi.name, s, m.shading_mode, m.texture_filter, m.cull_mode])
	for c in n.get_children():
		out.append_array(_bad_materials(c, shading))
	return out
