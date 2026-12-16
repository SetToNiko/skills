class_name FpMechanism
extends Node
## Generic firearm mechanism solver (decisions 16b, 17, 17b, 18, 18b of eval fps_glock).
## One JSON definition per gun (FpMechanismDef; format: skill fps-rig:fps-mechanism) runs here: parts with one
## degree of freedom (slide / rotate; dynamic, kinematic or coupled), springs, dampers, Coulomb friction,
## position-window resistances, stops with bounce, latches (slide stop, sear, action lock), couplings (cam tables,
## ratchets), drives (inputs such as the trigger), events at part positions with actions (fire, extract, eject,
## strip, chamber, set flags, emit), feed devices (box / tube magazine, cylinder), chambers (empty / live / spent),
## fire modes as sear logic, and a seeded random sample per shot (spreads blend pristine -> decrepit).
##
## Frame (G1b): with a "frame" block the frame recoils in the hand (spring-damper to the world) and every slide force,
## stop and latch acts between slide and frame; "fixed_frame": true (or no frame block) fixes it (a vice).
## Integration: fixed sub-steps (definition `substep_hz`, default 4000 Hz: 66 per 60 Hz physics frame) with
## semi-implicit Euler; stops and latches clamp exactly; events fire at the interpolated crossing time. Idle costs
## nothing: with every part at rest the solver sleeps until an input or an API call wakes it.
## Gun parts are never keyed (decision 17): bind nodes (`bind`, `bind_from_extras`) and the solver moves them.
##
## Events: typed signals below; each one is re-emitted on the psx bus `PsxEvents` (if the project has it) as
## event(name, this node, data). Definition-named events (slide_locked, mag_seated, trigger_reset ...) arrive as
## `mechanism_event(name, data)` and on the bus under their own name.

## A live round fired. sample = the per-shot random sample (gas, friction, spring, eject_speed, recoil, hand, flash).
signal fired(shot: int, round: Dictionary, chamber: String, impulse: float, sample: Dictionary)
## The striker / hammer fell on an empty or spent chamber.
signal dry_fired(chamber: String)
## The breech face took the case / round out of the chamber (it is on the extractor now).
signal extracted(round: Dictionary, chamber: String)
## A case or a live round left the gun. velocity: item space, Godot axes, m/s.
signal ejected(round: Dictionary, spent: bool, velocity: Vector3)
## The bolt / slide took the top round off a feed device (it rides on the breech face).
signal stripped(feed: String, round: Dictionary, count: int)
## A round went into a chamber (from the breech face).
signal chambered(round: Dictionary, chamber: String)
## A latch caught its part (slide stop, sear, action lock).
signal latched(latch: String, part: String, position: float)
## A latch let its part go.
signal unlatched(latch: String, part: String)
## A part hit the end of its range faster than its stop_event_speed. end: "min" or "max"; speed in units/s.
signal part_stopped(part: String, end: String, speed: float)
## A feed device came off (magazine released) with `count` rounds.
signal feed_detached(feed: String, count: int)
## A feed device was put in (magazine seated) with `count` rounds.
signal feed_attached(feed: String, count: int)
## A round was loaded into a feed device by hand (tube, cylinder, magazine refill).
signal round_loaded(feed: String, count: int)
## The live round count of a feed device changed.
signal count_changed(feed: String, count: int)
## A definition flag changed (cocked, reset, hand_engaged ...).
signal flag_changed(flag: String, value: bool)
## The fire mode changed (semi / burst / auto).
signal fire_mode_changed(mode: String)
## The cycle part (slide / bolt) came back to rest (in battery or latched) after a shot: seconds since the shot.
signal cycle_completed(seconds: float)
## A definition-named event (an "emit" of a stop, latch or action), e.g. slide_locked, mag_seated, trigger_reset.
signal mechanism_event(name: String, data: Dictionary)
## The frame reached its rearward peak after a shot (hand coupling only): peak displacement (m, along the recoil
## axis, + = to the rear), the peak frame speed (m/s) and the seconds from the shot. FpRig can drive the arms from it.
signal frame_recoiled(shot: int, displacement: float, velocity: float, seconds: float)

## The JSON definition (res:// path). Loaded on _ready and by load_definition().
@export_file("*.json") var definition_path: String = ""
## 0 = pristine, 1 = decrepit: blends every "$tuning" value and spread.
@export_range(0.0, 1.0, 0.01) var deterioration: float = 0.0
## Take the deterioration from the psx scene state (PsxTuning.deterioration) each physics frame, when the
## project has the psx template. Off: the game sets `deterioration` itself.
@export var follow_scene_deterioration: bool = true
## Seed of the per-shot random samples (0 = random at reset). Same seed + same inputs = same result.
@export var random_seed: int = 1
## Reload the JSON when the file changes (checked every 0.5 s), like PsxTuning.live.
@export var live_reload: bool = true
## Step in _physics_process. Off: call step(dt) yourself (tests, a Blender-like preview).
@export var auto_step: bool = true
## Record every sub-step (time + part positions) in `trace` (plots, tests).
@export var trace_enabled: bool = false

var def: FpMechanismDef
var time: float = 0.0
var shots: int = 0
var shots_since_trigger: int = 0
var last_cycle_time: float = -1.0
var last_sample: Dictionary = {}
var last_detached: Dictionary = {}
## [time, {part: position}] per sub-step while trace_enabled.
var trace: Array = []
## Events this solver emitted: {t, name, data} (newest last, at most 512): tests and debug overlays.
var event_log: Array = []

var _x := {}
var _v := {}
var _held := {}            # part -> hand target
var _inputs := {}
var _flags := {}
var _latch := {}           # name -> {active, holding, rearm}
var _feeds := {}           # name -> {type, rounds, capacity, present, ...}
var _chambers := {}        # name -> round or null
var _breech = null         # the round on the breech face / extractor / carrier
var _mode := "semi"
var _coupled_on := {}      # part -> bool (conditional couplings)
var _awake := true
var _still := 0
var _round_id := 0
var _cycle_t0 := -1.0
var _cycle_far := false
var _eject_rng := RandomNumberGenerator.new()
var _mtime := 0
var _poll := 0.0
var _binds: Array = []     # {node, rest, parts}
var _t_evt := -1.0         # time of the event whose actions run now (log times)
var _dv := {}              # part -> |speed change| of this sub-step from forces (resting-contact test)
var _fx := 0.0             # frame displacement along the recoil axis (m, + = rear; hand coupling)
var _fv := 0.0             # frame velocity (m/s)
var _faxis := Vector3.BACK # recoil axis, Godot item space
var _support := 0.0        # impulse the world gave the gun (hand, or the vice of a fixed frame), N s
var _ext := 0.0            # external impulses on the parts (gas), N s along the recoil axis
var _slope := {}           # coupled part -> its cam slope last sub-step
var _mr_last := {}         # part -> the mass its last dynamic sub-step used (contacts use the same mass)
var _fw_on := false
var _fw_t0 := 0.0
var _fw_vmax := 0.0
var _fw_shot := 0
var _frame_bind := {}
## The last frame recoil after a shot: {shot, displacement, velocity, seconds} (hand coupling).
var last_frame_recoil: Dictionary = {}
static var _bus_script: Script = null
static var _bus_looked := false
static var _tuning_script: Script = null
static var _tuning_looked := false


