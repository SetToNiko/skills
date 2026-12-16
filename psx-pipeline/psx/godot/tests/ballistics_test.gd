extends SceneTree
## Bullets test (eval fps_glock G2: PsxBallistics, PsxBullet, the bullet glass rule in PsxImpact). Headless:
##   godot --headless --path <project> -s res://tests/ballistics_test.gd [-- --report=<dir>]
## Physics checks, all inside a closed concrete bunker away from the world origin: the drop over 25 m (1/2 g t^2,
## ~2.4 cm at 360 m/s) and energy along the flight (KE + PE constant); no tunnelling through a 4 mm pane at ten
## distances; the penetration table (every library type, a thin (0.5 x stop) and a thick (1.5 x stop) panel,
## pristine and decrepit: through / stopped as the values say; energy after = the model); ricochet below vs above
## the angle on steel and concrete (pristine, decrepit), none on a soft type; energy never gained (every event, and
## KE + PE over each flight); the glass rule on the real building panes and the vending machine (float_pane holes
## then breaks into jagged shards at 4 / 2 holes, tempered shatters into cubes at once, vending_acrylic never
## shatters); thrown props and B unchanged; overrides (node / shape / material extras, a multi-type face by its ORM
## texel); determinism (same seed = same path, another seed = another path); events + bus; marks (size,
## orientation, kept after the bullet is removed); momentum into a loose body; the FpMechanism hookup (speed =
## 360 x the shot's gas factor). Writes the review table g2_penetration.md and the picture g2_paths.png into
## --report=<dir> (default: the test output folder).

const O := Vector3(-71.0, 0.0, 53.0)             # away from the world origin
const SPEED := 360.0
const BASIS := {
	"bare_metal": "mild steel: 9 mm FMJ holes ~3 mm (1/8 in) sheet, not 6 mm (1/4 in); hard steel / AR500 stops it",
	"painted_metal": "the same steel under paint (car doors, cabinets: 0.8 mm sheet is shot through); ricochets like bare steel (decision 40)",
	"glass": "decision 5 example (30 mm); plain panes (4-12 mm) are passed, laminated security glass ~25-30 mm stops 9 mm",
	"neon": "glass tube: as glass",
	"cloth": "woven fabric; soft armour needs ~20-30 aramid layers (~10 mm); everyday fabric far less dense: ~60 mm packed",
	"plastic": "UL 752 level 1 (9 mm): acrylic ~32 mm, polycarbonate ~19 mm; between them",
	"wood": "decision 5 example (150 mm); pine boards: 9 mm FMJ through ~6-7 boards of 19 mm",
	"paper_label": "paper stacks / phone books: 9 mm stops in ~200-300 mm of paper",
	"concrete": "user review, decision 39: 10 / 12 mm (9 mm FMJ usually does not go through concrete; ~10 mm crater)",
	"asphalt": "softer than concrete: a little deeper",
	"render": "cement plaster / render ~40 mm; plasterboard alone (2 x 12.5 mm) is passed",
	"vinyl": "soft plastic floor covering: a little above hard plastic",
	"ceramic": "tiles / porcelain: hard and brittle, shatters the bullet's way; ~15 mm",
	"rubber": "dense rubber absorbs: ~80 mm (tyre tread, thick mats)",
	"foliage": "leaves and twigs: practically never stop a bullet (400 mm of packed foliage)",
	"cardboard": "corrugated board ~0.1 g/cm3: ~400 mm of stacked board",
	"skin": "flesh: 10 % gelatin tests of 9 mm FMJ give ~600-750 mm"}
var fails := 0
var checks := 0
var mgr: PsxBallistics
var state: PsxSceneState
var recs := {}                  # bullet id -> record
var report_dir := ""
var table: Array = []           # penetration rows
var pic_bodies: Array = []      # the picture scene
var pic_paths: Array = []
var flight: Array = []          # the model at 10 / 25 / 50 / 100 m (review table)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> bool:
	checks += 1
	print(("PASS " if ok else "FAIL ") + text)
	if not ok:
		fails += 1
	return ok


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _det(d: float) -> void:
	state.deterioration = d
	PsxTuning.deterioration = d


# ------------------------------------------------------------------ helpers
## A static panel of `type` (meta psx_material_type), `thickness` m, centred at `at`, facing `normal` (its local z).
func panel(type: String, thickness: float, at: Vector3, normal: Vector3, size := Vector2(0.6, 0.6), meta := {}) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "Panel_%s_%d" % [type, int(thickness * 1000.0)]
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(size.x, size.y, thickness)
	cs.shape = bx
	b.add_child(cs)
	if type != "":
		b.set_meta("psx_material_type", type)
	for k in meta:
		b.set_meta(k, meta[k])
	root.add_child(b)
	var z := normal.normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	b.global_transform = Transform3D(Basis(x, z.cross(x), z), at)
	return b


