extends SceneTree
## Building kit test (psx-pipeline, PsxBuilding). Headless:
##   godot --headless --path <project> -s res://tests/building_test.gd
## Grid and 5 degree rotation snap on every axis (also at run time), one static body with one box per piece (none for decals),
## boxes follow moved pieces, shared meshes, `inside` exterior/interior, the player cannot walk through a wall,
## decals stick to the nearest face (5 mm, 1/16 m steps, mirror keeps the place), decals show only above their
## threshold (fade over 0.1), the saved Zoo sample scene, idle cost. Away from the world origin.
## Mixed building (core kit + building_openings, step 2): one kit for all building assets (shared Kit_Render),
## child meshes (glass, handles) with their piece, door frames with collision parts (walk through the doorway and the
## open door), glass that blocks, sliding leaves (mount in their tracks, slide to their limit and stop, E opens),
## noren without collision, window card cells.
## Facade (building_facade, step 3a interim): leaves mount through the frames' psx_tracks (psx_track_y fallback),
## windows / transoms block only at their frame parts and glass, sign rows (vertical cell offsets), 3 steady sign
## lights from the preset (deterioration, lit), tinted awning canvas + valance, grid_offset snapping, sign / plate boxes.
## Store room (building_storeroom, step 3b interim): hinged leaves mount on the frame's psx_hinges (left turned 180),
## fittings per side (staple + padlock left, hasp + bar right), a locked door does not open, B on the padlock drops
## it as a loose 0.3 kg prop, the bar flips (E), then a leaf swings to 100 deg and stops, the player walks into the
## closet, restore_padlocks(); the wall shelf is a static fixture (7 boxes, footprint grid snap) and a box rests on
## its middle deck.
## Services (building_services, step 3c interim): pipes and conduit snap at their wall offset in front of a wall face
## (psx_grid_offset, also turned 90 deg), every SOCKET_anchor* is a PsxCableAnchor in "psx_cable_anchors" (piece,
## index), the tap turns 0 -> 90 deg on E (player aim) and back, the water stream emits only while it is open and
## lands on the floor with a splash, water_toggled hook; the store room's fittings read psx_mount_side.
## Rotation (pack grid.rotation_step_deg 5): 37 -> 35, 92.4 -> 90 (exact), no drift on snapping again, a horizontal
## pipe and conduit run along a wall at their wall offset, a tipped wall's box turns with it, a mounted leaf follows a
## rolled frame. Floor decals (psx_decal_floor, synthetic): flat on the nearest floor tile, 5 mm above it, 1/16 m
## steps, turns in 5 degree steps, mirror, threshold 0 always visible. The Zoo conduit's horizontal run.

