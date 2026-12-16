extends "res://addons/fps_anim/tests/mech_test_base.gd"
## Pump shotgun (pump_shotgun.json), parts as boxes: the action lock holds the bolt with a live round chambered,
## fire, the pump cycle extracts + ejects + feeds from the tube, tube count, empty tube, action release ejects a
## live shell.
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_pump_test.gd


func pump(m: FpMechanism) -> void:
	m.set_input("pump", true)
	m.advance(0.25)
	m.set_input("pump", false)
	m.advance(0.25)


func _test() -> void:
	test_name = "MECHANISM PUMP"
	var m := make("pump_shotgun.json")
	check(m.chamber_state() == "live" and m.feed_count("tube") == 4, "start: chamber live, tube 4")
	m.set_input("pump", true)
	m.advance(0.25)
	check(m.part_position("bolt") == 0.0 and m.find_events("action_locked").size() == 1, "action lock: the pump does not open with a live round chambered")
	m.set_input("pump", false)
	m.advance(0.1)
	shoot(m)
	check(m.shots == 1 and m.chamber_state() == "spent" and m.find_events("ejected").is_empty(), "fire: chamber spent, nothing ejected yet")
	var t0 := m.time
	m.set_input("pump", true)
	m.advance(0.25)
	check(absf(m.part_position("bolt") - 0.09) < 1e-9, "pump back: bolt open %.3f m" % m.part_position("bolt"))
	check(in_order(m, ["extracted", "ejected", "stripped"], t0), "pump back: extracted < ejected < shell onto the carrier")
	var ej: Array = m.find_events("ejected")
	check(ej.size() == 1 and ej[0]["data"]["spent"] and m.feed_count("tube") == 3, "spent hull ejected, tube 3")
	m.set_input("pump", false)
	m.advance(0.25)
	check(m.chamber_state() == "live" and m.part_position("bolt") == 0.0 and m.find_events("chambered").size() == 1, "pump forward: chambered, bolt closed")
	var node := node_of(m, "bolt")
	check(node != null and absf(node.position.z - 0.0) < 1e-6, "bolt box back at rest")
	for i in 4:
		shoot(m)
		pump(m)
	check(m.shots == 5 and m.feed_count("tube") == 0 and m.chamber_state() == "empty", "5 shots (1 + 4), tube 0, chamber empty after the last pump")
	var dry := m.find_events("dry_fired").size()
	shoot(m)
	check(m.find_events("dry_fired").size() == dry + 1, "empty: the trigger clicks")
	m.load_round("tube")
	m.load_round("tube")
	pump(m)
	check(m.chamber_state() == "live" and m.feed_count("tube") == 1, "load 2 shells, pump: chamber live, tube 1")
	m.set_input("action_release", true)
	pump(m)
	m.set_input("action_release", false)
	var last: Dictionary = m.find_events("ejected")[-1]["data"]
	check(not last["spent"] and m.chamber_state() == "live" and m.feed_count("tube") == 0, "action release: the live shell is ejected and the next one chambered")
