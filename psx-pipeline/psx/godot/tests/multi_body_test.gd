extends SceneTree
## Multi-body assets (psx-pipeline 1.20): a top-level GLB node with the extra psx_body = "separate" becomes its
## own PsxProp. Headless:  godot --headless --path <project> -s res://tests/multi_body_test.gd
## Fixtures: the shoe_pair GLB with the marker injected on both shoes, on one shoe only, and stripped (one body).
## Checks: two bodies exist at their GLB positions, each with its own collider and psx_mass, independent
## (a push on one does not move the other), each settles after a drop, the player picks up, throws and stacks
## each on its own; one-body assets (kubleys, an unmarked pair) are unchanged. Away from the world origin.

const O := Vector3(37.0, 0.0, -23.0)
const SETTLE := 360

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


## The shoe_pair GLB as a scene with psx_body set on the named top-level nodes (and removed from the others).
func _fixture(marked: Array) -> Dictionary:
	var a := PsxKit.asset("shoe_pair")
	var v := (load(String(a["glb"])) as PackedScene).instantiate()
	for c in v.get_children():
		var e: Dictionary = (c.get_meta("extras", {}) as Dictionary).duplicate()
		if marked.has(String(c.name)):
			e["psx_body"] = "separate"
		else:
			e.erase("psx_body")
		c.set_meta("extras", e)
	var ps := PackedScene.new()
	ps.pack(v)
	v.free()
	var b := a.duplicate()
	b["glb"] = "user://multi_body_fixture_%d.tscn" % marked.size()
	ResourceSaver.save(ps, String(b["glb"]))
	return b


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _body(p: PsxProp, body: String) -> PsxProp:
	for b in p.bodies():
		if b.body_name == body:
			return b
	return null


## The world centre of a body's collision box.
func _centre(b: PsxProp) -> Vector3:
	for c in b.get_children():
		if c is CollisionShape3D:
			return (c as CollisionShape3D).global_position
	return b.global_position