const O := Vector3(37.0, 0.0, -23.0)
const EPS := 0.0005

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _run() -> void:
	if PsxBuilding.manifest_asset().is_empty():
		print("FAIL manifest: no asset with kit type \"building\"")
		print("BUILDING TEST: FAIL (1)")
		quit(1)
		return
	var state := PsxSceneState.new()
	root.add_child(state)
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new(); var gbs := BoxShape3D.new(); gbs.size = Vector3(60, 0.2, 60)
	gcs.shape = gbs; gcs.position = O + Vector3(0, -0.1, 0); ground.add_child(gcs)
	root.add_child(ground)

	var b := PsxBuilding.new()
	b.name = "TestBuilding"
	b.position = O
	b.rotation.y = deg_to_rad(90.0)                 # the building itself may turn: snapping is in its space
	root.add_child(b)
	await process_frame

	# 1. grid + 5 degree rotation snap (as added, and when moved in the running game)
	var rel := Transform3D(Basis.from_euler(Vector3(deg_to_rad(10), deg_to_rad(100), deg_to_rad(-7))), Vector3(0.37, 0.12, -0.61))
	var w := b.add_piece("Kit_WallG_100", rel)
	var r := b.relative(w)
	_check(r.origin.is_equal_approx(Vector3(0.25, 0.0, -0.5)), "snap: added at (0.37, 0.12, -0.61) -> %s (0.25 m grid)" % r.origin)
	var want_b := Basis.from_euler(Vector3(deg_to_rad(10), deg_to_rad(100), deg_to_rad(-5)))
	_check(r.basis.is_equal_approx(want_b) and absf(r.basis.determinant() - 1.0) < 1e-4 and is_equal_approx(b.rotation_step(), 5.0),
		"snap: rotation (10, 100, -7) deg -> %s deg (step %.0f on every axis), scale 1" % [r.basis.get_euler() * (180.0 / PI), b.rotation_step()])
	w.position = Vector3(1.13, 0.4, 0.0)
	w.rotation_degrees = Vector3(0, 225.0 - 20.0, 0)
	r = b.relative(w)
	_check(r.origin.is_equal_approx(Vector3(1.25, 0.5, 0.0)) and r.basis.is_equal_approx(Basis(Vector3.UP, deg_to_rad(205.0))),
		"snap at run time: moved to (1.13, 0.4, 0) yaw 205 -> %s yaw %.1f" % [r.origin, rad_to_deg(PsxBuildingPiece.yaw_of(r.basis))])
	var grp := Node3D.new()
	grp.position = Vector3(0.1, 0, 0)               # a group node between building and piece: still the building's grid
	b.add_child(grp)
	var gp := PsxBuildingPiece.new(); gp.piece = "Kit_PillarG"; gp.position = Vector3(2.0, 0, 0.3)
	grp.add_child(gp)
	_check(b.relative(gp).origin.is_equal_approx(Vector3(2.0, 0, 0.25)), "snap inside a group node: %s (building grid)" % b.relative(gp).origin)
	gp.get_parent().remove_child(gp); gp.free(); grp.free()
	w.free()

	# 2. one static body, one box per piece, decals none, boxes follow
	var names := ["Kit_WallG_200", "Kit_WallG_100", "Kit_PillarG", "Kit_Floor_100", "Kit_Step_100", "Kit_Parapet_100"]
	var ps: Array = []
	for i in names.size():
		ps.append(b.add_piece(names[i], Transform3D(Basis(), Vector3(i * 2.5, 0, 0))))
	var dec := b.add_piece("Kit_Decal_drip_long", Transform3D(Basis(), Vector3(0.3, 2.0, 0.3))) as PsxBuildingDecal
	await physics_frame
	var bodies := b.find_children("*", "CollisionObject3D", true, false)
	_check(bodies.size() == 1 and bodies[0] is StaticBody3D and bodies[0] == b.body, "one body: %d collision object(s) in the building, StaticBody3D %s" % [bodies.size(), b.body != null])
	var boxes := 0
	for c in b.body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			boxes += 1
	_check(boxes == names.size(), "one box per piece: %d boxes for %d pieces (+1 decal without)" % [boxes, names.size()])
	_check(b.shape_of(dec) == null, "decal: no collision")
	var wall: PsxBuildingPiece = ps[0]
	var cs := b.shape_of(wall)
	var want_c := wall.global_transform * Vector3(1.0, 2.0, -0.1)
	_check(cs.global_position.distance_to(want_c) < EPS and (cs.shape as BoxShape3D).size.is_equal_approx(Vector3(2.0, 4.0, 0.2)),
		"wall box: centre %s (want %s), size %s" % [cs.global_position, want_c, (cs.shape as BoxShape3D).size])
	var st: PsxBuildingPiece = ps[4]
	st.position = Vector3(10.0, 0, 0.25)
	want_c = st.global_transform * Vector3(0.5, 0.05, -0.125)
	_check(b.shape_of(st).global_position.distance_to(want_c) < EPS, "box follows a piece moved at run time")
	var shared := (b.piece_info("Kit_WallG_200")["mesh"] as Mesh)
	var w2 := b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(0, 0, -3)))
	_check(wall.mesh == shared and w2.mesh == shared, "meshes shared with the GLB (no copies)")
	# 3. inside: interior / exterior
	var in_tex := (wall.get_active_material(1) as BaseMaterial3D).albedo_texture
	w2.inside = "exterior"
	var out_tex := (w2.get_active_material(0) as BaseMaterial3D).albedo_texture
	var ex_tex := (w2.get_active_material(1) as BaseMaterial3D).albedo_texture
	var ex_m := w2.get_active_material(1) as BaseMaterial3D
	_check(ex_tex == out_tex and in_tex != out_tex and is_equal_approx(ex_m.uv1_scale.x, 0.5),
		"inside exterior: inside face uses the render texture (uv scale %.2f), interior wall keeps Kit_Interior" % ex_m.uv1_scale.x)
	_check(wall.is_wall() and not (ps[2] as PsxBuildingPiece).is_wall(), "wall-type pieces: wall yes, pillar no")
	w2.queue_free()

	# 4. decals: nearest face, 5 mm, 1/16 m, mirror
	var dr := b.relative(dec)
	var ok_face := absf(dr.origin.z - 0.005) < 1e-4 and dr.basis.z.is_equal_approx(Vector3(0, 0, 1))
	var on_16 := absf(dr.origin.x / 0.0625 - roundf(dr.origin.x / 0.0625)) < 1e-3 and absf(dr.origin.y / 0.0625 - roundf(dr.origin.y / 0.0625)) < 1e-3
	_check(ok_face and on_16, "decal: on the front face 5 mm off (z %.4f), facing out, 1/16 m steps (%s)" % [dr.origin.z, dr.origin])
	dec.position = Vector3(1.0, 2.0, -0.5)
	dr = b.relative(dec)
	_check(absf(dr.origin.z - (-0.205)) < 1e-4 and dr.basis.z.is_equal_approx(Vector3(0, 0, -1)), "decal: behind the wall -> inside face, 5 mm off (z %.4f), facing in" % dr.origin.z)
	dec.position = Vector3(0.3, 2.0, 0.3)
	var c0 := dec.global_transform * (dec.mesh.get_aabb().get_center())
	dec.mirror = true
	var c1 := dec.global_transform * (dec.mesh.get_aabb().get_center())
	_check(c0.distance_to(c1) < 0.032 and dec.scale.x < 0.0, "decal mirror: x scale %.0f, centre moved %.3f m" % [dec.scale.x, c0.distance_to(c1)])
	dec.mirror = false

	# 5. decal shows only above its threshold (fade in over 0.1)
	var thr := dec.threshold()
	var rows := [[thr - 0.05, false, 0.0], [thr, false, 0.0], [thr + 0.05, true, 0.5], [thr + 0.1, true, 1.0], [minf(thr + 0.4, 1.0), true, 1.0]]
	for row in rows:
		state.deterioration = row[0]
		var vis: bool = dec.visible
		var f: float = dec.get_instance_shader_parameter("fade")
		_check(vis == row[1] and absf(f - row[2]) < 0.01, "decal %s threshold %.2f: deterioration %.2f -> visible %s fade %.2f" % [dec.piece, thr, row[0], vis, f])
	state.deterioration = 0.0
	var dm := dec.get_active_material(0) as ShaderMaterial
	# surface layers: a decal atlas with a normal map uses the per-pixel variant; both include the dither fade
	var dsurf := dm != null and PsxMaterialLibrary.per_pixel(dm.get_meta(PsxMaterialLibrary.META, {}), "hybrid")
	var dwant := PsxBuilding.DECAL_SHADER_SURFACE if dsurf else PsxBuilding.DECAL_SHADER
	_check(dm != null and dm.shader == dwant and dm.shader.code.contains("psx_decal.gdshaderinc")
		and FileAccess.get_file_as_string("res://psx/psx_decal.gdshaderinc").contains("discard"),
		"decal material: the fade shader (dithered, alpha scissor; %s)" % dwant.resource_path.get_file())

	# 6. the player cannot walk through a wall
	var wb := PsxBuilding.new()
	wb.position = O + Vector3(-12, 0, 8)
	root.add_child(wb)
	wb.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(-1.0, 0, 0)))
	await physics_frame
	var player := PsxPlayer.new()
	root.add_child(player)
	player.teleport(wb.global_position + Vector3(0, 0, 1.5), 0.0)        # facing -z, toward the wall's outside face
	for f in 10:
		await physics_frame
	Input.action_press("move_forward")
	for f in 150:
		await physics_frame
	Input.action_release("move_forward")
	var dz := player.global_position.z - wb.global_position.z
	_check(dz > 0.2, "player walks 2.5 s into a wall: stops %.3f m in front of its outside face (capsule 0.3)" % dz)
	player.teleport(wb.global_position + Vector3(0, 0, -1.5), 180.0)     # from the inside
	for f in 10:
		await physics_frame
	Input.action_press("move_forward")
	for f in 150:
		await physics_frame
	Input.action_release("move_forward")
	dz = player.global_position.z - wb.global_position.z
	_check(dz < -0.4, "player walks into the wall from the inside: stops at z %.3f (inside face -0.2)" % dz)
	player.queue_free()
	# 7. S7 step-up (step 10a): from the pavement over a Kit_Step through the open half of the sliding door;
	# 0.15 m steps climb, 0.2 m steps block, slopes as before
	await _step_up()


	# 9. mixed building: core walls + building_openings pieces in one PsxBuilding
	await _mixed()
	# 10. facade: sign, lights, awning, wall plate, tracks, window collision parts
	await _facade()
	# 11. store room: hinged doors, padlock, hasp bar, closet; the wall shelf fixture
	await _storeroom()
	await _shelf()
	# 12. services: pipes, conduit, anchors, the tap and its water
	await _services()
	# 13. rotation in 5 degree steps on every axis; floor decals
	await _rotation()
	await _floor_decals()
	await _ground()
	# 14. step 10a: the awning crank, sliding-door push and lock with the open sign
	await _awning()
	await _doors()

	# 7. idle: no process in the game
	_check(not b.is_processing() and not b.is_physics_processing() and not wall.is_processing() and not dec.is_processing(),
		"idle: no process or physics process on the building, pieces or decals")

	# 8. the saved sample scene (Zoo): loads, meshes not saved in the file, on the grid
	var path := "res://zoo/multi_shopfront.tscn"
	if ResourceLoader.exists(path):
		var txt := FileAccess.get_file_as_string(path)
		_check(not txt.contains("ArrayMesh") and not txt.contains("surface_material_override"), "sample scene: no mesh or material saved in the .tscn (%d bytes)" % txt.length())
		var sb := (load(path) as PackedScene).instantiate() as PsxBuilding
		sb.position = O + Vector3(0, 0, 20)
		root.add_child(sb)
		await physics_frame
		var off := 0
		var offset_ok := 0
		var n := 0
		var xmin := INF; var xmax := -INF
		for p in sb.pieces():
			if p is PsxBuildingDecal:
				continue
			n += 1
			var pr := sb.relative(p)
			if p.grid_offset != Vector3.ZERO:
				var base := pr.origin - pr.basis * p.grid_offset
				if base.is_equal_approx(base.snapped(Vector3.ONE * 0.25)):
					offset_ok += 1
			elif not pr.origin.is_equal_approx(pr.origin.snapped(Vector3.ONE * 0.25)):
				off += 1
			if (p.piece.begins_with("Kit_Wall") or p.piece.begins_with("Kit_Pillar")) and pr.basis.z.is_equal_approx(Vector3(0, 0, 1)):
				xmin = minf(xmin, pr.origin.x); xmax = maxf(xmax, pr.origin.x + p.box()["size"].x)
		var nb := 0
		for c in sb.body.get_children():
			nb += int(c is CollisionShape3D)
		var want_nb := 0
		var mounted := 0
		for p in sb.pieces():
			if p is PsxBuildingDecal:
				continue
			if not p.own_body():
				want_nb += p.boxes().size() + p.kid_boxes().size()
			if not sb.piece_info(p.piece).get("mount", {}).is_empty():
				mounted += 1
		var with_offset := sb.pieces().filter(func(q): return q.grid_offset != Vector3.ZERO).size()
		var svc := sb.pieces().filter(func(q): return String(sb.piece_info(q.piece).get("asset", "")) == "building_services")
		var svc_offset := svc.filter(func(q): return q.grid_offset != Vector3.ZERO).size()
		_check(n > 0 and off == mounted and nb == want_nb and offset_ok == with_offset and with_offset - svc_offset == 6,
			"sample scene: %d pieces, %d off the grid = %d mounted (leaves, cards), %d of %d with grid_offset on grid + offset (want 6 awning / plate + %d services), %d boxes (want %d), %d decals, %d leaves" % [n, off, mounted, offset_ok, with_offset, svc_offset, nb, want_nb, sb.decals().size(), sb.leaves().size()])
		if sb.piece_names().has("Kit_Tap"):
			var cnt := func(pn: String) -> int: return svc.filter(func(q): return q.piece == pn).size()
			var stap: PsxBuildingPiece = null
			var shop: PsxBuildingPiece = null
			var sbr: PsxBuildingPiece = null
			var hop_y := 0.0
			var pipe_x := {}
			for q in svc:
				var qr := sb.relative(q)
				if q.piece == "Kit_Tap": stap = q
				if q.piece == "Kit_PipeHopper": hop_y = qr.origin.y
				if q.piece == "Kit_InsulatorBracket": sbr = q
				if q.piece.begins_with("Kit_Pipe_"): pipe_x[snappedf(qr.origin.x, 0.001)] = true
				shop = q if q.piece == "Kit_PipeShoe" else shop
			var pipe_len := 0.0
			for q in svc:
				if q.piece.begins_with("Kit_Pipe_"):
					pipe_len += (q.mesh as Mesh).get_aabb().size.y
			_check(svc.size() == 38 and stap != null and absf(sb.relative(stap).origin.y - 0.6) < EPS and sbr != null and absf(sb.relative(sbr).origin.y - 6.565) < EPS
				and cnt.call("Kit_PipeClamp") == 6 and cnt.call("Kit_JunctionBox") == 1 and cnt.call("Kit_HoseHook") == 1 and shop != null
				and is_equal_approx(sb.relative(shop).origin.y + pipe_len, hop_y) and pipe_x.size() == 1 and pipe_x.keys()[0] == 6.57
				and sb.taps().size() == 1 and sb.cable_anchors().size() == 6 + 8 + 1 + 2,
				"sample scene, services: %d pieces (want 38: the riser split around the breaker box, the service-drop conduit of adjustment 2), tap at %.2f m, bracket at %.2f m (upper front), downpipe shoe -> %.2f m of pipe -> hopper at %.2f m on x %s (wall face 6.5 + 0.07), %d pipe clamps, %d tap, %d cable anchors (want 17)" % [svc.size(),
				sb.relative(stap).origin.y if stap else -1.0, sb.relative(sbr).origin.y if sbr else -1.0, pipe_len, hop_y, pipe_x.keys(), cnt.call("Kit_PipeClamp"), sb.taps().size(), sb.cable_anchors().size()])
			# the service-drop conduit (adjustment 2, 2026-12-16): the insulator bracket high on the upper front near the left end
			# (6.565 m, x 0.445, close to the pole), a 0.25 drop under it, an elbow to +x, 6 m along under the parapet (above the
			# window heads, clear of the 0.05 m proud pillar faces), a corner elbow onto the right return, 0.5 m back to the
			# riser, an elbow down, 3.5 m of riser down to the old riser top at 2.65 m (into the breaker box). Every joint meets.
			var chain := ["Svc_Drop_Conduit_025", "Svc_Drop_Elbow", "Svc_Run_Conduit_200_0", "Svc_Run_Conduit_200_1", "Svc_Run_Conduit_200_2",
				"Svc_Corner_Elbow", "Svc_Return_Conduit_050", "Svc_Riser_Elbow", "Svc_Riser_Conduit_050", "Svc_Riser_Conduit_100", "Svc_Riser_Conduit_200", "Svc_Conduit_025"]
			var ends: Array = []
			var miss: Array = []
			for cn in chain:
				var q: PsxBuildingPiece = sb.get_node_or_null(cn)
				if q == null:
					miss.append(cn)
					continue
				var qr := sb.relative(q)
				if q.piece == "Kit_ConduitElbow":
					ends.append([qr.origin, qr * Vector3(0.045, 0.045, 0.0)])
				else:
					ends.append([qr.origin, qr * Vector3(0, (q.mesh as Mesh).get_aabb().size.y, 0)])
			var gap := 0.0
			for k in ends.size() - 1:
				var best := INF
				for e0 in ends[k]:
					for e1 in ends[k + 1]:
						best = minf(best, (e0 as Vector3).distance_to(e1))
				gap = maxf(gap, best)
			var br := sb.relative(sbr)
			var drop_top: Vector3 = ends[0][1] if not ends.is_empty() else Vector3.ZERO
			var run := sb.relative(sb.get_node("Svc_Run_Conduit_200_1")) if miss.is_empty() else Transform3D()
			var clamp_ok := true
			for cn in ["Svc_Run_Clamp_0", "Svc_Run_Clamp_1", "Svc_Return_Clamp", "Svc_Riser_Clamp_0", "Svc_Riser_Clamp_1", "Svc_Riser_Clamp_2"]:
				var cq: PsxBuildingPiece = sb.get_node_or_null(cn)
				if cq == null or cq.anchors().size() != 1:
					clamp_ok = false
					continue
				var ca: Vector3 = sb.global_transform.affine_inverse() * cq.anchors()[0].global_position
				var on_axis := (absf(ca.y - 6.195) < EPS and (absf(ca.z - 0.09) < EPS or absf(ca.x - 6.535) < EPS)) or (absf(ca.x - 6.535) < EPS and absf(ca.z + 0.5) < EPS)
				clamp_ok = clamp_ok and on_axis
			_check(miss.is_empty() and gap < EPS and br.basis.z.is_equal_approx(Vector3(0, 0, 1)) and br.origin.x < 1.0
				and absf(drop_top.y - (br.origin.y - 0.075)) < EPS and absf(drop_top.x - br.origin.x) < EPS
				and run.origin.y > 6.0 and run.origin.y < 7.0 and run.origin.z - 0.015 > 0.05 and clamp_ok,
				"sample scene, service-drop conduit: bracket at %s facing +z (left end of the upper front), %d pieces from its foot %s to the riser top, largest joint gap %.4f m %s; run at %.3f m (under the parapet 7.0, above the windows 6.0), %.3f m out (pillar faces 0.05); clamps on the axis %s" % [br.origin,
				ends.size(), drop_top, gap, miss, run.origin.y, run.origin.z, clamp_ok])
			var mp: PsxPole = sb.get_node_or_null("MultiPole")
			if mp != null and mp.anchor("anchor_side_0") != null and not sbr.anchors().is_empty():
				var pa: Vector3 = sb.global_transform.affine_inverse() * mp.anchor("anchor_side_0").global_position
				var ba: Vector3 = sb.global_transform.affine_inverse() * sbr.anchors()[0].global_position
				var sign_top := 0.0
				for sg in mp.parts("sign"):
					sign_top = maxf(sign_top, (sg as Node3D).position.y + (mp.module_info("sign")["aabb"] as AABB).end.y)
				_check(absf(pa.y - 7.5) < 0.2 and pa.y > ba.y and ba.y > sign_top and pa.distance_to(ba) < 2.5,
					"service drop (step 7d): MultiPole anchor_side_0 %s -> Svc_InsulatorBracket Anchor0 %s: %.2f m, above the signs (top %.2f m)" % [pa, ba, pa.distance_to(ba), sign_top])
			elif mp != null and not mp.kit.is_empty():
				_check(false, "sample scene: MultiPole has no anchor_side_0 or the bracket no anchors")
		var sign_rows := {}
		var tinted := 0
		var plate_z := -1.0
		for p in sb.pieces():
			if p.piece.begins_with("Kit_SignMid"):
				sign_rows[p.row] = true
			if p.is_tinted() and p.tint.is_equal_approx(p.default_tint()):
				tinted += 1
			if p.piece == "Kit_WallPlate":
				plate_z = sb.relative(p).origin.z
		var roller := -1.0
		for p in sb.pieces():
			if p.piece.begins_with("Kit_AwningCanvas"):
				roller = sb.relative(p).origin.y
		_check(sign_rows.size() == 3 and sb.sign_lights().size() == 3 and tinted == 3 and is_equal_approx(roller, 2.85) and is_equal_approx(plate_z, 0.05),
			"sample scene: sign rows %s, %d sign lights (want 3), %d red canvases (want 3), roller at %.2f m (want 2.85), wall plate z %.2f (pillar face 0.05)" % [sign_rows.keys(), sb.sign_lights().size(), tinted, roller, plate_z])
		var cards := {}
		for p in sb.pieces():
			if p.is_cells():
				cards[p.cell] = true
		_check(cards.size() == 3 and sb.leaves().size() == 4, "sample scene: window cards show %d different cells (want 3), %d leaves (want 4: 2 sliding, 2 hinged)" % [cards.size(), sb.leaves().size()])
		var sdoor: PsxBuildingPiece = null
		for p in sb.pieces():
			if p.has_hinges():
				sdoor = p
		var shelf := sb.find_children("*", "PsxFixture", true, false).filter(func(x): return x.asset == "wall_shelf")
		_check(sdoor != null and sdoor.locked and sdoor.padlocked() and sdoor.door_leaves().size() == 2 and sb.relative(sdoor).origin.is_equal_approx(Vector3(5.0, 0, 0))
			and shelf.size() == 1 and (shelf[0] as PsxFixture).position.is_equal_approx(Vector3(5.25, 0.1, -1.5)),
			"sample scene: store-room door at %s locked with its padlock, %d leaves, wall shelf in the closet at %s" % [sb.relative(sdoor).origin if sdoor else Vector3.ZERO,
			sdoor.door_leaves().size() if sdoor else 0, (shelf[0] as PsxFixture).position if shelf.size() > 0 else Vector3.ZERO])
		_check(is_equal_approx(xmin, 0.0) and is_equal_approx(xmax, 6.5), "sample scene: front walls and pillars span x %.2f..%.2f (6.5 m shop front)" % [xmin, xmax])
	else:
		_check(false, "sample scene %s missing" % path)

	print("BUILDING TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


## Walk the player `secs` forward from `from` (building space of `b`), facing -z (into the building) or +z.
func _walk(player: PsxPlayer, b: Node3D, from: Vector3, yaw: float, secs: float) -> Vector3:
	player.teleport(b.global_transform * from, yaw)
	for f in 10:
		await physics_frame
	Input.action_press("move_forward")
	for f in int(secs * 60.0):
		await physics_frame
	Input.action_release("move_forward")
	return b.global_transform.affine_inverse() * player.global_position


func _mixed() -> void:
	if PsxBuilding.manifest_assets().size() < 2 or PsxBuilding.load_kit("").get("pieces", {}).get("Kit_SlideDoor_150") == null:
		print("SKIP mixed building: building_openings is not in the manifest")
		return
	var mb := PsxBuilding.new()
	mb.name = "MixedBuilding"
	mb.position = O + Vector3(12, 0, -12)
	root.add_child(mb)
	await process_frame
	_check(mb.piece_names().has("Kit_WallG_100") and mb.piece_names().has("Kit_SlideDoor_150") and not mb.piece_names().has("Kit_DoorHandle")
		and not mb.piece_names().has("Kit_ShopWindow_150_Glass"),
		"one kit for all building assets: %d pieces (core + openings), child meshes are not pieces" % mb.piece_names().size())
	var wl := mb.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(0, 0, 0)))
	var door := mb.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(1.0, 0, 0)))
	var outer := mb.add_mounted("Kit_DoorLeaf_075", door, "outer")
	var inner := mb.add_mounted("Kit_DoorLeaf_075", door, "inner")
	var win := mb.add_piece("Kit_ShopWindow_150", Transform3D(Basis(), Vector3(2.5, 0, 0)))
	var way := mb.add_piece("Kit_DoorwayFrame_100", Transform3D(Basis(), Vector3(4.0, 0, 0)))
	var noren := mb.add_mounted("Kit_Noren_090", way)
	var wr := mb.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(5.0, 0, 0)))
	var top := mb.add_piece("Kit_Transom_150", Transform3D(Basis(), Vector3(1.0, 2.0, 0)))
	await physics_frame

	# mounts: leaves in their tracks, noren under the doorway; a leaf dragged near a track clicks in
	var ro := mb.relative(outer).origin; var ri := mb.relative(inner).origin
	_check(ro.distance_to(Vector3(1.003, 0.043, -0.06)) < EPS and ri.distance_to(Vector3(1.753, 0.043, -0.11)) < EPS and outer.track == "outer" and inner.track == "inner",
		"leaves mounted: outer %s, inner %s (frame at x 1.0; tracks 0.06 / 0.11 deep)" % [ro, ri])
	_check(mb.relative(noren).origin.distance_to(Vector3(4.5, 2.0, 0.035)) < EPS, "noren mounted under the doorway head: %s" % mb.relative(noren).origin)
	var drag := mb.add_piece("Kit_DoorLeaf_075", Transform3D(Basis(), Vector3(1.8, 0.1, -0.2)))
	_check(drag.track == "inner" and mb.relative(drag).origin.distance_to(ri) < EPS, "leaf dropped near the inner track clicks in: %s %s" % [drag.track, mb.relative(drag).origin])
	drag.queue_free()
	var far := mb.add_piece("Kit_DoorLeaf_075", Transform3D(Basis(), Vector3(8.1, 0.1, 3.0)))
	_check(mb.relative(far).origin.is_equal_approx(Vector3(8.0, 0.0, 3.0)), "leaf far from a frame snaps to the grid: %s" % mb.relative(far).origin)
	far.queue_free()
	await physics_frame

	# child meshes: with their piece; the inner leaf's handle on the shop face
	var oh: MeshInstance3D = null; var ih: MeshInstance3D = null; var wg: MeshInstance3D = null
	for k in outer.kids():
		if k.name.contains("Handle"): oh = k
	for k in inner.kids():
		if k.name.contains("Handle"): ih = k
	for k in win.kids():
		if k.name.contains("Glass"): wg = k
	_check(oh != null and ih != null and wg != null and outer.kids().size() == 2 and win.get_children().is_empty(),
		"child meshes: leaf %d (glass + handle), window glass, internal (not saved, %d saved children)" % [outer.kids().size(), win.get_children().size()])
	_check(oh.position.distance_to(Vector3(0.719, 0.95, 0)) < EPS and ih.position.distance_to(Vector3(0.025, 0.95, -0.04)) < EPS and ih.basis.z.is_equal_approx(Vector3(0, 0, -1)),
		"handles: outer leaf street face %s, inner leaf shop face %s turned 180" % [oh.position, ih.position])

	# materials shared by name across the kits; glass blended with render priority 1
	var render_core: Material = null; var render_open: Material = null
	for s in wl.mesh.get_surface_count():
		if wl.mesh.surface_get_material(s).resource_name == "Kit_Render": render_core = wl.get_active_material(s)
	for s in win.mesh.get_surface_count():
		if win.mesh.surface_get_material(s).resource_name == "Kit_Render": render_open = win.get_active_material(s)
	_check(render_core != null and render_core == render_open, "Kit_Render: one material for the core wall and the openings frame")
	var gm := wg.get_active_material(0) as BaseMaterial3D
	_check(gm != null and gm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and gm.render_priority == 1 and gm.cull_mode == BaseMaterial3D.CULL_BACK,
		"glass material: alpha blend, render priority %d" % (gm.render_priority if gm else -1))
	# QA re-export: the cloth is in 3 panel children (psx_cloth "chain"); old exports: surface 1 of the piece
	var nm := noren.get_active_material(1) if noren.mesh.get_surface_count() > 1 and noren.kids().is_empty() else null
	for k in noren.kids():
		if nm == null and String(k.name).contains("Panel"):
			nm = k.get_active_material(0)
	_check(PsxWind.sways(nm) and nm.get_meta("psx_two_sided", false) and (nm as ShaderMaterial).shader.code.contains("cull_disabled"),
		"noren cloth stays double-sided (the wind version of its material, PsxClothWind)")

	# collision: parts for the frames, thin glass, leaves own bodies, noren nothing
	_check(mb.shapes_of(door).size() == 4 and mb.shapes_of(way).size() == 3, "collision parts: door frame %d boxes (jambs, head, threshold), doorway %d" % [mb.shapes_of(door).size(), mb.shapes_of(way).size()])
	var g := mb.glass_of(win)
	_check(g.size() == 1 and (g[0].shape as BoxShape3D).size.z <= 0.011 and String(g[0].get_meta("psx_impact_class")) == "float_pane",
		"shop window glass: thin box %s, impact class %s" % [(g[0].shape as BoxShape3D).size if g.size() > 0 else Vector3.ZERO, g[0].get_meta("psx_impact_class") if g.size() > 0 else "-"])
	var lo: PsxBuildingLeaf = mb.piece_bodies.get(outer); var li: PsxBuildingLeaf = mb.piece_bodies.get(inner)
	_check(lo != null and li != null and mb.shape_of(outer) == null and mb.glass_of(outer).size() == 1 and lo.freeze and lo.freeze_mode == RigidBody3D.FREEZE_MODE_KINEMATIC,
		"leaves: own frozen kinematic bodies (no box in the static body), glass box %s" % mb.glass_of(outer).size())
	var solid := noren.find_children("*", "CollisionObject3D", true, false).filter(func(x: Node) -> bool: return not (x is Area3D and (x as Area3D).collision_layer == 0))
	_check(mb.shape_of(noren) == null and not mb.piece_bodies.has(noren) and solid.is_empty(), "noren: no collision (only its push area, layer 0)")
	var space := mb.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(mb.global_transform * Vector3(4.5, 1.5, 1.0), mb.global_transform * Vector3(4.5, 1.5, -1.0)))
	_check(hit.is_empty(), "noren: a ray through it at 1.5 m hits nothing (%s)" % (hit.get("collider").name if not hit.is_empty() else "nothing"))

	# leaves slide to their limit and stop there
	var x0 := lo.global_position
	lo.use()
	var t := 0.0
	while lo.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	for f in 30:
		await physics_frame
	var moved := mb.global_transform.basis.inverse() * (lo.global_position - x0)
	_check(absf(outer.slide - 0.75) < 0.003 and absf(moved.x - 0.75) < 0.003 and absf(moved.z) < EPS,
		"outer leaf: use -> slides %.3f m (limit 0.75) in %.2f s and stops there (body moved %s)" % [outer.slide, t, moved])
	_check(mb.relative(outer).origin.distance_to(Vector3(1.753, 0.043, -0.06)) < 0.003, "outer leaf open: %s, still in its track" % mb.relative(outer).origin)
	li.use()
	while li.moving():
		await physics_frame
	_check(absf(inner.slide + 0.75) < 0.003, "inner leaf: use -> slides to %.3f (limit -0.75)" % inner.slide)
	li.use()
	while li.moving():
		await physics_frame
	_check(is_equal_approx(inner.slide, 0.0) and not li.is_open, "inner leaf: use again -> back to %.3f (closed)" % inner.slide)

	# the player: blocked by the closed door, opens it with E, walks through the door opening, the doorway; not the glass
	var player := PsxPlayer.new()
	root.add_child(player)
	lo.use()                        # close the outer leaf again
	while lo.moving():
		await physics_frame
	var p := await _walk(player, mb, Vector3(1.4, 0, 1.5), 0.0, 2.5)
	_check(p.z > 0.2, "closed sliding door blocks: player stops at z %.2f" % p.z)
	player.teleport(mb.global_transform * Vector3(1.4, 0, 1.2), 0.0)
	await physics_frame
	player.cam.look_at(lo.global_transform * Vector3(0.372, 1.0, -0.02))
	player._update_aim()
	var aimed := player.hovered
	player._pickup_or_drop()
	_check(aimed == lo and lo.is_open and player.held == null and player.hint.text.contains("E"), "player aims at the leaf (%s, hint '%s') and E opens it" % [aimed.name if aimed else "nothing", player.hint.text])
	while lo.moving():
		await physics_frame
	player.cam.rotation = Vector3.ZERO
	p = await _walk(player, mb, Vector3(1.4, 0, 1.5), 0.0, 3.0)
	_check(p.z < -0.8, "open sliding door: player walks through the door opening to z %.2f" % p.z)
	p = await _walk(player, mb, Vector3(4.5, 0, 1.5), 0.0, 3.0)
	_check(p.z < -0.8, "doorway with noren: player walks through to z %.2f" % p.z)
	p = await _walk(player, mb, Vector3(3.25, 0, 1.5), 0.0, 2.5)
	_check(p.z > 0.2, "shop window glass blocks: player stops at z %.2f" % p.z)
	player.queue_free()

	# window card: the cell picks the atlas cell (u offset cell / 3)
	var w125 := mb.add_piece("Kit_Window_125", Transform3D(Basis(), Vector3(0, 2.5, 0)))
	var card := mb.add_mounted("Kit_WindowCard", w125)
	card.cell = 2
	var off: Vector2 = card.get_instance_shader_parameter("cell_offset")
	var cm := card.get_active_material(0) as ShaderMaterial
	_check(card.cell_names() == PackedStringArray(["dark", "pink_curtain", "beige_blind"]) and off.is_equal_approx(Vector2(2.0 / 3.0, 0)) and cm != null
		and [PsxProp.ATLAS_SHADER_SURFACE if PsxMaterialLibrary.per_pixel(cm.get_meta(PsxMaterialLibrary.META, {}), "hybrid") else PsxProp.ATLAS_SHADER].any(func(sh): return cm.shader == sh or cm.shader == PsxProp.clip_shader(sh))
		and cm.shader.code.contains("UV += offset_on ? (use_custom ? INSTANCE_CUSTOM.xy : cell_offset) : vec2(0.0)") and bool(cm.get_shader_parameter("offset_on")),
		"window card: cell %d (%s) -> offset %s, atlas shader" % [card.cell, card.cell_names()[2], off])
	_check(mb.relative(card).origin.distance_to(Vector3(0.05, 2.55, -0.61)) < EPS, "window card mounted 0.5 m behind its window glass: %s" % mb.relative(card).origin)
	_check(not mb.is_processing() and not lo.is_physics_processing() and not outer.is_processing(), "idle: the mixed building, leaves and pieces run no process")
	mb.queue_free()