func box_body(size: Vector3, at: Vector3, type: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	b.add_child(cs)
	b.set_meta("psx_material_type", type)
	root.add_child(b)
	b.global_position = at
	return b


func _on_fired(b: PsxBullet, origin: Vector3, velocity: Vector3, energy: float, shot: int) -> void:
	recs[b.id] = {"id": b.id, "origin": origin, "velocity": velocity, "energy": energy, "shot": shot, "hits": [],
		"pen": [], "ric": [], "stopped": false, "reason": "", "path": PackedVector3Array(), "glass": [], "bullet": b, "mass": b.mass}


func _on_hit(b: PsxBullet, kind: String, t: String, p: Vector3, n: Vector3, e: float, c: Object) -> void:
	if recs.has(b.id):
		recs[b.id]["hits"].append({"kind": kind, "type": t, "point": p, "normal": n, "energy": e, "collider": c})


func _on_pen(b: PsxBullet, t: String, tmm: float, ei: float, eo: float, en: Vector3, ex: Vector3, _c: Object) -> void:
	if recs.has(b.id):
		recs[b.id]["pen"].append({"type": t, "thickness_mm": tmm, "in": ei, "out": eo, "entry": en, "exit": ex})


func _on_ric(b: PsxBullet, t: String, ang: float, ei: float, eo: float, p: Vector3, _c: Object) -> void:
	if recs.has(b.id):
		recs[b.id]["ric"].append({"type": t, "angle": ang, "in": ei, "out": eo, "point": p, "v_after": b.velocity})


func _on_stop(b: PsxBullet, t: String, p: Vector3, e: float, reason: String, _c: Object) -> void:
	if recs.has(b.id):
		var r: Dictionary = recs[b.id]
		r["stopped"] = true
		r["reason"] = reason
		r["stop_type"] = t
		r["stop_point"] = p
		r["path"] = b.path.duplicate()


func _on_glass(_c: Object, cls: String, p: Vector3, _n: Vector3, holes: int, broke: bool) -> void:
	_glass_events.append({"cls": cls, "point": p, "holes": holes, "broke": broke})


var _glass_events: Array = []


## Fire from `from` along `dir` (exact velocity: 360 m/s x gas) and wait until the bullet is removed (or max_frames).
func shoot(from: Vector3, dir: Vector3, opts := {}, max_frames := 120) -> Dictionary:
	var o := opts.duplicate()
	o["velocity"] = dir.normalized() * SPEED * float(o.get("gas", 1.0))
	var b := PsxBallistics.fire(Transform3D(Basis(), from), o)
	var r: Dictionary = recs[b.id]
	var f := 0
	while not r["stopped"] and f < max_frames:
		await physics_frame
		f += 1
	return r


## Energy never gained: each event out <= in, and KE + m g h at every hit <= the start (+ 1e-6 J).
func _energy_ok(r: Dictionary) -> String:
	var g := PsxBallistics.gravity().length()
	var m: float = r["mass"]
	var e0: float = r["energy"] + m * g * (r["origin"] as Vector3).y
	for h in r["hits"]:
		var tot: float = h["energy"] + m * g * (h["point"] as Vector3).y
		if tot > e0 + 1e-3:                  # float32 positions: 1 mJ of 483 J
			return "bullet %d %s: KE+PE %.4f > start %.4f" % [r["id"], h["kind"], tot, e0]
	for p in r["pen"]:
		if p["out"] > p["in"] + 1e-9:
			return "bullet %d penetration out %.3f > in %.3f" % [r["id"], p["out"], p["in"]]
	for q in r["ric"]:
		if q["out"] > q["in"] + 1e-9:
			return "bullet %d ricochet out %.3f > in %.3f" % [r["id"], q["out"], q["in"]]
	return ""


# ------------------------------------------------------------------ run
func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			report_dir = a.trim_prefix("--report=")
	if report_dir == "":
		report_dir = PsxTuning.test_out()
	state = PsxSceneState.new()
	root.add_child(state)
	mgr = PsxBallistics.new()
	root.add_child(mgr)
	await process_frame
	mgr.bullet_fired.connect(_on_fired)
	mgr.bullet_hit.connect(_on_hit)
	mgr.bullet_penetrated.connect(_on_pen)
	mgr.bullet_ricocheted.connect(_on_ric)
	mgr.bullet_stopped.connect(_on_stop)
	mgr.glass_holed.connect(_on_glass)
	check(PsxBallistics.instance() == mgr, "PsxBallistics.instance() is the level's manager")
	# the bunker: 80 x 14 x 80 m inside, 1.5 m thick concrete all round (every bullet ends quickly)
	var half := 40.0
	for spec in [[Vector3(0, -0.75, 0), Vector3(83, 1.5, 83)], [Vector3(0, 14.75, 0), Vector3(83, 1.5, 83)],
			[Vector3(half + 0.75, 7, 0), Vector3(1.5, 16, 83)], [Vector3(-half - 0.75, 7, 0), Vector3(1.5, 16, 83)],
			[Vector3(0, 7, half + 0.75), Vector3(83, 16, 1.5)], [Vector3(0, 7, -half - 0.75), Vector3(83, 16, 1.5)]]:
		box_body(spec[1], O + spec[0], "concrete")
	await _frames(2)
	var st := PsxBallistics.settings()
	var e_ref := st.f("reference_energy")
	check(absf(PsxBallistics.bullet_energy(7.45, 360.0) - 482.76) < 0.01 and absf(e_ref - 482.8) < 0.05,
		"7.45 g at 360 m/s = %.2f J (reference energy %.1f J)" % [PsxBallistics.bullet_energy(7.45, 360.0), e_ref])

	await _drop()
	await _tunnelling()
	await _penetration_table()
	await _ricochet()
	await _overrides()
	await _determinism()
	await _events_marks_momentum()
	await _glass()
	await _mechanism()
	await _picture()
	_write_table()
	print("BALLISTICS TEST: %s (%d)" % ["PASS" if fails == 0 else "FAIL", checks if fails == 0 else fails])
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ 1. drop over 25 m, energy along the flight
func _drop() -> void:
	var st := PsxBallistics.settings()
	check(String(st.get("drag_model")) == "g1" and absf(st.f("ballistic_coefficient") - 0.145) < 1e-6,
		"air drag: G1 drag function, BC %.3f (published G1 BCs of 115 gr 9 mm FMJ RN: 0.14-0.15)" % st.f("ballistic_coefficient"))
	# the model against a published velocity table: Winchester USA 9 mm Luger 115 gr FMJ (Q4172), 1190 fps at the
	# muzzle, 1071 fps at 50 yd, 1002 fps at 100 yd (typical published values); a quadratic through the 3 points
	# gives the table at 25 m and 50 m
	var yd := 0.9144
	var fps := 0.3048
	var tb := [[0.0, 1190.0], [50.0 * yd, 1071.0], [100.0 * yd, 1002.0]]
	var quad := func(x: float) -> float:
		var x1: float = tb[1][0]; var x2: float = tb[2][0]
		var y0: float = tb[0][1]; var y1: float = tb[1][1]; var y2: float = tb[2][1]
		var c := ((y2 - y0) / x2 - (y1 - y0) / x1) / (x2 - x1)
		var bq := (y1 - y0) / x1 - c * x1
		return y0 + bq * x + c * x * x
	var mt := PsxBallistics.flight_table(1190.0 * fps, [25.0, 50.0, 50.0 * yd, 100.0 * yd])
	var rows: Array = []
	var ok := mt.size() == 4
	for k in [0, 2]:                                     # sorted: 25 m, 50 yd, 50 m, 100 yd
		var want_fps: float = quad.call(mt[k]["distance"])
		var got_fps: float = mt[k]["speed"] / fps
		rows.append("%.0f m: model %.0f fps, table %.0f fps" % [mt[k]["distance"], got_fps, want_fps])
		ok = ok and absf(got_fps - want_fps) < want_fps * 0.01
	ok = ok and absf(mt[1]["speed"] / fps - 1071.0) < 1071.0 * 0.01 and absf(mt[3]["speed"] / fps - 1002.0) < 1002.0 * 0.02
	check(ok, "G1 model vs the published table from 1190 fps: %s; 50 yd %.0f (1071), 100 yd %.0f (1002) fps"
		% [rows, mt[1]["speed"] / fps, mt[3]["speed"] / fps])
	flight = PsxBallistics.flight_table(SPEED, [10.0, 25.0, 50.0, 100.0])
	for k in [1, 2]:
		var x: float = flight[k]["distance"]
		flight[k]["table"] = SPEED * quad.call(x) / 1190.0         # the table scaled to our 360 m/s muzzle speed
	# the flight in the engine against the fine integration of the same model: 25 m and 50 m
	for dist in [25.0, 50.0]:
		var from := O + Vector3(-30, 1.5, -20)
		var catcher := box_body(Vector3(0.5, 2, 2), from + Vector3(dist + 0.25, 0, 0), "concrete")
		await _frames(1)
		var r := await shoot(from, Vector3.RIGHT)
		var hit: Dictionary = r["hits"][0] if not r["hits"].is_empty() else {}
		var ref: Dictionary = PsxBallistics.flight_table(SPEED, [dist])[0]
		var drop := from.y - (hit.get("point", from) as Vector3).y
		var v_hit := sqrt(2.0 * float(hit.get("energy", 0.0)) / float(r["mass"]))
		var vac := PsxBallistics.drop_over(dist, SPEED)
		check(not hit.is_empty() and absf(drop - float(ref["drop"])) < 0.0002 and absf(v_hit - float(ref["speed"])) < 0.2
			and (dist != 25.0 or absf(drop - 0.0247) < 0.001),
			"%.0f m at 360 m/s with drag: drop %.2f cm (model %.2f, vacuum 1/2 g t^2 %.2f), speed %.1f m/s (model %.1f, table %.1f)"
			% [dist, drop * 100.0, float(ref["drop"]) * 100.0, vac * 100.0, v_hit, ref["speed"], SPEED * quad.call(dist) / 1190.0])
		var g := PsxBallistics.gravity().length()
		var e_hit: float = hit.get("energy", 0.0)
		check(e_hit < r["energy"] + r["mass"] * g * drop and r["reason"] == "material" and String(hit.get("type", "")) == "concrete",
			"%.0f m: energy %.1f J < start %.1f J + m g drop (drag only takes energy); the concrete catcher stops it" % [dist, e_hit, r["energy"]])
		catcher.queue_free()
		await _frames(1)


# ------------------------------------------------------------------ 2. no tunnelling through a 4 mm pane
func _tunnelling() -> void:
	var from := O + Vector3(-30, 1.5, -10)
	var ok := 0
	var bad: Array = []
	for k in 10:
		var d := 3.0 + k * 0.731                      # every phase of a 6 m physics step
		var p := panel("glass", 0.004, from + Vector3(d, 0, 0), Vector3.LEFT, Vector2(0.4, 0.4))
		await _frames(1)
		var r := await shoot(from, Vector3.RIGHT)
		var kinds: Array = r["hits"].filter(func(h): return h["collider"] == p).map(func(h): return h["kind"])
		var pen: Array = r["pen"]
		if kinds == ["entry", "exit"] and pen.size() >= 1 and absf(float(pen[0]["thickness_mm"]) - 4.0) < 0.05:
			ok += 1
		else:
			bad.append("%.2f m: %s" % [d, kinds])
		p.queue_free()
		await _frames(1)
	check(ok == 10, "a 4 mm pane at 10 distances 3.0..9.6 m (6 m per step): hit and passed every time, thickness 4.0 mm %s" % [bad])


# ------------------------------------------------------------------ 3. the penetration table
func _penetration_table() -> void:
	var from := O + Vector3(-30, 1.5, 0)
	var types := PsxMaterialLibrary.types()
	check(types.size() == 17 and "cardboard" in types and "skin" in types, "17 library types incl. cardboard and skin")
	var lib := PsxMaterialLibrary.lib()
	var e_ref := PsxBallistics.settings().f("reference_energy")
	var bad: Array = []
	var bad_e: Array = []
	for det in [0.0, 1.0]:
		_det(det)
		for t in types:
			var s: float = lib.value(t, "bullet_stop_mm")
			var row := {"type": t, "det": det, "stop": s, "ric": lib.value(t, "ricochet_deg"), "decal": lib.value(t, "decal")}
			for which in ["thin", "thick"]:
				var tm := s * (0.5 if which == "thin" else 1.5) / 1000.0
				var p := panel(t, tm, from + Vector3(3.0 + tm * 0.5, 0, 0), Vector3.LEFT, Vector2(0.5, 0.5))
				await _frames(1)
				var r := await shoot(from, Vector3.RIGHT)
				var on_p: Array = r["hits"].filter(func(h): return h["collider"] == p)
				var through: bool = on_p.size() >= 2 and on_p[1]["kind"] == "exit"
				var e_in: float = on_p[0]["energy"] if not on_p.is_empty() else 0.0
				var e_out: float = on_p[1]["energy"] if through else 0.0
				row[which] = {"mm": tm * 1000.0, "through": through, "in": e_in, "out": e_out}
				if through != (which == "thin"):
					bad.append("%s %s det %.0f (%.1f mm vs stop %.1f): %s" % [t, which, det, tm * 1000.0, s, "through" if through else "stopped"])
				if through:
					var want := e_in - e_ref * tm * 1000.0 / s
					if absf(e_out - want) > 0.01 * e_in or e_out >= e_in:
						bad_e.append("%s: out %.1f want %.1f (in %.1f)" % [t, e_out, want, e_in])
				var eo := _energy_ok(r)
				if eo != "":
					bad_e.append(eo)
				p.queue_free()
				await _frames(1)
			table.append(row)
	_det(0.0)
	check(bad.is_empty(), "penetration table, 17 types x pristine / decrepit: thin (0.5 x stop) through, thick (1.5 x stop) stopped %s" % [bad])
	check(bad_e.is_empty(), "energy after penetration = E_in - E_ref x t / stop (within 1 %%), lower than before, never gained %s" % [bad_e])


# ------------------------------------------------------------------ 4. ricochet
func _ricochet() -> void:
	var from := O + Vector3(-30, 1.5, 10)
	var lib := PsxMaterialLibrary.lib()
	var bad: Array = []
	var info: Array = []
	for det in [0.0, 1.0]:
		_det(det)
		for t in ["bare_metal", "painted_metal", "concrete", "plastic"]:
			var ric: float = lib.value(t, "ricochet_deg")
			var angles: Array = [ric - 4.0, ric + 8.0] if ric > 0.0 else [5.0, 30.0]
			for ang in angles:
				var a := deg_to_rad(float(ang))
				var nrm := Vector3(-sin(a), cos(a), 0.0)            # the surface makes `ang` with the +x path
				var thick := 0.05 if t.ends_with("metal") else 0.3
				var p := panel(t, thick, from + Vector3(3.0, 0, 0) - nrm * thick * 0.5, nrm, Vector2(1.5, 1.0))
				await _frames(1)
				var r := await shoot(from, Vector3.RIGHT)
				var did: bool = not r["ric"].is_empty() and r["hits"].size() > 0 and r["hits"][0]["collider"] == p
				var want: bool = ric > 0.0 and float(ang) < ric
				if did != want:
					bad.append("%s det %.0f at %.1f deg (ricochet below %.1f): %s" % [t, det, ang, ric, "ricochet" if did else "none"])
				if did:
					var q: Dictionary = r["ric"][0]
					var v: Vector3 = q["v_after"]
					var keep := PsxBallistics.settings().f("ricochet_energy_keep")
					if absf(q["out"] - q["in"] * keep) > 0.001 or v.normalized().dot(nrm) <= 0.0 or absf(float(q["angle"]) - float(ang)) > 0.1:
						bad.append("%s: out %.1f of %.1f (keep %.2f), leaves into the surface %s, angle %.2f" % [t, q["out"], q["in"], keep, v.normalized().dot(nrm) <= 0.0, q["angle"]])
					info.append("%s %.0f deg -> %.0f%% kept, leaves %.1f deg" % [t, ang, 100.0 * q["out"] / q["in"], rad_to_deg(asin(clampf(v.normalized().dot(nrm), 0, 1)))])
				var eo := _energy_ok(r)
				if eo != "":
					bad.append(eo)
				p.queue_free()
				await _frames(1)
	_det(0.0)
	# penetration first (decision 40): a 1 mm sheet is shot through at 60 deg; at 10 deg the path through it
	# (1 / sin 10 = 5.8 mm) is longer than the 4 mm stop, so it ricochets
	var sheet: Array = []
	for t in ["painted_metal", "bare_metal"]:
		for ang in [60.0, 10.0]:
			var a := deg_to_rad(ang)
			var nrm := Vector3(-sin(a), cos(a), 0.0)
			var p := panel(t, 0.001, from + Vector3(3.0, 0, 0) - nrm * 0.0005, nrm, Vector2(1.5, 1.0))
			await _frames(1)
			var r := await shoot(from, Vector3.RIGHT)
			var on_p: Array = r["hits"].filter(func(h): return h["collider"] == p)
			var got: String = on_p[0]["kind"] if not on_p.is_empty() else "none"
			var want := "entry" if ang > 30.0 else "ricochet"
			sheet.append("%s %.0f deg: %s" % [t, ang, got])
			if got != want:
				bad.append("1 mm %s at %.0f deg: %s (want %s)" % [t, ang, got, want])
			p.queue_free()
			await _frames(1)
	check(bad.is_empty(), "ricochet below the angle on steel (20 / 18 deg) and concrete (15 / 12 deg), none above it, none on plastic; most energy lost, leaves flatter, away from the surface; painted steel like bare steel; penetration first: %s %s %s" % [sheet, bad, info])


# ------------------------------------------------------------------ 5. overrides and the hit face's type
func _overrides() -> void:
	var from := O + Vector3(-30, 1.5, 20)
	# node extras: wood 20 mm passes; with psx_bullet_stop_mm 10 it stops
	var p1 := panel("wood", 0.02, from + Vector3(3, 0, 0), Vector3.LEFT, Vector2(0.5, 0.5), {"extras": {"psx_bullet_stop_mm": 10.0}})
	await _frames(1)
	var r1 := await shoot(from, Vector3.RIGHT)
	check(r1["pen"].is_empty() and r1["reason"] == "material" and r1["hits"][0]["collider"] == p1,
		"node extras psx_bullet_stop_mm 10 on a 20 mm wood panel (wood 150): stopped")
	p1.queue_free()
	# shape meta: psx_ricochet_deg 45 on wood -> a 30 deg hit ricochets
	var a := deg_to_rad(30.0)
	var nrm := Vector3(-sin(a), cos(a), 0.0)
	var p2 := panel("wood", 0.3, from + Vector3(3, 0, 0) - nrm * 0.15, nrm, Vector2(1.5, 1.0))
	(p2.get_child(0) as Node).set_meta("psx_ricochet_deg", 45.0)
	await _frames(1)
	var r2 := await shoot(from, Vector3.RIGHT)
	check(r2["ric"].size() >= 1 and r2["hits"][0]["collider"] == p2, "shape psx_ricochet_deg 45 on wood: a 30 deg hit ricochets")
	p2.queue_free()
	# material extras on the visual face: plastic 5 mm, psx_bullet_stop_mm 2 -> stopped; type from the face
	var p3 := panel("", 0.005, from + Vector3(3, 0, 0), Vector3.LEFT, Vector2(0.5, 0.5))
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.5, 0.5, 0.005)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.set_meta("extras", {"psx_material_type": "plastic", "psx_bullet_stop_mm": 2.0})
	mi.material_override = mat
	p3.add_child(mi)
	await _frames(1)
	var r3 := await shoot(from, Vector3.RIGHT)
	check(r3["pen"].is_empty() and String(r3["hits"][0]["type"]) == "plastic" and r3["reason"] == "material",
		"material extras on the hit face: type plastic from psx_material_type, psx_bullet_stop_mm 2: a 5 mm plate stops it (%s)" % r3["hits"][0]["type"])
	p3.queue_free()
	# multi-type material: the ORM texel at the hit UV picks the type (left wood, right bare_metal)
	var p4 := panel("", 0.01, from + Vector3(3, 0, 0), Vector3.LEFT, Vector2(1.0, 0.5))
	var mi4 := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(1.0, 0.5)      # faces the panel's +z (the shooter), u 0..1 along its +x
	mi4.mesh = qm
	mi4.position = Vector3(0, 0, 0.0051)
	var img := Image.create(2, 1, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(1, PsxMaterialLibrary.baked("wood", "roughness"), PsxMaterialLibrary.baked("wood", "metallic")))
	img.set_pixel(1, 0, Color(1, PsxMaterialLibrary.baked("bare_metal", "roughness"), PsxMaterialLibrary.baked("bare_metal", "metallic")))
	var m4 := StandardMaterial3D.new()
	m4.roughness_texture = ImageTexture.create_from_image(img)
	m4.set_meta("extras", {"psx_material_types": ["wood", "bare_metal"]})
	mi4.material_override = m4
	p4.add_child(mi4)
	await _frames(1)
	var seen: Array = []
	for side in [-0.3, 0.3]:
		var at := p4.global_transform * Vector3(side, 0, 0.005)
		var s := PsxBallistics.surface_at(p4, p4.get_child(0), at, Vector3.RIGHT)
		var face: Dictionary = s["face"]
		seen.append("%s (u %.2f, via %s)" % [s["type"], (face.get("uv", Vector2(-1, -1)) as Vector2).x, s["via"]])
	var types_hit: Array = []
	var res: Array = []
	for z in [-0.3, 0.3]:
		var r4 := await shoot(from + Vector3(0, 0, z), Vector3.RIGHT)
		var on4: Array = r4["hits"].filter(func(hh): return hh["collider"] == p4)
		types_hit.append(on4[0]["type"] if not on4.is_empty() else "")
		res.append("through" if not r4["pen"].is_empty() and r4["pen"][0]["entry"].distance_to(on4[0]["point"]) < 0.001 else "stopped")
	check(types_hit == ["wood", "bare_metal"] and res == ["through", "stopped"],
		"multi-type material (wood + bare_metal, one ORM map): the hit face's type from the ORM texel at its UV: left %s, right %s; 10 mm: wood %s, steel %s %s"
		% [types_hit[0], types_hit[1], res[0], res[1], seen])
	p4.queue_free()
	await _frames(1)
	# impact class -> type, and the fallback
	var tp := panel("", 0.006, from + Vector3(3, 0, 0), Vector3.LEFT)
	(tp.get_child(0) as Node).set_meta("psx_impact_class", "vending_acrylic")
	var s5 := PsxBallistics.surface_at(tp, tp.get_child(0), tp.global_position, Vector3.RIGHT)
	(tp.get_child(0) as Node).remove_meta("psx_impact_class")
	var s6 := PsxBallistics.surface_at(tp, tp.get_child(0), tp.global_position, Vector3.RIGHT)
	check(s5["type"] == "plastic" and s5["via"] == "class" and s6["type"] == "concrete" and s6["via"] == "fallback",
		"no type: the impact class (vending_acrylic -> %s), else the fallback (%s)" % [s5["type"], s6["type"]])
	tp.queue_free()
	await _frames(1)


