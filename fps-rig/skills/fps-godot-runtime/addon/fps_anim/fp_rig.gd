class_name FpRig
extends Node
## Godot 4.6 runtime layer for an fps-rig bundle (<item>_fp.glb instanced in your player).
## Add as a child of the bundle root. It:
##  - creates IK target / pole markers and feeds them through FpSocketModifier3D,
##  - drives procedural sway / bob / recoil / landing / ADS with SecondOrderDynamics (f, zeta, r),
##  - blends IK influence per hand from clip events (mode C: CORRECT or DRIVEN per item),
##  - exposes Performance monitors under fps_anim/<name>/...
## Call the input methods from your player controller every frame.

enum IkMode { CORRECT, DRIVEN }

## Emitted on every footstep of the distance-driven bob (audio, camera, impacts).
signal footstep(side: int)
## Emitted when a stage sequence finishes (or is interrupted: completed = false).
signal sequence_finished(completed: bool)

@export var arms_skeleton: Skeleton3D
@export var item_skeleton: Skeleton3D
## The BoneAttachment3D on weapon_socket that holds the item (Godot creates it on import).
@export var socket_attachment: BoneAttachment3D
@export var socket_modifier: FpSocketModifier3D
## Rosen hybrid: holds are poses (FpPoseModifier3D), actions are baked stage clips.
@export var pose_modifier: FpPoseModifier3D
@export var animation_player: AnimationPlayer
@export var item_name: String = "pistol"
@export var default_hold: String = "idle"
## TwoBoneIK3D / CopyTransformModifier3D nodes per side (children of arms_skeleton).
@export var ik_L: SkeletonModifier3D
@export var ik_R: SkeletonModifier3D
@export var hand_rot_L: SkeletonModifier3D
@export var hand_rot_R: SkeletonModifier3D
@export var ik_mode: IkMode = IkMode.CORRECT
@export_file("*.json") var presets_path: String = "res://addons/fps_anim/fp_presets.json"
@export var archetype: String = "pistol"
## ik_* bone names on the item the hands use by default.
@export var grip_L: StringName = &"ik_grip_L"
@export var grip_R: StringName = &"ik_grip_R"
@export var sight_bone: StringName = &"ik_sight"
@export var ads_distance: float = 0.12

var P: Dictionary = {}           # resolved presets for this archetype
var _sod: Dictionary = {}        # name -> SecondOrderDynamics
var _look := Vector2.ZERO
var _vel := Vector3.ZERO
var _grounded := true
var _was_grounded := true
var _land_impulse := 0.0
var _ads := false
var _recoil_pos := Vector3.ZERO
var _recoil_rot := Vector3.ZERO
var _bob_phase := 0.0
var _ik_on := {"L": 1.0, "R": 1.0}
var _scale := {}                 # gameplay modulation: name -> {f, zeta, r multipliers}
var _markers := {}
var _last_us := 0
var _monitor_ids: Array[StringName] = []
var _hold := "idle"
var _hold_w := {}               # pose name -> SecondOrderDynamics (weight)
var _clip_active := false
var _queue: Array = []
var _last_step := 0


func _ready() -> void:
	_load_presets()
	_make_markers()
	if ik_mode == IkMode.DRIVEN:
		_ik_on = {"L": 1.0, "R": 1.0}
	var root := get_parent()
	if root and root.has_signal("fps_event"):
		root.fps_event.connect(_on_fps_event)
	_setup_poses()
	_register_monitors()


func _exit_tree() -> void:
	for id in _monitor_ids:
		if Performance.has_custom_monitor(id):
			Performance.remove_custom_monitor(id)


# ------------------------------------------------------------------ inputs (call every frame)
func set_look_delta(radians: Vector2) -> void: _look = radians
func set_move_velocity(local_velocity: Vector3) -> void: _vel = local_velocity
func set_grounded(on_ground: bool) -> void: _grounded = on_ground
func set_ads(aiming: bool) -> void: _ads = aiming
## Kick in view space: pos metres (z = toward camera), rot degrees (x = muzzle up).
func add_recoil(kick_pos: Vector3, kick_rot_deg: Vector3) -> void:
	var k: float = P.get("recoil_scale", 1.0)
	_recoil_pos += kick_pos * k
	_recoil_rot += Vector3(deg_to_rad(kick_rot_deg.x), deg_to_rad(kick_rot_deg.y), deg_to_rad(kick_rot_deg.z)) * k