## The shape a ray hit (CollisionShape3D of the hit body), or null.
func _hit_shape(hit: Dictionary) -> CollisionShape3D:
	if hit.is_empty():
		return null
	var co := hit["collider"] as CollisionObject3D
	return co.shape_owner_get_owner(co.shape_find_owner(int(hit["shape"]))) as CollisionShape3D


func _ray(b: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(b.global_transform * from, b.global_transform * to)
	return b.get_world_3d().direct_space_state.intersect_ray(q)


func _facade() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_SignMid_200") == null or k.get("pieces", {}).get("Kit_SlideDoor_100") == null:
		print("SKIP facade: building_facade / building_openings are not in the manifest")
		return
	var st := PsxSceneState.new()
	root.add_child(st)
	st.deterioration = 0.0
	var fb := PsxBuilding.new()
	fb.name = "FacadeBuilding"
	fb.position = O + Vector3(-20, 0, -14)
	fb.rotation.y = deg_to_rad(-90.0)
	root.add_child(fb)
	await process_frame

	# leaves mount through psx_tracks (closed_offset, slide, handle_side); psx_track_y only as a fallback
	var d150 := fb.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(0, 0, 0)))
	var lo := fb.add_mounted("Kit_DoorLeaf_075", d150, "outer")
	var li := fb.add_mounted("Kit_DoorLeaf_075", d150, "inner")
	var d100 := fb.add_piece("Kit_SlideDoor_100", Transform3D(Basis(), Vector3(3, 0, 0)))
	var l100 := fb.add_mounted("Kit_DoorLeaf_100", d100)
	var m075: Dictionary = fb.piece_info("Kit_DoorLeaf_075")["mount"]
	_check(m075["host"] == "Kit_SlideDoor_150" and (m075["track_info"] as Dictionary).size() == 2 and li.track_info().get("handle_side") == "shop"
		and li.slide_range().is_equal_approx(Vector2(-0.75, 0)) and lo.slide_range().is_equal_approx(Vector2(0, 0.75)),
		"psx_tracks: leaf 075 on %s, tracks %s, inner handle %s, slides outer %s inner %s" % [m075["host"], (m075["tracks"] as Dictionary).keys(), li.track_info().get("handle_side"), lo.slide_range(), li.slide_range()])
	_check(fb.relative(lo).origin.distance_to(Vector3(0.003, 0.043, -0.06)) < EPS and fb.relative(li).origin.distance_to(Vector3(0.753, 0.043, -0.11)) < EPS,
		"psx_tracks closed_offset: outer %s, inner %s (Blender (0.003, 0.06, 0.043) / (0.753, 0.11, 0.043))" % [fb.relative(lo).origin, fb.relative(li).origin])
	_check(l100 != null and l100.track == "main" and fb.relative(l100).origin.distance_to(Vector3(3.0, 0.103, -0.25)) < EPS and l100.slide_range().is_equal_approx(Vector2(-1, 0)),
		"psx_tracks: leaf 100 on its 1.0 m frame, track %s at %s, slide %s" % [l100.track if l100 else "-", fb.relative(l100).origin if l100 else Vector3.ZERO, l100.slide_range() if l100 else Vector2.ZERO])
	# old export: no psx_tracks on the host, the free-text psx_track_y on the leaf
	var old_ex := {"psx_interact": "slide", "psx_axis": "X", "psx_body": "separate", "psx_slide_inner": [-0.75, 0.0], "psx_track_y": "outer 0.06 (street), inner 0.11 (shop)"}
	var fake := {"Host": {"extras": {"psx_grid": 0.25}, "decal": false}, "Leaf": {"extras": old_ex, "decal": false}}
	var lay := {"Host": [Transform3D(), AABB(Vector3.ZERO, Vector3(1.5, 2, 0.2))], "Leaf": [Transform3D(Basis(), Vector3(0.003, 0.043, -0.06)), AABB(Vector3.ZERO, Vector3(0.75, 2, 0.04))]}
	PsxBuilding._mounts(fake, lay)
	var fm: Dictionary = fake["Leaf"].get("mount", {})
	var inner_xf: Transform3D = fm.get("tracks", {}).get("inner", Transform3D())
	_check(fm.get("host") == "Host" and inner_xf.origin.distance_to(Vector3(0.753, 0.043, -0.11)) < EPS and fm["track_info"]["inner"]["handle_side"] == "shop",
		"psx_track_y fallback (old export): inner track at %s" % inner_xf.origin)

	# windows and transoms: only the frame parts and the glass block the opening
	var win := fb.add_piece("Kit_ShopWindow_150", Transform3D(Basis(), Vector3(6, 0, 0)))
	var tr := fb.add_piece("Kit_Transom_150", Transform3D(Basis(), Vector3(6, 2, 0)))
	var w125 := fb.add_piece("Kit_Window_125", Transform3D(Basis(), Vector3(6, 3, 0)))
	await physics_frame
	var counts := [fb.shapes_of(win).size(), fb.shapes_of(tr).size(), fb.shapes_of(w125).size()]
	_check(counts == [5, 5, 5] and fb.glass_of(win).size() == 1 and fb.glass_of(tr).size() == 1 and fb.glass_of(w125).size() == 1,
		"collision parts: shop window / transom / window 125 -> %s boxes (4 frame parts + 1 glass each)" % [counts])
	var through := _hit_shape(_ray(fb, Vector3(6.75, 1.0, 1.0), Vector3(6.75, 1.0, -1.0)))
	var along := _ray(fb, Vector3(6.1, 1.0, -0.05), Vector3(7.4, 1.0, -0.05))
	var frame_hit := _hit_shape(_ray(fb, Vector3(6.02, 1.0, 1.0), Vector3(6.02, 1.0, -1.0)))
	var t_through := _hit_shape(_ray(fb, Vector3(6.75, 2.25, 1.0), Vector3(6.75, 2.25, -1.0)))
	var w_through := _hit_shape(_ray(fb, Vector3(6.625, 3.625, 1.0), Vector3(6.625, 3.625, -1.0)))
	var w_along := _ray(fb, Vector3(6.1, 3.625, -0.05), Vector3(7.15, 3.625, -0.05))
	_check(through != null and through.has_meta("psx_impact_class") and along.is_empty() and frame_hit != null and String(frame_hit.name).contains("frame_l"),
		"shop window: a ray through the opening hits the glass (%s), along the opening inside the frame nothing (%s), at the edge the frame (%s)"
		% [through.name if through else "nothing", "nothing" if along.is_empty() else _hit_shape(along).name, frame_hit.name if frame_hit else "nothing"])
	_check(t_through != null and t_through.has_meta("psx_impact_class") and w_through != null and w_through.has_meta("psx_impact_class") and w_along.is_empty(),
		"transom / window 125: rays through the opening hit their glass (%s, %s), along the window opening nothing" % [t_through.name if t_through else "nothing", w_through.name if w_through else "nothing"])

	# sign: L cap + 3 x SignMid_200 rows 0 / 1 / 2 + R cap, 3.0..4.0 on the wall face
	var cap_l := fb.add_piece("Kit_SignCap_L", Transform3D(Basis(), Vector3(10, 3, 0)))
	var mids: Array = []
	for i in 3:
		var m := fb.add_piece("Kit_SignMid_200", Transform3D(Basis(), Vector3(10.25 + 2 * i, 3, 0)))
		m.row = i
		mids.append(m)
	fb.add_piece("Kit_SignCap_R", Transform3D(Basis(), Vector3(16.25, 3, 0)))
	var ps := 1
	var offs: Array = []
	var frame_shared := true
	var row_colour: Array = []
	for m in mids:
		var pm := (m as PsxBuildingPiece).get_active_material(ps) as BaseMaterial3D
		offs.append(Vector2(pm.uv1_offset.x, pm.uv1_offset.y))
		frame_shared = frame_shared and (m as PsxBuildingPiece).get_active_material(0) == cap_l.get_active_material(0)
		row_colour.append(_row_colour(m, ps))
	var pm0 := (mids[0] as PsxBuildingPiece).get_active_material(ps) as BaseMaterial3D
	var sp := PsxBuildingPiece.sign_settings()
	var glow0 := PsxMaterialLibrary.glow_energy(pm0) * sp.f("panel_glow")
	_check(offs[0].is_equal_approx(Vector2.ZERO) and offs[1].is_equal_approx(Vector2(0, 1.0 / 3.0)) and offs[2].is_equal_approx(Vector2(0, 2.0 / 3.0)) and frame_shared
		and pm0.emission_enabled and is_equal_approx(pm0.emission_energy_multiplier, glow0) and pm0.emission_energy_multiplier <= 1.0 and pm0.emission_energy_multiplier > 0.5
		and (mids[1] as PsxBuildingPiece).cell_names()[1] == "maruya_kana" and pm0 != (mids[1] as PsxBuildingPiece).get_active_material(ps),
		"sign rows: panel UV offsets %s (vertical, row / 3), frame material shared with the caps (no offset), own panel glow %.2f = library %.2f x panel_glow %.2f (<= 1: the lettering keeps its colour)"
			% [offs, pm0.emission_energy_multiplier, PsxMaterialLibrary.glow_energy(pm0), sp.f("panel_glow")])
	_check(row_colour[0] == "red" and row_colour[1] == "blue" and row_colour[2] == "black", "sign rows show their lettering: %s (want red, blue, black)" % [row_colour])
	await physics_frame
	_check(fb.shapes_of(mids[0]).size() == 1 and (fb.shape_of(mids[0]).shape as BoxShape3D).size.is_equal_approx(Vector3(2.0, 1.0, 0.3)),
		"sign: one box 2.0 x 1.0 x 0.3 per middle")

	# sign lights (S6, step 10a): one omni per middle under the box, preset sign_light (palette light_warm), a PsxFlicker
	# each that does not run pristine; decrepit they flicker with their panel, and one panel may go dark
	var lights := fb.sign_lights()
	var l0: OmniLight3D = lights[0] if lights.size() > 0 else null
	var lp := fb.global_transform.affine_inverse() * l0.global_position if l0 else Vector3.ZERO
	var warm := PsxTuning.snap(sp.light_colour)
	_check(lights.size() == 3 and l0 != null and not l0.shadow_enabled and is_equal_approx(l0.light_energy, sp.light_energy) and is_equal_approx(l0.omni_range, sp.light_range)
		and absf(lp.y - 2.9) < EPS and absf(lp.z - 0.45) < EPS and l0.light_color.is_equal_approx(warm) and warm.is_equal_approx(Color(1.0, 0.88, 0.7)),
		"sign lights: %d omni (want 3), no shadow, energy %.2f range %.1f colour %s (palette light_warm) at %s (2.9 m, 0.45 m out)" % [lights.size(), l0.light_energy if l0 else 0.0, l0.omni_range if l0 else 0.0, l0.light_color.to_html(false) if l0 else "", lp])
	var e0 := l0.light_energy
	var steady := true
	for f in 30:
		await process_frame
		for l in lights:
			steady = steady and is_equal_approx(l.light_energy, e0) and l.visible
	var flickers: Array = []
	for l in lights:
		flickers.append_array(l.find_children("*", "PsxFlicker", true, false))
	_check(steady and flickers.size() == 3 and flickers.all(func(fl): return not (fl as Node).is_processing() and (fl as PsxFlicker).preset == sp)
		and is_equal_approx(pm0.emission_energy_multiplier, glow0) and fb.dark_sign() == null and not (mids[0] as Node).is_processing(),
		"pristine: steady over 30 frames (%d PsxFlicker, preset sign_light, none running), no dark panel" % flickers.size())
	var keep_dark := sp.dark_panel_chance_decrepit
	sp.dark_panel_chance_decrepit = 1.0                      # force the dark panel for the check
	st.deterioration = 1.0
	var dark_p := fb.dark_sign()
	var lit_m: Array = mids.filter(func(m): return m != dark_p)
	var ll: OmniLight3D = (lit_m[0] as PsxBuildingPiece).lights()[0]
	var pl := (lit_m[0] as PsxBuildingPiece).get_active_material(ps) as BaseMaterial3D
	var emin := INF; var emax := -INF; var gmin := INF; var gmax := -INF
	for f in 180:
		await process_frame
		emin = minf(emin, ll.light_energy); emax = maxf(emax, ll.light_energy)
		gmin = minf(gmin, pl.emission_energy_multiplier); gmax = maxf(gmax, pl.emission_energy_multiplier)
	var dim := PsxTuning.snap(sp.light_colour_decrepit)
	_check(dark_p != null and mids.has(dark_p) and not dark_p.lights()[0].visible and is_equal_approx(dark_p.panel_glow(), 0.0) and lit_m.size() == 2
		and lit_m.all(func(m): return (m as PsxBuildingPiece).lights()[0].visible and (m as PsxBuildingPiece).panel_glow() > 0.0),
		"decrepit (chance 1 for the test): ONE dark panel (%s: light off, glow 0), the other 2 lit" % (dark_p.name if dark_p else "none"))
	_check(emax - emin > 0.02 and gmax - gmin > 0.01 and emax <= sp.light_energy_decrepit * 1.2 + 0.001 and dim.is_equal_approx(Color(0.82, 0.66, 0.46)),
		"decrepit flicker: light %.2f..%.2f (base %.2f), its panel glow %.2f..%.2f in sync over 3 s; base colour palette light_warm_dim" % [emin, emax, sp.light_energy_decrepit, gmin, gmax])
	sp.dark_panel_chance_decrepit = keep_dark
	st.deterioration = 0.0
	await process_frame
	_check(is_equal_approx(l0.light_energy, sp.light_energy) and flickers.all(func(fl): return not (fl as Node).is_processing()) and fb.dark_sign() == null,
		"back to pristine: steady again (no flicker running), no dark panel")
	(mids[1] as PsxBuildingPiece).lit = false
	var dark := (mids[1] as PsxBuildingPiece).get_active_material(ps) as BaseMaterial3D
	var l1: OmniLight3D = (mids[1] as PsxBuildingPiece).lights()[0]
	_check(not l1.visible and is_equal_approx((mids[1] as PsxBuildingPiece).panel_glow(), 0.0) and dark.uv1_offset.is_equal_approx(Vector3(0, 1.0 / 3.0, 0)) and l0.visible,
		"lit off: that middle's light hidden, its panel without glow (same row), the others stay on")
	(mids[1] as PsxBuildingPiece).lit = true
	fb.set_powered(false)
	var all_off := fb.sign_lights().all(func(l): return not l.visible) and mids.all(func(m): return is_equal_approx((m as PsxBuildingPiece).panel_glow(), 0.0))
	fb.set_powered(true)
	_check(all_off and fb.sign_lights().size() == 3 and fb.sign_lights().all(func(l): return l.visible) and mids.all(func(m): return (m as PsxBuildingPiece).panel_glow() > 0.5),
		"building power: set_powered(false) turns all 3 lights and panels off, true on again")

	# awning: brackets + 3 canvases, roller at 2.85 / 0.12 out (grid_offset), tinted, fixed, valance static
	var cv := fb.add_piece("Kit_AwningCanvas_200", Transform3D(Basis(), Vector3(10.25, 2.75, 0)))
	cv.grid_offset = Vector3(0, 0.1, 0.12)
	_check(fb.relative(cv).origin.is_equal_approx(Vector3(10.25, 2.85, 0.12)), "awning canvas with grid_offset (0, 0.1, 0.12): roller at %s" % fb.relative(cv).origin)
	cv.position = Vector3(10.31, 2.8, 0.2)
	_check(fb.relative(cv).origin.is_equal_approx(Vector3(10.25, 2.85, 0.12)), "grid_offset kept when moved at run time: %s" % fb.relative(cv).origin)
	cv.rotation_degrees = Vector3(0, 90, 0)
	var turned := fb.relative(cv)
	_check(turned.origin.is_equal_approx(Vector3(10.37, 2.85, 0.0)) or turned.origin.is_equal_approx(Vector3(10.37, 2.85, 0.25)), "grid_offset turns with the piece (yaw 90): %s" % turned.origin)
	cv.rotation_degrees = Vector3.ZERO
	cv.position = Vector3(10.25, 2.85, 0.12)
	var cm := cv.get_active_material(1) as BaseMaterial3D
	var val: MeshInstance3D = cv.kids()[0] if cv.kids().size() > 0 else null
	# the valance sways in the wind (batch 7d: PsxClothWind, the atlas shader): its tint is the instance uniform tint_color
	var vm := val.get_active_material(0) as ShaderMaterial if val else null
	var want_tint := Color(0.72, 0.13, 0.2).linear_to_srgb()
	var vt = val.get_instance_shader_parameter("tint_color") if val else null
	_check(cv.is_tinted() and cm.albedo_color.is_equal_approx(want_tint) and vm != null and vt is Color and (vt as Color).is_equal_approx(want_tint.srgb_to_linear())
		and cm.cull_mode == BaseMaterial3D.CULL_DISABLED and vm.shader.code.contains("cull_disabled") and vm.shader.code.contains("#define PSX_CLIP"),
		"canvas tint: default psx_tint_default -> %s on canvas and valance (double-sided, valance alpha clip, in the wind)" % cm.albedo_color.to_html(false))
	cv.tint = Color(0.1, 0.3, 0.6)
	cm = cv.get_active_material(1) as BaseMaterial3D
	vt = cv.kids()[0].get_instance_shader_parameter("tint_color")
	var other := fb.add_piece("Kit_AwningCanvas_200", Transform3D(Basis(), Vector3(12.25, 2.75, 0)))
	_check(cm.albedo_color.is_equal_approx(Color(0.1, 0.3, 0.6)) and vt is Color and (vt as Color).is_equal_approx(Color(0.1, 0.3, 0.6).srgb_to_linear())
		and (other.get_active_material(1) as BaseMaterial3D).albedo_color.is_equal_approx(want_tint), "tint per piece: this canvas blue, a new one keeps the default red")
	await physics_frame
	var cb := fb.shape_of(cv)
	var cbox := AABB(fb.global_transform.affine_inverse() * cb.global_position - (cb.shape as BoxShape3D).size / 2.0, (cb.shape as BoxShape3D).size)
	_check(fb.shapes_of(cv).size() == 1 and cbox.position.y > 2.3 and cbox.end.y < 2.95, "canvas box above head height: y %.2f..%.2f, no box for the valance" % [cbox.position.y, cbox.end.y])
	var hk := cv.awning_hooks()
	var br := fb.add_piece("Kit_AwningBracket_L", Transform3D(Basis(), Vector3(10.25, 2.75, 0)))
	_check(hk["retract"] and hk["wind"] != "" and br.awning_hooks()["crank"] == "Kit_AwningCrank" and not cv.is_processing() and cv.slide == 0.0,
		"awning hooks: retract %s, wind %s (the valance sways, PsxClothWind), crank %s (fixed at 100 %%)" % [hk["retract"], hk["wind"], br.awning_hooks()["crank"]])
	var plate := fb.add_piece("Kit_WallPlate", Transform3D(Basis(), Vector3(9.5, 1.5, 0)))
	plate.grid_offset = Vector3(0, 0, 0.05)
	await physics_frame
	var ps_box := (fb.shape_of(plate).shape as BoxShape3D).size
	_check(fb.relative(plate).origin.is_equal_approx(Vector3(9.5, 1.5, 0.05)) and ps_box.z < 0.02, "wall plate on a pillar face (z %.2f), tiny box %s" % [fb.relative(plate).origin.z, ps_box])
	_check(not fb.is_processing(), "idle: the facade building runs no process")
	fb.queue_free()
	st.queue_free()