# ------------------------------------------------------------------ 6. determinism
func _determinism() -> void:
	var from := O + Vector3(-30, 1.5, 30)
	var ps: Array = []
	for k in 5:
		ps.append(panel("wood", 0.02, from + Vector3(2.0 + k * 1.5, 0, 0), Vector3.LEFT, Vector2(1.5, 1.5)))
	await _frames(1)
	var r1 := await shoot(from, Vector3.RIGHT, {"seed": 4242})
	var r2 := await shoot(from, Vector3.RIGHT, {"seed": 4242})
	var r3 := await shoot(from, Vector3.RIGHT, {"seed": 777})
	var same: bool = r1["path"].size() == r2["path"].size() and r1["path"].size() > 5
	for i in mini(r1["path"].size(), r2["path"].size()):
		if not (r1["path"][i] as Vector3).is_equal_approx(r2["path"][i]):
			same = false
	var diff := 0.0
	var e1: Vector3 = r1["hits"][-1]["point"] if not r1["hits"].is_empty() else Vector3.ZERO
	var e3: Vector3 = r3["hits"][-1]["point"] if not r3["hits"].is_empty() else Vector3.ZERO
	diff = e1.distance_to(e3)
	if not same:
		print("  path 1 ", r1["path"], "\n  path 2 ", r2["path"])
	check(same and r1["pen"].size() == 5, "same seed = same path (%d points, %d of 5 panels passed with deflection)" % [r1["path"].size(), r1["pen"].size()])
	check(diff > 0.001, "another seed = another path (end points %.1f mm apart)" % (diff * 1000.0))
	var bad: Array = []
	for r in [r1, r2, r3]:
		var eo := _energy_ok(r)
		if eo != "":
			bad.append(eo)
	check(bad.is_empty(), "energy never gained through 5 panels (each step lower; KE + PE never above the start) %s" % [bad])
	for p in ps:
		p.queue_free()
	await _frames(1)


