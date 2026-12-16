extends SceneTree
## PsxPole test (psx-pipeline, pole kit, step 5). Headless:
##   godot --headless --path <project> -s res://tests/pole_test.gd [-- --synthetic]
## Uses the manifest's pole kit (kit "pole", utility_pole GLB) when there is one, else (or with --synthetic) a
## synthetic module set built in code that follows the contract of modular/xl/utility_pole/job/plan.json (same module
## names, extras and pivots; boxes and cylinders as meshes). Expected values come from the kit's extras
## (psx_shaft_r, psx_shaft_h, psx_insulator_span, psx_cells) and the agreed numbers (0.6 m arms, bolts from 2.5 m
## every 0.45 m alternating +-90 deg), so the same checks run on the real GLB without changes.
## Checks: assembly counts (arms, insulators, side brackets, sleeve, bolts, signs, straps), crossarm and bolt
## heights, insulator spread, anchors in the group with their names and socket positions, surface modules on the
## tapered shaft (pivot and back within 5 mm), strap radius = shaft radius at its height (+ band), sign cell
## offsets, materials, the static body (cylinder + boxes; nothing loose), the player blocked by the shaft, grid and
## rotation snapping, rebuild on a setting change, no process.

const PoleTestKit := preload("res://tests/pole_test_kit.gd")
const O := Vector3(37.25, 0.0, -21.5)        # away from the world origin, on the 0.25 m grid
const EPS := 0.005
var fails := 0
var real := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _run() -> void:
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new(); var gbs := BoxShape3D.new(); gbs.size = Vector3(60, 0.2, 60)
	gcs.shape = gbs; gcs.position = Vector3(0, -0.1, 0); ground.add_child(gcs)
	ground.position = O
	root.add_child(ground)
	var ks: PackedScene = null
	real = not PsxPole.manifest_asset().is_empty() and not "--synthetic" in OS.get_cmdline_user_args()
	if not real:
		ks = PoleTestKit.make()
	print("pole kit: %s" % ("the manifest GLB (%s)" % PsxPole.manifest_asset()["glb"] if real else "SYNTHETIC module set (contract of utility_pole plan.json; no GLB yet)"))

	# 1. the multi pole: concrete, 1 arm x 3 insulators, 1 side anchor, sleeve, plate, bolts, 2 signs
	var p := _pole(ks, "MultiPole", O, {"shaft": "concrete", "crossarms": 1, "insulators_per_arm": 3,
		"side_anchors": PackedFloat32Array([5.0]), "side_anchor_angle": 90.0,
		"sign_mounts": [PsxPoleSign.make(2.0, 0.0, 0), PsxPoleSign.make(3.4, 0.0, 1)]})
	await process_frame
	if p.module_info("shaft").is_empty():
		_check(false, "the kit has no shaft module: nothing built")
		_finish()
		return
	var hh := p.shaft_height()
	var st := p.settings()
	var r_ex = p.module_info("shaft")["extras"].get("psx_shaft_r")
	_check(r_ex is Array and hh > 0.0, "shaft extras: psx_shaft_r %s, psx_shaft_h %.2f" % [r_ex, hh])
	_check(absf(p.shaft_radius(hh / 2.0) - (float(r_ex[0]) + float(r_ex[1])) / 2.0) < 1e-4,
		"linear taper: radius %.4f at the base, %.4f at half height, %.4f at the top" % [p.shaft_radius(0), p.shaft_radius(hh / 2.0), p.shaft_radius(hh)])
	var want_bolts := _bolts_expected(hh, 1, st)
	var sl_h: float = (p.module_info("sleeve")["aabb"] as AABB).size.y
	var want_sl := ceili(st.sleeve_height / sl_h - 0.001)
	_counts(p, "multi", 1, 3, 1, want_sl, 1, want_bolts.size(), 2)
	var arm_y: float = (p.parts("crossarm")[0] as Node3D).position.y
	_check(absf(arm_y - (hh - st.crossarm_top)) < 1e-4, "crossarm at %.2f m (top %.2f - %.2f)" % [arm_y, hh, st.crossarm_top])

	# bolts: heights from 2.5 every 0.45, alternating +90 / -90 degrees about the shaft
	var bo_info := p.module_info("step_bolt")
	var ok_b := true
	var b_txt: Array = []
	for i in p.parts("step_bolt").size():
		var b: Node3D = p.parts("step_bolt")[i]
		var d: Vector3 = b.transform.basis * (bo_info["out"] as Vector3)
		var ang := rad_to_deg(atan2(d.x, d.z))
		var want_ang := 90.0 if i % 2 == 0 else -90.0
		if absf(b.position.y - want_bolts[i]) > 1e-4 or absf(ang - want_ang) > 0.01:
			ok_b = false
		b_txt.append("%.2f@%.0f" % [b.position.y, ang])
	_check(ok_b and absf(want_bolts[0] - 2.5) < 1e-4 and absf(want_bolts[1] - want_bolts[0] - 0.45) < 1e-4,
		"step bolts from 2.5 m every 0.45 m, alternating +-90 deg: %s" % ", ".join(b_txt.slice(0, 4)) + " ... %s" % b_txt[-1])

	# insulators evenly over psx_insulator_span, sitting on the crossarm top
	var span := float(p.module_info("crossarm")["extras"].get("psx_insulator_span", 0.0))
	var abb: AABB = p.module_info("crossarm")["aabb"]
	var xs: Array = p.parts("insulator").map(func(n): return snappedf((n as Node3D).position.x, 0.0001))
	var ins_y: float = (p.parts("insulator")[0] as Node3D).position.y
	_check(xs == [-span / 2.0, 0.0, span / 2.0] and absf(ins_y - (arm_y + abb.end.y)) < 1e-4 and absf(ins_y - (arm_y + PsxPole.arm_top(p.module_info("crossarm")).y)) < 1e-4,
		"3 insulators spread over psx_insulator_span %.2f: x %s, on the arm top at %.3f m" % [span, xs, ins_y])
	# the crossarm is bolted to the street side (crossarm_angle 0 = local +z, like the signs) with its pivot on the axis;
	# the insulators stand on its top face (not over the braces) and clear the shaft
	var arm0: Node3D = p.parts("crossarm")[0]
	var arm_out: Vector3 = arm0.transform.basis * (p.module_info("crossarm")["out"] as Vector3)
	var top := PsxPole.arm_top(p.module_info("crossarm"))
	var want_z: float = (arm0.transform.basis * top).z
	var ins_r := (p.module_info("insulator")["aabb"] as AABB)
	var clear := INF
	var z_off := 0.0
	for n in p.parts("insulator"):
		var o: Vector3 = (n as Node3D).position
		clear = minf(clear, Vector2(o.x, o.z).length() - maxf(ins_r.size.x, ins_r.size.z) / 2.0 - p.shaft_radius(o.y))
		z_off = maxf(z_off, absf(o.z - want_z))
	_check(arm_out.distance_to(Vector3(0, 0, 1)) < 1e-4 and Vector2(arm0.position.x, arm0.position.z).length() < 1e-6 and want_z > 0.0 and z_off < 1e-4 and clear > 0.0,
		"crossarm out (psx_out) -> %s (street side, local +z), pivot on the axis; insulators on its top face at z %.3f, clear of the shaft by %.3f m" % [arm_out, want_z, clear])

	# anchors: in the group, named, at the insulator / bracket sockets
	var names: Array = p.anchors().map(func(a): return String(a.name))
	var in_group := root.get_tree().get_nodes_in_group(PsxCableAnchor.GROUP).filter(func(a): return a.piece == p).size()
	_check(names == ["anchor_0_0", "anchor_0_1", "anchor_0_2", "anchor_side_0"] and in_group == 4 and p.anchor("anchor_side_0") != null,
		"anchors %s, %d in the group %s, ids %s" % [names, in_group, PsxCableAnchor.GROUP, p.anchors().map(func(a): return a.anchor_id())])
	var ins_sock := _anchor_socket(p.module_info("insulator"))
	var a01: PsxCableAnchor = p.anchor("anchor_0_1")
	var ins1: Node3D = p.parts("insulator")[1]
	var want_a: Vector3 = (p.global_transform * ins1.transform * ins_sock).origin
	_check(a01.global_position.distance_to(want_a) < 1e-4 and a01.socket.begins_with("SOCKET_anchor"),
		"anchor_0_1 at the insulator's %s: %s (pole space %s)" % [a01.socket, a01.global_position, p.to_local(a01.global_position)])
	var sa: PsxCableAnchor = p.anchor("anchor_side_0")
	var sa_l := p.to_local(sa.global_position)
	_check(sa_l.x > p.shaft_radius(5.0) and absf(sa_l.z) < 0.05 and absf(sa_l.y - 5.0) < 0.3,
		"anchor_side_0 on the bracket at 5.0 m on the +x side (side_anchor_angle 90): %s" % sa_l)

	# surface modules on the tapered shaft
	_surface(p, "number_plate", true)
	_surface(p, "step_bolt", true)
	_surface(p, "side_anchor", true)
	_surface(p, "sign", false)
	var plate_y: float = (p.parts("number_plate")[0] as Node3D).position.y
	_check(absf(plate_y - p.plate_height()) < 1e-4 and absf(plate_y - 3.5) < 1e-4, "number plate at %.2f m (psx_mount shaft@3.5)" % plate_y)

	# signs: bottom edge at the mount height, cells, straps
	var gbb: AABB = p.module_info("sign")["aabb"]
	var s0: MeshInstance3D = p.parts("sign")[0]
	var s1: MeshInstance3D = p.parts("sign")[1]
	_check(absf(s0.position.y + gbb.position.y - 2.0) < 1e-4 and absf(s1.position.y + gbb.position.y - 3.4) < 1e-4,
		"sign bottoms at %.3f and %.3f m (mounts 2.0 / 3.4; board %.2f m tall: tops %.3f / %.3f)" % [s0.position.y + gbb.position.y, s1.position.y + gbb.position.y,
		gbb.size.y, s0.position.y + gbb.end.y, s1.position.y + gbb.end.y])
	var cells := int(p.module_info("sign")["extras"].get("psx_cells", 1))
	var c0 = s0.get_instance_shader_parameter("cell_offset")
	var c1 = s1.get_instance_shader_parameter("cell_offset")
	var atlas_ok := _has_atlas(s0) and _has_atlas(s1)
	_check(cells == 2 and c0 == Vector2(0, 0) and c1 == Vector2(0.5, 0) and atlas_ok and p.cell_names().size() == 2,
		"sign cells (psx_cells %d, axis u, %s): sign 0 cell_offset %s, sign 1 %s, atlas material on the sign surface %s" % [cells, p.cell_names(), c0, c1, atlas_ok])
	_strap_check(p)
	_materials(p)

	# static body: cylinder (base radius, full height) + 1 crossarm box + 2 sign boxes, nothing else
	var shapes := p.body.get_children().filter(func(c): return c is CollisionShape3D)
	var cyl: CylinderShape3D = shapes[0].shape if shapes.size() > 0 and shapes[0].shape is CylinderShape3D else null
	var boxes := shapes.filter(func(c): return c.shape is BoxShape3D).size()
	var rigid := p.find_children("*", "RigidBody3D", true, false).size()
	_check(cyl != null and absf(cyl.radius - p.shaft_radius(0)) < 1e-4 and absf(cyl.height - hh) < 1e-4
		and absf((shapes[0] as Node3D).position.y - hh / 2.0) < 1e-4 and boxes == 3 and shapes.size() == 4 and rigid == 0 and p.body is StaticBody3D,
		"static body: cylinder r %.3f h %.2f + %d boxes (1 crossarm, 2 signs), %d rigid bodies" % [cyl.radius if cyl else -1.0, cyl.height if cyl else -1.0, boxes, rigid])
	_check(not p.is_processing() and not p.is_physics_processing(), "idle: no process, no physics process")

	# the player walks into the shaft from behind (-z) and is stopped
	var player := PsxPlayer.new()
	root.add_child(player)
	player.teleport(O + Vector3(0, 0, -1.6), 180.0)           # facing +z, toward the pole
	for f in 10:
		await physics_frame
	Input.action_press("move_forward")
	for f in 150:
		await physics_frame
	Input.action_release("move_forward")
	var dxz := Vector2(player.global_position.x - O.x, player.global_position.z - O.z).length()
	_check(dxz > p.shaft_radius(0) + 0.25 and player.global_position.z < O.z,
		"player walks 2.5 s into the shaft: stops %.3f m from its axis (radius %.3f + capsule 0.3)" % [dxz, p.shaft_radius(0)])
	player.queue_free()

	# 2. the full set: 3 arms x 6 insulators, 4 side anchors, 4 signs
	var q := _pole(ks, "FullPole", O + Vector3(4, 0, 0), {"crossarms": 3, "insulators_per_arm": 6,
		"side_anchors": PackedFloat32Array([3.0, 4.0, 5.0, 6.0]),
		"sign_mounts": [PsxPoleSign.make(1.5, 0, 0), PsxPoleSign.make(3.0, 90, 1), PsxPoleSign.make(4.5, 180, 0), PsxPoleSign.make(6.0, -90, 5)]})
	await process_frame
	_counts(q, "full", 3, 18, 4, want_sl, 1, _bolts_expected(hh, 3, st).size(), 4)
	var ys: Array = q.parts("crossarm").map(func(n): return snappedf((n as Node3D).position.y, 0.0001))
	_check(ys.size() == 3 and absf(ys[0] - ys[1] - 0.6) < 1e-4 and absf(ys[1] - ys[2] - 0.6) < 1e-4, "3 crossarms 0.6 m apart at the top: %s" % [ys])
	var want_names: Array = []
	for a in 3:
		for j in 6:
			want_names.append("anchor_%d_%d" % [a, j])
	for k in 4:
		want_names.append("anchor_side_%d" % k)
	var qn: Array = q.anchors().map(func(a): return String(a.name))
	_check(qn == want_names and q.anchors().all(func(a): return a.is_in_group(PsxCableAnchor.GROUP)),
		"full pole: %d anchors in the group, anchor_0_0 .. anchor_2_5 + anchor_side_0 .. 3" % qn.size())
	var c3 = q.parts("sign")[3].get_instance_shader_parameter("cell_offset")
	_check(c3 == Vector2(0.5, 0), "sign cell 5 of 2 clamps to the last cell: %s" % c3)
	_surface(q, "sign", false)
	_strap_check(q)
	var qshapes := q.body.get_children().filter(func(c): return c is CollisionShape3D).size()
	_check(qshapes == 1 + 3 + 4, "full pole body: %d shapes (cylinder + 3 crossarms + 4 signs)" % qshapes)

	# 3. a wood pole (no arms, no bolts, plate off) and a steel post (2 signs, no sleeve)
	var w := _pole(ks, "WoodPole", O + Vector3(-4, 0, 0), {"shaft": "wood", "crossarms": 0, "step_bolts": false, "plate": false,
		"side_anchors": PackedFloat32Array([6.0, 7.0])})
	var s := _pole(ks, "SteelPost", O + Vector3(-8, 0, 0), {"shaft": "steel", "crossarms": 0, "sleeve": false, "plate": false,
		"side_anchors": PackedFloat32Array(), "sign_mounts": [PsxPoleSign.make(2.5, 0, 1)]})
	await process_frame
	_counts(w, "wood", 0, 0, 2, want_sl, 0, 0, 0)
	_counts(s, "steel", 0, 0, 0, 0, 0, _bolts_expected(s.shaft_height(), 0, st).size(), 1)
	var wr = w.module_info("shaft")["extras"].get("psx_shaft_r")
	_check(w.module_info("shaft")["key"] == "shaft_wood" and s.module_info("shaft")["key"] == "shaft_steel"
		and absf(w.shaft_radius(0) - float(wr[0])) < 1e-4 and absf(s.shaft_height() - float(s.module_info("shaft")["extras"].get("psx_shaft_h", 0))) < 1e-4,
		"wood shaft r %.3f -> %.3f, steel shaft r %.3f -> %.3f h %.1f" % [w.shaft_radius(0), w.shaft_radius(w.shaft_height()), s.shaft_radius(0), s.shaft_radius(s.shaft_height()), s.shaft_height()])
	var sleeve_ok := true
	var sl_info := w.module_info("sleeve")
	var sl_w := maxf((sl_info["aabb"] as AABB).size.x, (sl_info["aabb"] as AABB).size.z) / 2.0
	for n in w.parts("sleeve"):
		var mid: float = (n as Node3D).position.y + (sl_info["aabb"] as AABB).get_center().y
		var outer: float = (n as Node3D).transform.basis.x.length() * sl_w
		if absf(outer - (w.shaft_radius(mid) + st.sleeve_clearance)) > 0.001:
			sleeve_ok = false
	_check(sleeve_ok, "sleeve sections fit the wood shaft: outer radius = shaft radius + %.3f" % st.sleeve_clearance)
	_strap_check(s)
	_surface(s, "sign", false)

	# 4. grid and rotation snapping (in the parent's space)
	p.position = O + Vector3(0.1, 0.04, -0.12)
	p.rotation_degrees = Vector3(0, 37.0, 0)
	await process_frame
	_check(p.position.is_equal_approx(O) and absf(p.rotation_degrees.y - 35.0) < 0.01,
		"snap: moved to %s / yaw 37 -> %s / yaw %.2f (0.25 m grid, 5 deg steps)" % [O + Vector3(0.1, 0.04, -0.12), p.position, p.rotation_degrees.y])
	var cyl_g: Vector3 = (p.body.get_child(0) as Node3D).global_position
	_check(absf(cyl_g.x - O.x) < 1e-4 and absf(cyl_g.z - O.z) < 1e-4, "the body moves with the pole: cylinder centre %s" % cyl_g)

	# 5. a setting change rebuilds
	p.crossarms = 2
	(p.sign_mounts[1] as PsxPoleSign).cell = 0
	await process_frame
	await process_frame
	_check(p.parts("crossarm").size() == 2 and p.parts("insulator").size() == 6 and p.anchors().size() == 7
		and p.parts("sign")[1].get_instance_shader_parameter("cell_offset") == Vector2(0, 0)
		and root.get_tree().get_nodes_in_group(PsxCableAnchor.GROUP).filter(func(a): return a.piece == p and not a.is_queued_for_deletion()).size() == 7,
		"rebuild: crossarms 2 -> %d arms, %d insulators, %d anchors; sign 1 cell 0 -> %s" % [p.parts("crossarm").size(), p.parts("insulator").size(), p.anchors().size(),
		p.parts("sign")[1].get_instance_shader_parameter("cell_offset")])
	_finish()