## The lettering colour of a sign middle's panel (the texture under its panel UVs + its row offset).
func _row_colour(m: PsxBuildingPiece, s: int) -> String:
	var mat := m.get_active_material(s) as BaseMaterial3D
	var img := mat.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var uvs: PackedVector2Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_TEX_UV]
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for uv in uvs:
		lo = lo.min(uv); hi = hi.max(uv)
	var off := Vector2(mat.uv1_offset.x, mat.uv1_offset.y)
	var red := 0; var blue := 0; var black := 0
	for y in range(int((lo.y + off.y) * img.get_height()), int((hi.y + off.y) * img.get_height())):
		for x in range(int((lo.x + off.x) * img.get_width()), int((hi.x + off.x) * img.get_width())):
			var c := img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1))
			if c.r > c.g + 0.25 and c.r > c.b + 0.2:
				red += 1
			elif c.b > c.r + 0.25:
				blue += 1
			elif c.r + c.g + c.b < 0.6:
				black += 1
	if red > blue and red > black:
		return "red"
	return "blue" if blue > black else "black"


## Aim the player's camera at `target` (world) from `from` (building space of `b`) and update the aim.
func _aim(player: PsxPlayer, b: Node3D, from: Vector3, target: Vector3) -> void:
	player.teleport(b.global_transform * from, rad_to_deg(b.global_rotation.y))
	await physics_frame
	player.cam.look_at(target)
	player._update_aim()