# ------------------------------------------------------------------ 7. events, marks, momentum
func _events_marks_momentum() -> void:
	var from := O + Vector3(-10, 1.5, -30)
	var bus := PsxEventBus.get_bus()
	bus.clear()
	var thick := panel("wood", 0.4, from + Vector3(3.2, 0, 0), Vector3.LEFT, Vector2(0.5, 0.5))
	await _frames(1)
	var r := await shoot(from, Vector3.RIGHT)
	var b = r["bullet"]
	await _frames(1)
	var cnt := func(n: String) -> int: return int(bus.counts.get(StringName(n), 0))
	check(cnt.call("bullet_fired") == 1 and cnt.call("bullet_hit") == 1 and cnt.call("bullet_stopped") == 1 and cnt.call("bullet_penetrated") == 0
		and bus.find(&"bullet_hit", thick).size() == 1 and String(bus.find(&"bullet_hit", thick)[0]["data"]["kind"]) == "stop",
		"stopped in 400 mm of wood: bullet_fired, bullet_hit (stop, source the panel), bullet_stopped once each on the bus %s" % [bus.counts])
	check(not is_instance_valid(b), "a stopped bullet is removed")
	var m: Node3D = null
	for k in thick.get_children(true):
		if k.is_in_group(PsxBallistics.MARK_GROUP):
			m = k
	var want_n: Vector3 = r["hits"][0]["normal"]
	var dec := PsxMaterialLibrary.lib().value("wood", "decal") / 1000.0
	check(m != null and not m.get_parent().get_children().has(m) and absf(((m as MeshInstance3D).mesh as QuadMesh).size.x - dec) < 1e-5
		and m.global_basis.z.normalized().dot(want_n) > 0.999 and m.global_position.distance_to(r["hits"][0]["point"]) < 0.002,
		"its mark stays: an internal child of the panel, %.0f mm (wood decal), facing the surface normal, 1 mm off the hit" % (dec * 1000.0))
	thick.queue_free()
	# through: entry + exit events, exit mark x exit_scale
	bus.clear()
	var thin := panel("wood", 0.03, from + Vector3(3.0, 0, 0), Vector3.LEFT, Vector2(0.5, 0.5))
	await _frames(1)
	var r2 := await shoot(from, Vector3.RIGHT)
	var kinds: Array = r2["hits"].map(func(h): return h["kind"])
	var ex_mark: Node3D = null
	for k in thin.get_children(true):
		if k.is_in_group(PsxBallistics.MARK_GROUP) and String(k.get_meta("psx_mark_kind", "")) == "exit":
			ex_mark = k
	var xs := PsxBallistics.settings().f("exit_scale")
	check(kinds.slice(0, 2) == ["entry", "exit"] and cnt.call("bullet_penetrated") == 1 and ex_mark != null
		and absf(((ex_mark as MeshInstance3D).mesh as QuadMesh).size.x - dec * xs) < 1e-5,
		"through 30 mm of wood: bullet_hit entry + exit, bullet_penetrated once, exit mark x %.1f %s" % [xs, kinds])
	thin.queue_free()
	# ricochet streak mark
	var a := deg_to_rad(8.0)
	var nrm := Vector3(-sin(a), cos(a), 0.0)
	var steel := panel("bare_metal", 0.05, from + Vector3(3, 0, 0) - nrm * 0.025, nrm, Vector2(1.5, 1.0))
	await _frames(1)
	bus.clear()
	var r3 := await shoot(from, Vector3.RIGHT)
	var streak: Node3D = null
	for k in steel.get_children(true):
		if String(k.get_meta("psx_mark_kind", "")) == "streak":
			streak = k
	var sl := PsxBallistics.settings().f("streak_length")
	var dsteel := PsxMaterialLibrary.lib().value("bare_metal", "decal") / 1000.0
	check(r3["ric"].size() == 1 and cnt.call("bullet_ricocheted") == 1 and streak != null
		and absf(((streak as MeshInstance3D).mesh as QuadMesh).size.y - dsteel * sl) < 1e-5
		and absf(streak.global_basis.y.normalized().dot(Vector3.RIGHT)) > 0.98,
		"ricochet on steel at 8 deg: bullet_ricocheted once, a streak %.0f x %.0f mm along the travel" % [dsteel * 1000.0, dsteel * sl * 1000.0])
	steel.queue_free()
	# momentum into a loose body: a 2 kg box, no gravity, stops the bullet (400 mm wood)
	var rb := RigidBody3D.new()
	rb.mass = 2.0
	rb.gravity_scale = 0.0
	rb.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	rb.linear_damp = 0.0
	var rcs := CollisionShape3D.new(); var rbx := BoxShape3D.new(); rbx.size = Vector3(0.4, 0.3, 0.3); rcs.shape = rbx
	rb.add_child(rcs)
	rb.set_meta("psx_material_type", "wood")
	root.add_child(rb)
	rb.global_position = from + Vector3(4.0, 0, 0)
	await _frames(2)
	var r4 := await shoot(from, Vector3.RIGHT)
	await _frames(1)
	var pb := rb.linear_velocity * rb.mass
	var want: float = r4["mass"] * SPEED
	check(r4["reason"] == "material" and absf(pb.x - want) < want * 0.05,
		"a loose 2 kg box stops the bullet and takes its momentum: %.3f N s (m v = %.3f)" % [pb.x, want])
	rb.queue_free()
	# the mark limit
	var lim := PsxBallistics.settings().f("mark_limit")
	check(PsxBallistics.all_marks().size() <= lim, "%d marks <= mark_limit %.0f" % [PsxBallistics.all_marks().size(), lim])
	PsxBallistics.clear_marks()
	await _frames(1)
	check(PsxBallistics.all_marks().is_empty() and get_nodes_in_group(PsxBallistics.MARK_GROUP).filter(func(x): return not x.is_queued_for_deletion()).is_empty(),
		"clear_marks() removes every mark")