## Named impact from fp_presets "impacts" (footstep, mag_attach, mag_detach, melee_hit, land_hard...).
## Same spring as recoil (Rosen: one rotational spring accents every sudden event).
func impact(impact_name: String, scale: float = 1.0) -> void:
	var c: Dictionary = P.get("impacts", {}).get(impact_name, {})
	if c.is_empty():
		return
	var pp: Array = c.get("pos", [0, 0, 0])
	var rr: Array = c.get("rot", [0, 0, 0])
	add_recoil(Vector3(pp[0], pp[1], pp[2]) * scale, Vector3(rr[0], rr[1], rr[2]) * scale)


# ------------------------------------------------------------------ holds + stage clips (hybrid)
## Switch the spring-blended hold pose: idle, ads, sprint, crouch, low_ready... (poses that exist).
func set_hold(hold_name: String) -> void:
	if _hold_w.has(hold_name):
		_hold = hold_name

## Play baked stage clips in order, e.g. ["reload_mag_out", "reload_mag_in", "reload_chamber"].
## Variants: if "<item>_<stage>_a/_b/..." exist and `vary` is true, one is picked at random.
## Interruptible at any time (interrupt()); the hold pose springs back in after the last stage.
func play_sequence(stages: Array, vary: bool = true) -> void:
	_queue = []
	for st in stages:
		_queue.append(_pick_variant(String(st), vary))
	_next_stage()

func interrupt() -> void:
	_queue.clear()
	if animation_player and _clip_active:
		animation_player.pause()
	_clip_active = false
	sequence_finished.emit(false)

func is_playing_sequence() -> bool:
	return _clip_active
## Gameplay state modulation (t3ssel8r): e.g. set_modulation("exhausted", 0.6, 0.8, 1.0)
func set_modulation(state: String, f_mul: float, zeta_mul: float, r_mul: float) -> void:
	_scale[state] = Vector3(f_mul, zeta_mul, r_mul)
	_apply_params()
## Named states from fp_presets.json "states" (exhausted, injured, focused, panicked...).
func set_state(state: String, on: bool = true) -> void:
	var all = JSON.parse_string(FileAccess.get_file_as_string(presets_path)) if FileAccess.file_exists(presets_path) else {}
	var m = all.get("states", {}).get(state, null)
	if m == null:
		push_warning("FpRig: unknown state %s" % state)
		return
	if on:
		set_modulation(state, m[0], m[1], m[2])
	else:
		clear_modulation(state)
func clear_modulation(state: String) -> void:
	_scale.erase(state)
	_apply_params()


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	if socket_modifier == null:
		return
	var s: float = 1.0 - 0.75 * float(_sod_v("ads", 0.0))  # procedural motion shrinks while aiming

	# sway: item lags behind the look direction
	var sway_cfg: Dictionary = P.get("sway", {})
	var sway_in := Vector3(-_look.x * sway_cfg.get("pos_gain", 0.02), _look.y * sway_cfg.get("pos_gain", 0.02), 0.0)
	var sway_rot_in := Vector3(_look.y * sway_cfg.get("rot_gain", 0.6), _look.x * sway_cfg.get("rot_gain", 0.6), -_look.x * sway_cfg.get("roll_gain", 0.4))
	var sway_p: Vector3 = _sod["sway_pos"].update(delta, sway_in)
	var sway_r: Vector3 = _sod["sway_rot"].update(delta, sway_rot_in)

	# bob: phase from horizontal speed, amplitude through SOD so start/stop has inertia
	var bob_cfg: Dictionary = P.get("bob", {})
	var speed := Vector2(_vel.x, _vel.z).length()
	var speed01 := clampf(speed / bob_cfg.get("ref_speed", 5.0), 0.0, 1.5) if _grounded else 0.0
	_bob_phase += delta * TAU * bob_cfg.get("steps_per_m", 0.45) * speed * 0.5
	var amp: Vector3 = Vector3(bob_cfg.get("amp_x", 0.008), bob_cfg.get("amp_y", 0.006), 0.0) * speed01
	var bob_in := Vector3(sin(_bob_phase) * amp.x, -absf(cos(_bob_phase)) * amp.y, 0.0)
	var bob: Vector3 = _sod["bob"].update(delta, bob_in)
	var step := int(floor(_bob_phase / PI))
	if step != _last_step and speed01 > 0.05:
		_last_step = step
		footstep.emit(step % 2)
		impact("footstep", speed01)

	# landing dip: impulse on touchdown
	if _grounded and not _was_grounded:
		_land_impulse = P.get("landing", {}).get("dip", 0.03)
	_was_grounded = _grounded
	var land: float = _sod["landing"].update(delta, -_land_impulse)
	_land_impulse = 0.0

	# recoil: impulse for one frame, the SOD turns it into kick + settle
	var rec_p: Vector3 = _sod["recoil_pos"].update(delta, _recoil_pos)
	var rec_r: Vector3 = _sod["recoil_rot"].update(delta, _recoil_rot)
	_recoil_pos = Vector3.ZERO
	_recoil_rot = Vector3.ZERO

	socket_modifier.offset_pos = (sway_p + bob) * s + Vector3(0, land, 0) + rec_p
	socket_modifier.offset_rot = sway_r * s + rec_r

	# ADS (the modifier does the geometry with this frame's pose)
	socket_modifier.ads_weight = clampf(_sod["ads"].update(delta, 1.0 if _ads else 0.0), 0.0, 1.0)
	socket_modifier.ads_distance = ads_distance

	# IK influence per hand
	for side in ["L", "R"]:
		var w: float = _sod["ik_" + side].update(delta, _ik_on[side])
		var ik: SkeletonModifier3D = ik_L if side == "L" else ik_R
		var hr: SkeletonModifier3D = hand_rot_L if side == "L" else hand_rot_R
		if ik: ik.influence = clampf(w, 0.0, 1.0)
		if hr: hr.influence = clampf(w, 0.0, 1.0)
	# holds: pose weights + pose modifier influence (fades out while a stage clip plays)
	if pose_modifier:
		for n in _hold_w:
			pose_modifier.weights[n] = maxf(_hold_w[n].update(delta, 1.0 if n == _hold else 0.0), 0.0)
		pose_modifier.influence = clampf(_sod["hold_blend"].update(delta, 0.0 if _clip_active else 1.0), 0.0, 1.0)
	_last_us = Time.get_ticks_usec() - t0