func _press(player: PsxPlayer, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	player._unhandled_input(ev)


## A static box (or a ramp: rot_deg about x) for the step-up checks, size `size`, its top-front edge at `at`.
func _block(size: Vector3, centre: Vector3, rot_deg: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = centre
	sb.rotation_degrees = Vector3(rot_deg, 0, 0)
	root.add_child(sb)
	return sb


## S7 (step 10a): the player steps up to PsxPlayer.STEP_MAX (0.15 m). The scenario that failed in real play: start on
## the PAVEMENT in front of a Kit_Step (0.1 m, its front edge gave a 48 deg contact) at the sliding door and walk into
## the shop (floor tiles, top 0.1 m) through the open half. Then plain blocks: 0.15 climbs, 0.2 blocks; a 30 deg ramp
## is walked up, a 60 deg one is not; the camera rises smoothly (no pop).
func _step_up() -> void:
	if PsxBuilding.load_kit("").get("pieces", {}).get("Kit_SlideDoor_150") == null:
		print("SKIP step-up: building_openings is not in the manifest")
		return
	var sb := PsxBuilding.new()
	sb.name = "StepBuilding"
	sb.position = O + Vector3(-12, 0, -24)
	root.add_child(sb)
	await process_frame
	sb.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(0, 0, 0)))
	var door := sb.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(1.0, 0, 0)))
	var outer := sb.add_mounted("Kit_DoorLeaf_075", door, "outer")
	sb.add_mounted("Kit_DoorLeaf_075", door, "inner")
	sb.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(2.5, 0, 0)))
	for x in [0, 1, 2, 3]:
		for z in [0, -1, -2]:
			sb.add_piece("Kit_Floor_100", Transform3D(Basis(), Vector3(x, 0, z)))
	sb.add_piece("Kit_Step_200", Transform3D(Basis(), Vector3(0, 0, 0.25)))
	sb.add_piece("Kit_Step_200", Transform3D(Basis(), Vector3(2, 0, 0.25)))
	await physics_frame
	var lo: PsxBuildingLeaf = sb.piece_bodies.get(outer)
	lo.use()                                       # the open half: the outer leaf slides over the inner one
	while lo.moving():
		await physics_frame
	var player := PsxPlayer.new()
	root.add_child(player)
	player.teleport(sb.global_transform * Vector3(1.4, 0, 1.5), rad_to_deg(sb.global_rotation.y))
	for f in 10:
		await physics_frame
	var y0 := player.global_position.y
	var cam_step := 0.0
	var body_step := 0.0
	var last_cam := player.cam.global_position.y
	var last_y := player.global_position.y
	var p := Vector3.ZERO
	Input.action_press("move_forward")
	for f in 180:
		await physics_frame
		cam_step = maxf(cam_step, player.cam.global_position.y - last_cam)
		body_step = maxf(body_step, player.global_position.y - last_y)
		last_cam = player.cam.global_position.y
		last_y = player.global_position.y
		p = sb.global_transform.affine_inverse() * player.global_position
		if p.z < -1.5:
			break                                  # well inside the shop (the floor tiles reach z -3)
	Input.action_release("move_forward")
	_check(absf(y0 - sb.global_position.y) < 0.01 and p.z < -1.0 and absf(p.y - 0.1) < 0.01,
		"step-up: from the pavement (y %.3f) over the Kit_Step (0.1 m) through the open half of the sliding door into the shop: z %.2f, on the shop floor y %.3f"
			% [y0 - sb.global_position.y, p.z, p.y])
	_check(body_step <= PsxPlayer.STEP_MAX + 0.01 and cam_step < 0.05,
		"step-up is smooth: the body rises at most %.3f m in one frame, the camera at most %.3f m per frame (eased, STEP_EASE %.0f/s)" % [body_step, cam_step, PsxPlayer.STEP_EASE])
	# plain blocks, away from the building: 0.15 climbs, 0.2 blocks; ramps 30 deg climbs, 60 deg blocks
	var base := O + Vector3(-22, 0, 20)
	var results := {}
	var cases := [["step 0.15", 0.15, 0.0], ["step 0.20", 0.20, 0.0], ["ramp 30", 0.0, 30.0], ["ramp 60", 0.0, 60.0]]
	for i in cases.size():
		var c: Array = cases[i]
		var at := base + Vector3(i * 4.0, 0, 0)
		var blk: StaticBody3D
		if float(c[2]) == 0.0:
			blk = _block(Vector3(2, float(c[1]), 2), at + Vector3(0, float(c[1]) / 2.0, -1.0))
		else:
			# a ramp from the floor up toward -z: a 3 m long plank tilted by the angle, its low edge at the floor
			var ang := deg_to_rad(float(c[2]))
			var ln := 3.0
			blk = _block(Vector3(2, 0.1, ln), at + Vector3(0, ln / 2.0 * sin(ang) - 0.05 * cos(ang), -ln / 2.0 * cos(ang)), float(c[2]))
		await physics_frame
		player.teleport(at + Vector3(0, 0, 1.0), 0.0)
		for f in 10:
			await physics_frame
		var top := -INF
		var reach := INF
		Input.action_press("move_forward")
		for f in 60:
			await physics_frame
			top = maxf(top, player.global_position.y - at.y)
			reach = minf(reach, player.global_position.z - at.z)
		Input.action_release("move_forward")
		results[c[0]] = Vector3(0, top, reach)        # the highest point reached and the farthest z
		blk.queue_free()
	var s15: Vector3 = results["step 0.15"]; var s20: Vector3 = results["step 0.20"]
	var r30: Vector3 = results["ramp 30"]; var r60: Vector3 = results["ramp 60"]
	_check(absf(s15.y - 0.15) < 0.01 and s15.z < -0.5, "0.15 m step (STEP_MAX): climbed, on top at y %.3f, z %.2f" % [s15.y, s15.z])
	_check(s20.y < 0.01 and s20.z > 0.25, "0.20 m step: blocks (highest y %.3f, stops at z %.2f in front of it)" % [s20.y, s20.z])
	_check(r30.y > 0.5 and r30.z < -0.8, "30 deg ramp: walked up to y %.2f (z %.2f)" % [r30.y, r30.z])
	_check(r60.y < 0.2 and r60.z > 0.0, "60 deg ramp: too steep, stays below y %.2f, z %.2f" % [r60.y, r60.z])
	player.queue_free()
	sb.queue_free()


## Awning (S5, step 10a): the crank on Kit_AwningBracket_L rolls the whole awning (2 canvases, both brackets) up and
## out: hold E, the mouse wheel; canvas, valance, arms and boxes follow `extended`; the valance's wind fades.
func _awning() -> void:
	if PsxBuilding.load_kit("").get("pieces", {}).get("Kit_AwningCanvas_200") == null:
		print("SKIP awning: building_facade is not in the manifest")
		return
	var st := PsxSceneState.new()
	root.add_child(st)
	st.deterioration = 0.0
	var ab := PsxBuilding.new()
	ab.name = "AwningBuilding"
	ab.position = O + Vector3(20, 0, 22)
	root.add_child(ab)
	await process_frame
	var bl := ab.add_piece("Kit_AwningBracket_L", Transform3D(Basis(), Vector3(0.25, 2.75, 0)))
	bl.grid_offset = Vector3(-0.1, 0.1, 0)
	var cvs: Array[PsxBuildingPiece] = []
	for x in [0.25, 2.25]:
		var c := ab.add_piece("Kit_AwningCanvas_200", Transform3D(Basis(), Vector3(x, 2.75, 0)))
		c.grid_offset = Vector3(0, 0.1, 0.12)
		cvs.append(c)
	var br := ab.add_piece("Kit_AwningBracket_R", Transform3D(Basis(), Vector3(4.25, 2.75, 0)))
	br.grid_offset = Vector3(0, 0.1, 0)
	var lone := ab.add_piece("Kit_AwningCanvas_200", Transform3D(Basis(), Vector3(9.25, 2.75, 0)))
	lone.grid_offset = Vector3(0, 0.1, 0.12)
	await physics_frame
	var aw := bl.awning_pieces()
	var cranks := ab.cranks()
	_check(aw.size() == 4 and aw.has(cvs[0]) and aw.has(cvs[1]) and aw.has(br) and not aw.has(lone) and cranks.size() == 1 and ab.shapes_of(bl).size() == 1,
		"awning: the crank bracket's awning = %d pieces (2 canvases + 2 brackets; a canvas 5 m away is not in it), 1 crank body, the rod not in the static body" % aw.size())
	var c0 := cvs[0]
	var kit_mesh := c0.mesh
	var val0: MeshInstance3D = c0.kids()[0]
	var cw: PsxClothWind = null
	for ch in val0.get_children(true):
		if ch is PsxClothWind:
			cw = ch
	var amp1: float = (val0.get_instance_shader_parameter("wind_span") as Vector4).w
	var box1 := (ab.shape_of(c0).shape as BoxShape3D).size
	var arm1 := br.mesh.get_aabb().end.z
	# the player holds E on the crank rod
	var ck := cranks[0]
	var rod := bl.kid(bl.crank_kid())
	var player := PsxPlayer.new()
	root.add_child(player)
	await _aim(player, ab, Vector3(0.6, 0, 1.2), rod.global_transform * Vector3(0, -0.7, 0))
	var hint := player.hint.text
	_check(player.hovered == ck and hint.contains("hold E"), "player aims at the crank rod: '%s'" % hint)
	_press(player, "pickup")
	for f in 120:
		await physics_frame
	var ev := InputEventAction.new(); ev.action = "pickup"; ev.pressed = false
	player._unhandled_input(ev)
	var e_half := c0.extended
	for f in 30:
		await physics_frame
	var sp := ab.settings()
	_check(absf(e_half - (1.0 - 2.0 * sp.f("crank_speed"))) < 0.03 and is_equal_approx(c0.extended, e_half) and aw.all(func(p): return is_equal_approx(p.extended, e_half))
		and not ck.is_physics_processing() and is_equal_approx(lone.extended, 1.0),
		"hold E 2 s: rolled up to %.2f (crank_speed %.2f/s), all 4 pieces together, stops on release (still %.2f after 0.5 s), the other awning stays at 1.0" % [e_half, sp.f("crank_speed"), c0.extended])
	var d := c0.reach()
	var front := c0.mesh.get_aabb().end.z
	var vxf := val0.transform
	var amp_h: float = (val0.get_instance_shader_parameter("wind_span") as Vector4).w
	var box_h := (ab.shape_of(c0).shape as BoxShape3D).size
	_check(c0.mesh != kit_mesh and absf(front - (front_of(kit_mesh) - (1.0 - e_half) * d.y)) < 0.01 and absf(vxf.origin.z - (1.095 - (1.0 - e_half) * d.y)) < 0.005
		and absf(vxf.basis.y.y - e_half) < 0.005 and absf(amp_h - amp1 * e_half) < 0.0005 and box_h.z < box1.z - 0.3,
		"at %.2f: canvas front %.3f m out (full %.3f), valance hangs at z %.3f, rolled to %.2f of its height, wind sway %.4f (full %.4f), box depth %.2f (full %.2f)"
			% [e_half, front, front_of(kit_mesh), vxf.origin.z, vxf.basis.y.y, amp_h, amp1, box_h.z, box1.z])
	# again: the other way (out), then all the way up with Q (runs to the end)
	_press(player, "pickup")
	for f in 30:
		await physics_frame
	player._unhandled_input(ev)
	_check(c0.extended > e_half + 0.05, "hold E again: the crank turns the other way, out to %.2f" % c0.extended)
	_press(player, "use")
	var t := 0
	while ck.cranking() and t < 600:
		await physics_frame
		t += 1
	var box0 := (ab.shape_of(c0).shape as BoxShape3D).size
	var arm0 := br.mesh.get_aabb().end.z
	_check(is_equal_approx(c0.extended, 0.0) and not ck.cranking() and c0.mesh.get_aabb().end.z < 0.1 and not val0.visible and box0.z <= 0.13
		and arm1 > 1.1 and arm0 < 0.3 and absf(bl.crank_angle() - sp.f("crank_turns") * 360.0) < 0.01,
		"Q: rolled up to 0 and stopped: canvas within %.3f m of the roller, valance gone, box %.2f deep, arms folded %.2f -> %.2f m, rod turned %d times"
			% [c0.mesh.get_aabb().end.z, box0.z, arm1, arm0, int(bl.crank_angle() / 360.0)])
	player.wheel(-1.0)
	var e_w := c0.extended
	player.wheel(1.0)
	_check(is_equal_approx(e_w, sp.f("crank_wheel_step")) and is_equal_approx(c0.extended, 0.0), "mouse wheel on the crank: down rolls out one step (%.2f), up rolls it back (%.2f)" % [e_w, c0.extended])
	st.deterioration = 1.0
	_press(player, "pickup")
	for f in 60:
		await physics_frame
	player._unhandled_input(ev)
	_check(absf(c0.extended - sp.f("crank_speed")) < 0.03 and is_equal_approx(sp.f("crank_speed"), sp.crank_speed_decrepit), "decrepit: a stiff crank, 1 s rolls out only %.2f" % c0.extended)
	st.deterioration = 0.0
	bl.extended = 1.0
	await physics_frame
	_check(c0.mesh == kit_mesh and val0.visible and (ab.shape_of(c0).shape as BoxShape3D).size.is_equal_approx(box1) and is_equal_approx((val0.get_instance_shader_parameter("wind_span") as Vector4).w, amp1)
		and not ck.is_physics_processing() and cw != null and is_equal_approx(cw.amount, 1.0),
		"extended = 1 (Inspector / code on any awning piece): the shared kit mesh, the full box and the full wind sway again, no process")
	player.queue_free()
	ab.queue_free()
	st.queue_free()


## The far front (max z) of a mesh in its own space.
func front_of(m: Mesh) -> float:
	return m.get_aabb().end.z


## Sliding doors (step 10a): the player and a prop push a leaf along its track within its limits; the frame's
## `locked` stops that (E shows "locked") and flips the open sign to 準備中; locked glass still breaks.
func _doors() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_SlideDoor_150") == null or k.get("pieces", {}).get("Kit_OpenSign") == null:
		print("SKIP doors: building_openings is not in the manifest")
		return
	var db := PsxBuilding.new()
	db.name = "DoorBuilding"
	db.position = O + Vector3(-4, 0, 24)
	root.add_child(db)
	await process_frame
	var frame := db.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(0, 0, 0)))
	var outer := db.add_mounted("Kit_DoorLeaf_075", frame, "outer")
	var inner := db.add_mounted("Kit_DoorLeaf_075", frame, "inner")
	var plate := db.add_piece("Kit_OpenSign", Transform3D(Basis(), Vector3(0.5, 1.75, -0.25)))
	await physics_frame
	var lo: PsxBuildingLeaf = db.piece_bodies.get(outer)
	var li: PsxBuildingLeaf = db.piece_bodies.get(inner)
	var plate_mesh := plate.mesh
	_check(not frame.locked and plate.flip_frame() == frame and not plate.flipped() and plate.mesh == k["pieces"]["Kit_OpenSign"]["mesh"],
		"sliding frame: locked defaults to false (open for business), the open sign near it shows 営業中 (as exported)")
	# the player walks diagonally against the outer leaf: it slides with his walk along the track, to its limit
	var player := PsxPlayer.new()
	root.add_child(player)
	player.teleport(db.global_transform * Vector3(0.2, 0, 0.45), -45.0)
	for f in 10:
		await physics_frame
	Input.action_press("move_forward")
	var s_mid := 0.0
	for f in 60:
		await physics_frame
		if f == 15:
			s_mid = outer.slide
	Input.action_release("move_forward")
	_check(s_mid > 0.05 and absf(outer.slide - 0.75) < 0.03 and lo.is_open and is_equal_approx(inner.slide, 0.0),
		"player push: walking against the outer leaf slides it (%.2f m after 0.25 s) to its limit %.2f (track 0..0.75); the inner leaf stays" % [s_mid, outer.slide])
	lo.close_now()
	await physics_frame
	# a loose prop sliding against the inner leaf's shop face pushes it toward its open end (-0.75)
	var box := RigidBody3D.new()
	var bcs := CollisionShape3D.new(); var bbs := BoxShape3D.new(); bbs.size = Vector3(0.3, 0.3, 0.3)
	bcs.shape = bbs; box.add_child(bcs); box.mass = 2.0
	box.position = db.global_transform * Vector3(1.2, 0.2, -0.32)
	root.add_child(box)
	await physics_frame
	for f in 45:
		box.linear_velocity = db.global_basis * Vector3(-1.0, 0, 0.3)
		await physics_frame
	var s_prop := inner.slide
	_check(s_prop < -0.15 and s_prop >= -0.75, "prop push: a 2 kg box sliding along the inner leaf (shop side) pushes it to %.2f (track -0.75..0)" % s_prop)
	box.queue_free()
	li.close_now()
	await physics_frame
	# locked: no push, no E ("locked"), the sign flips to 準備中; open leaves close when the frame locks
	lo.use()
	while lo.moving():
		await physics_frame
	frame.locked = true
	var t := 0
	while lo.moving() or t < 2:
		await physics_frame
		t += 1
	_check(is_equal_approx(outer.slide, 0.0) and plate.flipped() and plate.mesh != plate_mesh and absf(plate.mesh.get_aabb().get_center().z + plate_mesh.get_aabb().get_center().z) < 0.001,
		"locked: the open leaf closes (%.2f), the open sign turns 180 deg to 準備中" % outer.slide)
	player.teleport(db.global_transform * Vector3(0.2, 0, 0.45), -45.0)
	for f in 10:
		await physics_frame
	Input.action_press("move_forward")
	for f in 60:
		await physics_frame
	Input.action_release("move_forward")
	var pushed := outer.slide
	await _aim(player, db, Vector3(0.4, 0, 1.0), lo.global_transform * Vector3(0.372, 1.0, -0.02))
	var hint := player.hint.text
	_press(player, "pickup")
	for f in 10:
		await physics_frame
	_check(is_equal_approx(pushed, 0.0) and hint.contains("locked") and not lo.is_open and is_equal_approx(outer.slide, 0.0),
		"locked: the walk does not push it (%.2f), E shows '%s' and does nothing" % [pushed, hint])
	var glass := ""
	for kd in outer.kid_infos():
		if kd["extras"].has("psx_impact_class"):
			glass = String(kd["name"])
	lo.smash()
	await physics_frame
	_check(outer.is_kid_broken(glass) and String(outer.kid_info(glass)["extras"]["psx_impact_class"]) == "tempered", "locked door: its tempered glass still breaks (B / impacts)")
	db.restore_glass()
	frame.locked = false
	await physics_frame
	_check(not plate.flipped() and plate.mesh == plate_mesh and lo.can_open() and lo.hint() == "E open", "unlocked: the sign shows 営業中 again, E opens")
	player.queue_free()
	db.queue_free()