func _ready() -> void:
	if def == null and definition_path != "":
		load_definition(definition_path)
	set_physics_process(auto_step)


func _physics_process(delta: float) -> void:
	if follow_scene_deterioration:
		if not _tuning_looked:
			_tuning_looked = true
			for c in ProjectSettings.get_global_class_list():
				if String(c["class"]) == "PsxTuning":
					_tuning_script = load(String(c["path"]))
		if _tuning_script != null:
			deterioration = float(_tuning_script.get("deterioration"))
	if live_reload and def != null and def.path != "":
		_poll += delta
		if _poll >= 0.5:
			_poll = 0.0
			var m := FileAccess.get_modified_time(def.path)
			if m != _mtime and _mtime != 0:
				var d := FpMechanismDef.load_from(def.path)
				if d.errors.is_empty():
					def = d
			_mtime = m
	step(delta)


# ------------------------------------------------------------------ setup
## Load a definition (path or Dictionary) and reset the state. Returns the definition's errors (empty = fine).
func load_definition(src) -> PackedStringArray:
	var d := FpMechanismDef.load_from(src)
	if not d.errors.is_empty():
		push_error("FpMechanism: %s" % "; ".join(d.errors))
		return d.errors
	def = d
	if d.path != "":
		definition_path = d.path
		_mtime = FileAccess.get_modified_time(d.path)
	reset_state()
	return d.errors


## Back to the definition's start state: positions, flags, feeds, chambers, fire mode, counters, random streams.
func reset_state() -> void:
	time = 0.0
	shots = 0
	shots_since_trigger = 0
	last_cycle_time = -1.0
	_round_id = 0
	_breech = null
	_held.clear()
	_inputs.clear()
	trace.clear()
	event_log.clear()
	_cycle_t0 = -1.0
	_x.clear(); _v.clear(); _coupled_on.clear()
	for pn in def.part_order:
		_x[pn] = def.value(def.parts[pn].get("start", _range(pn).x if def.parts[pn].has("range") else 0.0), deterioration)
		_v[pn] = 0.0
		_coupled_on[pn] = def.parts[pn]["mode"] == "coupled"
	_flags.clear()
	var fl: Dictionary = def.data.get("flags", {})
	for f in fl:
		_flags[String(f)] = bool(fl[f])
	_latch.clear()
	for l in def.data.get("latches", []):
		_latch[String(l["name"])] = {"active": bool(l.get("start_active", false)), "holding": false, "rearm": false}
	_feeds.clear()
	var fd: Dictionary = def.data.get("feeds", {})
	for fn in fd:
		var f: Dictionary = fd[fn]
		var st := {"type": String(f.get("type", "box")), "capacity": int(f.get("capacity", 0)),
			"present": bool(f.get("present", true)), "rounds": []}
		if st["type"] == "cylinder":
			var n := int(f.get("chambers", 6))
			st["capacity"] = n
			for i in n:
				st["rounds"].append(_new_round() if i < int(f.get("count", n)) else null)
		else:
			for i in int(f.get("count", 0)):
				st["rounds"].append(_new_round())
		_feeds[String(fn)] = st
	_chambers.clear()
	var ch: Dictionary = def.data.get("chambers", {})
	for cn in ch:
		var s := String((ch[cn] as Dictionary).get("state", "empty"))
		var r = null
		if s != "empty":
			r = _new_round()
			r["kind"] = s
		_chambers[String(cn)] = r
	var modes: Array = def.data.get("fire_modes", ["semi"])
	_mode = String(def.data.get("fire_mode", modes[0] if not modes.is_empty() else "semi"))
	var s0 := random_seed if random_seed != 0 else randi()
	random_seed = s0
	_eject_rng.seed = hash([s0, "eject"])
	last_sample = {}
	_dv.clear()
	_fx = 0.0; _fv = 0.0; _support = 0.0; _ext = 0.0
	_slope.clear()
	_mr_last.clear()
	_fw_on = false
	last_frame_recoil = {}
	var fr: Dictionary = def.data.get("frame", {})
	_faxis = def.axis_vec(fr.get("axis", [0, 1, 0])).normalized()
	_update_couplings({})
	_latch_logic()                            # latches with active_if start in their state
	_apply_visuals()
	_awake = true


func _new_round() -> Dictionary:
	_round_id += 1
	return {"id": _round_id, "kind": "live", "type": String(def.data.get("cartridge", "round"))}


# ------------------------------------------------------------------ public API: inputs and hands
## Set a named input (trigger, slide_release, mag_release, pump, action_release ...). Pressing the trigger input
## (definition `trigger_input`, default "trigger") starts a new count of shots_since_trigger (burst / semi logic).
func set_input(input_name: String, on: bool) -> void:
	var was := bool(_inputs.get(input_name, false))
	_inputs[input_name] = on
	if on and not was and input_name == String(def.data.get("trigger_input", "trigger")):
		shots_since_trigger = 0
	wake()


func is_input(input_name: String) -> bool:
	return bool(_inputs.get(input_name, false))


func pull_trigger() -> void:
	set_input(String(def.data.get("trigger_input", "trigger")), true)


func release_trigger() -> void:
	set_input(String(def.data.get("trigger_input", "trigger")), false)


## A hand constraint: the hand moves `part` toward `position` (definition units) at most at the part's
## hand_speed. Latches and stops still apply. Call it each frame while a clip holds the part.
func hold_part(part: String, position: float) -> void:
	_held[part] = position
	wake()


## The hand lets go: the part is dynamic again with the hand's last velocity.
func release_part(part: String) -> void:
	_held.erase(part)
	wake()


func is_held(part: String) -> bool:
	return _held.has(part)


func part_position(part: String) -> float:
	return float(_x.get(part, 0.0))


func part_velocity(part: String) -> float:
	return float(_v.get(part, 0.0))


func part_names() -> Array[String]:
	return def.part_order


## Apply an impulse (N s, or N m s for rotate parts) along the part's axis: a kick, a slap on the bolt.
func apply_impulse(part: String, impulse: float) -> void:
	var p: Dictionary = def.parts[part]
	var m := _mass_eff(part)
	if m > 0.0:
		_v[part] = float(_v[part]) + impulse * float(p["scale"]) / m
		_ext += impulse * _proj(part)
		_update_couplings({})              # coupled parts take the new speed at once (momentum checks)
	wake()


