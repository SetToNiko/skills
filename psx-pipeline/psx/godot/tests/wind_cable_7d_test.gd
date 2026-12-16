extends SceneTree
## Batch 7d test (psx-pipeline): the shared wind (S4), PsxCable (S2) and the 7d props (sack, doormat, umbrella,
## drain grate, hose coil; the manifest GLBs).
## Headless: godot --headless --path <project> -s res://tests/wind_cable_7d_test.gd
## Checks, against the agreed numbers (inventory A5, A9, A15 Q2, A17 Q1, C7, C13, C16, N3, N4):
## - cables: the sag matches the slack (catenary, level and sloped), auto segments ~1 per 0.25 m, the gauges; a sway
##   cable follows a moving anchor; a physical cable hangs between its ends, swings when hit and settles back, its
##   segments can be carried;
## - zoo/multi_shopfront.tscn: the service drop runs MultiPole/anchor_side_0 -> Svc_InsulatorBracket/0 (cable gauge,
##   sway, 0.3 m sag) and 2 thin street wires leave the crossarm insulators;
## - wind: the valance, the noren and the cables move in it (PsxWind.displace, the shader's twin, with the meshes'
##   own instance uniforms), twice the wind moves them about twice as far, no wind: still; the registered materials
##   get the wind uniform; the noren parts when something goes through it and falls back;
## - sack: held by the knot it hangs below the hand and swings when the hand moves; a drop dents it and it springs
##   back; the knot ears are in the wind;
## - doormat: drapes over a step edge (the overhang bends down to the lower floor, the supported part flat), slides
##   when pushed, carried flat;
## - umbrella: E swaps folded / open (mesh and collision), it hangs on a hook and swings back, it follows a swinging
##   kinematic leaf, dropped open it tumbles away in the wind (and stays in still air); psx_tool;
## - grate: 12 boxes, 6 kg, rests flush in the ground-kit drain recess, a small prop falls through a slot into the
##   channel, a large one stays on it, it clangs (struck);
## - hose: static on the hook under the tap; E uncoils it into a physical cable of 32 segments from SOCKET_hose; it
##   reaches 8 m; the water leaves the nozzle (not the spout) and fills a bucket at a distance; it coils back.

const O := Vector3(-143.0, 0.0, 97.0)             # away from the world origin
var fails := 0
var wind: PsxWindPreset


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _box(at: Vector3, size: Vector3, parent: Node = null) -> StaticBody3D:
	var w := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	w.add_child(cs)
	(parent if parent != null else root).add_child(w)
	w.global_position = at
	return w


## A steady test wind (no gusts, no veer) of `speed` m/s toward +x.
func _wind(speed: float) -> void:
	wind.strength = speed
	wind.strength_decrepit = speed
	PsxWind.update()