## Store room (building_storeroom): hinged leaves on the frame's psx_hinges, padlock, hasp bar, closet.
func _storeroom() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_HingeDoor_125") == null:
		print("SKIP store room: building_storeroom is not in the manifest")
		return
	var b := PsxBuilding.new()
	b.name = "StoreRoom"
	b.position = O + Vector3(14, 0, 10)
	b.rotation.y = PI                                # turned: everything in the building's space
	root.add_child(b)
	await process_frame
	_check(not b.piece_names().has("Kit_Padlock") and not b.piece_names().has("Kit_Hasp_Staple") and b.piece_names().has("Kit_PlankLeaf_0625"),
		"store room: staple and padlock are fittings of the leaf, not pieces")
	var door := b.add_piece("Kit_HingeDoor_125")
	var ll := b.add_mounted("Kit_PlankLeaf_0625", door, "left")
	var lr := b.add_mounted("Kit_PlankLeaf_0625", door, "right")
	# the closet (as in the Zoo sample, frame at x 0): side walls, back wall 1.75 behind the front, floor
	for w in [["Kit_WallG_100", Vector3(-0.25, 0, -1.75), -90.0], ["Kit_WallG_050", Vector3(-0.25, 0, -0.75), -90.0],
			["Kit_WallG_100", Vector3(1.5, 0, -1.75), 90.0], ["Kit_WallG_050", Vector3(1.5, 0, -0.75), 90.0],
			["Kit_WallG_100", Vector3(1.5, 0, -1.75), 180.0], ["Kit_WallG_050", Vector3(0.5, 0, -1.75), 180.0], ["Kit_WallG_025", Vector3(0.0, 0, -1.75), 180.0],
			["Kit_Floor_100", Vector3(-0.75, 0, 0), 0.0], ["Kit_Floor_100", Vector3(0.25, 0, 0), 0.0], ["Kit_Floor_100", Vector3(-0.75, 0, -1), 0.0], ["Kit_Floor_100", Vector3(0.25, 0, -1), 0.0]]:
		b.add_piece(w[0], Transform3D(Basis(Vector3.UP, deg_to_rad(w[2])), w[1]))
	await physics_frame
	var rl := b.relative(ll); var rr := b.relative(lr)
	_check(rl.origin.distance_to(Vector3(0.063, 1.935, 0.01)) < EPS and rl.basis.x.is_equal_approx(Vector3(-1, 0, 0)) and rl.basis.y.is_equal_approx(Vector3(0, -1, 0))
		and rr.origin.distance_to(Vector3(1.187, 0.015, 0.01)) < EPS and rr.basis.is_equal_approx(Basis()) and ll.track == "left" and lr.track == "right",
		"hinged leaves mounted from psx_hinges: left %s turned 180 (x %s), right %s" % [rl.origin, rl.basis.x, rr.origin])
	var kl: Array = ll.kids().map(func(c): return String(c.name)); var kr: Array = lr.kids().map(func(c): return String(c.name))
	_check(kl.has("Kit_Hasp_Staple") and kl.has("Kit_Padlock") and not kl.has("Kit_Hasp") and kr.has("Kit_Hasp") and kr.has("Kit_Hasp_Bar") and not kr.has("Kit_Padlock"),
		"fittings per side: left %s, right %s" % [kl, kr])
	var pad_mesh := ll.kid("Kit_Padlock")
	var pad_g := b.global_transform.affine_inverse() * pad_mesh.global_position
	var stp_g := b.global_transform.affine_inverse() * ll.kid("Kit_Hasp_Staple").global_position
	_check(pad_g.distance_to(Vector3(0.606, 0.9945, 0.016)) < EPS and stp_g.distance_to(Vector3(0.5925, 0.975, 0.0)) < EPS and pad_mesh.visible,
		"padlock %s and staple %s at their GLB places on the left leaf, padlock shown" % [pad_g, stp_g])
	var bl: PsxBuildingLeaf = b.piece_bodies.get(ll); var br: PsxBuildingLeaf = b.piece_bodies.get(lr)
	var pad: PsxBuildingPadlock = null; var hasp: PsxBuildingHasp = null
	for a in bl.attachments + br.attachments:
		if a is PsxBuildingPadlock: pad = a
		if a is PsxBuildingHasp: hasp = a
	_check(bl != null and br != null and pad != null and hasp != null and b.leaves().size() == 2 and b.shapes_of(door).size() == 4
		and b.glass_of(ll).size() == 1 and String(b.glass_of(ll)[0].get_meta("psx_impact_class")) == "padlock",
		"bodies: 2 hinged leaves, a padlock body (impact class %s), a hasp bar body; frame 4 boxes" % (b.glass_of(ll)[0].get_meta("psx_impact_class") if b.glass_of(ll).size() > 0 else "-"))

	# 1. a locked door does not open
	_check(door.locked and door.padlocked() and br.hint() == "locked", "locked by default: padlock on, leaf hint '%s'" % br.hint())
	br.use(); bl.use(); hasp.use()
	for f in 40:
		await physics_frame
	_check(lr.swing == 0.0 and ll.swing == 0.0 and not br.is_open and lr.bar == 0.0 and hasp.hint() == "locked (padlock)",
		"locked door: E on the leaves and the bar does nothing (swing %.1f / %.1f, bar %.1f)" % [lr.swing, ll.swing, lr.bar])
	var player := PsxPlayer.new()
	root.add_child(player)
	var p := await _walk(player, b, Vector3(0.625, 0, 1.5), rad_to_deg(b.global_rotation.y), 2.5)
	_check(p.z > 0.2, "locked door blocks the player: stops at z %.2f" % p.z)

	# 2. B on the padlock drops it as a loose prop
	await _aim(player, b, Vector3(0.6, 0, 1.0), pad_mesh.global_position)
	var aimed := player.hovered
	var hint_txt := player.hint.text
	_press(player, "break")
	var loose: PsxProp = door.loose_padlock
	_check(aimed == pad and hint_txt.contains("B") and loose != null and is_equal_approx(loose.mass, 0.3) and not loose.freeze and not door.locked
		and not pad_mesh.visible and pad.get_children().all(func(c): return not (c is CollisionShape3D) or c.disabled),
		"B on the padlock (aimed %s, hint '%s'): loose prop %.2f kg, door unlocked, padlock mesh and body gone" % [aimed.name if aimed else "nothing", hint_txt, loose.mass if loose else 0.0])
	var y0 := loose.global_position.y if loose else 0.0
	for f in 150:
		await physics_frame
	_check(loose != null and loose.global_position.y < y0 - 0.5 and loose.global_position.y > -0.05 and String(loose.get_meta("psx_impact_class", "")) == "padlock"
		and loose.collision_info.get("shape") == "box",
		"the loose padlock dropped from %.2f to %.2f m and lies there (impact class %s kept for step 9)" % [y0, loose.global_position.y if loose else 0.0, loose.get_meta("psx_impact_class", "") if loose else ""])

	# 3. the bar flips; a leaf then swings to 100 deg and stops
	br.use()
	await physics_frame
	_check(not br.is_open and lr.swing == 0.0 and br.hint().begins_with("barred"), "bar down: the leaf stays shut (hint '%s')" % br.hint())
	var bar_mesh := lr.kid("Kit_Hasp_Bar")
	var tip0 := b.global_transform.affine_inverse() * (bar_mesh.global_transform * Vector3(-0.085, 0, 0))
	await _aim(player, b, Vector3(0.65, 0, 1.0), bar_mesh.global_transform * Vector3(-0.04, 0, 0))
	aimed = player.hovered
	_press(player, "use")
	var t := 0.0
	while hasp.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	var tip1 := b.global_transform.affine_inverse() * (bar_mesh.global_transform * Vector3(-0.085, 0, 0))
	_check(aimed == hasp and is_equal_approx(lr.bar, 170.0) and tip1.x > tip0.x + 0.15 and absf(tip1.y - tip0.y) < EPS,
		"E on the bar (aimed %s): flips to %.1f deg in %.2f s, its tip moved from x %.3f to %.3f (off the staple)" % [aimed.name if aimed else "nothing", lr.bar, t, tip0.x, tip1.x])
	var edge0 := b.global_transform.affine_inverse() * (lr.global_transform * Vector3(-0.559, 1.0, 0))
	player.teleport(b.global_transform * Vector3(0.65, 0, 2.5))   # out of the swing (a physics door stalls on the player, QA job 2)
	await physics_frame
	br.use()
	t = 0.0
	while br.moving() and t < 5.0:
		await physics_frame
		t += 1.0 / 60.0
	for f in 30:
		await physics_frame
	var rr1 := b.relative(lr)
	var ang := rad_to_deg(rr.basis.x.signed_angle_to(rr1.basis.x, Vector3.UP))
	var edge1 := b.global_transform.affine_inverse() * (lr.global_transform * Vector3(-0.559, 1.0, 0))
	_check(absf(lr.swing - 100.0) < 0.3 and absf(absf(ang) - 100.0) < 0.3 and edge1.z > edge0.z + 0.5 and rr1.origin.distance_to(rr.origin) < EPS and br.is_open,
		"right leaf: E -> swings %.2f deg (turned %.2f) in %.2f s and stops; free edge out to the street z %.3f -> %.3f, hinge kept" % [lr.swing, ang, t, edge0.z, edge1.z])
	var bl_edge0 := b.global_transform.affine_inverse() * (ll.global_transform * Vector3(-0.559, -1.0, 0))
	bl.use()
	while bl.moving():
		await physics_frame
	var bl_edge1 := b.global_transform.affine_inverse() * (ll.global_transform * Vector3(-0.559, -1.0, 0))
	_check(absf(ll.swing - 100.0) < 0.3 and bl_edge1.z > bl_edge0.z + 0.5 and absf(bl_edge1.y - bl_edge0.y) < EPS,
		"left leaf (turned 180): swings %.1f deg, outward too (free edge z %.3f -> %.3f)" % [ll.swing, bl_edge0.z, bl_edge1.z])
	_check(hasp.hint() == "close the doors first", "bar cannot close while a leaf is open: '%s'" % hasp.hint())

	# 4. the player walks into the closet through the open leaves
	player.cam.rotation = Vector3.ZERO
	p = await _walk(player, b, Vector3(0.625, 0, 1.5), rad_to_deg(b.global_rotation.y), 3.0)
	_check(p.z < -0.8 and p.z > -1.55 and p.x > 0.0 and p.x < 1.25, "open door: the player walks into the closet to (%.2f, %.2f, %.2f) (back wall inside face -1.55)" % [p.x, p.y, p.z])
	player.queue_free()

	# 5. restore hook (Gym, Zoo)
	b.restore_padlocks()
	await physics_frame
	_check(door.locked and ll.swing == 0.0 and lr.swing == 0.0 and lr.bar == 0.0 and (not is_instance_valid(loose) or loose.is_queued_for_deletion()),
		"restore_padlocks(): padlock back, leaves shut, bar down, the loose padlock removed")
	_check(pad_mesh.visible and not pad.get_children().filter(func(c): return c is CollisionShape3D).any(func(c): return c.disabled) and br.hint() == "locked",
		"restored: padlock mesh and body back, leaf '%s'" % br.hint())
	_check(not b.is_processing() and not br.is_physics_processing() and not lr.is_processing(), "idle: the store-room door runs no process")
	b.queue_free()