func _run() -> void:
	if PsxKit.asset("shoe_pair").is_empty() or PsxKit.asset("kubleys").is_empty():
		print("FAIL the manifest needs shoe_pair and kubleys")
		quit(1)
		return
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(30, 0.2, 30)
	cs.shape = bs; cs.position = Vector3(0, -0.1, 0); ground.add_child(cs)
	ground.position = O
	root.add_child(ground)

	# ---- 1. both shoes marked: two bodies at their GLB positions
	var two := _fixture(["Shoe_L", "Shoe_R"])
	var p := PsxKit.prop(two)
	root.add_child(p)
	p.position = O + Vector3(0, 1.0, 0)
	await _frames(1)
	var bs2 := p.bodies()
	_check(bs2.size() == 2, "two bodies: %d (%s)" % [bs2.size(), ", ".join(bs2.map(func(b): return b.body_name))])
	var l := _body(p, "Shoe_L"); var r := _body(p, "Shoe_R")
	_check(l != null and r != null and l != r, "Shoe_L and Shoe_R are separate bodies")
	if l == null or r == null:
		quit(1)
		return
	_check(l.is_inside_tree() and r.is_inside_tree() and l.get_parent() == r.get_parent(), "both in the scene, same parent")
	for b in [l, r]:
		var n := 0
		for c in b.get_children():
			if c is CollisionShape3D:
				n += 1
		_check(n == 1 and (b as PsxProp).collision_info.get("shape") == "box", "%s: own collider (%d shape)" % [b.body_name, n])
		_check(is_equal_approx(b.mass, 0.35), "%s: mass %.3f kg (psx_mass 0.35)" % [b.body_name, b.mass])
		_check(b.find_children("*", "MeshInstance3D", true, false).size() == 1, "%s: its own mesh only" % b.body_name)
	var dx := _centre(r).x - _centre(l).x
	_check(absf(dx - 0.14) < 0.002, "GLB positions kept: collider centres %.3f m apart in x (0.140)" % dx)
	var rel: Vector3 = _centre(r) - (r.visual.get_child(0) as Node3D).global_position
	_check(rel.is_equal_approx(Vector3(0, 0.05, 0)), "collider centre 0.05 m above the shoe origin (%s)" % rel)

	# ---- 2. each settles after the drop
	await _frames(SETTLE)
	for b in [l, r]:
		var y := _centre(b).y - O.y
		_check((b.sleeping or b.linear_velocity.length() < 0.05) and absf(y - 0.05) < 0.01,
			"%s settled: collider centre y %.3f (0.05), speed %.3f" % [b.body_name, y, b.linear_velocity.length()])

	# ---- 3. independent: a push on Shoe_L (away from Shoe_R) does not move Shoe_R
	var r0 := r.global_position; var l0 := l.global_position
	l.apply_central_impulse(Vector3(-1, 0, 0) * l.mass * 1.5)
	await _frames(90)
	_check(l.global_position.distance_to(l0) > 0.05 and r.global_position.distance_to(r0) < 0.001,
		"independent: Shoe_L moved %.3f m, Shoe_R %.4f m" % [l.global_position.distance_to(l0), r.global_position.distance_to(r0)])

	# ---- 4. the player picks up Shoe_R alone (from a counter: floor props are out of the 1.5 m reach), holds it
	# at its centre, throws it
	PsxKit.box(root, Vector3(1.0, 0.9, 0.6), O + Vector3(0, 0.45, -2.0), Color.GRAY)
	r.linear_velocity = Vector3.ZERO; r.angular_velocity = Vector3.ZERO
	r.global_transform = Transform3D(Basis(), O + Vector3(0, 0.92, -2.0))
	await _frames(120)
	var pl := PsxPlayer.new()
	root.add_child(pl)
	pl.teleport(Vector3(_centre(r).x, O.y, _centre(r).z + 0.9))
	await _frames(30)
	pl.cam.look_at(_centre(r))
	pl._update_aim()
	_check(pl.hovered == r, "aim: the ray hits Shoe_R (%s)" % (pl.hovered.name if pl.hovered else "nothing"))
	l0 = l.global_position
	pl._pickup_or_drop()
	_check(pl.held == r, "pickup: Shoe_R held alone")
	await _frames(60)
	var gap := _centre(r).distance_to(pl.hold_point.global_position)
	_check(pl.held == r and gap < 0.05, "held at its collider centre: %.3f m from the hand" % gap)
	_check(l.global_position.distance_to(l0) < 0.001, "Shoe_L stays while Shoe_R is carried (%.4f m)" % l.global_position.distance_to(l0))
	pl.cam.rotation.x = 0.0                 # aim level down the room, then throw
	await _frames(20)
	var t0 := r.global_position
	var ev := InputEventAction.new(); ev.action = "throw"; ev.pressed = true
	pl._unhandled_input(ev)
	var ev_up := InputEventAction.new(); ev_up.action = "throw"; ev_up.pressed = false
	pl._unhandled_input(ev_up)                 # a click: the throw goes on release (hold to throw harder)
	_check(pl.held == null, "throw: released")
	await _frames(60)
	var flown := Vector2(r.global_position.x - t0.x, r.global_position.z - t0.z).length()
	_check(flown > 1.0 and l.global_position.distance_to(l0) < 0.001, "thrown Shoe_R flew %.2f m; Shoe_L moved %.4f m" % [flown, l.global_position.distance_to(l0)])
	pl.queue_free()

	# ---- 5. stack: Shoe_R dropped onto Shoe_L rests on it
	await _frames(30)
	r.linear_velocity = Vector3.ZERO; r.angular_velocity = Vector3.ZERO
	r.global_basis = l.global_basis
	r.global_position += _centre(l) + Vector3(0, 0.15, 0) - _centre(r)      # bodies share the asset origin: move by the centres
	await _frames(SETTLE)
	var top := _centre(r).y - O.y
	_check(absf(top - 0.15) < 0.02 and (r.sleeping or r.linear_velocity.length() < 0.05), "stacked: Shoe_R rests on Shoe_L, centre y %.3f (0.15)" % top)

	# ---- 6. one shoe marked: the unmarked one stays in the main body
	var one := _fixture(["Shoe_L"])
	var q := PsxKit.prop(one)
	root.add_child(q)
	q.position = O + Vector3(3, 0.2, 0)
	await _frames(1)
	_check(q.bodies().size() == 2 and q.body_name == "" and q.split_bodies[0].body_name == "Shoe_L"
		and q.visual.find_child("Shoe_R", false, false) != null and q.visual.find_child("Shoe_L", true, false) == null,
		"one marked node: the main body keeps Shoe_R (unmarked), Shoe_L split off")
	_check(is_equal_approx(q.mass, 0.35) and q.hold_target(Vector3.ONE) == Vector3.ONE, "main body: manifest mass, held at its origin")

	# ---- 7. unchanged one-body cases: an unmarked pair and kubleys
	var none := _fixture([])
	var u := PsxKit.prop(none)
	root.add_child(u)
	u.position = O + Vector3(-3, 0.2, 0)
	var k := PsxKit.prop(PsxKit.asset("kubleys"))
	root.add_child(k)
	k.position = O + Vector3(-5, 0.2, 0)
	await _frames(1)
	_check(u.bodies().size() == 1 and u.find_children("*", "MeshInstance3D", true, false).size() == 2 and not u.collision_info.has("origin"),
		"unmarked pair: one body, both meshes, first collider (as before 1.20)")
	var ks: CollisionShape3D = null
	for c in k.get_children():
		if c is CollisionShape3D:
			ks = c
	_check(k.bodies().size() == 1 and k.body_name == "" and str(k.collision_info) == '{ "shape": "box", "size": [0.072, 0.042, 0.182], "offset": [0.0, 0.0, 0.091] }'
		and ks != null and ks.position.is_equal_approx(Vector3(0, 0.091, 0)) and is_equal_approx(k.mass, 1.0),
		"kubleys unchanged: one body, collision %s at %s, mass %.2f" % [k.collision_info, ks.position if ks else null, k.mass])
	_check(k.hold_target(Vector3(1, 2, 3)) == Vector3(1, 2, 3), "kubleys: held at its origin (no hold offset)")
	_check(PsxKit.body_masses(two) == [0.35, 0.35] and PsxKit.body_masses(one) == [0.35, 0.35] and PsxKit.body_masses(PsxKit.asset("kubleys")) == [1.0],
		"body masses: pair %s, one marked %s, kubleys %s" % [PsxKit.body_masses(two), PsxKit.body_masses(one), PsxKit.body_masses(PsxKit.asset("kubleys"))])

	# ---- 8. levels with the real asset (when the export carries the marker)
	var real := PsxKit.asset("shoe_pair")
	var marked_now := PsxKit.body_masses(real).size() > 1
	if not marked_now:
		print("SKIP zoo/gym: the shoe_pair GLB has no psx_body marker yet (re-export)")
	else:
		var zoo := (load("res://zoo/zoo.tscn") as PackedScene).instantiate()
		root.add_child(zoo)
		await _frames(2)
		var zs := _bodies_of(zoo, "shoe_pair")
		_check(zs.size() == 2 and zs.all(func(b): return b.freeze and not b.interactive), "zoo: one exhibit, 2 frozen bodies")
		zoo.queue_free()
		await _frames(2)
		var gym := (load("res://gym/gym.tscn") as PackedScene).instantiate()
		root.add_child(gym)
		await _frames(2)
		var gs := _bodies_of(gym, "shoe_pair")
		_check(gs.size() >= 2 and gs.size() % 2 == 0 and gs.all(func(b): return b.interactive and not b.freeze),
			"gym: %d shoe bodies on stations 1-5, each carryable" % gs.size())
		gym.queue_free()

	print("MULTI BODY TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _bodies_of(level: Node, asset_name: String) -> Array:
	var out: Array = []
	for n in level.find_children("*", "PsxProp", true, false):
		var b := n as PsxProp
		var m := b if b.main_body == null else b.main_body
		if String(m.name).begins_with(asset_name) and b.body_name != "":
			out.append(b)
	return out