func _finish() -> void:
	print("POLE TEST (%s): %s (%d)" % ["real GLB" if real else "synthetic", "PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _pole(ks: PackedScene, n: String, pos: Vector3, cfg: Dictionary) -> PsxPole:
	var p := PsxPole.new()
	p.name = n
	p.kit_scene = ks
	for k in cfg:
		if k == "sign_mounts":
			var arr: Array[PsxPoleSign] = []
			arr.assign(cfg[k])
			p.sign_mounts = arr
		else:
			p.set(k, cfg[k])
	p.position = pos
	root.add_child(p)
	return p


func _bolts_expected(hh: float, arms: int, st: PsxPolePreset) -> Array:
	var top := hh - st.step_bolt_top_gap
	if arms > 0:
		top = minf(top, hh - st.crossarm_top - (arms - 1) * 0.6 - st.step_bolt_arm_gap)
	var out: Array = []
	var y := 2.5
	while y <= top + 1e-4:
		out.append(y)
		y += 0.45
	return out


func _counts(p: PsxPole, label: String, arms: int, ins: int, side: int, sleeve: int, plate: int, bolts: int, signs: int) -> void:
	var got := [p.parts("crossarm").size(), p.parts("insulator").size(), p.parts("side_anchor").size(), p.parts("sleeve").size(),
		p.parts("number_plate").size(), p.parts("step_bolt").size(), p.parts("sign").size(), p.parts("sign_strap").size(), p.parts("shaft").size()]
	var want := [arms, ins, side, sleeve, plate, bolts, signs, signs * 2, 1]
	_check(got == want, "%s pole (%s): arms %d, insulators %d, side brackets %d, sleeve sections %d, plate %d, bolts %d, signs %d, straps %d, shaft %d (want %s)" % ([label, p.shaft] + got + [want]))


## A surface module sits on the tapered shaft: its pivot at the shaft radius of its height (5 mm), and (back = true)
## the back of its mesh (the innermost vertex along its out direction) on the surface too.
func _surface(p: PsxPole, kind: String, back: bool) -> void:
	var info := p.module_info(kind)
	var worst := 0.0
	var worst_back := 0.0
	var mesh: Mesh = info["mesh"]
	var verts := mesh.get_faces() if mesh != null else PackedVector3Array()
	for n in p.parts(kind):
		var xf: Transform3D = (n as Node3D).transform
		var o := xf.origin
		worst = maxf(worst, absf(Vector2(o.x, o.z).length() - p.shaft_radius(o.y)))
		if back and not verts.is_empty():
			var d: Vector3 = (xf.basis * (info["out"] as Vector3)).normalized()
			var inner := INF
			for v in verts:
				var w := xf * v
				inner = minf(inner, Vector2(w.x, w.z).dot(Vector2(d.x, d.z)))
			worst_back = maxf(worst_back, absf(inner - p.shaft_radius(o.y)))
	_check(worst < EPS and worst_back < EPS and p.parts(kind).size() > 0,
		"%s %s on the tapered shaft: pivot off the surface by at most %.2f mm%s (%d modules)" % [p.name, kind, worst * 1000.0,
		", back of the mesh %.2f mm" % (worst_back * 1000.0) if back else "", p.parts(kind).size()])


func _strap_check(p: PsxPole) -> void:
	var st := p.settings()
	var info := p.module_info("sign_strap")
	var bb: AABB = info["aabb"]
	var w := maxf(bb.size.x, bb.size.z) / 2.0
	var worst := 0.0
	var txt: Array = []
	for n in p.parts("sign_strap"):
		var t := n as Node3D
		var y: float = t.get_meta("psx_height")
		var got := t.transform.basis.x.length() * w
		worst = maxf(worst, absf(got - (p.shaft_radius(y) + st.strap_band)))
		txt.append("%.2f m: %.4f" % [y, got])
	_check(worst < 0.001 and p.parts("sign_strap").size() > 0,
		"%s strap radius = shaft radius at its height + band %.3f (off by %.2f mm): %s" % [p.name, st.strap_band, worst * 1000.0, ", ".join(txt)])


func _has_atlas(mi: MeshInstance3D) -> bool:
	for s in mi.mesh.get_surface_count():
		var m := mi.get_surface_override_material(s)
		if m is ShaderMaterial:
			return true
	return false


func _materials(p: PsxPole) -> void:
	var bad: Array = []
	var want := BaseMaterial3D.SHADING_MODE_UNSHADED if p.lighting == "painted" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	for n in p.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m is ShaderMaterial:
				continue
			if not m is BaseMaterial3D:
				bad.append("%s: no pack material" % mi.name)
				continue
			var b := m as BaseMaterial3D
			var shade_ok := b.shading_mode == want or (b.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and b.normal_enabled)
			if b.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS or b.cull_mode != BaseMaterial3D.CULL_BACK or not shade_ok:
				bad.append(mi.name)
	_check(bad.is_empty(), "%s materials: pack settings (Nearest Mipmap, cull back, lighting %s) %s" % [p.name, p.lighting, bad])


func _anchor_socket(info: Dictionary) -> Transform3D:
	for s in info["sockets"]:
		if String(s["kind"]) == "anchor":
			return s["xf"]
	return Transform3D.IDENTITY