func _sod_v(key: String, default):
	return _sod[key].y if _sod.has(key) else default


func _item_rel() -> Transform3D:
	# item skeleton relative to the socket bone (constant: set by the export)
	if socket_attachment == null or item_skeleton == null:
		return Transform3D.IDENTITY
	return socket_attachment.global_transform.affine_inverse() * item_skeleton.global_transform


# ------------------------------------------------------------------ markers
func _make_markers() -> void:
	var rel := _item_rel()
	var list: Array = []
	for side in ["L", "R"]:
		# reuse markers placed in the editor (the IK nodes' settings point at them), else create
		var t: Node3D = get_node_or_null("IK_Target_" + side)
		if t == null:
			t = Marker3D.new(); t.name = "IK_Target_" + side; add_child(t)
		var p: Node3D = get_node_or_null("IK_Pole_" + side)
		if p == null:
			p = Marker3D.new(); p.name = "IK_Pole_" + side; add_child(p)
		t.top_level = true
		p.top_level = true
		_markers["target_" + side] = t
		_markers["pole_" + side] = p
		var grip: StringName = grip_L if side == "L" else grip_R
		if item_skeleton and item_skeleton.find_bone(grip) >= 0:
			list.append({"marker": t, "skeleton": item_skeleton, "bone": item_skeleton.find_bone(grip), "rel": rel, "from_item": true})
		var pole_i := arms_skeleton.find_bone("ik_pole_" + side) if arms_skeleton else -1
		if pole_i >= 0:
			list.append({"marker": p, "skeleton": arms_skeleton, "bone": pole_i, "rel": Transform3D.IDENTITY, "from_item": false})
	if socket_modifier:
		socket_modifier.markers = list
		if item_skeleton and item_skeleton.find_bone(sight_bone) >= 0:
			socket_modifier.sight = {"skeleton": item_skeleton, "bone": item_skeleton.find_bone(sight_bone), "rel": rel}


## Point a hand's IK target at another ik_* bone on the item (e.g. "ik_mag_grip"), or "off"/"on".
func set_hand_target(side: String, what: String) -> void:
	if what == "off":
		_ik_on[side] = 0.0
		return
	if what == "on":
		_ik_on[side] = 1.0
		return
	var bi := item_skeleton.find_bone(what)
	if bi < 0:
		push_warning("FpRig: item has no bone %s" % what)
		return
	for m in socket_modifier.markers:
		if m.marker == _markers["target_" + side]:
			m.bone = bi
	_ik_on[side] = 1.0


func _on_fps_event(evt: String) -> void:
	# clip events: "ik_L=off", "ik_R=on", "ik_L=ik_mag_grip"
	if evt.begins_with("ik_") and evt.contains("="):
		var side := evt.substr(3, 1)
		set_hand_target(side, evt.get_slice("=", 1))
		return
	# any event with an entry in fp_presets "impacts" kicks the impact spring (mag_attach, ...)
	if P.get("impacts", {}).has(evt):
		impact(evt)