# ------------------------------------------------------------------ public API: feeds, chambers, modes
## Put a feed device in (seat a magazine). rounds: a count of new live rounds, or an Array of round dicts.
func insert_feed(feed: String, rounds = -1) -> void:
	var f: Dictionary = _feeds[feed]
	if rounds is Array:
		f["rounds"] = (rounds as Array).duplicate(true)
	elif int(rounds) >= 0:
		f["rounds"] = []
		for i in int(rounds):
			f["rounds"].append(_new_round())
	f["present"] = true
	var n := feed_count(feed)
	_emit_typed("feed_attached", {"feed": feed, "count": n})
	feed_attached.emit(feed, n)
	_emit_named(String(_feed_def(feed).get("emit_attach", "")), {"feed": feed, "count": n})
	_emit_count(feed)
	wake()


## Take a feed device off (release the magazine). Returns {rounds, count, capacity} (also `last_detached`).
func detach_feed(feed: String) -> Dictionary:
	var f: Dictionary = _feeds[feed]
	if not bool(f["present"]):
		return {}
	f["present"] = false
	last_detached = {"rounds": (f["rounds"] as Array).duplicate(true), "count": feed_count(feed, true),
		"capacity": int(f["capacity"])}
	f["rounds"] = []
	var n := int(last_detached["count"])
	_emit_typed("feed_detached", {"feed": feed, "count": n})
	feed_detached.emit(feed, n)
	_emit_named(String(_feed_def(feed).get("emit_detach", "")), {"feed": feed, "count": n})
	wake()
	return last_detached


## Load one round by hand (tube, cylinder: the first empty chamber, magazine refill). False if full.
func load_round(feed: String, rnd: Dictionary = {}) -> bool:
	var f: Dictionary = _feeds[feed]
	var r: Dictionary = rnd if not rnd.is_empty() else _new_round()
	if f["type"] == "cylinder":
		var rs: Array = f["rounds"]
		for i in rs.size():
			if rs[i] == null:
				rs[i] = r
				break
			if i == rs.size() - 1:
				return false
	else:
		if (f["rounds"] as Array).size() >= int(f["capacity"]):
			return false
		f["rounds"].append(r)
	var n := feed_count(feed)
	_emit_typed("round_loaded", {"feed": feed, "count": n})
	round_loaded.emit(feed, n)
	_emit_count(feed)
	return true


## Live rounds in a feed device (0 when it is out, unless `even_out`).
func feed_count(feed: String, even_out: bool = false) -> int:
	var f: Dictionary = _feeds.get(feed, {})
	if f.is_empty() or (not bool(f["present"]) and not even_out):
		return 0
	var n := 0
	for r in f["rounds"]:
		if r != null and r["kind"] == "live":
			n += 1
	return n


func feed_present(feed: String) -> bool:
	return bool(_feeds.get(feed, {}).get("present", false))


## The rounds of a feed device (cylinder: one entry per chamber, null = empty). Top of a magazine = last.
func feed_rounds(feed: String) -> Array:
	return (_feeds[feed]["rounds"] as Array).duplicate(true)


## Cylinder: the chamber index lined up with the barrel.
func feed_index(feed: String) -> int:
	var f: Dictionary = _feed_def(feed)
	if String(f.get("type", "")) != "cylinder":
		return -1
	var n := int(_feeds[feed]["capacity"])
	var step_v := float(f.get("step", 360.0 / maxf(n, 1)))
	return posmod(roundi(part_position(String(f["index_part"])) / step_v + float(f.get("offset", 0.0))), n)


## Height of the round stack (m) for a follower: count x pitch (double stack: pitch per round in the stagger).
func stack_height(feed: String) -> float:
	return feed_count(feed, true) * float(_feed_def(feed).get("pitch", 0.0))


## "empty", "live" or "spent" (a cylinder name: the chamber lined up with the barrel).
func chamber_state(chamber: String = "barrel") -> String:
	var r = _chamber_round(chamber)
	return "empty" if r == null else String(r["kind"])


## The round on the breech face / extractor / carrier, or null.
func breech_round():
	return _breech


## Every live round in the gun (chambers + feeds that are in).
func round_count() -> int:
	var n := 0
	for c in _chambers:
		if _chambers[c] != null and _chambers[c]["kind"] == "live":
			n += 1
	for f in _feeds:
		n += feed_count(f)
	if _breech != null and _breech["kind"] == "live":
		n += 1
	return n


## Throw every case (and round) out of a cylinder (revolver extractor). spent_only: keep the live rounds.
func eject_all(feed: String, spent_only: bool = false) -> int:
	var rs: Array = _feeds[feed]["rounds"]
	var n := 0
	for i in rs.size():
		if rs[i] != null and (not spent_only or rs[i]["kind"] == "spent"):
			_eject_round(rs[i], 0.0)
			rs[i] = null
			n += 1
	_emit_count(feed)
	return n


func set_fire_mode(mode: String) -> void:
	if not mode in def.data.get("fire_modes", ["semi"]):
		push_warning("FpMechanism %s: no fire mode %s" % [def.name, mode])
		return
	if mode != _mode:
		_mode = mode
		_emit_typed("fire_mode_changed", {"mode": mode})
		fire_mode_changed.emit(mode)


func fire_mode() -> String:
	return _mode


func flag(flag_name: String) -> bool:
	return bool(_flags.get(flag_name, false))


func set_flag(flag_name: String, value: bool) -> void:
	if bool(_flags.get(flag_name, false)) != value:
		_flags[flag_name] = value
		_emit_typed("flag_changed", {"flag": flag_name, "value": value})
		flag_changed.emit(flag_name, value)
	wake()


func is_latched(latch_name: String) -> bool:
	return bool(_latch.get(latch_name, {}).get("holding", false))


func latch_active(latch_name: String) -> bool:
	return bool(_latch.get(latch_name, {}).get("active", false))


## A tuning value now (blended by deterioration).
func tuning(key: String) -> float:
	return def.value("$" + key, deterioration)


func is_awake() -> bool:
	return _awake


func wake() -> void:
	_awake = true
	_still = 0


# ------------------------------------------------------------------ public API: visuals
## Move `node` with these parts (its transform now = every part at 0). Slides move along the part axis,
## rotate parts turn about the node origin (psx: origins on the pivots); parts are applied in definition order.
func bind(node: Node3D, parts: Array) -> void:
	_binds.append({"node": node, "rest": node.transform, "parts": parts})
	_apply_visuals()


## Bind every node under `root` whose glTF extras (meta "extras") or meta carry psx_part == a part's "node"
## (or its name). Returns the number of bound nodes.
func bind_from_extras(root: Node) -> int:
	var by_node := {}
	for pn in def.part_order:
		var key := String(def.parts[pn].get("node", pn))
		if not by_node.has(key):
			by_node[key] = []
		by_node[key].append(pn)
	var n := 0
	for c in root.find_children("*", "Node3D", true, false):
		var tag := ""
		var e = c.get_meta("extras", {})
		if e is Dictionary and (e as Dictionary).has("psx_part"):
			tag = String(e["psx_part"])
		elif c.has_meta("psx_part"):
			tag = String(c.get_meta("psx_part"))
		if tag != "" and by_node.has(tag):
			bind(c, by_node[tag])
			n += 1
	return n


