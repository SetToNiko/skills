extends "res://addons/fps_anim/tests/mech_test_base.gd"
## Per-shot randomness (decision 18b): the same seed gives the same result (slide trace, event times, case
## velocities, samples), another seed does not; decrepit spreads are larger than pristine (gas, recoil, friction,
## hand, case direction and speed).
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_random_test.gd


func run_glock(seed_v: int, det: float) -> FpMechanism:
	var m := make("glock19.json")
	m.random_seed = seed_v
	m.deterioration = det
	m.reset_state()
	m.trace_enabled = true
	for i in 6:
		shoot(m)
	return m


func _sd(a: Array) -> float:
	var mean := 0.0
	for x in a:
		mean += x
	mean /= a.size()
	var s := 0.0
	for x in a:
		s += (x - mean) * (x - mean)
	return sqrt(s / a.size())


func _test() -> void:
	test_name = "MECHANISM RANDOM"
	var a := run_glock(77, 0.5)
	var b := run_glock(77, 0.5)
	var c := run_glock(78, 0.5)
	var same_trace := a.trace.size() == b.trace.size()
	if same_trace:
		for i in a.trace.size():
			if a.trace[i][1]["slide"] != b.trace[i][1]["slide"]:
				same_trace = false
				break
	check(same_trace and a.trace.size() > 1000, "same seed: identical slide trace (%d sub-steps)" % a.trace.size())
	var ta := a.event_log.map(func(e): return [e["name"], e["t"]])
	var tb := b.event_log.map(func(e): return [e["name"], e["t"]])
	check(ta == tb, "same seed: identical events and times (%d events)" % ta.size())
	var va := a.find_events("ejected").map(func(e): return e["data"]["velocity"])
	var vb := b.find_events("ejected").map(func(e): return e["data"]["velocity"])
	var vc := c.find_events("ejected").map(func(e): return e["data"]["velocity"])
	check(va == vb and va.size() == 6, "same seed: identical case velocities")
	check(a.shot_sample(3) == b.shot_sample(3), "same seed: identical shot sample")
	check(va != vc and a.shot_sample(3) != c.shot_sample(3), "another seed: other samples and case velocities")
	var differs := false
	for i in mini(a.trace.size(), c.trace.size()):
		if a.trace[i][1]["slide"] != c.trace[i][1]["slide"]:
			differs = true
			break
	check(differs, "another seed: another slide motion (gas, friction, spring samples)")
	check(a.shot_sample(4) == a.shot_sample(4) and a.shot_sample(4) != a.shot_sample(5), "a sample depends only on seed + shot number")
	# spreads: pristine vs decrepit
	var m := make("glock19.json")
	var stats := {}
	for det in [0.0, 1.0]:
		m.deterioration = det
		var g := []; var r := []; var fr := []; var hd := []
		for k in range(1, 401):
			var s := m.shot_sample(k)
			g.append(s["gas"]); r.append(s["recoil"]); fr.append(s["friction"]); hd.append((s["hand"] as Vector3).x)
		stats[det] = {"gas": _sd(g), "recoil": _sd(r), "friction": _sd(fr), "hand": _sd(hd)}
	for k in ["gas", "recoil", "friction", "hand"]:
		check(stats[1.0][k] > stats[0.0][k] * 1.5, "spread %s: decrepit %.4f > pristine %.4f" % [k, stats[1.0][k], stats[0.0][k]])
	var ang := {}
	var spd := {}
	for det in [0.0, 1.0]:
		var g := make("glock19.json")
		g.deterioration = det
		g.reset_state()
		var sock := g.def.axis_vec([-0.9, 0.3, 0.4]).normalized()
		for i in 16:
			shoot(g)
		var aa := []; var ss := []
		for e in g.find_events("ejected"):
			var v: Vector3 = e["data"]["velocity"]
			aa.append(rad_to_deg(v.angle_to(sock)))
			ss.append(v.length())
		ang[det] = aa.reduce(func(x, y): return x + y, 0.0) / aa.size()
		spd[det] = _sd(ss)
	check(ang[1.0] > ang[0.0], "case direction spread: decrepit %.1f deg > pristine %.1f deg (mean angle off the socket)" % [ang[1.0], ang[0.0]])
	check(spd[1.0] > spd[0.0], "case speed spread: decrepit %.3f > pristine %.3f m/s" % [spd[1.0], spd[0.0]])
