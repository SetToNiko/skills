extends "res://addons/fps_anim/tests/mech_test_base.gd"
## Double-action revolver (revolver_da.json), parts as boxes: 6 shots, the cylinder indexes 60 deg per pull and
## lines up the next chamber, spent cases stay in the cylinder until eject_all, a 7th pull clicks on a spent case,
## the hammer rises with the trigger and falls on the sear trip, reload by hand.
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_revolver_test.gd


func _test() -> void:
	test_name = "MECHANISM REVOLVER"
	var m := make("revolver_da.json")
	check(m.feed_count("cylinder") == 6 and m.feed_index("cylinder") == 0, "start: 6 live rounds, chamber 0 in line")
	var idx: Array = []
	var fired_idx: Array = []
	m.fired.connect(func(_s, _r, _c, _i, _smp): fired_idx.append(m.feed_index("cylinder")))
	var hammer_peak := 0.0
	var pull_ms := 0.0
	for i in 6:
		var t0 := m.time
		m.pull_trigger()
		for k in 12:
			m.step(1.0 / 60.0)
			hammer_peak = maxf(hammer_peak, m.part_position("hammer"))
		if i == 0:
			pull_ms = (t_of(m, "fired", t0) - t0) * 1000.0
		m.release_trigger()
		m.advance(0.2)
		idx.append(m.feed_index("cylinder"))
	print("  DA pull to shot: %.1f ms; cylinder %.0f deg after 6 pulls" % [pull_ms, m.part_position("cylinder")])
	check(m.shots == 6, "6 pulls, 6 shots (%d)" % m.shots)
	check(idx == [1, 2, 3, 4, 5, 0], "the cylinder indexes one chamber (60 deg) per pull %s" % [idx])
	check(fired_idx == [1, 2, 3, 4, 5, 0], "each shot fires the chamber in line, a new one each time %s" % [fired_idx])
	check(absf(m.part_position("cylinder") - 360.0) < 1e-6, "cylinder turned 360 deg in 6 pulls")
	check(hammer_peak > 45.0 and m.part_position("hammer") == 0.0, "hammer rises with the trigger (%.1f deg) and falls" % hammer_peak)
	check(m.find_events("sear_tripped").size() == 6 and m.find_events("hammer_fell").size() == 6, "sear trips and hammer falls once per pull (%d, %d)" % [m.find_events("sear_tripped").size(), m.find_events("hammer_fell").size()])
	var rs := m.feed_rounds("cylinder")
	check(rs.filter(func(r): return r != null and r["kind"] == "spent").size() == 6, "spent cases stay in the cylinder (6 spent)")
	check(m.find_events("ejected").is_empty(), "nothing ejected while firing")
	shoot(m, 0.2, 0.2)
	check(m.find_events("dry_fired").size() == 1 and m.shots == 6, "7th pull: the hammer falls on a spent case (dry_fired)")
	var node := node_of(m, "cylinder")
	var rel: Basis = node.transform.basis
	check(rel.is_equal_approx(Basis(Vector3(0, 0, -1), deg_to_rad(420.0))), "cylinder box turned with the cylinder (about the bore)")
	var n := m.eject_all("cylinder")
	check(n == 6 and m.find_events("ejected").filter(func(e): return e["data"]["spent"]).size() == 6, "eject: 6 spent cases out")
	check(m.feed_rounds("cylinder").filter(func(r): return r != null).is_empty(), "cylinder empty")
	for i in 6:
		m.load_round("cylinder")
	check(m.feed_count("cylinder") == 6 and m.find_events("round_loaded").size() == 6, "reloaded by hand: 6 live (round_loaded x6)")
	shoot(m, 0.2, 0.2)
	check(m.shots == 7, "fires again after the reload")