## Move `node` (the gun's root or its frame mesh) with the frame recoil along the recoil axis (hand coupling).
func bind_frame(node: Node3D) -> void:
	_frame_bind = {"node": node, "rest": node.transform}
	_apply_visuals()


func _apply_visuals() -> void:
	if not _frame_bind.is_empty() and is_instance_valid(_frame_bind["node"]):
		var fb: Node3D = _frame_bind["node"]
		fb.transform = Transform3D((_frame_bind["rest"] as Transform3D).basis, (_frame_bind["rest"] as Transform3D).origin + _faxis * _fx)
	for b in _binds:
		var node: Node3D = b["node"]
		if not is_instance_valid(node):
			continue
		var rest: Transform3D = b["rest"]
		var o := rest.origin
		var bs := rest.basis
		for pn in b["parts"]:
			var p: Dictionary = def.parts[pn]
			var ax: Vector3 = p["axis_g"]
			var x := float(_x[pn])
			if p["type"] == "slide":
				o += ax * x
			else:
				bs = Basis(ax, deg_to_rad(x)) * bs
		node.transform = Transform3D(bs, o)


# ------------------------------------------------------------------ stepping
## Advance by dt seconds in fixed sub-steps. Sleeping: only the clock moves.
func step(dt: float) -> void:
	if def == null or dt <= 0.0:
		return
	if not _awake:
		time += dt
		return
	var hz := float(def.data.get("substep_hz", 4000.0))
	var n := maxi(1, ceili(dt * hz - 1e-9))
	var h := dt / n
	for i in n:
		_substep(h)
		if not _awake:
			time += h * (n - i - 1)
			break
	_apply_visuals()


## Advance `seconds` in 60 Hz frames (tests, previews).
func advance(seconds: float, frame: float = 1.0 / 60.0) -> void:
	var t := 0.0
	while t < seconds - 1e-9:
		var d := minf(frame, seconds - t)
		step(d)
		t += d


func _substep(h: float) -> void:
	var prev := _x.duplicate()
	var moved := false
	var fac_f := float(last_sample.get("friction", 1.0))
	var fac_s := float(last_sample.get("spring", 1.0))
	var free := frame_free()
	var fm := _frame_mass() if free else 1.0
	var hand_f := frame_hand_force() if free else 0.0
	var frame_imp := 0.0                       # impulse the parts give the frame this sub-step (recoil axis)
	var support_imp := 0.0
	for pn in def.part_order:
		var p: Dictionary = def.parts[pn]
		if p["mode"] == "coupled" and _coupled_cond(pn):
			continue
		var target = null
		var speed := 0.0
		if _held.has(pn):
			target = float(_held[pn])
			speed = float(p.get("hand_speed", 2.0 if p["type"] == "slide" else 720.0))
		else:
			var dr := _drive_of(pn)
			if not dr.is_empty():
				target = dr[0]
				speed = dr[1]
			elif p["mode"] == "kinematic":
				var fo: Dictionary = p.get("follow", {})
				if not fo.is_empty():
					target = def.value(fo.get("else", _x[pn]), deterioration)
					for r in fo.get("rules", []):
						if _cond(r.get("if")):
							target = def.value(r["to"], deterioration)
							break
					speed = def.value(fo.get("speed", 1e9), deterioration)
		if target != null:
			var x0 := float(_x[pn])
			var dx := clampf(float(target) - x0, -speed * h, speed * h)
			_x[pn] = x0 + dx
			_v[pn] = dx / h
			_dv[pn] = 0.0
			if absf(dx) > 0.0:
				moved = true
			continue
		if p["mode"] == "kinematic":
			_v[pn] = 0.0
			continue
		# dynamic: relative to the frame; a free frame takes the reaction (reduced mass, hand force)
		var m := _mass_eff(pn)
		var pp := _proj(pn)
		var mr := _reduced(m, pp)
		_mr_last[pn] = mr
		var q := _gen_force(pn, fac_s)
		var a_rel := q / mr - (pp * hand_f / fm if free else 0.0)
		var v0 := float(_v[pn])
		var mu := _gen_friction(pn, fac_f, v0 + a_rel * h)
		var vt := v0 + a_rel * h
		_dv[pn] = absf(a_rel * h)
		var dvf := mu / mr * h
		if absf(vt) <= dvf:
			vt = 0.0
		else:
			vt -= signf(vt) * dvf
		_v[pn] = vt
		_x[pn] = float(_x[pn]) + vt * h
		if pp != 0.0:
			# internal impulse on the part (springs, friction, resistances): the frame gets -p x it
			var imp := mr * (vt - v0 + (pp * hand_f / fm * h if free else 0.0))
			frame_imp -= pp * imp
	if free:
		_fv += (hand_f * h + frame_imp) / fm
		support_imp += hand_f * h
	else:
		support_imp -= frame_imp
	_support += support_imp
	# latches clamp, stops clamp
	for l in def.data.get("latches", []):
		_latch_clamp(l, prev)
	for pn in def.part_order:
		if def.parts[pn].has("range") and not (def.parts[pn]["mode"] == "coupled" and _coupled_cond(pn)):
			_stop_clamp(pn)
	_update_couplings(prev)
	if free:
		_fx += _fv * h                         # after the contacts: a resting contact moves nothing
	# events at crossings, in crossing order
	var hits: Array = []
	var k := 0
	for e in def.data.get("events", []):
		var pn: String = e["part"]
		var a := float(def.value(e["at"], deterioration))
		var x0 := float(prev.get(pn, _x[pn])); var x1 := float(_x[pn])
		var mv := int(e.get("moving", 0))
		var frac := -1.0
		if mv >= 0 and x0 < a and x1 >= a:
			frac = (a - x0) / (x1 - x0)
		elif mv <= 0 and x0 > a and x1 <= a:
			frac = (x0 - a) / (x0 - x1)
		if frac >= 0.0:
			hits.append([frac, k, e])
		k += 1
	if hits.size() > 1:
		hits.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for hit in hits:
		var e: Dictionary = hit[2]
		if _cond(e.get("if")):
			for act in e.get("do", []):
				_t_evt = time + h * float(hit[0])
				_action(act, time + h * float(hit[0]))
	_t_evt = -1.0
	time += h
	_latch_logic()
	_cycle_check()
	_frame_watch()
	if trace_enabled:
		var snap := _x.duplicate()
		snap["@frame"] = _fx
		snap["@frame_v"] = _fv
		trace.append([time, snap])
	# sleep when nothing moves
	var still := not moved and _held.is_empty() and (not free or (absf(_fv) < 1e-6 and absf(_fx) < 1e-6))
	if still:
		for pn in def.part_order:
			if absf(float(_v[pn])) > 1e-7 or absf(float(_x[pn]) - float(prev[pn])) > 1e-9:
				still = false
				break
	_still = _still + 1 if still else 0
	if _still > 4:
		_awake = false


