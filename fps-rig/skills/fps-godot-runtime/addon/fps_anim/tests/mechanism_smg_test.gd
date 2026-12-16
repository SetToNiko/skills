extends "res://addons/fps_anim/tests/mech_test_base.gd"
## Open-bolt SMG (smg_open_bolt.json), parts as boxes: the bolt rests on the sear; auto fire with the trigger held
## until the magazine is empty (rate of fire from the cycle, printed), the bolt closes on the empty chamber and
## stays; charging handle back onto the sear; semi (1 per pull) and burst (3 per pull) as sear logic.
## Run: godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_smg_test.gd


func _test() -> void:
	test_name = "MECHANISM SMG"
	var m := make("smg_open_bolt.json")
	m.advance(0.1)
	check(m.is_latched("sear") and absf(m.part_position("bolt") - 0.09) < 1e-9 and m.chamber_state() == "empty", "open bolt: on the sear at 0.09 m, chamber empty")
	m.pull_trigger()
	m.advance(5.0)
	var f: Array = m.find_events("fired")
	var dts: Array = []
	for i in range(1, f.size()):
		dts.append(f[i]["t"] - f[i - 1]["t"])
	var mean := 0.0
	for d in dts:
		mean += d
	mean /= maxf(dts.size(), 1)
	var rpm := 60.0 / mean if mean > 0.0 else 0.0
	var lo: float = dts.min() if not dts.is_empty() else 0.0
	var hi: float = dts.max() if not dts.is_empty() else 0.0
	print("  AUTO RATE: %.0f rounds/min (cycle %.1f ms, min %.1f, max %.1f); first shot %.1f ms after the pull"
		% [rpm, mean * 1000.0, lo * 1000.0, hi * 1000.0, (f[0]["t"] - 0.1) * 1000.0 if not f.is_empty() else -1.0])
	check(m.shots == 32 and f.size() == 32, "auto: the whole magazine (32) with the trigger held")
	check(rpm > 400.0 and rpm < 900.0, "auto rate %.0f rpm comes from the cycle (open-bolt SMG range 400-900)" % rpm)
	var t_last: float = f[-1]["t"]
	check(m.find_events("fired").size() == 32 and m.part_position("bolt") == 0.0 and m.chamber_state() == "empty" and not m.is_awake(),
		"empty: the bolt closes on an empty chamber, stays forward, no more shots, solver idle")
	check(m.find_events("bolt_closed").filter(func(e): return e["t"] > t_last).size() == 1, "one bolt_closed after the last shot")
	m.release_trigger()
	m.advance(0.1)
	m.detach_feed("mag")
	m.insert_feed("mag", 32)
	m.hold_part("bolt", 0.1)                      # charging handle
	m.advance(0.2)
	m.release_part("bolt")
	m.advance(0.2)
	check(m.is_latched("sear") and absf(m.part_position("bolt") - 0.09) < 1e-9 and m.shots == 32, "charging handle: bolt back onto the sear, no shot")
	m.set_fire_mode("semi")
	var s0 := m.shots
	m.pull_trigger(); m.advance(0.5); m.release_trigger(); m.advance(0.2)
	check(m.shots == s0 + 1 and m.is_latched("sear"), "semi: one shot per pull (trigger held 0.5 s), bolt caught on the sear")
	m.pull_trigger(); m.advance(0.3); m.release_trigger(); m.advance(0.2)
	check(m.shots == s0 + 2, "semi: the next pull fires again")
	m.set_fire_mode("burst")
	var s1 := m.shots
	m.pull_trigger(); m.advance(1.0); m.release_trigger(); m.advance(0.2)
	check(m.shots == s1 + 3 and m.is_latched("sear"), "burst: 3 shots per pull (%d)" % (m.shots - s1))
	check(m.find_events("fire_mode_changed").size() == 2, "fire_mode_changed on each change")
	var node := node_of(m, "bolt")
	check(node != null and absf(node.position.z + 0.09) < 1e-6, "bolt box at the sear (0.09 m back, Godot -Z)")
