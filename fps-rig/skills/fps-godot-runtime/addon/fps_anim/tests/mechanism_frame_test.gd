extends "res://addons/fps_anim/tests/mech_test_base.gd"
## Frame + hand recoil (G1b): the frame is a body coupled to the world by the hand (spring-damper); the slide group's
## forces, the barrel stop and the stops act between slide and frame. Checks momentum (gun momentum = gas + support
## impulse, within 1 %) with the hand, a free gun (no hand) and a fixed frame (fixed_frame: true), frame_recoiled,
## bind_frame, the revolver's frame_impulse, and prints the F028 comparison (fixed vs hand, the real Gen4 spring).
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_frame_test.gd


func glock(over: Dictionary, frame_over: Dictionary = {}, fixed := false) -> FpMechanism:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MECH_DIR + "glock19.json"))
	for k in over:
		d["tuning"][k] = over[k]
	for k in frame_over:
		d["frame"][k] = frame_over[k]
	d["fixed_frame"] = fixed
	var m := FpMechanism.new()
	m.auto_step = false
	m.live_reload = false
	m.follow_scene_deterioration = false
	root.add_child(m)
	m.load_definition(d)
	return m


## One shot in 1 ms steps; returns the worst |momentum - (external + support)| relative to the gas impulse.
func shot_balance(m: FpMechanism, seconds := 0.25) -> float:
	m.pull_trigger()
	var worst := 0.0
	var t := 0.0
	while t < seconds:
		m.step(0.001)
		t += 0.001
		if t > 0.1:
			m.release_trigger()
		var ext := m.external_impulse()
		if ext > 0.0:
			worst = maxf(worst, absf(m.momentum() - ext - m.support_impulse()) / ext)
	return worst


func _test() -> void:
	test_name = "MECHANISM FRAME"
	# --- momentum, three modes
	var h := glock({}, {"round_mass": 0.0})
	var e1 := shot_balance(h)
	check(h.frame_free() and e1 < 0.01, "hand coupling: gun momentum = gas + hand impulse within 1 %% (worst %.3f %%)" % (e1 * 100.0))
	check(absf(h.support_impulse() + h.external_impulse()) / h.external_impulse() < 0.01 and absf(h.momentum()) < 0.03,
		"hand coupling: after the shot the hand took the whole recoil (%.3f of %.3f N s), the gun is at rest" % [-h.support_impulse(), h.external_impulse()])
	var f := glock({}, {"round_mass": 0.0, "hand_k": 0.0, "hand_c": 0.0})
	var e2 := shot_balance(f, 0.06)
	check(e2 < 0.01 and absf(f.momentum() - f.external_impulse()) / f.external_impulse() < 0.01 and absf(f.support_impulse()) < 1e-9,
		"free gun (no hand): momentum stays the gas impulse %.3f N s (worst %.3f %%), no support" % [f.external_impulse(), e2 * 100.0])
	check(f.frame_velocity() > 0.0, "free gun: it flies back at %.2f m/s after the cycle (gas / gun mass)" % f.frame_velocity())
	var x := glock({}, {"round_mass": 0.0}, true)
	var e3 := shot_balance(x)
	check(not x.frame_free() and e3 < 0.01 and x.frame_position() == 0.0, "fixed frame: the frame does not move, momentum balanced by the vice (worst %.3f %%)" % (e3 * 100.0))
	# --- frame_recoiled, idle, bind_frame
	var g := make("glock19.json")
	var rig: Node3D = g.get_parent()
	var frame_node: Node3D = rig.get_node("Frame")
	g.bind_frame(frame_node)
	var rest := frame_node.position
	var got: Array = []
	g.frame_recoiled.connect(func(s, d, v, t): got.append([s, d, v, t]))
	var peak_node := 0.0
	g.pull_trigger()
	for i in 200:
		g.step(0.0005)
		peak_node = maxf(peak_node, (frame_node.position - rest).dot(Vector3(0, 0, -1)))
	g.release_trigger()
	g.advance(0.5)
	check(got.size() == 1 and got[0][0] == 1 and got[0][1] > 0.005 and got[0][2] > 0.5 and got[0][3] > 0.005,
		"frame_recoiled once: %.1f mm back, %.2f m/s, peak %.1f ms after the shot" % [got[0][1] * 1000.0, got[0][2], got[0][3] * 1000.0] if got.size() > 0 else "frame_recoiled once")
	check(absf(peak_node - float(got[0][1])) < 0.001 if got.size() > 0 else false, "bind_frame: the frame box moved %.1f mm to the rear (Godot -Z)" % (peak_node * 1000.0))
	check(absf(g.frame_position()) < 1e-5 and not g.is_awake() and frame_node.position.distance_to(rest) < 1e-4, "the hand brings the frame back; the solver sleeps")
	check(g.last_frame_recoil.get("shot", 0) == 1 and g.find_events("frame_recoiled").size() == 1, "last_frame_recoil and the event log")
	var bus := root.get_node_or_null(^"PsxEvents")
	check(bus == null or bus.find(&"frame_recoiled", g).size() == 1, "frame_recoiled on the PsxEvents bus")
	# --- revolver: no slide group, the recoil goes into the frame
	var r := make("revolver_da.json")
	r.pull_trigger()
	var rw := 0.0
	var rmax := 0.0
	for i in 300:
		r.step(0.001)
		rmax = maxf(rmax, r.frame_position())
		if r.external_impulse() > 0.0:
			rw = maxf(rw, absf(r.momentum() - r.external_impulse() - r.support_impulse()) / r.external_impulse())
	check(r.shots == 1 and rmax > 0.002 and rw < 0.01, "revolver: frame_impulse moves the frame %.1f mm, momentum within 1 %% (%.3f %%)" % [rmax * 1000.0, rw * 100.0])
	# --- F028 comparison (printed, the user decides with footage)
	print("  F028 (one shot, pristine; hand: frame 0.35 kg + rounds, hand 0.4 kg, 12000 N/m, 86 N s/m):")
	var real := {"recoil_preload": 40.0, "recoil_preload_decrepit": 40.0, "recoil_rate": 1212.0, "recoil_rate_decrepit": 1212.0}
	var anchor := {"recoil_preload": 10.4, "recoil_preload_decrepit": 10.4}
	for row in [["G1 anchor spring 10.4 N + 30 N/m", anchor], ["glock19.json now 18 N + 30 N/m", {}], ["real Gen4 40 N + 1212 N/m (80 N back)", real], ["real shape 11 N + 333 N/m (22 N back)", {"recoil_preload": 11.0, "recoil_preload_decrepit": 11.0, "recoil_rate": 333.0, "recoil_rate_decrepit": 333.0}]]:
		var out := []
		for fixed in [true, false]:
			var m := glock(row[1], {}, fixed)
			m.pull_trigger(); m.advance(0.2); m.release_trigger(); m.advance(0.2)
			out.append([m.last_cycle_time * 1000.0, float(m.find_events("slide_back")[0]["data"]["speed"]), m.last_frame_recoil.get("displacement", 0.0) * 1000.0])
		print("    %-40s fixed: cycle %5.1f ms, rear stop %.2f m/s | hand: cycle %5.1f ms, rear stop %.2f m/s (relative), frame back %.1f mm"
			% [row[0], out[0][0], out[0][1], out[1][0], out[1][1], out[1][2]])