## [target, speed] of the active drive of a part, or [].
func _drive_of(pn: String) -> Array:
	var off: Array = []
	for d in def.data.get("drives", []):
		if d["part"] != pn:
			continue
		if bool(_inputs.get(String(d["input"]), false)):
			return [def.value(d["on"], deterioration), def.value(d.get("on_speed", 1e9), deterioration)]
		if off.is_empty() and d.has("off") and (not d.has("off_if") or _cond(d["off_if"])):
			off = [def.value(d["off"], deterioration), def.value(d.get("off_speed", 1e9), deterioration)]
	return off


func _range(pn: String) -> Vector2:
	var r: Array = def.parts[pn].get("range", [-1e9, 1e9])
	return Vector2(def.value(r[0], deterioration), def.value(r[1], deterioration))


## Generalised mass of a part in its own units (kg, or kg m^2 per rad^2 -> per unit^2) plus every active coupled
## part (mass x (d child / d part)^2).
func _mass_eff(pn: String) -> float:
	var p: Dictionary = def.parts[pn]
	var s := float(p["scale"])
	var m := def.value(p.get("mass", p.get("inertia", 0.0)), deterioration) * s * s
	for cn in def.part_order:
		var c: Dictionary = def.parts[cn]
		if c["mode"] != "coupled" or String(c["coupled"].get("to", "")) != pn or not _coupled_cond(cn):
			continue
		if String(c["coupled"].get("kind", "cam")) == "ratchet":
			continue
		var cs := float(c["scale"])
		var sl := FpMechanismDef.table_eval(c["coupled"]["table"], float(_x[pn]), signf(float(_v[pn]))).y
		m += def.value(c.get("mass", c.get("inertia", 0.0)), deterioration) * cs * cs * sl * sl
	return maxf(m, 1e-9)


## Springs, dampers (generalised force on the part, + its active coupled parts through the cam slope).
func _gen_force(pn: String, fac_s: float) -> float:
	var q := _own_force(pn, fac_s)
	for cn in def.part_order:
		var c: Dictionary = def.parts[cn]
		if c["mode"] != "coupled" or String(c["coupled"].get("to", "")) != pn or not _coupled_cond(cn):
			continue
		if String(c["coupled"].get("kind", "cam")) == "ratchet":
			continue
		var sl := FpMechanismDef.table_eval(c["coupled"]["table"], float(_x[pn]), signf(float(_v[pn]))).y
		q += _own_force(cn, fac_s) * sl
	return q


func _own_force(pn: String, fac_s: float) -> float:
	var s := float(def.parts[pn]["scale"])
	var x := float(_x[pn]); var v := float(_v[pn])
	var f := 0.0
	for sp in def.data.get("springs", []):
		if sp["part"] != pn or not _cond(sp.get("if")):
			continue
		var from := def.value(sp.get("from", 0.0), deterioration)
		var dir := signf(float(sp.get("dir", -1)))
		var dist := absf(x - from) * s
		f += dir * (def.value(sp.get("preload", 0.0), deterioration) + def.value(sp.get("rate", 0.0), deterioration) * dist) * fac_s
	for dp in def.data.get("dampers", []):
		if dp["part"] == pn:
			f -= def.value(dp.get("c", 0.0), deterioration) * v * s
	return f * s


## Coulomb friction + resistances that act in the direction of motion `vt` (generalised).
func _gen_friction(pn: String, fac_f: float, vt: float) -> float:
	var p: Dictionary = def.parts[pn]
	var s := float(p["scale"])
	var mu := def.value(p.get("friction", 0.0), deterioration) * fac_f
	var x := float(_x[pn])
	for r in def.data.get("resistances", []):
		if r["part"] != pn:
			continue
		var mv := int(r.get("moving", 0))
		if mv != 0 and signf(vt) != float(mv):
			continue
		var a := def.value(r["from"], deterioration); var b := def.value(r["to"], deterioration)
		if x < minf(a, b) or x > maxf(a, b) or not _cond(r.get("if")):
			continue
		mu += def.value(r["force"], deterioration)
	return mu * s


func _coupled_cond(pn: String) -> bool:
	var c: Dictionary = def.parts[pn].get("coupled", {})
	return c.is_empty() or not c.has("if") or _cond(c["if"])


func _update_couplings(prev: Dictionary) -> void:
	for pn in def.part_order:
		var p: Dictionary = def.parts[pn]
		if p["mode"] != "coupled":
			continue
		var c: Dictionary = p["coupled"]
		var to := String(c["to"])
		var on := _coupled_cond(pn)
		if not on:
			if bool(_coupled_on[pn]):
				_coupled_on[pn] = false        # released: keeps its last velocity, dynamic from now
			continue
		_coupled_on[pn] = true
		var xa := float(_x[to]); var va := float(_v[to])
		if String(c.get("kind", "cam")) == "ratchet":
			var xa0 := float(prev.get(to, xa))
			var d := FpMechanismDef.table_eval(c["table"], xa).x - FpMechanismDef.table_eval(c["table"], xa0).x
			if d > 0.0:
				_x[pn] = float(_x[pn]) + d
			_v[pn] = 0.0
			continue
		var ev := FpMechanismDef.table_eval(c["table"], xa, signf(va))
		var s_old := float(_slope.get(pn, ev.y))
		_slope[pn] = ev.y
		if p["type"] == "slide" and def.parts[to]["mode"] == "dynamic" and not prev.is_empty():
			var mc := def.value(p.get("mass", 0.0), deterioration)
			var d2 := ev.y * ev.y - s_old * s_old
			if d2 > 1e-9 and mc > 0.0:
				# picked up (the slide takes the barrel along): momentum of the moving group is kept
				var m_now := _mass_eff(to)
				_v[to] = va * (m_now - mc * d2) / m_now
				va = float(_v[to])
			elif d2 < -1e-9 and mc > 0.0:
				# parked (the barrel stops on the locking block): its momentum goes into the frame
				_to_frame(_proj(pn) * mc * (s_old - ev.y) * va)
				va = float(_v[to])
		var nx := ev.x
		if p.has("range"):
			var r := _range(pn)
			nx = clampf(nx, r.x, r.y)
		_x[pn] = nx
		_v[pn] = ev.y * va


