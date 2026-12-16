extends SceneTree
## psx-pipeline 1.17: presets (live reload, pristine/decrepit blend), PsxFlicker (limits, palette, bursts) and the
## vending machine's flicker wiring. Run: godot --headless --path <project> -s res://tests/presets_test.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", msg])


func _wait(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _run() -> void:
	# 1. the shipped presets load and blend
	var bag := PsxTuning.live("res://psx/presets/soft_bag.tres") as PsxSoftPreset
	var fl := PsxTuning.live("res://psx/presets/vending_light.tres") as PsxFlickerPreset
	_check(bag != null and fl != null, "presets load (soft_bag, vending_light)")
	var state := PsxSceneState.new(); root.add_child(state)
	state.deterioration = 0.0
	var a := bag.f("seal_max_deg")
	state.deterioration = 1.0
	var b := bag.f("seal_max_deg")
	state.deterioration = 0.5
	var c := bag.f("seal_max_deg")
	_check(is_equal_approx(a, bag.seal_max_deg) and is_equal_approx(b, bag.seal_max_deg_decrepit) and is_equal_approx(c, (a + b) / 2.0),
		"blend by deterioration: seal bend %.1f / %.1f / %.1f deg at 0 / 0.5 / 1" % [a, c, b])
	state.deterioration = 0.0
	# 2. live reload: save a changed copy, the shared instance follows
	var path := PsxTuning.test_out().path_join("_tmp_preset.tres")      # own folder (parallel runner)
	var tmp := PsxSoftPreset.new(); tmp.seal_max_deg = 11.0
	ResourceSaver.save(tmp, path)
	var live := PsxTuning.live(path) as PsxSoftPreset
	await _wait(1.1)                       # file times have 1 s resolution
	tmp.seal_max_deg = 22.0
	ResourceSaver.save(tmp, path)
	await _wait(1.0)
	_check(live != null and is_equal_approx(live.seal_max_deg, 22.0), "live reload: saved 22, the running instance has %.1f" % (live.seal_max_deg if live else -1.0))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# 3. flicker on a plain light: limits, bursts, palette
	for d in [0.0, 1.0]:
		state.deterioration = d
		var light := OmniLight3D.new(); light.light_energy = 1.0; light.light_color = Color(0.85, 0.95, 1.0)
		root.add_child(light)
		var f := PsxFlicker.new(); f.seed = 7
		light.add_child(f)
		var lo := INF; var hi := -INF; var off_palette := 0; var shifted := 0
		var end := Time.get_ticks_msec() + 8000
		while Time.get_ticks_msec() < end:
			await process_frame
			lo = minf(lo, f.factor); hi = maxf(hi, f.factor)
			if f.tone >= 0.001:
				shifted += 1
				if not f.colour.is_equal_approx(PsxTuning.snap(f.colour)):
					off_palette += 1
		var p := f.preset
		var floor_f := (1.0 - p.f("waver_intensity")) * (1.0 - p.f("burst_depth")) - 0.01
		_check(lo >= floor_f and hi <= 1.0 + p.f("waver_intensity") + 0.01, "flicker at deterioration %.0f: brightness %.2f..%.2f (limits %.2f..%.2f)" % [d, lo, hi, floor_f, 1.0 + p.f("waver_intensity")])
		_check(lo < 1.0 - p.f("burst_depth") * 0.4, "flicker at deterioration %.0f: bursts happened (lowest %.2f)" % [d, lo])
		_check(shifted > 0 and off_palette == 0, "flicker at deterioration %.0f: %d shifted tones, %d off the pack palette" % [d, shifted, off_palette])
		light.queue_free()
	state.deterioration = 0.0
	# 4. the vending machine flickers its light and display glow, not the LED
	var va := {}
	for x in PsxKit.assets():
		if x.get("vending", false):
			va = x
	if not va.is_empty():
		var vm := PsxKit.prop(va, true, "") as PsxVending
		root.add_child(vm)
		await _wait(0.2)
		var fk := vm.find_child("Flicker", true, false) as PsxFlicker
		_check(fk != null and fk.light == vm._light and fk.glow_materials.size() > 0 and vm._led != null and not vm._led.is_ancestor_of(fk),
			"vending: Flicker drives the display light + %d glow materials; the LED is separate" % (fk.glow_materials.size() if fk else 0))
	print("PRESETS TEST: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()