# ------------------------------------------------------------------ 8. glass: the real panes
func _glass() -> void:
	var ist := PsxImpact.settings()
	var have_kit := PsxBuilding.load_kit("").get("pieces", {}).get("Kit_ShopWindow_150") != null
	if not check(have_kit, "building_openings in the manifest (shop window, sliding door)"):
		return
	var bpos := O + Vector3(10, 0, -25)
	var b := PsxBuilding.new()
	b.name = "BulletBuilding"
	b.position = bpos
	root.add_child(b)
	await process_frame
	var win := b.add_piece("Kit_ShopWindow_150", Transform3D(Basis(), Vector3(0, 0, 0)))
	var door := b.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(2.5, 0, 0)))
	var leaf := b.add_mounted("Kit_DoorLeaf_075", door, "outer")
	await _frames(3)
	var wg: CollisionShape3D = b.glass_of(win)[0]
	var lg: CollisionShape3D = b.glass_of(leaf)[0]
	var wkid := String(wg.get_meta("psx_kid"))
	var lkid := String(lg.get_meta("psx_kid"))
	var out := (wg.global_basis * Vector3.BACK).normalized()
	if out.dot(Vector3.BACK) < 0.0:
		out = -out
	var ax := wg.global_basis.x.normalized()
	var ay := wg.global_basis.y.normalized()
	var spots := [Vector2(-0.3, 0.2), Vector2(0.3, 0.2), Vector2(-0.3, -0.2), Vector2(0.3, -0.2)]
	# float_pane, pristine: 3 holes keep it, the 4th breaks it into large jagged shards
	var need := int(ist.f("float_pane_bullet_holes"))
	_glass_events.clear()
	var ok_holes := true
	var thr := true
	for i in need:
		var at: Vector3 = wg.global_position + ax * spots[i].x + ay * spots[i].y
		var r := await shoot(at + out * 2.0, -out)
		thr = thr and r["pen"].size() >= 1
		if i < need - 1:
			ok_holes = ok_holes and not win.is_kid_broken(wkid) and PsxBallistics.holes_of(wg) == i + 1
	var gm: Array = b.body.get_children(true).filter(func(k): return String(k.get_meta("psx_mark_kind", "")) == "glass_hole" and not k.is_queued_for_deletion())
	check(need == 4 and ok_holes and _glass_events.size() == need and _glass_events.slice(0, need - 1).all(func(e): return not e["broke"])
		and _glass_events.map(func(e): return e["holes"]) == [1, 2, 3, 4] and thr,
		"float_pane, pristine: holes 1..3 keep the pane (glass_holed holes 1, 2, 3, broke false), every bullet goes through")
	await _frames(2)
	var shards: Array = b.shards.filter(func(s): return is_instance_valid(s) and s is RigidBody3D)
	var jagged: bool = not shards.is_empty() and shards.all(func(s): return (s as Node).get_child(0) is CollisionShape3D and ((s as Node).get_child(0) as CollisionShape3D).shape is ConvexPolygonShape3D)
	check(win.is_kid_broken(wkid) and bool(_glass_events[-1]["broke"]) and jagged and shards.size() >= 3 and gm.is_empty()
		and PsxBallistics.holes_of(wg) == 0,
		"hole %d breaks it: %d large jagged shards (float_pane style), its hole marks removed, the hole count reset" % [need, shards.size()])
	b.restore_glass()
	await _frames(3)
	# decrepit: 2 holes
	_det(1.0)
	var need_d := int(round(ist.f("float_pane_bullet_holes")))
	_glass_events.clear()
	for i in need_d:
		var at: Vector3 = wg.global_position + ax * spots[i].x + ay * spots[i].y
		await shoot(at + out * 2.0, -out)
	_det(0.0)
	check(need_d == 2 and win.is_kid_broken(wkid) and _glass_events.size() == 2 and not _glass_events[0]["broke"] and _glass_events[1]["broke"],
		"float_pane, decrepit: the 2nd hole breaks it")
	b.restore_glass()
	await _frames(3)
	# thrown props and B unchanged: holes do not weaken the pane for thrown props (energy rule)
	for i in 3:
		var at: Vector3 = wg.global_position + ax * spots[i].x + ay * spots[i].y
		await shoot(at + out * 2.0, -out)
	var hlo := PsxImpact.apply_impact(b.body, ist.break_energy("float_pane") * 0.9, wg.global_position, out, wg, null)
	var still := not win.is_kid_broken(wkid)
	var hhi := PsxImpact.apply_impact(b.body, ist.break_energy("float_pane") * 1.1, wg.global_position, out, wg, null)
	check(not hlo and still and hhi and win.is_kid_broken(wkid),
		"thrown props unchanged: after 3 bullet holes a %.0f J hit (0.9 x break) holds, %.0f J (1.1 x) breaks the pane (energy rule)"
		% [ist.break_energy("float_pane") * 0.9, ist.break_energy("float_pane") * 1.1])
	PsxBallistics.clear_marks()
	b.restore_glass()
	await _frames(3)
	# tempered: one bullet shatters the whole pane into cubes
	var lout := (lg.global_basis * Vector3.BACK).normalized()
	if lout.dot(Vector3.BACK) < 0.0:
		lout = -lout
	_glass_events.clear()
	var n0 := b.shards.size()
	var rt := await shoot(lg.global_position + Vector3(0, -0.3, 0) + lout * 2.0, -lout)
	await _frames(2)
	var cubes: Array = b.shards.slice(n0).filter(func(s): return is_instance_valid(s) and s is RigidBody3D)
	var all_cubes: bool = not cubes.is_empty() and cubes.all(func(s): return ((s as Node).get_child(0) as CollisionShape3D).shape is BoxShape3D)
	check(leaf.is_kid_broken(lkid) and _glass_events.size() == 1 and _glass_events[0]["cls"] == "tempered" and _glass_events[0]["broke"]
		and all_cubes and cubes.size() > 20 and rt["pen"].size() >= 1,
		"tempered (door leaf): one bullet shatters the whole pane into %d cubes and goes on" % cubes.size())
	b.restore_glass()
	await _frames(3)
	var lo_t := PsxImpact.apply_impact(b.piece_bodies[leaf], ist.break_energy("tempered") * 0.6, lg.global_position, lout, lg, null)
	check(not lo_t and not leaf.is_kid_broken(lkid), "thrown props unchanged: a %.0f J hit does not break the tempered leaf" % (ist.break_energy("tempered") * 0.6))
	b.restore_glass()
	# vending_acrylic: holes, never shatters; B still breaks it
	var va := {}
	for x in PsxKit.assets():
		if x.get("vending", false):
			va = x
	if not check(not va.is_empty(), "a vending machine in the manifest"):
		return
	var vm := PsxKit.prop(va, true, "") as PsxVending
	vm.position = O + Vector3(16, 0, -25)
	root.add_child(vm)
	await _frames(3)
	var g0: CollisionShape3D = vm._glass_shapes[0]
	var vout := vm.global_basis.z
	_glass_events.clear()
	var gx := g0.global_basis.x.normalized()
	var gy := g0.global_basis.y.normalized()
	for i in 8:
		var at: Vector3 = g0.global_position + gx * (-0.12 + 0.08 * (i % 4)) + gy * (0.1 if i < 4 else -0.1)
		await shoot(at + vout * 2.0, -vout)
	var holes_total := 0
	for g in vm._glass_shapes:
		holes_total += PsxBallistics.holes_of(g)
	check(vm.glass_intact and _glass_events.size() == 8 and _glass_events.all(func(e): return e["cls"] == "vending_acrylic" and not e["broke"]) and holes_total == 8,
		"vending_acrylic: 8 bullets make 8 holes (glass_holed, broke false), the glass never shatters")
	var hb := PsxImpact.apply_impact(vm, ist.f("synthetic_energy"), g0.global_position, vout, g0, null)
	check(hb and not vm.glass_intact, "B unchanged: the synthetic 1000 J hit still breaks the vending glass")
	vm.restore_glass()
	PsxBallistics.clear_marks()
	await _frames(2)