## The wall shelf (fixture tier): a static body, one box per collision part, footprint grid snap; a box rests on its
## middle deck.
func _shelf() -> void:
	var a := PsxKit.asset("wall_shelf")
	if a.is_empty() or not PsxKit.is_fixture(a):
		print("SKIP wall shelf: no fixture wall_shelf in the manifest")
		return
	var f := PsxKit.fixture(a)
	f.position = O + Vector3(-6.13, 0.0, 14.07)
	f.rotation_degrees = Vector3(0, 93.0, 0)
	root.add_child(f)
	await physics_frame
	var fb := f.footprint_box()
	var lo := Vector3(INF, 0, INF)
	for i in 8:
		var c := f.transform * (fb.position + Vector3(fb.size.x if i & 1 else 0.0, fb.size.y if i & 4 else 0.0, fb.size.z if i & 2 else 0.0))
		lo = Vector3(minf(lo.x, c.x), 0, minf(lo.z, c.z))
	var on_grid := absf(lo.x / 0.25 - roundf(lo.x / 0.25)) < 1e-3 and absf(lo.z / 0.25 - roundf(lo.z / 0.25)) < 1e-3
	_check(f is StaticBody3D and f.find_children("*", "RigidBody3D", true, false).is_empty() and f.boxes().size() == 7 and on_grid
		and absf(f.rotation_degrees.y - 95.0) < 0.01 and f.grid_footprint.is_equal_approx(Vector2(1.0, 0.5)),
		"wall shelf: static (no RigidBody3D), %d boxes (3 decks + 4 uprights), yaw 93 -> %.1f (5 deg steps), turned footprint 1.0 x 0.5: its box corner on the 0.25 grid %s" % [f.boxes().size(), f.rotation_degrees.y, lo])
	f.rotation_degrees = Vector3(0, 90.0, 0)
	await physics_frame
	var fb90 := f.transform * fb
	_check(absf(fb90.size.x - 0.5) < 1e-3 and absf(fb90.size.z - 1.0) < 1e-3 and absf(fb90.position.x / 0.25 - roundf(fb90.position.x / 0.25)) < 1e-3
		and absf(fb90.position.z / 0.25 - roundf(fb90.position.z / 0.25)) < 1e-3,
		"wall shelf at yaw 90: the footprint box is exactly 0.5 x 1.0 on the grid (%s)" % fb90)
	f.rotation_degrees = Vector3.ZERO
	f.position = O + Vector3(-6.0, 0.0, 14.0)
	var crate := RigidBody3D.new()
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.4, 0.3, 0.3); cs.shape = bs
	crate.add_child(cs)
	crate.mass = 8.0
	root.add_child(crate)
	crate.global_position = f.global_transform * Vector3(0.5, 0.75 + 0.15 + 0.2, 0.225)
	for i in 180:
		await physics_frame
	var bottom := (f.global_transform.affine_inverse() * crate.global_position).y - 0.15
	_check(absf(bottom - 0.75) < 0.01 and crate.linear_velocity.length() < 0.05,
		"an 8 kg box dropped on the middle deck rests on it: bottom at %.3f m (deck top 0.75), speed %.3f" % [bottom, crate.linear_velocity.length()])
	var shelf_pos := f.global_position
	for i in 30:
		await physics_frame
	_check(f.global_position == shelf_pos, "the shelf does not move under the box (static)")
	crate.queue_free()
	f.queue_free()


## Services (building_services, step 3c interim): pipes and conduit at their wall offset, cable anchors, the tap and
## its water stream; the store room's fittings read psx_mount_side.
func _services() -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_Tap") == null:
		print("SKIP services: building_services is not in the manifest")
		return
	var b := PsxBuilding.new()
	b.name = "Services"
	b.position = O + Vector3(-12, 0, -10)
	b.rotation.y = deg_to_rad(-90.0)                 # turned: everything in the building's space
	root.add_child(b)
	await process_frame

	# 1. pipes and conduit snap at their wall offset in front of a wall face (also on a wall turned 90 deg)
	var wa := b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(0, 0, 0)))
	var wb := b.add_piece("Kit_WallG_100", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(2.0, 0, 0)))
	var faces := b.wall_faces()
	var fa: Dictionary = faces.filter(func(f): return f["xf"] == b.relative(wa) and f["n"] > 0)[0]
	var fb: Dictionary = faces.filter(func(f): return f["xf"] == b.relative(wb) and f["n"] > 0)[0]
	for t in [["Kit_Pipe_100", wa, fa, Vector3(0.37, 0.6, 0.1), 0.07, 0.0433], ["Kit_Conduit_100", wa, fa, Vector3(1.13, 1.1, 0.01), 0.035, 0.013],
			["Kit_Pipe_050", wb, fb, Vector3(2.13, 0.3, -0.4), 0.07, 0.0433], ["Kit_PipeHopper", wb, fb, Vector3(2.04, 2.0, -0.7), 0.07, 0.07]]:
		var wr: Transform3D = b.relative(t[1])
		var p := b.add_piece(t[0], Transform3D(wr.basis, t[3]))
		var local: Vector3 = wr.affine_inverse() * b.relative(p).origin      # in the wall's space: z = in front of its face
		var gap: float = local.z - float(t[2]["z"])
		var back_ok := true
		for bx in p.boxes():
			var back := (wr.affine_inverse() * b.relative(p) * ((bx["center"] as Vector3) - Vector3(0, 0, (bx["size"] as Vector3).z / 2.0))).z
			back_ok = back_ok and back >= float(t[2]["z"]) - EPS
		var on_grid: bool = Vector2(local.x, local.y).is_equal_approx(Vector2(local.x, local.y).snapped(Vector2(0.25, 0.25)))
		_check(absf(gap - float(t[4])) < EPS and on_grid and back_ok and b.relative(p).basis.is_equal_approx(wr.basis),
			"%s on %s: snapped to %s, its axis %.3f m in front of the wall face (want %.3f), x / y on the grid, box not in the wall" % [t[0], (t[1] as Node).name, b.relative(p).origin, gap, t[4]])

	# 2. cable anchors: every SOCKET_anchor* a named PsxCableAnchor in the group, with its piece and index
	var clamp := b.add_piece("Kit_PipeClamp", Transform3D(Basis(), Vector3(0.25, 1.0, 0)))
	var cclamp := b.add_piece("Kit_ConduitClamp", Transform3D(Basis(), Vector3(1.0, 1.5, 0)))
	var jbox := b.add_piece("Kit_JunctionBox", Transform3D(Basis(), Vector3(1.25, 0.5, 0)))
	var brk := b.add_piece("Kit_InsulatorBracket", Transform3D(Basis(), Vector3(1.0, 2.75, 0)))
	await process_frame
	var mine := get_nodes_in_group(PsxCableAnchor.GROUP).filter(func(a): return (a as PsxCableAnchor).piece != null and (a as PsxCableAnchor).piece.building == b)
	var ba := b.cable_anchors()
	var names: Array = ba.map(func(a): return "%s:%s" % [a.anchor_id(), a.socket])
	var clamp_a: Vector3 = b.global_transform.affine_inverse() * clamp.anchors()[0].global_position if clamp.anchors().size() > 0 else Vector3.ZERO
	var br_a: Array = brk.anchors().map(func(a): return a.index)
	_check(ba.size() == 5 and mine.size() == 5 and clamp.anchors().size() == 1 and cclamp.anchors().size() == 1 and jbox.anchors().size() == 1 and br_a == [0, 1]
		and brk.anchors()[1].socket == "SOCKET_anchor_2" and brk.anchors()[1].name == "Anchor1" and clamp_a.distance_to(Vector3(0.25, 1.0, 0.07)) < EPS,
		"cable anchors: %d in the building, %d in the group %s (want 5): %s; pipe clamp anchor at %s (the pipe axis 0.07 out)" % [ba.size(), mine.size(), PsxCableAnchor.GROUP, names, clamp_a])

	# 3. the tap: E turns the handle 0 -> 90 deg, the water runs only while it is open
	var tp := b.add_piece("Kit_Tap", Transform3D(Basis(), Vector3(0.75, 0.6, 0)))
	tp.grid_offset = Vector3(0, 0.1, 0)              # 0.6 m as in the Zoo sample
	await physics_frame
	var tb: PsxBuildingTap = b.piece_bodies.get(tp)
	_check(tb != null and tp.own_body() and b.shape_of(tp) == null and tb.freeze and tb.get_children().filter(func(c): return c is CollisionShape3D).size() == 1
		and tb.stream != null and b.taps() == [tb] and tb.is_in_group(PsxBuildingTap.GROUP) and absf(b.relative(tp).origin.y - 0.6) < EPS,
		"tap: own frozen body with its box (none in the static body), a water stream at SOCKET_water, in group %s; at %.2f m (grid_offset 0.1)" % [PsxBuildingTap.GROUP, b.relative(tp).origin.y])
	if tb == null:
		b.queue_free()
		return
	var toggles: Array = []
	tb.water_toggled.connect(func(on): toggles.append(on))
	var handle := tp.kid("Kit_TapHandle")
	var h0 := handle.transform.basis
	_check(not tb.stream.stream.emitting and not tb.stream.splash.emitting and not tb.is_running() and not tb.stream.is_physics_processing(),
		"tap shut: no water (stream and splash not emitting, no process)")
	var player := PsxPlayer.new()
	root.add_child(player)
	await _aim(player, b, Vector3(0.75, 0, 1.0), handle.global_position)
	var aimed := player.hovered
	var hint_txt := player.hint.text
	_press(player, "use")
	var t := 0.0
	var early_on := false
	while tb.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
		if tp.tap < 0.4:
			early_on = early_on or tb.stream.stream.emitting
	var turned := rad_to_deg(h0.x.signed_angle_to(handle.transform.basis.x, h0.y))
	var settings := b.settings()
	_check(aimed == tb and hint_txt.contains("turn on") and is_equal_approx(tp.tap, 90.0) and absf(turned - 90.0) < 0.01 and absf(t - 90.0 / settings.f("tap_speed")) < 0.05 and tb.is_open,
		"E on the tap (aimed %s, hint '%s'): the handle turns to %.1f deg (mesh turned %.2f about its axis) in %.2f s (tap_speed %.0f deg/s)" % [aimed.name if aimed else "nothing", hint_txt, tp.tap, turned, t, settings.f("tap_speed")])
	for f in 20:
		await physics_frame
	var hit := tb.hit()
	var sock_y := tb.stream.global_position.y - b.global_position.y
	_check(tb.is_running() and tb.stream.stream.emitting and tb.stream.splash.emitting and not hit.is_empty() and absf((hit["position"] as Vector3).y - b.global_position.y) < 0.01
		and absf(tb.stream.fall_height() - sock_y) < 0.01 and absf(sock_y - (0.6 - 0.105)) < EPS and toggles == [true] and not early_on,
		"open: water runs from SOCKET_water at %.3f m (want 0.495), lands on the floor (fall %.3f m) with a splash, water_toggled %s" % [sock_y, tb.stream.fall_height(), toggles])
	var st := tb.stream.stream
	var drop_t := st.lifetime
	var v0 := settings.f("water_speed")
	var fall := v0 * drop_t + 0.5 * 9.8 * drop_t * drop_t
	_check(st.amount == int(settings.f("water_amount")) and absf(fall - sock_y) < 0.005 and st.direction == Vector3.DOWN and not st.local_coords
		and is_equal_approx(PsxTuning.snap(settings.v("water_colour")).r, ((st.mesh as BoxMesh).material as StandardMaterial3D).albedo_color.r),
		"stream: %d drops (preset water_amount), lifetime %.3f s = the fall to the floor (%.3f m), palette water colour %s" % [st.amount, drop_t, fall, ((st.mesh as BoxMesh).material as StandardMaterial3D).albedo_color])
	var hose = tb.hose_socket()
	_check(hose is Transform3D and (b.global_transform.affine_inverse() * (hose as Transform3D).origin).distance_to(Vector3(0.75, 0.6 - 0.088, 0.145)) < EPS,
		"hooks (step 9): hose_socket() at SOCKET_hose %s, hit(), water_toggled, is_running()" % [b.global_transform.affine_inverse() * (hose as Transform3D).origin if hose is Transform3D else hose])
	# a box put under the running tap: the stream lands on it (the ray runs again while running)
	var box := StaticBody3D.new()
	var bcs := CollisionShape3D.new(); var bbs := BoxShape3D.new(); bbs.size = Vector3(0.3, 0.2, 0.3); bcs.shape = bbs; box.add_child(bcs)
	root.add_child(box)
	box.global_position = tb.stream.global_position - Vector3(0, tb.stream.global_position.y - b.global_position.y - 0.1, 0)
	for f in PsxWaterStream.RECAST + 2:
		await physics_frame
	_check(not tb.hit().is_empty() and tb.hit()["collider"] == box and absf(tb.stream.fall_height() - (sock_y - 0.2)) < 0.01,
		"a box put under the running tap: the stream now lands on it (fall %.3f m)" % tb.stream.fall_height())
	box.queue_free()
	# close again
	tb.use()
	t = 0.0
	var late_off := false
	while tb.moving() and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
		if tp.tap > 1.0:
			late_off = late_off or not tb.stream.stream.emitting
	_check(tp.tap == 0.0 and handle.transform.basis.is_equal_approx(h0) and not tb.stream.stream.emitting and not tb.stream.splash.emitting and not tb.is_running()
		and toggles == [true, false] and not late_off and not tb.stream.is_physics_processing() and not tb.is_open,
		"E again: the handle turns back to %.1f deg, the water stops (emitting %s, water_toggled %s), no process" % [tp.tap, tb.stream.stream.emitting, toggles])
	player.queue_free()
	b.queue_free()

	# 4. the store room's fittings read psx_mount_side (the note is the fallback)
	var leaf: Dictionary = k["pieces"].get("Kit_PlankLeaf_0625", {})
	var sides := {}
	for kd in leaf.get("children", []):
		if kd["name"] in ["Kit_Hasp", "Kit_Hasp_Staple"]:
			sides[kd["name"]] = [String(kd["extras"].get("psx_mount_side", "")), String(kd["side"])]
	_check(sides.get("Kit_Hasp", []) == ["right", "right"] and sides.get("Kit_Hasp_Staple", []) == ["left", "left"]
		and PsxBuilding._side_of({"psx_mount_side": "right", "psx_mount_note": "left leaf"}) == "right"
		and PsxBuilding._side_of({"psx_mount_note": "left leaf (rotY 180)"}) == "left",
		"store room: fittings take psx_mount_side (Kit_Hasp / Kit_Hasp_Staple [extra, side] %s), psx_mount_note only as the fallback" % sides)