func _run() -> void:
	PsxTuning.deterioration = 0.0
	wind = PsxWindPreset.new()
	wind.direction_deg = 0.0
	wind.direction_deg_decrepit = 0.0
	wind.veer_deg = 0.0
	wind.veer_deg_decrepit = 0.0
	wind.gust_strength = 0.0
	wind.gust_strength_decrepit = 0.0
	PsxWind.preset = wind
	_wind(3.0)
	var fl := _box(O + Vector3(0, -0.1, 0), Vector3(80, 0.2, 80))
	fl.name = "Floor"
	await _frames(2)
	await _cables()
	await _shopfront()
	await _noren()
	await _sack()
	await _doormat()
	await _umbrella()
	await _grate()
	await _hose()
	PsxWind.preset = null
	print("WIND CABLE 7D TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ cables
func _cable(a: Vector3, b: Vector3, slack: float, gauge: String = "cable") -> PsxCable:
	var c := PsxCable.new()
	c.start_position = a
	c.end_position = b
	c.slack = slack
	c.gauge = gauge
	root.add_child(c)
	return c


func _cables() -> void:
	var p := O + Vector3(-20, 0, -20)
	var c := _cable(p + Vector3(0, 5, 0), p + Vector3(6, 5, 0), 0.3)
	var s := _cable(p + Vector3(0, 6, 2), p + Vector3(4, 7, 2), 0.5, "thin")
	await _frames(3)
	var n := c.segment_count()
	var tb := c.tube.mesh.get_aabb() if c.tube != null else AABB()
	_check(c.tube != null and absf(c.measured_sag() - 0.3) < 0.005 and n == int(ceil(c.rest_length() / 0.25)) and tb.size.z > 0.017 and tb.size.z <= 0.0201,
		"level cable 6 m, slack 0.3: sag %.3f m, %d segments for %.2f m (~1 per 0.25 m), gauge cable 0.02 (6 sides: %.3f m across the flats)" % [c.measured_sag(), n, c.rest_length(), tb.size.z])
	_check(s.tube != null and absf(s.measured_sag() - 0.5) < 0.01 and s.side_count() == 4 and is_equal_approx(s.diameter(), 0.01),
		"sloped cable (1 m up over 4 m), slack 0.5: sag %.3f m; thin: %.3f m, %d sides" % [s.measured_sag(), s.diameter(), s.side_count()])
	# exact catenary: the middle drops exactly the slack, the ends none, symmetric
	_check(is_equal_approx(PsxCable.catenary_drop(0.5, 6.0, 0.3), 0.3) and PsxCable.catenary_drop(0.0, 6.0, 0.3) < 1e-6
		and is_equal_approx(PsxCable.catenary_drop(0.25, 6.0, 0.3), PsxCable.catenary_drop(0.75, 6.0, 0.3)),
		"catenary: drop 0 at the ends, %.4f at the middle, symmetric" % PsxCable.catenary_drop(0.5, 6.0, 0.3))
	# follows a moving anchor (a node)
	var anchor := Node3D.new()
	root.add_child(anchor)
	anchor.global_position = p + Vector3(0, 4, 5)
	var f := PsxCable.new()
	root.add_child(f)
	f.start_node = f.get_path_to(anchor)
	f.end_position = f.to_local(p + Vector3(3, 4, 5))
	await _frames(3)
	var first: Vector3 = f.tube.global_transform * (f.tube.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0]
	anchor.global_position += Vector3(-1.0, 1.0, 0.0)
	await process_frame
	await process_frame
	var pts := f.points()
	var ring: Vector3 = f.tube.global_transform * (f.tube.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0]
	_check(pts[0].distance_to(anchor.global_position) < 0.001 and ring.distance_to(anchor.global_position) < 0.02 and first.distance_to(anchor.global_position) > 1.0,
		"a cable follows its moving anchor: the tube's first ring moved %.2f m with it (%.3f m from it)" % [first.distance_to(ring), ring.distance_to(anchor.global_position)])
	# physical: a 1.4 m cable between two fixed nodes hangs, swings when hit, settles back
	var a1 := Node3D.new()
	var a2 := Node3D.new()
	root.add_child(a1)
	root.add_child(a2)
	a1.global_position = p + Vector3(8, 3, 0)
	a2.global_position = p + Vector3(9.2, 3, 0)
	var ph := PsxCable.new()
	ph.mode = "physical"
	ph.slack = 0.25
	root.add_child(ph)
	ph.start_node = ph.get_path_to(a1)
	ph.end_node = ph.get_path_to(a2)
	await _frames(150)
	var mid := ph.bodies[ph.bodies.size() / 2]
	var rest := mid.global_position
	var tip_ok := ph.points()[0].distance_to(a1.global_position) < 0.03 and ph.tip().distance_to(a2.global_position) < 0.04
	_check(ph.bodies.size() == ph.segment_count() and ph.joints.size() == ph.bodies.size() + 1 and ph.measured_sag() > 0.15 and tip_ok and ph.tube == null,
		"physical cable: %d segments, %d joints, hangs %.3f m below its ends (slack 0.25), ends on the anchors %s" % [ph.bodies.size(), ph.joints.size(), ph.measured_sag(), tip_ok])
	mid.apply_central_impulse(Vector3(0, 0, 0.25))
	var far := 0.0
	for i in 40:
		await physics_frame
		far = maxf(far, mid.global_position.distance_to(rest))
	await _frames(360)
	_check(far > 0.08 and mid.global_position.distance_to(rest) < 0.04,
		"hit: it swings %.2f m and settles back (%.3f m from rest)" % [far, mid.global_position.distance_to(rest)])
	_check(PsxPlayer.carryable(mid) and mid.has_meta("psx_cable"), "a segment can be picked up (%.3f kg)" % mid.mass)
	for x in [c, s, f, ph, anchor, a1, a2]:
		x.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ the shop front: service drop, street wires, wind
var shop: Node3D


func _shopfront() -> void:
	var path := "res://zoo/multi_shopfront.tscn"
	if not ResourceLoader.exists(path):
		_check(false, "no %s" % path)
		return
	shop = (load(path) as PackedScene).instantiate() as Node3D
	shop.position = O + Vector3(20, 0, -20)
	root.add_child(shop)
	await _frames(12)
	var drop: PsxCable = shop.get_node_or_null("ServiceDrop")
	if drop == null:
		_check(false, "multi_shopfront: no ServiceDrop cable")
		return
	var pole_a := PsxCable.find_anchor(drop, "MultiPole/anchor_side_0")
	var br_a := PsxCable.find_anchor(drop, "Svc_InsulatorBracket/0")
	_check(pole_a != null and br_a != null and drop.start_target() == pole_a and drop.end_target() == br_a and pole_a.piece is PsxPole
		and drop.gauge == "cable" and drop.mode == "sway" and is_equal_approx(drop.slack, 0.3) and drop.tube != null
		and absf(drop.measured_sag() - 0.3) < 0.01,
		"service drop: MultiPole/anchor_side_0 %s -> Svc_InsulatorBracket/0 %s, gauge cable, sway, sag %.3f m" % [
			shop.to_local(drop.start_point()), shop.to_local(drop.end_point()), drop.measured_sag()])
	var wires := 0
	for n in ["StreetWire_0", "StreetWire_1"]:
		var w: PsxCable = shop.get_node_or_null(n)
		if w != null and w.gauge == "thin" and w.mode == "sway" and w.start_target() is PsxCableAnchor \
				and w.start_anchor.begins_with("MultiPole/anchor_0_") and w.end_point().distance_to(w.start_point()) > 15.0 and w.tube != null:
			wires += 1
	_check(wires == 2, "2 thin street wires from the crossarm insulators to off-screen anchors (%d)" % wires)
	# wind: valance (each canvas' kid), cables
	var valances: Array[MeshInstance3D] = []
	for cw in shop.find_children("*", "PsxClothWind", true, false):
		if (cw as PsxClothWind).kind == "valance":
			valances.append((cw as PsxClothWind).mesh)
	for cw in _cloth_winds(shop):
		if cw.kind == "valance" and not valances.has(cw.mesh):
			valances.append(cw.mesh)
	if valances.is_empty():
		_check(false, "no valance with PsxClothWind in the shop front")
		return
	var v := valances[0]
	_wind(3.0)
	await process_frame
	var v3 := _peak(v)
	var c3 := _peak(drop.tube)
	_wind(6.0)
	await process_frame
	var v6 := _peak(v)
	var c6 := _peak(drop.tube)
	var mat := v.get_active_material(0) as ShaderMaterial
	var u: Vector4 = mat.get_shader_parameter("psx_wind") if mat != null else Vector4.ZERO
	_wind(0.0)
	await process_frame
	var v0 := _peak(v)
	_check(valances.size() == 3 and v3 > 0.02 and absf(v6 / v3 - 2.0) < 0.15 and v0 < 0.0005,
		"valance (%d) sways in the wind: hem %.3f m at 3 m/s, %.3f m at 6 m/s (x%.2f), %.4f m still" % [valances.size(), v3, v6, v6 / maxf(v3, 1e-6), v0])
	_check(c3 > 0.01 and absf(c6 / c3 - 2.0) < 0.15, "service drop sways: %.3f m at 3 m/s, %.3f m at 6 m/s" % [c3, c6])
	_check(mat != null and PsxWind.materials().has(mat) and PsxWind.materials().has(drop.tube.get_active_material(0)) and is_equal_approx(u.x, 6.0),
		"the wind materials are registered and carry the wind (%s)" % u)
	_wind(3.0)


func _cloth_winds(n: Node) -> Array[PsxClothWind]:
	var out: Array[PsxClothWind] = []
	for c in n.get_children(true):
		if c is PsxClothWind:
			out.append(c)
		out.append_array(_cloth_winds(c))
	return out


## The largest displacement of a swaying mesh over one second of wind clock (the swing passes its peak).
func _peak(mi: MeshInstance3D) -> float:
	var best := 0.0
	for k in 12:
		best = maxf(best, PsxWind.max_offset(mi, PsxWind.time + float(k) / 12.0 * 2.5))
	return best


# ------------------------------------------------------------------ noren
func _noren() -> void:
	var b := PsxBuilding.new()
	b.name = "NorenWall"
	b.position = O + Vector3(-6, 0, 10)
	root.add_child(b)
	await process_frame
	var way := b.add_piece("Kit_DoorwayFrame_100", Transform3D(Basis(), Vector3.ZERO))
	var noren := b.add_mounted("Kit_Noren_090", way)
	await _frames(3)
	# QA re-export: the cloth is 3 panel children (psx_cloth "chain"); old exports: the piece's surface 1
	var cloth: MeshInstance3D = noren
	var cs_i := 1
	for k in (noren.kids() if noren != null else []):
		if String(k.name).contains("Panel"):
			cloth = k
			cs_i = 0
			break
	var cws := _cloth_winds(cloth)
	if noren == null or cws.is_empty():
		_check(false, "noren: no PsxClothWind on the noren piece")
		return
	var cw := cws[0]
	var m1 := cloth.get_active_material(cs_i)
	var chain: PsxClothChain = null
	for c in cloth.get_children(true):
		if c is PsxClothChain:
			chain = c
	_check(cw.kind == "noren" and chain != null and chain.area != null and PsxWind.sways(m1) and not PsxWind.sways(noren.get_active_material(0))
		and noren.find_children("*", "CollisionObject3D", true, false).filter(func(x: Node) -> bool: return not x is Area3D).is_empty(),
		"noren: each panel a cloth chain (%d rows) in the wind (the rod static), a push area, still no collision" % (chain.rows.size() if chain else 0))
	var n3 := _peak(cloth)
	_wind(6.0)
	await process_frame
	var n6 := _peak(cloth)
	_wind(3.0)
	_check(n3 > 0.01 and absf(n6 / n3 - 2.0) < 0.15, "noren sways: %.3f m at 3 m/s, %.3f m at 6 m/s" % [n3, n6])
	# a prop pushed through it (the player works the same way: any body in the area): the panel goes AWAY along its
	# travel, never toward it (physics QA job 6)
	var ball := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.25
	cs.shape = sp
	ball.add_child(cs)
	ball.gravity_scale = 0.0
	ball.mass = 20.0
	root.add_child(ball)
	var through := cloth.global_transform * Vector3(0.0, -0.6, 0.0)
	ball.global_position = through + cloth.global_basis.z * 0.8
	ball.linear_velocity = -cloth.global_basis.z * 1.2
	var most := 0.0
	var toward := 0.0
	for i in 90:
		await physics_frame
		most = maxf(most, chain.hem_offset())
		toward = maxf(toward, chain.hem_z())       # + = toward the side the ball came from
	ball.queue_free()
	_check(most > 0.15 and toward < 0.01 and _events_of(chain, &"pushed") >= 1,
		"noren panel pushed away by a prop going through: hem out %.2f m, never toward it (%.3f m), pushed event" % [most, toward])
	await _frames(300)
	_check(chain.hem_offset() < 0.01 and not chain.is_physics_processing() and _events_of(chain, &"settled") >= 1,
		"it swings back after it has gone (%.3f m, idle %s, settled)" % [chain.hem_offset(), not chain.is_physics_processing()])
	b.queue_free()


func _events_of(n: Node, ev: StringName) -> int:
	var bus := PsxEventBus.get_bus()
	if bus == null:
		return 0
	var src: Node = n.get_parent()
	return bus.find(ev, src).size()


# ------------------------------------------------------------------ sack
func _sack() -> void:
	var a := PsxKit.asset("plastic_sack")
	if a.is_empty():
		_check(false, "manifest: plastic_sack missing")
		return
	var s := PsxKit.prop(a) as PsxSoftSack
	if s == null:
		_check(false, "plastic_sack is not a PsxSoftSack (soft preset %s)" % PsxKit.soft_preset(a))
		return
	root.add_child(s)
	s.position = O + Vector3(4, 1.5, 0)
	await _frames(2)
	_check(is_equal_approx(s.mass, 2.0) and s.skin != null and s.knot != null and s.collision_info.get("shape") == "box"
		and s.knot.get_instance_shader_parameter("wind_span").x == 3.0,
		"sack: %.1f kg (psx_mass), rigid box middle, knot ears in the wind (mode 3)" % s.mass)
	var e3 := _peak(s.knot)
	_wind(6.0)
	await process_frame
	var e6 := _peak(s.knot)
	_wind(3.0)
	_check(e3 > 0.002 and absf(e6 / e3 - 2.0) < 0.2, "the ears flutter: %.4f m at 3 m/s, %.4f m at 6 m/s" % [e3, e6])
	# held by the knot: a stand-in hand (the player's hold: velocity to the hold target, gravity off)
	s.gravity_scale = 0.0
	s.on_pickup()
	var hand := s.hang_point()
	var gap := 0.0
	for i in 60:
		await physics_frame
		_hold(s, hand)
	gap = s.hang_point().distance_to(hand)
	var centre := PsxContainer.centre_of(s)
	var below := hand.y - centre.y
	var swing := 0.0
	for i in 60:
		hand += Vector3(1.8 / 60.0, 0, 0) * (1.0 if i < 30 else 0.0)
		await physics_frame
		_hold(s, hand)
		swing = maxf(swing, s.swing_deg())
	_check(gap < 0.03 and below > 0.15, "held: the knot at the hand (%.3f m), the sack hangs %.2f m below it" % [gap, below])
	_check(swing > 5.0 and swing <= s.preset.f("swing_max_deg") + 0.5, "it swings %.1f deg when the hand moves (max %.0f)" % [swing, s.preset.f("swing_max_deg")])
	s.on_drop()
	s.gravity_scale = 1.0
	s.linear_velocity = Vector3.ZERO
	s.angular_velocity = Vector3.ZERO
	s.global_transform = Transform3D(Basis(), O + Vector3(4, 1.0, 1.5))
	var dmax := 0.0
	for i in 90:
		await physics_frame
		dmax = maxf(dmax, s.dent)
	await _frames(120)
	_check(dmax > 0.03 and dmax <= s.preset.f("dent_max") + 0.001 and s.dent < 0.002,
		"a 1 m drop dents the skin %.0f %% (max %.0f %%), it springs back (%.1f %%)" % [dmax * 100.0, s.preset.f("dent_max") * 100.0, s.dent * 100.0])
	await _frames(120)
	_check(not s.is_physics_processing(), "resting sack: no physics process")
	s.queue_free()


func _hold(b: RigidBody3D, hand: Vector3) -> void:
	var t: Vector3 = b.hold_target(hand)
	b.linear_velocity = ((t - b.global_position) * 15.0).limit_length(6.0)


# ------------------------------------------------------------------ doormat
func _doormat() -> void:
	var a := PsxKit.asset("doormat")
	if a.is_empty():
		_check(false, "manifest: doormat missing")
		return
	var base := O + Vector3(10, 0, 6)
	_box(base + Vector3(-1.0, 0.05, 0), Vector3(2.0, 0.1, 2.0))         # a 0.1 m step, its edge at base.x
	var m := PsxKit.prop(a) as PsxDrape
	if m == null:
		_check(false, "doormat is not a PsxDrape (soft preset %s)" % PsxKit.soft_preset(a))
		return
	root.add_child(m)
	m.position = base + Vector3(-0.375 + 0.25, 0.11, 0)                 # 0.25 m past the edge
	for i in 300:
		await physics_frame
		if m.sleeping and i > 30:
			break
	await _frames(2)
	var end := m.drop_at(0.375, 0.0)
	var held_end := m.drop_at(-0.375, 0.0)
	var at_edge := m.drop_at(0.375 - 0.25, 0.0)
	_check(is_equal_approx(m.mass, 1.5) and end > 0.08 and end < 0.106 and held_end < 0.002 and at_edge < 0.05 and m.global_position.y > base.y + 0.095,
		"doormat on a 0.1 m step, 0.25 m over the edge: the overhang hangs %.3f m (to the floor), the edge %.3f, the supported end %.3f; the mat rests on the step (y %.3f)" % [end, at_edge, held_end, m.global_position.y - base.y])
	var vs: PackedVector3Array = m.mesh_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var low := INF
	for vv in vs:
		low = minf(low, vv.y)
	_check(low < -0.08, "the mesh bends down (lowest vertex %.3f m)" % low)
	var x0 := m.global_position.x
	m.apply_central_impulse(Vector3(-1.2, 0, 0) * m.mass)
	await _frames(60)
	_check(m.global_position.x < x0 - 0.1, "it slides when pushed (%.2f m)" % (x0 - m.global_position.x))
	_check(PsxPlayer.carryable(m), "it can be picked up (%.1f kg)" % m.mass)
	m.on_pickup()
	_check(m.max_drop_now() == 0.0, "held: flat")
	m.on_drop()
	m.queue_free()


# ------------------------------------------------------------------ umbrella
func _umbrella() -> void:
	var a := PsxKit.asset("umbrella")
	if a.is_empty():
		_check(false, "manifest: umbrella missing")
		return
	var u := PsxKit.prop(a) as PsxUmbrella
	if u == null:
		_check(false, "umbrella is not a PsxUmbrella")
		return
	root.add_child(u)
	u.position = O + Vector3(-10, 0.5, 4)
	await _frames(2)
	var size_f := ((u._shape.shape as BoxShape3D).size)
	var r1 := u.use_held(null)
	var size_o := ((u._shape.shape as BoxShape3D).size)
	_check(is_equal_approx(u.mass, 0.4) and u.is_tool() and r1 and u.is_open and u.open_node.visible and not u.folded_node.visible
		and size_o.x > 0.8 and size_f.x < 0.1, "umbrella %.1f kg, tool; E opens it: Umbrella_Open shown, box %s (folded %s)" % [u.mass, size_o, size_f])
	u.use_held(null)
	_check(not u.is_open and u.folded_node.visible and ((u._shape.shape as BoxShape3D).size).x < 0.1, "E again: folded")
	# hangs on a hook (the world) and swings back to hanging straight down
	var hook := O + Vector3(-10, 2.0, 4)
	u.hang_on(null, hook)
	await _frames(60)
	u.apply_central_impulse(Vector3(0.6, 0, 0))
	var most := 0.0
	for i in 60:
		await physics_frame
		most = maxf(most, u.hang_deg())
	await _frames(420)
	_check(u.hanging() and u.hook_point().distance_to(hook) < 0.02 and most > 10.0 and u.hang_deg() < 5.0,
		"hung by the J-handle: swings %.0f deg when bumped, back to %.1f deg, handle %.3f m from the hook" % [most, u.hang_deg(), u.hook_point().distance_to(hook)])
	# on a leaf: a frozen kinematic body (like PsxBuildingLeaf) that swings 90 deg about its hinge
	var leaf := RigidBody3D.new()
	leaf.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	leaf.freeze = true
	var lcs := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(0.6, 1.9, 0.04)
	lcs.shape = lb
	lcs.position = Vector3(0.3, 0.95, 0)
	leaf.add_child(lcs)
	root.add_child(leaf)
	leaf.global_position = O + Vector3(-12, 0, 6)
	var u2 := PsxKit.prop(a) as PsxUmbrella
	root.add_child(u2)
	await process_frame
	var peg_local := Vector3(0.45, 1.6, 0.05)
	u2.hang_on(leaf, leaf.global_transform * peg_local)
	await _frames(60)
	var sw := 0.0
	for i in 60:
		leaf.global_rotation = Vector3(0, deg_to_rad(90.0 * float(i + 1) / 60.0), 0)
		await physics_frame
		sw = maxf(sw, u2.hang_deg())
	await _frames(30)
	var follow := u2.hook_point().distance_to(leaf.global_transform * peg_local)
	_check(follow < 0.03 and sw > 3.0, "on a swinging leaf: the handle stays on its peg (%.3f m) and it swings %.1f deg" % [follow, sw])
	# taken: off the hook
	u2.on_pickup()
	_check(not u2.hanging(), "taking it unhooks it")
	u2.queue_free()
	leaf.queue_free()
	# dropped open: tumbles in the wind, stays in still air
	u.unhook()
	u.set_open(true)
	u.global_transform = Transform3D(Basis(), O + Vector3(-14, 0.9, -8))
	u.linear_velocity = Vector3.ZERO
	await _frames(90)
	_wind(0.0)
	var still0 := u.global_position
	await _frames(120)
	var still := Vector2(u.global_position.x - still0.x, u.global_position.z - still0.z).length()
	_wind(6.0)
	var p0 := u.global_position
	await _frames(240)
	var moved := u.global_position.x - p0.x
	_wind(3.0)
	_check(still < 0.05 and moved > 1.0, "open on the floor: %.2f m in still air, blown %.2f m downwind in 4 s at 6 m/s" % [still, moved])
	u.queue_free()


# ------------------------------------------------------------------ drain grate
func _grate() -> void:
	var a := PsxKit.asset("drain_grate")
	if a.is_empty():
		_check(false, "manifest: drain_grate missing")
		return
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_Drain_050") == null:
		_check(false, "no Kit_Drain_050 (ground_kit) for the grate test")
		return
	var b := PsxBuilding.new()
	b.name = "Drain"
	b.position = O + Vector3(14, 0.3, -10)
	root.add_child(b)
	await process_frame
	var d := b.add_piece("Kit_Drain_050", Transform3D(Basis(), Vector3.ZERO))
	await _frames(2)
	var g := PsxKit.prop(a)
	var centre := d.global_transform * Vector3(0.25, 0.0, -0.25)
	root.add_child(g)
	var shapes := g.get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D)
	_check(is_equal_approx(g.mass, 6.0) and shapes.size() == 12 and g.surface == "metal" and PsxPlayer.carryable(g),
		"grate: %.1f kg (psx_mass), %d boxes (frame + bars), metal, liftable" % [g.mass, shapes.size()])
	g.global_position = centre + Vector3(0, 0.02, 0)
	var clangs := [0]
	g.struck.connect(func(_e: float, _o: Object) -> void: clangs[0] += 1)
	await _frames(120)
	var top := g.global_position.y + 0.03
	_check(absf(top - centre.y) < 0.006 and Vector2(g.global_position.x - centre.x, g.global_position.z - centre.z).length() < 0.02 and clangs[0] > 0,
		"it rests in the drain recess: top %.4f m from the ground surface, %d clang(s)" % [top - centre.y, clangs[0]])
	var small := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.02, 0.02, 0.02)
	cs.shape = bs
	small.add_child(cs)
	small.mass = 0.02
	small.continuous_cd = true
	root.add_child(small)
	small.global_position = g.global_transform * Vector3(0.0, 0.25, 0.0)
	var big := RigidBody3D.new()
	var cs2 := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(0.1, 0.1, 0.1)
	cs2.shape = bs2
	big.add_child(cs2)
	root.add_child(big)
	big.global_position = g.global_transform * Vector3(0.1, 0.25, 0.0)
	await _frames(120)
	_check(small.global_position.y < centre.y - 0.05 and big.global_position.y > centre.y + 0.03,
		"a 2 cm prop falls through a slot into the channel (%.3f m), a 10 cm one stays on the grate (%.3f m)" % [small.global_position.y - centre.y, big.global_position.y - centre.y])
	for x in [small, big, g, b]:
		x.queue_free()