# ------------------------------------------------------------------ 9. the FpMechanism hookup
func _mechanism() -> void:
	var path := "res://addons/fps_anim/fp_mechanism.gd"
	if not ResourceLoader.exists(path):
		print("SKIP no fps_anim addon: the mechanism hookup is not tested")
		return
	var m: Node = (load(path) as GDScript).new()
	m.set("auto_step", false)
	m.set("live_reload", false)
	root.add_child(m)
	var errs: Array = m.call("load_definition", "res://addons/fps_anim/mechanisms/glock19.json")
	var muzzle := Node3D.new()
	muzzle.name = "SOCKET_muzzle"
	root.add_child(muzzle)
	muzzle.global_position = O + Vector3(-10, 1.5, 30)
	muzzle.global_basis = Basis(Vector3.UP, PI / 2.0)          # +Z (Blender -Y) turned to +X
	var catcher := box_body(Vector3(0.5, 2, 2), muzzle.global_position + Vector3(10, 0, 0), "concrete")
	var fired: Array = []
	mgr.bullet_fired.connect(func(b, _o, v, _e, shot): fired.append({"shot": shot, "speed": v.length(), "dir": v.normalized(), "gas": b.gas, "seed": b.seed_value}))
	var c := PsxBallistics.attach(m, muzzle)
	var samples: Array = []
	m.connect("fired", func(_s, _r, _c, _i, smp): samples.append(smp))
	for k in 2:
		m.call("pull_trigger")
		for i in 160:
			m.call("step", 0.0005)
		m.call("release_trigger")
		for i in 80:
			m.call("step", 0.0005)
	await _frames(4)
	var ok := fired.size() == 2 and samples.size() == 2
	var txt: Array = []
	if ok:
		for k in 2:
			var want := SPEED * float(samples[k]["gas"])
			txt.append("shot %d gas %.3f -> %.1f m/s" % [fired[k]["shot"], samples[k]["gas"], fired[k]["speed"]])
			ok = ok and absf(fired[k]["speed"] - want) < 0.01 and int(fired[k]["shot"]) == k + 1 and (fired[k]["dir"] as Vector3).dot(Vector3.RIGHT) > 0.9999
		ok = ok and not is_equal_approx(fired[0]["speed"], fired[1]["speed"])
	check(errs.is_empty() and ok, "FpMechanism glock19 fired twice: bullets from SOCKET_muzzle (+Z = Blender -Y), speed = 360 x the shot's gas factor %s" % [txt])
	m.disconnect("fired", c)
	m.queue_free()
	muzzle.queue_free()
	catcher.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ 10. the picture for the review
