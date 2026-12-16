extends "res://addons/fps_anim/tests/mech_test_base.gd"
## Glock 19 (glock19.json) on FpMechanism, parts as boxes: one shot (event order with times, slide travel, barrel
## lock + tilt on the bound nodes, cycle time), 16 rounds in order with the slide locked on the last, the dead
## trigger while locked, reload from slide lock + slide release, 15+1 with a chambered round, dry click with an
## empty chamber and the dead trigger until the slide cycles, press check, slingshot release, decrepit cycle,
## the node in the tree at 60 Hz physics, the PsxEvents bus, idle sleep.
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_glock_test.gd


func _test() -> void:
	test_name = "MECHANISM GLOCK"
	var m := make("glock19.json")
	check(m.chamber_state() == "live" and m.feed_count("mag") == 15 and m.round_count() == 16, "start: 15 + 1 (chamber live, mag 15)")
	m.advance(0.1)
	check(not m.is_awake(), "idle at rest: the solver sleeps")
	# --- one shot, small steps so the nodes are sampled inside the cycle
	m.trace_enabled = true
	m.trace.clear()
	m.event_log.clear()
	var slide_node := node_of(m, "slide")
	var barrel_node := node_of(m, "barrel_tilt")
	var slide_rest := slide_node.position
	var barrel_rest := barrel_node.transform
	var max_node := 0.0
	var max_tilt_node := 0.0
	var max_barrel_slide_node := 0.0
	var rear_drop := 0.0
	var t0 := m.time
	m.pull_trigger()
	for i in 240:
		m.step(0.0005)
		max_node = maxf(max_node, (slide_node.position - slide_rest).dot(Vector3(0, 0, -1)))
		var rel := barrel_rest.basis.inverse() * barrel_node.transform.basis
		max_tilt_node = maxf(max_tilt_node, rad_to_deg(rel.get_rotation_quaternion().get_angle()))
		rear_drop = minf(rear_drop, (rel * Vector3(0, 0, -0.05)).y)
		max_barrel_slide_node = maxf(max_barrel_slide_node, (barrel_node.position - barrel_rest.origin).dot(Vector3(0, 0, -1)))
	m.release_trigger()
	m.advance(0.3)
	var max_slide := 0.0
	var max_tilt := 0.0
	var tilt_at_3mm := 0.0
	for tr in m.trace:
		max_slide = maxf(max_slide, tr[1]["slide"])
		max_tilt = maxf(max_tilt, tr[1]["barrel_tilt"])
		if tr[1]["slide"] <= 0.003:
			tilt_at_3mm = maxf(tilt_at_3mm, tr[1]["barrel_tilt"])
	var t_fire := t_of(m, "fired")
	print("  one shot (ms after the trigger pull; the trigger breaks at 10 deg after %.2f ms):" % ((t_fire - t0) * 1000.0))
	for e in m.event_log:
		if e["name"] in ["fired", "extracted", "ejected", "slide_back", "stripped", "chambered", "slide_forward", "cycle_completed", "trigger_reset"]:
			print("    %7.2f ms (%+6.2f after the shot)  %s" % [(e["t"] - t0) * 1000.0, (e["t"] - t_fire) * 1000.0, e["name"]])
	var seq := ["fired", "extracted", "ejected", "slide_back", "stripped", "chambered", "slide_forward", "cycle_completed"]
	check(in_order(m, seq, t0), "events in order: " + " < ".join(seq))
	check(absf(max_slide - 0.033) < 1e-6, "slide back distance reached: %.4f m (plan travel 0.033)" % max_slide)
	check(absf(max_node - 0.033) < 1e-4, "slide box moved %.4f m to the rear (Godot -Z)" % max_node)
	check(absf(max_tilt - 3.0) < 1e-6 and tilt_at_3mm < 1e-6, "barrel tilt reached %.2f deg, none while locked (first 3 mm)" % max_tilt)
	check(absf(max_tilt_node - 3.0) < 0.01 and rear_drop < -0.0025, "barrel box turned %.2f deg, its rear 5 cm back dropped %.2f mm" % [max_tilt_node, rear_drop * 1000.0])
	check(absf(max_barrel_slide_node - 0.003) < 1e-4, "barrel box moved back %.4f m with the slide, then stopped" % max_barrel_slide_node)
	print("  CYCLE TIME: %.2f ms (fire -> back in battery); rear stop at %.2f ms; slide speed at the rear stop %.2f m/s"
		% [m.last_cycle_time * 1000.0, (t_of(m, "slide_back", t0) - t_fire) * 1000.0, m.find_events("slide_back")[0]["data"]["speed"]])
	check(m.last_cycle_time > 0.048 and m.last_cycle_time < 0.056, "anchor B: cycle %.1f ms in 48-56 ms (target 52, Glock 18 1100-1200 rounds/min)" % (m.last_cycle_time * 1000.0))
	var fe: Dictionary = m.find_events("fired")[0]["data"]
	var total := 0.00745 * 360.0 + 0.00035 * 1.75 * 360.0
	check(absf(float(fe["impulse"]) / float(fe["sample"]["gas"]) - 2.89) < 1e-6 and absf(m.tuning("recoil_impulse") - total) < 0.01,
		"anchor A: recoil %.2f N s (bullet 2.68 + gas 0.22), slide group gets %.2f N s" % [m.tuning("recoil_impulse"), float(fe["impulse"]) / float(fe["sample"]["gas"])])
	var sb := float(m.find_events("slide_back")[0]["data"]["speed"])
	check(sb > 6.0, "the slide hits the rear stop hard: %.2f m/s" % sb)
	var pristine_cycle := m.last_cycle_time
	var ej: Dictionary = m.find_events("ejected")[0]["data"]
	var v: Vector3 = ej["velocity"]
	var sock := m.def.axis_vec([-0.9, 0.3, 0.4]).normalized()
	check(ej["spent"] and v.x < 0.0 and v.y > 0.0 and rad_to_deg(v.angle_to(sock)) < 22.0 and v.length() > 1.0 and v.length() < 4.0,
		"spent case ejected right and up, %.1f deg off SOCKET_ejection, %.2f m/s" % [rad_to_deg(v.angle_to(sock)), v.length()])
	check(m.chamber_state() == "live" and m.feed_count("mag") == 14, "after one shot: chamber live, mag 14")
	check(t_of(m, "trigger_reset", t0) > t_of(m, "cycle_completed", t0), "trigger_reset only when the finger lets the trigger forward")
	check(not m.is_awake(), "idle again after the cycle")
	m.trace_enabled = false
	# --- 16 rounds in order, slide locks on the last
	m.reset_state()
	var expected: Array = [16]                    # the chamber round was made after the 15 mag rounds
	for i in range(15, 0, -1):
		expected.append(i)
	var got: Array = []
	m.fired.connect(func(_s, r, _c, _i, _smp): got.append(int(r["id"])))
	var locked_early := false
	for i in 16:
		shoot(m)
		if i < 15 and m.is_latched("slide_stop"):
			locked_early = true
	check(got == expected, "16 rounds fire in order: chamber round, then the magazine from the top %s" % [got])
	var mean_v := Vector3.ZERO
	for e in m.find_events("ejected"):
		mean_v += e["data"]["velocity"]
	check(mean_v.x < 0.0 and mean_v.y > 0.0 and mean_v.z < 0.0, "16 cases: on average right, up and slightly rear %s" % (mean_v / 16.0))
	check(not locked_early, "the slide does not lock before the last round")
	check(m.is_latched("slide_stop") and absf(m.part_position("slide") - 0.030) < 1e-9, "slide locked back on the last round at %.3f m" % m.part_position("slide"))
	check(m.chamber_state() == "empty" and m.feed_count("mag") == 0 and m.feed_present("mag"), "locked: chamber empty, empty mag in")
	check(m.find_events("slide_locked").size() == 1 and t_of(m, "slide_locked") > m.find_events("fired")[-1]["t"], "slide_locked once, after the 16th shot")
	check(absf(m.part_position("slide_stop") - 6.0) < 1e-6, "slide stop lever up (%.1f deg)" % m.part_position("slide_stop"))
	# dead trigger while locked
	var n_ev := m.event_log.size()
	shoot(m)
	check(m.event_log.slice(n_ev).filter(func(e): return e["name"] in ["fired", "dry_fired"]).is_empty(), "slide locked: the trigger does nothing (no shot, no click)")
	# --- reload from slide lock: mag out (catch), new mag, slide release
	var t_r := m.time
	m.set_input("mag_release", true)
	m.advance(0.1)
	m.set_input("mag_release", false)
	m.advance(0.1)
	check(not m.feed_present("mag") and m.find_events("mag_released").size() == 1 and int(m.last_detached.get("count", -1)) == 0,
		"mag catch: the empty mag drops (mag_released, count 0)")
	check(m.is_latched("slide_stop"), "slide stays locked with the mag out")
	m.insert_feed("mag", 15)
	m.advance(0.1)
	check(m.find_events("mag_seated").size() == 1 and m.is_latched("slide_stop"), "new mag seated, slide still locked (the stop holds it)")
	var t_rel := m.time
	m.set_input("slide_release", true)
	m.advance(0.1)
	m.set_input("slide_release", false)
	m.advance(0.1)
	check(in_order(m, ["slide_released", "stripped", "chambered", "slide_forward"], t_rel), "slide release: slide_released < stripped < chambered < slide_forward")
	check(m.chamber_state() == "live" and m.feed_count("mag") == 14 and m.part_position("slide") == 0.0, "reload from slide lock chambers a round (mag 14)")
	check(absf(m.part_position("slide_stop")) < 1e-6, "slide stop lever down")
	# --- 15 + 1 with a chambered round
	shoot(m)
	var out := m.detach_feed("mag")
	m.insert_feed("mag", 15)
	check(int(out["count"]) == 13 and m.chamber_state() == "live" and m.round_count() == 16, "reload with a chambered round: 15 + 1 = %d (old mag had %d)" % [m.round_count(), out["count"]])
	# --- dry click with an empty chamber, dead trigger until the slide cycles
	m.detach_feed("mag")
	shoot(m)                                      # fires the chambered round, nothing to feed
	check(m.chamber_state() == "empty" and not m.is_latched("slide_stop") and m.part_position("slide") == 0.0,
		"mag out, last round fired: slide closes on an empty chamber (no lock without a mag)")
	var dry0 := m.find_events("dry_fired").size()
	shoot(m)
	check(m.find_events("dry_fired").size() == dry0 + 1, "empty chamber: dry click (dry_fired)")
	check(absf(m.part_position("trigger") - 12.0) < 1e-6, "after the click the trigger stays back (%.1f deg)" % m.part_position("trigger"))
	shoot(m)
	check(m.find_events("dry_fired").size() == dry0 + 1, "dead trigger: a second pull does nothing")
	m.hold_part("slide", 0.033)                   # rack by hand
	m.advance(0.1)
	m.release_part("slide")
	m.advance(0.2)
	check(m.flag("cocked") and m.part_position("trigger") == 0.0, "racking cocks the striker and the trigger comes forward")
	shoot(m)
	check(m.find_events("dry_fired").size() == dry0 + 2, "after the rack: click again")
	# --- press check
	m.insert_feed("mag", 15)
	m.hold_part("slide", 0.033)
	m.advance(0.1)
	m.release_part("slide")
	m.advance(0.2)
	var rid := int(m._chambers["barrel"]["id"])
	var ej0 := m.find_events("ejected").size()
	m.hold_part("slide", 0.010)
	m.advance(0.15)
	var mid_state := m.chamber_state()
	var on_breech = m.breech_round()
	m.release_part("slide")
	m.advance(0.2)
	check(mid_state == "empty" and on_breech != null and int(on_breech["id"]) == rid, "press check: the round rides back on the extractor (visible, not ejected)")
	check(m.chamber_state() == "live" and int(m._chambers["barrel"]["id"]) == rid and m.find_events("ejected").size() == ej0,
		"press check: the same round goes back into the chamber, nothing ejected")
	# --- slingshot from slide lock
	m.reset_state()
	m.detach_feed("mag")
	m.insert_feed("mag", 0)
	shoot(m)
	check(m.is_latched("slide_stop"), "empty mag: locked after the chambered round")
	m.detach_feed("mag")
	m.insert_feed("mag", 15)
	m.hold_part("slide", 0.033)
	m.advance(0.1)
	m.release_part("slide")
	m.advance(0.2)
	check(not m.is_latched("slide_stop") and m.chamber_state() == "live" and m.feed_count("mag") == 14, "slingshot: pull back + let go releases the stop and chambers")
	# --- decrepit
	m.deterioration = 1.0
	m.reset_state()
	for i in 16:
		shoot(m)
	var dc: Array = m.find_events("cycle_completed").map(func(e): return e["data"]["seconds"] * 1000.0)
	print("  decrepit cycle time: %.2f ms (first shot; %.2f ms to slide lock on the last)" % [dc[0], dc[-1]])
	check(m.shots == 16 and m.is_latched("slide_stop"), "decrepit: still 16 shots and the slide locks")
	check(dc[0] > pristine_cycle * 1000.0 + 1.0, "decrepit slower: %.1f ms vs pristine %.1f ms" % [dc[0], pristine_cycle * 1000.0])
	var stalls := 0
	var mags := 0
	for i in 60:
		if m.is_latched("slide_stop"):
			m.detach_feed("mag")
			m.insert_feed("mag", 15)
			mags += 1
			m.set_input("slide_release", true)
			m.advance(0.2)
			m.set_input("slide_release", false)
		var s0 := m.shots
		shoot(m, 0.1, 0.15)
		if m.shots != s0 + 1 or not (m.part_position("slide") == 0.0 or m.is_latched("slide_stop")):
			stalls += 1
			m.hold_part("slide", 0.0)
			m.advance(0.1)
			m.release_part("slide")
	check(stalls == 0, "decrepit: 60 more shots (%d reloads), every one cycles into battery or locks (%d stalls)" % [mags, stalls])
	# --- in the tree at 60 Hz physics (auto_step)
	var a := make("glock19.json", true)
	await physics_frame
	a.pull_trigger()
	for i in 6:
		await physics_frame
	a.release_trigger()
	for i in 12:
		await physics_frame
	check(a.shots == 1 and a.chamber_state() == "live" and a.feed_count("mag") == 14 and a.last_cycle_time > 0.0,
		"60 Hz physics with sub-steps (%d per frame): one full cycle in the tree" % ceili(float(a.def.data["substep_hz"]) / Engine.physics_ticks_per_second))
	var bus := root.get_node_or_null(^"PsxEvents")
	check(bus != null and bus.find(&"fired", a).size() == 1 and bus.find(&"slide_back", a).size() == 1, "events on the PsxEvents bus (fired, slide_back from the mechanism)")
	# --- deterioration from the psx scene state, live reload of the JSON (PsxPreset pattern)
	var tun: Script = null
	for c in ProjectSettings.get_global_class_list():
		if String(c["class"]) == "PsxTuning":
			tun = load(String(c["path"]))
	if tun != null:
		tun.set("deterioration", 0.6)
		await physics_frame
		await physics_frame
		check(absf(a.deterioration - 0.6) < 1e-6 and absf(a.tuning("slide_friction") - lerpf(1.5, 2.5, 0.6)) < 1e-6,
			"follows PsxTuning.deterioration (0.6): slide friction %.2f N (1.5 -> 2.5 blended)" % a.tuning("slide_friction"))
		tun.set("deterioration", 0.0)
	var tmp := "user://glock19_live_test.json"
	var src := FileAccess.get_file_as_string(MECH_DIR + "glock19.json")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(src)
	f.close()
	var lv := FpMechanism.new()
	lv.definition_path = tmp
	lv.follow_scene_deterioration = false
	root.add_child(lv)
	var g0 := lv.tuning("gas_impulse")
	OS.delay_msec(1100)                           # file times have a 1 s resolution
	f = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(src.replace("\"gas_impulse\": 2.89,", "\"gas_impulse\": 3.05,"))
	f.close()
	for i in 45:
		await physics_frame
	check(absf(g0 - 2.89) < 1e-6 and absf(lv.tuning("gas_impulse") - 3.05) < 1e-6 and lv.chamber_state() == "live",
		"live reload: the edited JSON applies within 0.5 s, the state stays (gas %.2f -> %.2f N s)" % [g0, lv.tuning("gas_impulse")])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