# ------------------------------------------------------------------ hose
func _hose() -> void:
	var a := PsxKit.asset("hose_coil")
	if a.is_empty():
		_check(false, "manifest: hose_coil missing")
		return
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_Tap") == null or k.get("pieces", {}).get("Kit_HoseHook") == null:
		_check(false, "no Kit_Tap / Kit_HoseHook (building_services) for the hose test")
		return
	var b := PsxBuilding.new()
	b.name = "HoseWall"
	b.position = O + Vector3(-20, 0, 20)
	root.add_child(b)
	await process_frame
	b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3.ZERO))
	var tp := b.add_piece("Kit_Tap", Transform3D(Basis(), Vector3(0.75, 0.6, 0)))
	tp.grid_offset = Vector3(0, 0.1, 0)
	var hk := b.add_piece("Kit_HoseHook", Transform3D(Basis(), Vector3(0.75, 0.35, 0)))
	hk.grid_offset = Vector3(0, 0.1, 0)
	await _frames(2)
	var tb: PsxBuildingTap = b.piece_bodies.get(tp)
	var h := PsxKit.prop(a) as PsxHose
	if h == null:
		_check(false, "hose_coil is not a PsxHose")
		return
	root.add_child(h)
	h.global_transform = hk.global_transform * Transform3D(Basis(), Vector3(0, 0.05, 0.0))
	await _frames(3)
	_check(h.tap == tb and h.freeze and h.hose_length == 8.0 and h.nozzle_node != null and h.segment_node != null and not h.segment_node.visible
		and h.part_role(h.nozzle_node) == "grab" and h.closed_parts().is_empty(),
		"hose coil: static on the hook under the tap, 8 m, nozzle (grab, not a Q part), segment template hidden")
	# E on the coil: uncoil
	var nz := h.pick_target(null)
	await _frames(3)
	var c := h.cable
	_check(nz != null and h.uncoiled and not h.coil.visible and c != null and c.mode == "physical" and c.bodies.size() == 32 and c.end_body == nz,
		"E: uncoiled into a physical cable of %d segments ending in the nozzle; the coil hidden" % (c.bodies.size() if c else 0))
	await _frames(120)
	var sock: Vector3 = (tb.hose_socket() as Transform3D).origin
	var seg0: Vector3 = c.bodies[0].global_transform * Vector3(0, -0.125, 0)
	_check(c.points()[0].distance_to(sock) < 0.001 and seg0.distance_to(sock) < 0.04,
		"the hose starts at the tap's SOCKET_hose (first segment %.3f m from it)" % (c.bodies[0].global_transform * Vector3(0, -0.125, 0)).distance_to(sock))
	# drag the nozzle away along the floor at hand height: it stops at the hose length
	nz.gravity_scale = 0.0
	nz.on_pickup()
	var out := hk.global_basis.z
	out.y = 0.0
	out = out.normalized()
	var hand := nz.global_position
	var best := 0.0
	for i in 600:
		var want := Vector3(sock.x, 1.0, sock.z) + out * minf(0.5 + float(i) * 0.03, 11.0)
		hand = hand.move_toward(want, 0.05)
		_hold(nz, hand)
		await physics_frame
		if nz.global_position.distance_to(hand) < 0.5:
			best = maxf(best, h.reach())
	_check(best > 7.5 and best < 8.5, "dragged away it reaches %.2f m from the tap (hose 8 m)" % best)
	# water: the nozzle 1.5 m from a bucket, aimed so the jet lands in it
	var bk_a := PsxKit.asset("plastic_bucket")
	if bk_a.is_empty():
		_check(false, "manifest: plastic_bucket missing")
	else:
		var noz_at := Vector3(sock.x, 0.9, sock.z) + out * 3.0
		var bucket := PsxKit.prop(bk_a)
		root.add_child(bucket)
		var aside := Vector3.UP.cross(out).normalized()     # beside the hose line (the hose lies along `out`)
		var bpos := noz_at + aside * 1.5
		bucket.global_position = Vector3(bpos.x, O.y + 0.002, bpos.z)
		nz.on_drop()
		nz.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		nz.freeze = true
		await _frames(30)
		var aim: bool = await _aim_jet(nz, noz_at, aside, bucket)
		_check(aim, "the jet can be aimed into the bucket 1.5 m away")
		tb.use()
		await _frames(30)
		var w0 := bucket.container.water_l
		await _frames(120)
		var got := bucket.container.water_l - w0
		_check(nz.jet.running and not tb.stream.running and nz.jet.hit.get("collider") == bucket and got > 0.3,
			"tap on: the water leaves the nozzle (the spout dry) and fills the bucket at 1.5 m: %.2f L in 2 s" % got)
		tb.use()
		await _frames(20)
		nz.freeze = false
		bucket.queue_free()
	# coil back
	h.coil_back(null)
	await _frames(3)
	_check(not h.uncoiled and h.coil.visible and h.cable == null and not is_instance_valid(nz) and not h._shape.disabled,
		"E at the hook: the hose coils back (cable and nozzle gone, the coil on the hook)")
	tb.use()
	await _frames(20)
	_check(tb.stream.running, "coiled: the tap runs from its spout again")
	tb.use()
	b.queue_free()
	h.queue_free()


## Point the frozen nozzle at `at` toward `out` with the pitch whose jet lands in the bucket. True if one does.
func _aim_jet(nz: PsxHose.Nozzle, at: Vector3, out: Vector3, bucket: PsxProp) -> bool:
	var side := Vector3.UP.cross(out).normalized()
	for q4 in range(-160, 200, 1):
		var deg := float(q4) * 0.25
		var dir := out.rotated(side, deg_to_rad(deg))
		nz.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), at)
		await physics_frame
		nz.jet._cast()
		if nz.jet.hit.get("collider") == bucket:
			var hp: Vector3 = nz.jet.hit["position"]
			var axis := bucket.global_position
			if Vector2(hp.x - axis.x, hp.z - axis.z).length() < 0.125:     # inside the walls (inner face 0.124, outer 0.136)
				return true
	return false