## Rotation (pack grid.rotation_step_deg, 5 deg): snap_basis numbers, a horizontal pipe run along a wall at its wall
## offset, a tipped wall's box, a leaf on a tipped frame. Away from the origin, in a turned building.
func _rotation() -> void:
	var y37 := PsxBuildingPiece.snap_basis(Basis(Vector3.UP, deg_to_rad(37.0)), 5.0).get_euler() * (180.0 / PI)
	var x92 := PsxBuildingPiece.snap_basis(Basis.from_euler(Vector3(deg_to_rad(92.4), 0, 0)), 5.0)
	var exact := true
	for c in 3:
		for i in 3:
			exact = exact and (x92[c][i] == -1.0 or x92[c][i] == 0.0 or x92[c][i] == 1.0)
	var b270 := PsxBuildingPiece.snap_basis(Basis(Vector3.UP, deg_to_rad(271.0)), 5.0)
	var b0 := PsxBuildingPiece.snap_basis(Basis.from_euler(Vector3(deg_to_rad(33), deg_to_rad(-122), deg_to_rad(47))), 5.0)
	var bn := b0
	for i in 100:
		bn = PsxBuildingPiece.snap_basis(bn, 5.0)
	var x90 := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	_check(absf(y37.y - 35.0) < 1e-4 and exact and x92 == x90 and b270.x == Vector3(0, 0, 1) and b270.z == Vector3(-1, 0, 0)
		and bn == b0 and absf(b0.get_euler().x * 180.0 / PI - 35.0) < 1e-4,
		"snap_basis: yaw 37 -> %.2f, pitch 92.4 -> exactly 90 (%s %s), yaw 271 -> exactly 270, (33, -122, 47) -> %s, 100 snaps again: no drift (%s)" % [y37.y, exact, x92, b0.get_euler() * (180.0 / PI), bn == b0])

	var b := PsxBuilding.new()
	b.name = "Rotation"
	b.position = O + Vector3(18, 0, -14)
	b.rotation.y = deg_to_rad(35.0)                    # a building turned off the world axes
	root.add_child(b)
	await process_frame
	# a piece turned by the gizmo in the game: (0, 37, 0) -> 35, (92.4, 0, 0) -> 90
	var pl := b.add_piece("Kit_PillarG", Transform3D(Basis(), Vector3(4, 0, 4)))
	pl.rotation_degrees = Vector3(0, 37, 0)
	var e1 := b.relative(pl).basis.get_euler() * (180.0 / PI)
	pl.rotation_degrees = Vector3(92.4, 0, 0)
	var r2 := b.relative(pl).basis
	_check(absf(e1.y - 35.0) < 1e-4 and r2 == x90,
		"piece turned in the game: yaw 37 -> %.2f, pitch 92.4 -> exactly 90 (%s)" % [e1.y, r2])
	pl.queue_free()

	# a horizontal pipe run along a wall: the straight rolled 90 deg (its +y along the wall), axis at its wall offset
	b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3(0, 0, 0)))
	await physics_frame
	var roll := Basis(Vector3(0, 0, 1), deg_to_rad(-88.0))   # nearly horizontal, as a hand on the gizmo leaves it
	var pp := b.add_piece("Kit_Pipe_100", Transform3D(roll, Vector3(0.37, 1.1, 0.1)))
	var pc := b.add_piece("Kit_Conduit_100", Transform3D(roll, Vector3(0.62, 1.6, 0.01)))
	await physics_frame
	for t in [[pp, 0.07], [pc, 0.035]]:
		var p: PsxBuildingPiece = t[0]
		var pr := b.relative(p)
		var pivot := pr.origin - pr.basis * p.grid_offset
		var back_ok := true
		for bx in p.boxes():
			back_ok = back_ok and (pr * ((bx["center"] as Vector3) - Vector3(0, 0, (bx["size"] as Vector3).z / 2.0))).z >= -EPS
		var cs := b.shape_of(p)
		var csb := b.global_transform.affine_inverse() * cs.global_transform
		var bs := (cs.shape as BoxShape3D).size
		var long_ax := csb.basis * Vector3(0, bs.y, 0) if bs.y >= bs.x and bs.y >= bs.z else csb.basis * Vector3(0, 0, bs.z)
		_check(pr.basis.y.is_equal_approx(Vector3(1, 0, 0)) and pr.basis.z.is_equal_approx(Vector3(0, 0, 1)) and absf(pr.origin.z - float(t[1])) < EPS
			and pivot.is_equal_approx(pivot.snapped(Vector3.ONE * 0.25)) and back_ok and absf(absf(long_ax.normalized().x) - 1.0) < 1e-4,
			"horizontal %s along the wall: runs along %s, axis %.3f m in front of the wall face (want %.3f), pivot on the grid %s, box along the run (%s) and not in the wall" % [p.piece, pr.basis.y, pr.origin.z, t[1], pivot, long_ax])

	# a tipped wall: lying on its back (pitch -91 -> -90), then leaning at -85; its box turns with it
	var tw := b.add_piece("Kit_WallG_100", Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(-91.0)), Vector3(3.1, 0.2, 3.0)))
	await physics_frame
	await physics_frame
	var tr := b.relative(tw)
	var tcs := b.shape_of(tw)
	var tcs_b := b.global_transform.affine_inverse() * tcs.global_transform
	var want_c := tr * Vector3(0.5, 2.0, -0.1)
	var space := b.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(b.global_transform * (tr.origin + Vector3(0.5, 1.0, -2.0)), b.global_transform * (tr.origin + Vector3(0.5, -1.0, -2.0)))
	var hit := space.intersect_ray(q)
	var hy: float = (b.global_transform.affine_inverse() * (hit["position"] as Vector3)).y if not hit.is_empty() else -1.0
	_check(tr.basis.is_equal_approx(Basis(Vector3(1, 0, 0), -PI / 2.0)) and tr.origin.is_equal_approx(Vector3(3.0, 0.25, 3.0)) and tcs_b.basis.is_equal_approx(tr.basis)
		and tcs_b.origin.distance_to(want_c) < EPS and absf(hy - 0.25) < 0.005,
		"tipped wall (pitch -91 -> -90, on its back at %s): its box turned with it (centre %s, want %s), a ray from above hits its outside face at %.3f m (want 0.25)" % [tr.origin, tcs_b.origin, want_c, hy])
	tw.rotation_degrees = Vector3(-85.0, 0, 0)
	await physics_frame
	tr = b.relative(tw)
	tcs_b = b.global_transform.affine_inverse() * tcs.global_transform
	_check(tcs_b.basis.is_equal_approx(tr.basis) and tcs_b.origin.distance_to(tr * Vector3(0.5, 2.0, -0.1)) < EPS and absf(tr.basis.get_euler().x * 180.0 / PI + 85.0) < 1e-3,
		"tipped wall leaning at pitch -85: box basis = piece basis, centre %s" % tcs_b.origin)

	# a mounted piece follows its host's full rotation: a sliding leaf on a frame rolled 90 deg
	var k := PsxBuilding.load_kit("")
	var leaf_name := ""
	for n in k.get("pieces", {}):
		if String(k["pieces"][n].get("mount", {}).get("host", "")) == "Kit_SlideDoor_150":
			leaf_name = n
	if leaf_name != "":
		var fr := b.add_piece("Kit_SlideDoor_150", Transform3D(Basis(Vector3(0, 0, 1), PI / 2.0), Vector3(8, 0, 0)))
		var lf := b.add_mounted(leaf_name, fr, "outer")
		await physics_frame
		var want_l := b.relative(fr) * (b.piece_info(leaf_name)["mount"]["tracks"]["outer"] as Transform3D)
		_check(lf != null and b.relative(lf).is_equal_approx(want_l), "%s on a frame rolled 90 deg follows its full rotation: %s (want %s)" % [leaf_name, b.relative(lf).origin if lf else Vector3.ZERO, want_l.origin])
	b.queue_free()


## Floor decals (psx_decal_floor; synthetic until the ground kit is exported): a flat quad (normal local +y) on a
## floor tile.
func _floor_decals() -> void:
	var b := PsxBuilding.new()
	b.name = "FloorDecals"
	b.position = O + Vector3(-20, 0, 18)
	b.rotation.y = deg_to_rad(-90.0)
	root.add_child(b)
	await process_frame
	var src: Mesh = b.piece_info(b.piece_names(1)[0])["mesh"]
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, -0.5), Vector3(0, 0, 0), Vector3(1, 0, -0.5), Vector3(0, 0, -0.5)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, src.surface_get_material(0))
	var pieces: Dictionary = b.kit()["pieces"]
	for t in [["Kit_Decal_test_line", 0.0], ["Kit_Decal_test_oil", 0.4]]:
		pieces[t[0]] = {"mesh": am, "extras": {"psx_decal": true, "psx_decal_floor": true, "psx_decal_threshold": t[1]}, "decal": true,
			"asset": "test", "children": [], "mount": {}, "sockets": []}
	var fl := b.add_piece("Kit_Floor_100", Transform3D(Basis(), Vector3(2, 0, 2)))       # top 0.1, x 2..3, z 1..2
	var fl2 := b.add_piece("Kit_Floor_100", Transform3D(Basis(), Vector3(3, 0.5, 2)))    # a raised tile next to it, top 0.6
	b.add_piece("Kit_WallG_100", Transform3D(Basis(), Vector3(2, 0, 0.75)))             # a wall nearby: floor decals ignore walls
	var d := b.add_piece("Kit_Decal_test_line", Transform3D(Basis(Vector3.UP, deg_to_rad(37.0)), Vector3(2.33, 0.4, 1.6))) as PsxBuildingDecal
	var d2 := b.add_piece("Kit_Decal_test_oil", Transform3D(Basis(), Vector3(3.2, 1.0, 1.4))) as PsxBuildingDecal
	await process_frame
	var dr := b.relative(d)
	var on16 := func(v: float) -> bool: return absf(v / 0.0625 - roundf(v / 0.0625)) < 1e-3
	var ang := rad_to_deg(atan2(-dr.basis.x.z, dr.basis.x.x))
	_check(d.is_floor() and dr.basis.y.is_equal_approx(Vector3.UP) and absf(dr.origin.y - 0.105) < 1e-4 and on16.call(dr.origin.x) and on16.call(dr.origin.z)
		and absf(ang - 35.0) < 1e-3 and b.floor_faces().size() == 2,
		"floor decal: flat on the floor tile (normal %s), %.4f m = 5 mm above its top 0.1, origin on 1/16 m steps %s, heading 37 -> %.1f deg, %d floor faces (the wall is none)" % [dr.basis.y, dr.origin.y, dr.origin, ang, b.floor_faces().size()])
	var d2r := b.relative(d2)
	_check(absf(d2r.origin.y - 0.605) < 1e-4 and d2r.basis.y.is_equal_approx(Vector3.UP), "floor decal over the raised tile: lies on it at %.4f m (top 0.6 + 5 mm)" % d2r.origin.y)
	var c0 := d.global_transform * d.mesh.get_aabb().get_center()
	d.mirror = true
	var c1 := d.global_transform * d.mesh.get_aabb().get_center()
	_check(d.scale.x < 0.0 and c0.distance_to(c1) < 0.045 and absf(b.relative(d).origin.y - 0.105) < 1e-4,
		"floor decal mirror: x scale %.0f, centre moved %.3f m, still 5 mm above the tile" % [d.scale.x, c0.distance_to(c1)])
	d.mirror = false
	d.position = Vector3(2.1, 0.3, 1.3)                  # moved up in the game: back down onto the nearest floor
	_check(absf(b.relative(d).origin.y - 0.105) < 1e-4, "floor decal moved 0.3 m up: back on the floor at %.4f m" % b.relative(d).origin.y)
	var st := root.find_children("*", "PsxSceneState", true, false)[0] as PsxSceneState
	for row in [[0.0, true, 1.0, false], [0.45, true, 1.0, true], [1.0, true, 1.0, true]]:
		st.deterioration = row[0]
		b.update_decals()
		_check(d.visible == row[1] and absf(float(d.get_instance_shader_parameter("fade")) - row[2]) < 0.01 and d2.visible == row[3],
			"floor decals at deterioration %.2f: threshold 0 visible %s fade %.2f (always), threshold 0.4 visible %s" % [row[0], d.visible, d.get_instance_shader_parameter("fade"), d2.visible])
	st.deterioration = 0.0
	b.update_decals()
	_check(b.shape_of(d) == null and fl.is_inside_tree() and fl2.is_inside_tree(), "floor decal: no collision")
	pieces.erase("Kit_Decal_test_line")
	pieces.erase("Kit_Decal_test_oil")
	b.queue_free()


## The ground kit (ground_kit, the first real export with surface maps): floor decals lie flat on the asphalt and
## fade by their threshold, the drain's collision parts leave the recess open, the asphalt maps repeat (surface layers).
func _ground() -> void:
	if PsxKit.asset("ground_kit").is_empty():
		print("SKIP ground kit: not in the manifest")
		return
	var b := PsxBuilding.new()
	b.name = "Ground"
	b.position = O + Vector3(-28, 2.0, 26)         # above any ground plane: the drain rays must reach its recess
	root.add_child(b)
	await process_frame
	var t1 := b.add_piece("Kit_Asphalt_100", Transform3D(Basis(), Vector3(0, 0, 0)))
	b.add_piece("Kit_Asphalt_100", Transform3D(Basis(), Vector3(1, 0, 0)))
	var dr := b.add_piece("Kit_Drain_050", Transform3D(Basis(), Vector3(2, 0, 0)))
	var crack := b.add_piece("Kit_GroundDecal_crack", Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), Vector3(0.2, 0.3, -0.2))) as PsxBuildingDecal
	var line := b.add_piece("Kit_GroundDecal_line_dash", Transform3D(Basis(), Vector3(0.1, 0.5, -0.6))) as PsxBuildingDecal
	await process_frame
	await physics_frame
	await physics_frame
	var cr := b.relative(crack)
	_check(crack.is_floor() and cr.basis.y.is_equal_approx(Vector3.UP) and absf(cr.origin.y - 0.005) < 1e-4 and absf(rad_to_deg(atan2(-cr.basis.x.z, cr.basis.x.x)) - 10.0) < 1e-3
		and absf(b.relative(line).origin.y - 0.005) < 1e-4,
		"ground: floor decals flat on the asphalt (normal %s), %.4f m (top 0 + 5 mm), heading 12 -> 10 deg" % [cr.basis.y, cr.origin.y])
	var st := root.find_children("*", "PsxSceneState", true, false)[0] as PsxSceneState
	var thr := crack.threshold()
	for row in [[0.0, false, true], [thr + 0.05, true, true], [1.0, true, true]]:
		st.deterioration = row[0]
		b.update_decals()
		_check(crack.visible == row[1] and line.visible == row[2] and absf(float(line.get_instance_shader_parameter("fade")) - 1.0) < 0.01,
			"ground decals at %.2f: crack (threshold %.2f) visible %s fade %.2f, line (threshold 0) visible %s" % [row[0], thr, crack.visible, float(crack.get_instance_shader_parameter("fade")), line.visible])
	st.deterioration = 0.0
	b.update_decals()
	var dm := crack.get_active_material(0) as ShaderMaterial
	_check(dm != null and dm.shader == PsxBuilding.DECAL_SHADER_SURFACE and dm.get_shader_parameter("use_normal") == true,
		"ground decals: the surface decal shader with their normal map (dither fade, alpha scissor)")
	# drain: rays straight down; the recess (x 0.02..0.48, z -0.145..-0.355) is open down to its floor top -0.18
	var mid := _ray(b, Vector3(2.25, 1.0, -0.25), Vector3(2.25, -1.0, -0.25))
	var rim := _ray(b, Vector3(2.25, 1.0, -0.06), Vector3(2.25, -1.0, -0.06))
	var tile := _ray(b, Vector3(0.5, 1.0, -0.5), Vector3(0.5, -1.0, -0.5))
	var y_of := func(h: Dictionary) -> float: return (b.global_transform.affine_inverse() * (h["position"] as Vector3)).y if not h.is_empty() else 99.0
	_check(b.shapes_of(dr).size() == 7 and absf(y_of.call(mid) + 0.18) < 0.005 and absf(y_of.call(rim)) < 0.005 and absf(y_of.call(tile)) < 0.005,
		"ground: drain %d boxes; the recess is open to its floor at %.3f m (want -0.18), the rim at %.3f, asphalt top at %.3f" % [b.shapes_of(dr).size(), y_of.call(mid), y_of.call(rim), y_of.call(tile)])
	var am := t1.get_active_material(0) as StandardMaterial3D
	_check(am != null and am.texture_repeat and am.normal_enabled and am.normal_texture != null and am.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		and am.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and is_equal_approx(am.normal_scale, PsxMaterialLibrary.lib().value("asphalt", "bump"))
		and is_equal_approx(am.roughness, PsxMaterialLibrary.lib().value("asphalt", "roughness")),
		"ground: asphalt maps repeat, Nearest Mipmap, per pixel, normal_scale %.2f and roughness %.2f from the library (asphalt)" % [am.normal_scale if am else -1.0, am.roughness if am else -1.0])
	b.queue_free()
