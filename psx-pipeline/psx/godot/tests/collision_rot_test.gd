extends SceneTree
## Decision 33 (eval fps_glock G1): psx_collision_parts boxes take a full rotation "rot_deg" [x, y, z] (Blender Euler
## XYZ degrees, about the box centre); "rot_z" stays accepted. Checks PsxFixture.part_basis, PsxFixture.parts_boxes
## (fixtures, register, fixture parts), PsxProp (plain props: the Glock grip box) and the physics shape itself with
## point queries away from the world origin.
## Run: godot --headless --path <project> -s res://tests/collision_rot_test.gd

var fails := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)


func _run() -> void:
	# 1. the helper
	var b22 := PsxFixture.part_basis({"rot_deg": [22, 0, 0]})
	var want := Basis(Vector3.RIGHT, deg_to_rad(22.0))      # Blender X = Godot X
	_check(b22.is_equal_approx(want), "rot_deg [22, 0, 0] = 22 deg about Godot X (%s)" % b22)
	var bz := PsxFixture.part_basis({"rot_z": 45})
	_check(bz.is_equal_approx(Basis(Vector3.UP, deg_to_rad(45.0))), "rot_z 45 = 45 deg about Godot Y (as before)")
	_check(PsxFixture.part_basis({"rot_deg": [0, 0, 45]}).is_equal_approx(bz), "rot_deg [0, 0, 45] = rot_z 45")
	_check(PsxFixture.part_basis({"rot_deg": [22, 0, 0], "rot_z": 45}).is_equal_approx(want), "rot_deg wins over rot_z")
	_check(PsxFixture.part_basis({}).is_equal_approx(Basis()), "no rotation key: identity")
	var by := PsxFixture.part_basis({"rot_deg": [0, 30, 0]})
	_check(by.is_equal_approx(Basis(Vector3(0, 0, -1), deg_to_rad(30.0))), "rot_deg [0, 30, 0] = 30 deg about Godot -Z (Blender Y)")
	# 2. fixture boxes
	var parts := [
		{"name": "slide_body", "size": [0.0255, 0.174, 0.034], "offset": [0, -0.016, 0.0]},
		{"name": "grip", "size": [0.03, 0.06, 0.088], "offset": [0, 0.035, -0.06], "rot_deg": [22, 0, 0]},
		{"name": "corner", "size": [0.1, 0.1, 0.1], "offset": [0, 0, 0], "rot_z": 45}]
	var boxes := PsxFixture.parts_boxes(parts)
	_check(boxes.size() == 3, "parts_boxes: 3 boxes")
	_check((boxes[0]["xf"] as Transform3D).basis.is_equal_approx(Basis()), "parts_boxes: unrotated box stays axis-aligned")
	_check((boxes[1]["xf"] as Transform3D).basis.is_equal_approx(want) and boxes[1].has("rot_deg"), "parts_boxes: grip box turned by rot_deg")
	_check((boxes[1]["xf"] as Transform3D).origin.is_equal_approx(Vector3(0, -0.06, -0.035)), "parts_boxes: grip centre (0, -0.06, -0.035)")
	_check(boxes[2].has("rot_z") and (boxes[2]["xf"] as Transform3D).basis.is_equal_approx(bz), "parts_boxes: rot_z box as before (counter corner)")
	# JSON string form (exporters write strings too)
	_check(PsxFixture.parts_boxes(JSON.stringify(parts)).size() == 3, "parts_boxes: JSON string form")
	# 3. a plain prop (the Glock pattern: psx_collision_parts on the root, no psx_collision)
	var n := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.12, 0.18)
	n.mesh = bm
	n.name = "Glock_Frame"
	n.set_meta("extras", {"psx_collision_parts": parts.slice(0, 2), "psx_mass": 0.6})
	var scene_root := Node3D.new()                 # like an imported GLB: root + the frame node
	scene_root.name = "glock_test"
	scene_root.add_child(n)
	n.owner = scene_root
	var ps := PackedScene.new()
	ps.pack(scene_root)
	scene_root.free()
	var p := PsxProp.new()
	p.asset_scene = ps
	p.prop_mass = 0.6
	p.freeze = true
	var at := Vector3(41.0, 3.0, -27.0)
	p.position = at
	root.add_child(p)
	var grip: CollisionShape3D = null
	var nshapes := 0
	for c in p.get_children():
		if c is CollisionShape3D:
			nshapes += 1
			if String(c.name).ends_with("grip"):
				grip = c
	_check(nshapes == 2, "prop: 2 boxes from psx_collision_parts (%d)" % nshapes)
	_check(grip != null and grip.transform.basis.is_equal_approx(want), "prop: grip shape turned 22 deg about X")
	await physics_frame
	await physics_frame
	# a point inside the turned box but outside the axis-aligned one, and the other way round
	var c0 := at + Vector3(0, -0.06, -0.035)
	var space := p.get_world_3d().direct_space_state
	var hits := 0
	var agree := 0
	for off in [Vector3(0, 0.03, -0.028), Vector3(0, 0.03, 0.028), Vector3(0, -0.03, 0.028), Vector3(0, -0.03, -0.028)]:
		var local: Vector3 = want.inverse() * off
		var inside_turned := absf(local.x) < 0.015 and absf(local.y) < 0.044 and absf(local.z) < 0.03
		var q := PhysicsPointQueryParameters3D.new()
		q.position = c0 + off
		q.collide_with_bodies = true
		var got := false
		for r in space.intersect_point(q, 8):
			if r["collider"] == p and int(r["shape"]) == p.get_children().filter(func(x): return x is CollisionShape3D).find(grip):
				got = true
		if got:
			hits += 1
		if got == inside_turned:
			agree += 1
	_check(agree == 4 and hits == 2, "physics: point queries follow the turned grip box (%d/4 agree, %d inside)" % [agree, hits])
	print("COLLISION ROT TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", checks if fails == 0 else fails])
	quit(1 if fails > 0 else 0)