func _stop_clamp(pn: String) -> void:
	var p: Dictionary = def.parts[pn]
	var r := _range(pn)
	var x := float(_x[pn]); var v := float(_v[pn])
	var end := ""
	if x < r.x:
		_x[pn] = r.x
		if v < 0.0:
			end = "min"
	elif x > r.y:
		_x[pn] = r.y
		if v > 0.0:
			end = "max"
	if end == "":
		if x < r.x or x > r.y:
			_v[pn] = 0.0
		return
	var stops: Dictionary = p.get("stops", {})
	var sd: Dictionary = stops.get(end, {})
	var e := def.value(sd.get("restitution", 0.0), deterioration)
	var speed := absf(v)
	if speed <= float(_dv.get(pn, 0.0)) * 1.01:
		_frame_react(pn, -v)
		_v[pn] = 0.0                           # resting contact: the spring holds it on the stop
		return
	var nv := -v * e
	if absf(nv) < float(p.get("rest_speed", 0.01 if p["type"] == "slide" else 2.0)):
		nv = 0.0
	if _held.has(pn) or p["mode"] == "kinematic":
		nv = 0.0
	# the stop is on the frame: the part and the parts it carries give their momentum change to the frame
	_frame_react(pn, nv - v)
	_v[pn] = nv
	var ev_speed := float(p.get("stop_event_speed", 0.05 if p["type"] == "slide" else 20.0))
	if speed >= ev_speed:
		_emit_typed("part_stopped", {"part": pn, "end": end, "speed": speed})
		part_stopped.emit(pn, end, speed)
		_emit_named(String(sd.get("emit", "")), {"part": pn, "speed": speed})


func _latch_clamp(l: Dictionary, prev: Dictionary) -> void:
	var st: Dictionary = _latch[String(l["name"])]
	var pn := String(l["part"])
	var at := def.value(l["at"], deterioration)
	var b := int(l.get("blocks", -1))
	var x := float(_x[pn]); var x0 := float(prev.get(pn, x))
	if bool(st["rearm"]):
		if (b < 0 and x < at - 1e-5) or (b > 0 and x > at + 1e-5):
			st["rearm"] = false
	var clamped := false
	if bool(st["active"]) and not bool(st["rearm"]):
		if b < 0 and x0 >= at - 1e-9 and x < at:
			clamped = true
		elif b > 0 and x0 <= at + 1e-9 and x > at:
			clamped = true
	if clamped:
		_frame_react(pn, -float(_v[pn]))
		_x[pn] = at
		_v[pn] = 0.0
		if not bool(st["holding"]):
			st["holding"] = true
			_emit_typed("latched", {"latch": l["name"], "part": pn, "position": at})
			latched.emit(String(l["name"]), pn, at)
			_emit_named(String(l.get("emit", "")), {"latch": l["name"], "part": pn})
	elif bool(st["holding"]) and absf(x - at) > 1e-6:
		st["holding"] = false                  # moved off the latch the other way (a hand pulled it)


func _latch_logic() -> void:
	for l in def.data.get("latches", []):
		var st: Dictionary = _latch[String(l["name"])]
		var was := bool(st["active"])
		if l.has("active_if"):
			st["active"] = _cond(l["active_if"])
			if was and not bool(st["active"]):
				st["rearm"] = true
		else:
			if was and l.has("release_if") and _cond(l["release_if"]):
				st["active"] = false
				st["rearm"] = true
			elif not was and l.has("engage_if") and _cond(l["engage_if"]):
				st["active"] = true
			elif was and not bool(st["holding"]) and l.has("engage_if") and not _cond(l["engage_if"]):
				st["active"] = false               # its spring drops it (slide stop with a loaded magazine)
		if was and not bool(st["active"]) and bool(st["holding"]):
			st["holding"] = false
			_emit_typed("unlatched", {"latch": l["name"], "part": l["part"]})
			unlatched.emit(String(l["name"]), String(l["part"]))
			_emit_named(String(l.get("emit_release", "")), {"latch": l["name"], "part": l["part"]})
			wake()


func _cycle_check() -> void:
	var cp := String(def.data.get("cycle_part", ""))
	if cp == "" or _cycle_t0 < 0.0:
		return
	var r := _range(cp)
	var x := float(_x[cp])
	if x > r.x + (r.y - r.x) * 0.5:
		_cycle_far = true
	if not _cycle_far:
		return
	var held := false
	for l in def.data.get("latches", []):
		if String(l["part"]) == cp and bool(_latch[String(l["name"])]["holding"]):
			held = true
	if held or (x <= r.x + 1e-9 and absf(float(_v[cp])) < 1e-6):
		last_cycle_time = time - _cycle_t0
		_cycle_t0 = -1.0
		_cycle_far = false
		_emit_typed("cycle_completed", {"seconds": last_cycle_time})
		cycle_completed.emit(last_cycle_time)


# ------------------------------------------------------------------ conditions
func _cond(c) -> bool:
	if c == null:
		return true
	if c is Array:
		for x in c:
			if not _cond(x):
				return false
		return true
	if not c is Dictionary:
		return bool(c)
	var d: Dictionary = c
	if d.has("all") and not _cond(d["all"]):
		return false
	if d.has("any"):
		var ok := false
		for x in d["any"]:
			if _cond(x):
				ok = true
				break
		if not ok:
			return false
	if d.has("not") and _cond(d["not"]):
		return false
	if d.has("input") and bool(_inputs.get(String(d["input"]), false)) != bool(d.get("is", true)):
		return false
	if d.has("flag") and bool(_flags.get(String(d["flag"]), false)) != bool(d.get("is", true)):
		return false
	if d.has("part"):
		var x := float(_x[String(d["part"])])
		if d.has("above") and not x > def.value(d["above"], deterioration):
			return false
		if d.has("below") and not x < def.value(d["below"], deterioration):
			return false
	if d.has("feed"):
		var fn := String(d["feed"])
		if d.has("present") and feed_present(fn) != bool(d["present"]):
			return false
		if d.has("empty") and (feed_count(fn) == 0) != bool(d["empty"]):
			return false
		if d.has("count_at_least") and feed_count(fn) < int(d["count_at_least"]):
			return false
	if d.has("chamber") and chamber_state(String(d["chamber"])) != String(d.get("is", "live")):
		return false
	if d.has("breech") and ((_breech != null) != (String(d["breech"]) == "full")):
		return false
	if d.has("latch"):
		var st: Dictionary = _latch.get(String(d["latch"]), {})
		if d.has("active") and bool(st.get("active", false)) != bool(d["active"]):
			return false
		if d.has("holding") and bool(st.get("holding", false)) != bool(d["holding"]):
			return false
	if d.has("mode") and _mode != String(d["mode"]):
		return false
	if d.has("shots_since_trigger") and shots_since_trigger < int(d["shots_since_trigger"]):
		return false
	return true