func _picture() -> void:
	var from := O + Vector3(10, 1.5, 15)
	var rows := [["wood", 0.03, -0.9], ["wood", 0.3, -0.5], ["glass", 0.006, -0.1], ["cardboard", 0.004, 0.3], ["concrete", 0.2, 0.7],
		["bare_metal", 0.006, 1.1]]
	for rw in rows:
		var p := panel(rw[0], rw[1], from + Vector3(4.0 + rw[1] * 0.5, 0, rw[2]), Vector3.LEFT, Vector2(0.35, 0.5))
		pic_bodies.append([p, rw[0]])
	# a cardboard box (two walls) behind the cardboard panel
	pic_bodies.append([panel("cardboard", 0.004, from + Vector3(5.0, 0, 0.3), Vector3.LEFT, Vector2(0.35, 0.5)), "cardboard"])
	# a steel plate at 10 deg (ricochet) and a concrete backstop
	var a := deg_to_rad(10.0)
	var nrm := Vector3(-sin(a), cos(a), 0.0)
	pic_bodies.append([panel("bare_metal", 0.02, from + Vector3(4.0, -0.35, -1.6) - nrm * 0.01, nrm, Vector2(1.2, 0.5)), "bare_metal"])
	var back := panel("concrete", 0.5, from + Vector3(9.0, 0, 0), Vector3.LEFT, Vector2(7.0, 3.0))
	pic_bodies.append([back, "concrete"])
	await _frames(1)
	for rw in rows:
		var r := await shoot(from, (Vector3(4.0, 0, rw[2]) - Vector3.ZERO).normalized(), {"seed": 100 + int(rw[2] * 10)})
		pic_paths.append(r)
	var r2 := await shoot(from, (Vector3(4.0, -0.37, -1.6)).normalized(), {"seed": 5})
	pic_paths.append(r2)
	check(pic_paths.size() == 7 and pic_paths.all(func(r): return r["stopped"]), "picture scene: 7 shots fired and ended")
	_draw_picture(from)
	for pb in pic_bodies:
		(pb[0] as Node).queue_free()