func _setup_poses() -> void:
	if pose_modifier == null or arms_skeleton == null:
		return
	if animation_player:
		pose_modifier.animation_player = animation_player
		animation_player.animation_finished.connect(_on_clip_finished)
	pose_modifier.item_name = item_name
	var names: Array = pose_modifier.build_library(arms_skeleton)
	var fzr := _fzr("hold_blend")
	for n in names:
		_hold_w[n] = SecondOrderDynamics.new(fzr[0], fzr[1], fzr[2], 1.0 if n == default_hold else 0.0)
	_hold = default_hold if _hold_w.has(default_hold) else (names[0] if names.size() > 0 else "")


func _pick_variant(stage: String, vary: bool) -> String:
	var base := item_name + "_" + stage
	if not vary or animation_player == null:
		return base
	var options: Array = []
	for suffix in ["", "_a", "_b", "_c", "_d"]:
		if animation_player.has_animation(base + suffix):
			options.append(base + suffix)
	return options.pick_random() if options.size() > 0 else base


func _next_stage() -> void:
	if _queue.is_empty() or animation_player == null:
		var was := _clip_active
		_clip_active = false
		if was:
			sequence_finished.emit(true)
		return
	var clip: String = _queue.pop_front()
	if not animation_player.has_animation(clip):
		push_warning("FpRig: missing stage clip %s" % clip)
		_next_stage()
		return
	_clip_active = true
	animation_player.play(clip)


func _on_clip_finished(_anim_name: StringName) -> void:
	if _clip_active:
		_next_stage()


# ------------------------------------------------------------------ presets
func _load_presets() -> void:
	var all = JSON.parse_string(FileAccess.get_file_as_string(presets_path)) if FileAccess.file_exists(presets_path) else null
	if all == null:
		push_warning("FpRig: presets not found at %s, using defaults" % presets_path)
		all = {"default": {}}
	P = (all.get("default", {}) as Dictionary).duplicate(true)
	var over: Dictionary = all.get("archetypes", {}).get(archetype, {})
	for k in over:
		if P.has(k) and P[k] is Dictionary and over[k] is Dictionary:
			P[k].merge(over[k], true)
		else:
			P[k] = over[k]
	var defaults := {
		"sway_pos": [Vector3.ZERO], "sway_rot": [Vector3.ZERO], "bob": [Vector3.ZERO],
		"landing": [0.0], "recoil_pos": [Vector3.ZERO], "recoil_rot": [Vector3.ZERO],
		"ads": [0.0], "ik_L": [1.0], "ik_R": [1.0], "hold_blend": [1.0]}
	for n in defaults:
		var key: String = "ik_blend" if str(n).begins_with("ik_") else str(n)
		var fzr: Array = _fzr(key)
		var method := SecondOrderDynamics.Method.POLE_ZERO if P.get(key, {}).get("method", "clamp") == "pzm" else SecondOrderDynamics.Method.CLAMP
		_sod[n] = SecondOrderDynamics.new(fzr[0], fzr[1], fzr[2], defaults[n][0], method)


func _fzr(key: String) -> Array:
	var c: Dictionary = P.get(key, {})
	return [float(c.get("f", 4.0)), float(c.get("zeta", 0.7)), float(c.get("r", 0.0))]


func _apply_params() -> void:
	for n in _sod:
		var key: String = "ik_blend" if str(n).begins_with("ik_") else str(n)
		var fzr: Array = _fzr(key)
		var m := Vector3.ONE
		for st in _scale:
			m *= _scale[st]
		_sod[n].set_params(fzr[0] * m.x, fzr[1] * m.y, fzr[2] * m.z)


# ------------------------------------------------------------------ performance monitors
func _register_monitors() -> void:
	var base := "fps_anim/%s/" % str(get_parent().name)
	var defs := {
		base + "rig_us": func(): return _last_us,
		base + "socket_modifier_us": func(): return socket_modifier.last_us if socket_modifier else 0,
		base + "pose_modifier_us": func(): return pose_modifier.last_us if pose_modifier else 0,
		"fps_anim/sod_updates_total": func(): return SecondOrderDynamics.total_updates,
	}
	for id in defs:
		if not Performance.has_custom_monitor(id):
			Performance.add_custom_monitor(id, defs[id])
			_monitor_ids.append(StringName(id))