# ------------------------------------------------------------------ actions
func _action(a: Dictionary, t: float) -> void:
	match String(a.get("do", "")):
		"fire":
			_fire(String(a.get("chamber", "barrel")), t)
		"extract":
			var cn := String(a.get("chamber", "barrel"))
			var r = _chamber_round(cn)
			if r != null and _breech == null:
				_set_chamber_round(cn, null)
				_breech = r
				_emit_typed("extracted", {"round": r, "chamber": cn}, t)
				extracted.emit(r, cn)
		"eject":
			if _breech != null:
				var r = _breech
				_breech = null
				var ref := String(def.data.get("eject", {}).get("ref_part", ""))
				_eject_round(r, absf(float(_v.get(ref, 0.0))) if ref != "" else 0.0, t)
		"strip":
			var fn := String(a.get("feed", "mag"))
			if _breech == null and feed_present(fn):
				var rs: Array = _feeds[fn]["rounds"]
				if not rs.is_empty():
					_breech = rs.pop_back()
					var n := feed_count(fn)
					_emit_typed("stripped", {"feed": fn, "round": _breech, "count": n}, t)
					stripped.emit(fn, _breech, n)
					_emit_count(fn)
		"chamber":
			var cn := String(a.get("chamber", "barrel"))
			if _breech != null and _chamber_round(cn) == null:
				var r = _breech
				_breech = null
				_set_chamber_round(cn, r)
				_emit_typed("chambered", {"round": r, "chamber": cn}, t)
				chambered.emit(r, cn)
		"set":
			set_flag(String(a["flag"]), bool(a.get("value", true)))
		"emit":
			_emit_named(String(a.get("event", "")), a.get("data", {}), t)
		"detach":
			detach_feed(String(a.get("feed", "mag")))
		"eject_all":
			eject_all(String(a.get("feed", "cylinder")), bool(a.get("spent_only", false)))
		"impulse":
			apply_impulse(String(a["part"]), def.value(a["value"], deterioration))
		_:
			push_warning("FpMechanism %s: unknown action %s" % [def.name, a])


func _fire(cn: String, t: float) -> void:
	var r = _chamber_round(cn)
	if r == null or r["kind"] != "live":
		_emit_typed("dry_fired", {"chamber": cn}, t)
		dry_fired.emit(cn)
		return
	r["kind"] = "spent"
	shots += 1
	shots_since_trigger += 1
	var smp := shot_sample(shots)
	last_sample = smp
	var shot: Dictionary = def.data.get("shot", {})
	var total := 0.0
	for imp in shot.get("impulses", []):
		var j := def.value(imp["value"], deterioration) * float(smp.get("gas", 1.0))
		total += j
		apply_impulse(String(imp["part"]), j * signf(float(imp.get("dir", 1))))
	var fi := def.value(shot.get("frame_impulse", 0.0), deterioration) * float(smp.get("gas", 1.0))
	if fi != 0.0:
		# guns without a recoiling slide group (revolver, pump): the recoil goes straight into the frame
		_to_frame(fi)
		_ext += fi
	if not shot.get("impulses", []).is_empty() or def.data.has("cycle_part"):
		_cycle_t0 = t
		_cycle_far = false
	if frame_free():
		_fw_on = true
		_fw_t0 = t
		_fw_vmax = 0.0
		_fw_shot = shots
	var data := {"shot": shots, "round": r, "chamber": cn, "impulse": total, "sample": smp}
	_emit_typed("fired", data, t)
	fired.emit(shots, r, cn, total, smp)