func _draw_picture(from: Vector3) -> void:
	var w := 1280
	var h := 720
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.07, 0.07, 0.09))
	var cam_pos := from + Vector3(-2.5, 2.6, 5.0)
	var look := from + Vector3(4.0, -0.3, 0.0)
	var cam := Transform3D(Basis.looking_at(look - cam_pos, Vector3.UP), cam_pos)
	var inv := cam.affine_inverse()
	var f := 1.0 / tan(deg_to_rad(70.0) * 0.5)
	var proj := func(p: Vector3) -> Vector2:
		var c := inv * p
		if c.z > -0.05:
			return Vector2(-1, -1)
		return Vector2((c.x * f * h / (-c.z)) + w * 0.5, (-c.y * f * h / (-c.z)) + h * 0.5)
	# the floor grid (1 m)
	for i in range(-2, 12):
		_line(img, proj.call(from + Vector3(i, -1.5, -3)), proj.call(from + Vector3(i, -1.5, 3)), Color(0.16, 0.16, 0.18))
	for j in range(-3, 4):
		_line(img, proj.call(from + Vector3(-2, -1.5, j)), proj.call(from + Vector3(11, -1.5, j)), Color(0.16, 0.16, 0.18))
	var tcol := {"wood": Color(0.75, 0.55, 0.3), "glass": Color(0.6, 0.85, 0.95), "cardboard": Color(0.8, 0.7, 0.45),
		"concrete": Color(0.6, 0.6, 0.6), "bare_metal": Color(0.75, 0.8, 0.9)}
	for pb in pic_bodies:
		var body: StaticBody3D = pb[0]
		var sz := ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size * 0.5
		var xf := body.global_transform
		var cs: Array = []
		for k in 8:
			cs.append(proj.call(xf * Vector3(sz.x * (1 if k & 1 else -1), sz.y * (1 if k & 2 else -1), sz.z * (1 if k & 4 else -1))))
		for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
			_line(img, cs[e[0]], cs[e[1]], tcol.get(pb[1], Color.WHITE))
	var kcol := {"entry": Color(1, 1, 1), "exit": Color(0.2, 0.9, 1.0), "ricochet": Color(1.0, 0.3, 1.0), "stop": Color(1.0, 0.25, 0.2)}
	for r in pic_paths:
		var pth: PackedVector3Array = r["path"]
		for i in pth.size() - 1:
			_line(img, proj.call(pth[i]), proj.call(pth[i + 1]), Color(1.0, 0.85, 0.2))
		for hh in r["hits"]:
			var q: Vector2 = proj.call(hh["point"])
			_dot(img, q, kcol.get(hh["kind"], Color.WHITE), 3 if hh["kind"] == "exit" else 5)
	_dot(img, proj.call(from), Color(0.3, 1.0, 0.3), 6)
	# legend squares (top left): muzzle, path, entry, exit, ricochet, stop
	var leg := [Color(0.3, 1.0, 0.3), Color(1.0, 0.85, 0.2), kcol["entry"], kcol["exit"], kcol["ricochet"], kcol["stop"]]
	for i in leg.size():
		_dot(img, Vector2(20 + i * 22, 20), leg[i], 7)
	var pth_out := report_dir.path_join("g2_paths.png")
	var err := img.save_png(pth_out)
	check(err == OK, "picture saved: %s" % pth_out)


func _line(img: Image, a: Vector2, b: Vector2, c: Color) -> void:
	if a.x < 0 and a.y < 0 or b.x < 0 and b.y < 0:
		return
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	n = mini(n, 4000)
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxf(n, 1))
		var x := int(p.x)
		var y := int(p.y)
		if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
			img.set_pixel(x, y, c)


func _dot(img: Image, p: Vector2, c: Color, r: int) -> void:
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var x := int(p.x) + dx
			var y := int(p.y) + dy
			if dx * dx + dy * dy <= r * r and x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, c)


# ------------------------------------------------------------------ the review table
func _write_table() -> void:
	var lines: Array[String] = []
	lines.append("# G2 penetration table (9x19 115 gr FMJ, 7.45 g at 360 m/s = 482.8 J)")
	lines.append("")
	lines.append("Generated by `tests/ballistics_test.gd` (headless). Each type: a panel of 0.5 x and 1.5 x its stop value,")
	lines.append("shot head-on at 360 m/s. Energy model: the stop thickness S is measured at the reference energy E_ref = 482.8 J;")
	lines.append("the material takes E_ref / S joules per mm, so a part of thickness t costs E_ref x t / S (constant resisting")
	lines.append("force). Through when E_in - E_ref x t / S >= 5 J (min_energy). Ricochet (when not through): hits flatter than")
	lines.append("ricochet_deg from the surface bounce with 25 % of the energy (decrepit 20 %). decal = entry mark diameter (mm). The")
	lines.append("panels stand 3 m from the muzzle (drag: ~477 J at the panel). All values are")
	lines.append("ESTIMATES (start values, decision 6: revisit after the test); edit them live in res://psx/presets/materials.tres.")
	lines.append("")
	lines.append("| type | stop mm (P / D) | ricochet deg (P / D) | decal mm (P / D) | thin: mm -> result, E out (P) | thick: mm -> result (P) | thin / thick (D) | basis (estimate) |")
	lines.append("|---|---|---|---|---|---|---|---|")
	var by := {}
	for row in table:
		by[[row["type"], row["det"]]] = row
	for t in PsxMaterialLibrary.types():
		var p: Dictionary = by.get([t, 0.0], {})
		var d: Dictionary = by.get([t, 1.0], {})
		if p.is_empty() or d.is_empty():
			continue
		var res := func(x: Dictionary) -> String: return "through" if x["through"] else "stopped"
		lines.append("| %s | %.0f / %.0f | %.0f / %.0f | %.0f / %.0f | %.1f -> %s, %.0f J | %.1f -> %s | %s / %s | %s |" % [t, p["stop"], d["stop"],
			p["ric"], d["ric"], p["decal"], d["decal"], p["thin"]["mm"], res.call(p["thin"]), p["thin"]["out"], p["thick"]["mm"],
			res.call(p["thick"]), res.call(d["thin"]), res.call(d["thick"]), BASIS.get(t, "")])
	lines.append("")
	lines.append("## Flight with air drag (decision 41)")
	lines.append("")
	lines.append("G1 drag function (standard G1 table), ballistic coefficient 0.145 lb/in^2 (published G1 BCs of 115 gr 9 mm")
	lines.append("round-nose FMJ bullets: 0.14-0.15), air 1.225 kg/m^3, sound 340.3 m/s. Level shot at 360 m/s. Published table")
	lines.append("used for the check: Winchester USA 9 mm Luger 115 gr FMJ (Q4172): 1190 fps muzzle, 1071 fps at 50 yd, 1002 fps")
	lines.append("at 100 yd (typical published values); 25 m / 50 m by a quadratic through them, scaled to 360 m/s. From the")
	lines.append("table's own 1190 fps the model gives 1071 fps at 50 yd and 989 fps at 100 yd.")
	lines.append("")
	lines.append("| distance m | speed m/s | table m/s | time s | drop cm | energy J |")
	lines.append("|---|---|---|---|---|---|")
	for fr in flight:
		lines.append("| %.0f | %.1f | %s | %.4f | %.2f | %.0f |" % [fr["distance"], fr["speed"], ("%.1f" % fr["table"]) if fr.has("table") else "-",
			fr["time"], fr["drop"] * 100.0, fr["energy"]])
	lines.append("")
	lines.append("Order of the rules on a hit: penetration first (thickness along the path), then ricochet (types with")
	lines.append("ricochet_deg > 0: bare_metal, painted_metal, concrete, asphalt, ceramic), else stop. A thin sheet is shot")
	lines.append("through at steep angles; at flat angles the path through it (t / sin angle) is too long and it ricochets.")
	lines.append("")
	lines.append("Glass per impact class (source \"bullet\" only; thrown props and B keep the energy rule): float_pane = hole + radial")
	lines.append("cracks, breaks into large jagged shards at the 4th hole (decrepit 2nd; impact.tres float_pane_bullet_holes);")
	lines.append("tempered = one bullet shatters the whole pane into cubes; vending_acrylic = hole + small crack star, never shatters.")
	lines.append("The bullet passes a 4-6 mm pane in every case (glass stop 30 mm).")
	var f := FileAccess.open(report_dir.path_join("g2_penetration.md"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	check(f != null and table.size() == 34, "penetration table written: %s (%d rows)" % [report_dir.path_join("g2_penetration.md"), table.size()])