## The seeded random sample of shot `k` (1-based): factors around 1 with the definition's spreads (blended by
## deterioration). Same seed + same k = same sample, whatever happened before.
func shot_sample(k: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([random_seed, k])
	var sp: Dictionary = def.data.get("shot", {}).get("spreads", {})
	var out := {"shot": k}
	for key in ["gas", "friction", "spring", "eject_speed", "recoil"]:
		var s := def.value(sp.get(key, 0.0), deterioration)
		out[key] = 1.0 + s * clampf(rng.randfn(0.0, 1.0), -2.5, 2.5)
	var hs := def.value(sp.get("hand_m", 0.0), deterioration)
	out["hand"] = Vector3(rng.randfn(0.0, hs), rng.randfn(0.0, hs), rng.randfn(0.0, hs))
	out["recoil_impulse"] = def.value(def.data.get("shot", {}).get("recoil", 0.0), deterioration) * float(out["recoil"])
	out["flash"] = rng.randi_range(0, maxi(int(def.data.get("shot", {}).get("flash_variants", 1)) - 1, 0))
	return out


func _eject_round(r: Dictionary, ref_speed: float, t: float = -1.0) -> void:
	var ej: Dictionary = def.data.get("eject", {})
	var dir := def.axis_vec(ej.get("dir", [1, 0, 0])).normalized()
	var sp := def.value(ej.get("speed", 0.0), deterioration)
	var scale := 1.0
	if float(ej.get("ref_speed", 0.0)) > 0.0:
		scale = clampf(ref_speed / float(ej["ref_speed"]), float(ej.get("min_scale", 0.1)), float(ej.get("max_scale", 1.3)))
	var sd := deg_to_rad(def.value(ej.get("spread_deg", 0.0), deterioration))
	var a1 := clampf(_eject_rng.randfn(0.0, 1.0), -2.5, 2.5) * sd
	var a2 := clampf(_eject_rng.randfn(0.0, 1.0), -2.5, 2.5) * sd
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	dir = dir.rotated(up, a1).rotated(side, a2)
	var vs := def.value(ej.get("speed_spread", 0.0), deterioration)
	var speed := sp * scale * (1.0 + vs * clampf(_eject_rng.randfn(0.0, 1.0), -2.5, 2.5))
	var vel := dir * speed
	var spent := String(r["kind"]) == "spent"
	_emit_typed("ejected", {"round": r, "spent": spent, "velocity": vel}, t)
	ejected.emit(r, spent, vel)


func _feed_def(feed: String) -> Dictionary:
	return def.data.get("feeds", {}).get(feed, {})


func _chamber_round(cn: String):
	if _chambers.has(cn):
		return _chambers[cn]
	if _feeds.has(cn) and _feeds[cn]["type"] == "cylinder":
		return _feeds[cn]["rounds"][feed_index(cn)]
	return null


func _set_chamber_round(cn: String, r) -> void:
	if _chambers.has(cn):
		_chambers[cn] = r
	elif _feeds.has(cn) and _feeds[cn]["type"] == "cylinder":
		_feeds[cn]["rounds"][feed_index(cn)] = r


func _emit_count(feed: String) -> void:
	var n := feed_count(feed)
	_emit_typed("count_changed", {"feed": feed, "count": n})
	count_changed.emit(feed, n)


# ------------------------------------------------------------------ event plumbing
func _emit_typed(n: String, data: Dictionary, t: float = -1.0) -> void:
	_log(n, data, t)
	_bus(StringName(n), data)


func _emit_named(n: String, data: Dictionary, t: float = -1.0) -> void:
	if n == "":
		return
	_log(n, data, t)
	mechanism_event.emit(n, data)
	_bus(StringName(n), data)


func _log(n: String, data: Dictionary, t: float) -> void:
	if t < 0.0:
		t = _t_evt if _t_evt >= 0.0 else time
	event_log.append({"t": t, "name": n, "data": data})
	if event_log.size() > 512:
		event_log.remove_at(0)


## The psx event bus (autoload PsxEvents / class PsxEventBus) when the project has one; else nothing.
func _bus(n: StringName, data: Dictionary) -> void:
	if not is_inside_tree():
		return
	var b := get_tree().root.get_node_or_null(^"PsxEvents")
	if b != null and b.has_method("_send"):
		b.call("_send", n, self, data)
		return
	if not _bus_looked:
		_bus_looked = true
		for c in ProjectSettings.get_global_class_list():
			if String(c["class"]) == "PsxEventBus":
				_bus_script = load(String(c["path"]))
	if _bus_script != null:
		_bus_script.call("send", n, self, data)


## Events of the log named `n` (tests).
func find_events(n: String) -> Array:
	return event_log.filter(func(e): return e["name"] == n)


# ------------------------------------------------------------------ frame and hand (G1b)
## True when the frame recoils in the hand: the definition has a "frame" block and not "fixed_frame": true.
## Otherwise the frame is fixed to the world (a gun in a vice; every definition without a frame block).
func frame_free() -> bool:
	return def != null and def.data.has("frame") and not bool(def.data.get("fixed_frame", false))


## Frame displacement along the recoil axis (m, + = to the rear) and velocity (m/s), item space. 0 for a fixed frame.
func frame_position() -> float:
	return _fx


func frame_velocity() -> float:
	return _fv


## The recoil axis (Godot item space, unit vector, toward the rear).
func frame_axis() -> Vector3:
	return _faxis


## The force of the hand (or arm) on the frame now (N, + = to the rear): -hand_k x - hand_c v.
func frame_hand_force() -> float:
	if not frame_free():
		return 0.0
	var fr: Dictionary = def.data["frame"]
	return -def.value(fr.get("hand_k", 0.0), deterioration) * _fx - def.value(fr.get("hand_c", 0.0), deterioration) * _fv


## Mass that recoils with the frame: frame + hand_mass + round_mass x the rounds in the gun + coupled parts parked on
## the frame (the barrel after unlock).
func _frame_mass() -> float:
	var fr: Dictionary = def.data.get("frame", {})
	var m := def.value(fr.get("mass", 1.0), deterioration) + def.value(fr.get("hand_mass", 0.0), deterioration)
	var rm := def.value(fr.get("round_mass", 0.0), deterioration)
	if rm > 0.0:
		var n := 0
		for f in _feeds:
			if bool(_feeds[f]["present"]):
				for r in _feeds[f]["rounds"]:
					if r != null:
						n += 1
		for c in _chambers:
			if _chambers[c] != null:
				n += 1
		if _breech != null:
			n += 1
		m += rm * n
	for pn in def.part_order:
		var p: Dictionary = def.parts[pn]
		if p["mode"] == "coupled" and p["type"] == "slide" and _coupled_cond(pn) and String(p["coupled"].get("kind", "cam")) == "cam":
			var s := float(_slope.get(pn, 0.0))
			m += def.value(p.get("mass", 0.0), deterioration) * maxf(0.0, 1.0 - s * s)
	return maxf(m, 1e-6)


## Projection of a slide part's axis on the recoil axis (rotate parts: 0).
func _proj(pn: String) -> float:
	var p: Dictionary = def.parts[pn]
	if p["type"] != "slide":
		return 0.0
	return (p["axis_g"] as Vector3).dot(_faxis)


## Mass of the relative motion (slide against a free frame): m M / (M + m p^2); m for a fixed frame.
func _reduced(m: float, pp: float) -> float:
	if not frame_free() or pp == 0.0:
		return m
	var fm := _frame_mass()
	return m * fm / (fm + m * pp * pp)


## A stop, latch or resting contact changed a part's relative velocity by dv: the frame takes the opposite impulse.
func _frame_react(pn: String, dv: float) -> void:
	var p: Dictionary = def.parts[pn]
	if dv == 0.0 or p["mode"] == "kinematic" or _held.has(pn) or (p["mode"] == "coupled" and _coupled_cond(pn)):
		return
	var pp := _proj(pn)
	if pp == 0.0:
		return
	var mr := float(_mr_last.get(pn, _reduced(_mass_eff(pn), pp)))
	_to_frame(-pp * mr * dv, pn)


## An impulse into the frame along the recoil axis: a free frame moves (every other moving slide part keeps its
## absolute speed, so its speed relative to the frame drops), a fixed frame passes it to the world.
func _to_frame(imp: float, except: String = "") -> void:
	if frame_free():
		var dV := imp / _frame_mass()
		_fv += dV
		for pn in def.part_order:
			var p: Dictionary = def.parts[pn]
			if pn == except or p["mode"] == "kinematic" or _held.has(pn) or (p["mode"] == "coupled" and _coupled_cond(pn)):
				continue
			_v[pn] = float(_v[pn]) - _proj(pn) * dV
	else:
		_support -= imp


func _frame_watch() -> void:
	if not _fw_on:
		return
	_fw_vmax = maxf(_fw_vmax, _fv)
	if _fw_vmax > 0.01 and _fv <= 0.0:
		_fw_on = false
		last_frame_recoil = {"shot": _fw_shot, "displacement": _fx, "velocity": _fw_vmax, "seconds": time - _fw_t0}
		_emit_typed("frame_recoiled", last_frame_recoil)
		frame_recoiled.emit(_fw_shot, _fx, _fw_vmax, time - _fw_t0)


## Momentum of the gun along the recoil axis (N s, + = to the rear): frame (+ hand mass + rounds) and every slide
## part with a mass (absolute velocity = frame velocity + its relative velocity along the axis).
func momentum() -> float:
	var V := _fv if frame_free() else 0.0
	var P := 0.0
	if frame_free():
		var fr: Dictionary = def.data["frame"]
		var base := _frame_mass()
		for pn in def.part_order:
			var p: Dictionary = def.parts[pn]
			if p["mode"] == "coupled" and p["type"] == "slide" and _coupled_cond(pn) and String(p["coupled"].get("kind", "cam")) == "cam":
				base -= def.value(p.get("mass", 0.0), deterioration) * maxf(0.0, 1.0 - pow(float(_slope.get(pn, 0.0)), 2.0))
		P += base * V
	for pn in def.part_order:
		var p: Dictionary = def.parts[pn]
		if p["type"] != "slide" or p["mode"] == "kinematic" or not p.has("mass"):
			continue
		P += def.value(p["mass"], deterioration) * (V + _proj(pn) * float(_v[pn]))
	return P


## Impulse the world gave the gun since reset_state (N s along the recoil axis): the hand, or the vice.
## Momentum check: momentum() = external_impulse() + support_impulse().
func support_impulse() -> float:
	return _support


## External impulses on the parts since reset_state (the gas of each shot), N s along the recoil axis.
func external_impulse() -> float:
	return _ext
