class_name PsxSoftCap
extends PsxProp
## Soft prop, preset "cap" (psx-pipeline:soft-body, agreed with the user 2026-12-04): unstructured caps and soft
## hats. The same method as PsxSoftBag: a normal rigid body, and only the crown deforms, in the vertex shader
## (psx_soft.gdshaderinc, soft_dims.y = 1). No SoftBody3D. The brim, strap and buckle never bend.
## UV2 (Blender UV map "soft"): u = crown height weight (0 at the band, 1 at the apex), v = crown mask.
## - Dent: a hit dents the crown along the hit (dent_max, full at dent_full_speed) and springs back. Pickup: none.
## - Wobble: the crown top sways (<= wobble_max_m) behind movement, turning, landing, holding and brushing past.
## - Squash: the weight resting on the crown flattens it (squash_start_kg .. squash_full_kg -> squash_full of the
##   crown height) and it springs back when the weight goes. The player standing on it counts as full weight
##   (stood_on(), called by PsxPlayer). The crown's collision hull flattens with it, so a prop on top sinks.
## - Crush: a hit faster than crush_min_speed crushes the crown for good (adds up to crush_max); it pops out on
##   pickup.
## - Held: the standard prop hold, upright, logo (front, Blender -Y = Godot +Z) towards the player.
## Collision: the crown is a convex hull of the crown vertices (its height follows the squash); the brim is the
## fixed box from the glTF extras psx_collision_brim* (PsxProp adds it as "Collision_brim").
## Every number is in the preset (PsxSoftCapPreset, res://psx/presets/soft_cap.tres, live).
## Idle caps turn their physics process off (a cap with a weight on it keeps its squash while asleep).

const DEFAULT_PRESET := "res://psx/presets/soft_cap.tres"
const DENT_MIN_SPEED := 0.8        ## below this change of velocity (m/s), no dent
const LOAD_HOLD_S := 0.25          ## the measured load is held this long (a prop sinking with the crown loses contact briefly)
const STOOD_S := 0.2               ## the player counts as standing on the cap this long after the last stood_on()

## How soft this cap is. Empty: res://psx/presets/soft_cap.tres (shared, live-reloaded, blended by deterioration).
@export var preset: PsxSoftCapPreset
## Seed of the landing wobble direction (0 = random).
@export var wobble_seed: int = 0

var held := false
var _mi: MeshInstance3D
var _rel := Transform3D.IDENTITY   ## the mesh's transform in body space
var _top := 0.1                    ## crown top (mesh y)
var _band := 0.0                   ## top of the band ring (mesh y): weight 0 below
var _crown_shape: CollisionShape3D
var _hull: ConvexPolygonShape3D
var _hull_base := PackedVector3Array()
var _hull_s := 0.0
# state
var _dent := 0.0
var _dent_v := 0.0
var _dent_dir := Vector3.UP
var _crush := Vector3.ZERO         ## lasting crush: direction * amount (mesh space)
var _pop_rate := 0.0               ## > 0 while the crush pops out (amount per second)
var squash := 0.0                  ## current squash (fraction of the crown height)
var load_kg := 0.0                 ## the weight on the crown (held over LOAD_HOLD_S)
var _load_t := -10.0
var _awake_until := -10.0          ## after a weight moved: stay awake until its contacts are measured again
var _stood_t := -10.0
var _w := Vector2.ZERO             ## wobble of the crown top (mesh x, z; metres)
var _wv := Vector2.ZERO
var _prev_top_w := Vector3.ZERO
var _prev_top_v := Vector3.ZERO
var _prev_v := Vector3.ZERO
var _track := false                ## _prev_* valid
var _brush_t := -10.0
var _rng := RandomNumberGenerator.new()
var _on_top := {}                  ## the free bodies lying on the crown at the last measure


func build() -> void:
	super.build()
	add_to_group(PsxSoftBag.GROUP)          # the player brushes past every soft prop in this group
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxSoftCapPreset
	if preset == null:
		preset = PsxSoftCapPreset.new()
	if wobble_seed != 0:
		_rng.seed = wobble_seed
	else:
		_rng.randomize()
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		_mi = m as MeshInstance3D
		break
	if _mi == null:
		return
	# the shader deform needs the atlas shader (the cap is not a family: one cell, offset 0)
	if PsxProp.family_meta(visual).is_empty():
		PsxProp.use_atlas_materials(visual, lighting)
	var n: Node = _mi
	while n != null and n != self:
		if n is Node3D:
			_rel = (n as Node3D).transform * _rel
		n = n.get_parent()
	_read_crown()
	# the crown collision: a convex hull of the crown vertices instead of the extras' box
	for ch in get_children():
		if ch is CollisionShape3D and not String(ch.name).begins_with("Collision_"):
			_crown_shape = ch as CollisionShape3D
			break
	if _crown_shape != null and _hull_base.size() >= 4:
		_hull = ConvexPolygonShape3D.new()
		_hull.points = _hull_base
		_crown_shape.shape = _hull
		_crown_shape.transform = _rel
	_mi.set_instance_shader_parameter("soft_dims", Vector4(_top, 1.0, _band, 0.0))
	_apply()
	contact_monitor = true
	max_contacts_reported = 16
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC    # a frozen cap reports hits (knock_speed)
	body_entered.connect(_on_body_entered)
	sleeping_state_changed.connect(func() -> void:
		if not sleeping:
			_wake())
	set_physics_process(true)


## Crown vertices (UV2: mask = 1 - v after the glTF V flip, weight u): the hull points, the band top and the crown top.
func _read_crown() -> void:
	var arr := _mi.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv2 = arr[Mesh.ARRAY_TEX_UV2]
	if uv2 == null or (uv2 as PackedVector2Array).size() != vs.size():
		push_warning("PsxSoftCap %s: the mesh has no UV2 'soft' map: nothing deforms" % name)
		_top = _mi.mesh.get_aabb().end.y
		return
	var top := -INF
	var band := -INF
	var seen := {}
	for i in vs.size():
		var w: Vector2 = uv2[i]
		if 1.0 - w.y < 0.5:
			continue
		top = maxf(top, vs[i].y)
		if w.x <= 0.001:
			band = maxf(band, vs[i].y)
		var key := Vector3i((vs[i] * 1000.0).round())
		if not seen.has(key):
			seen[key] = true
			_hull_base.append(vs[i])
	_top = top if top > -INF else _mi.mesh.get_aabb().end.y
	_band = band if band > -INF else 0.0


## Crown height (mesh y of the top above the opening), for tests and level code.
func crown_height() -> float:
	return _top


## The current top of the crown collision hull (mesh y): follows the squash.
func crown_collision_top() -> float:
	var t := -INF
	if _hull == null:
		return _top
	for p in _hull.points:
		t = maxf(t, p.y)
	return t


## Physics time in seconds (frames / tick rate): the same in headless tests and in the game.
static func now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


func _wake() -> void:
	set_physics_process(true)


## A body that lay on the crown woke or left: wake the cap body too (its sleeping contacts are stale) and measure.
func _weight_moved() -> void:
	if not is_inside_tree():
		return
	set_deferred("sleeping", false)
	_awake_until = PsxSoftCap.now() + LOAD_HOLD_S + 0.1
	_wake()


func on_pickup() -> void:
	held = true
	_track = false
	var a := _crush.length()
	_pop_rate = a / maxf(0.05, preset.f("crush_pop_s")) if a > 0.0 else 0.0
	_wake()


func on_drop(_impulse: Vector3 = Vector3.ZERO) -> void:
	held = false
	_wake()


## The player stands on the cap (PsxPlayer calls this for its floor collider): full weight on the crown.
func stood_on(_by: Node = null) -> void:
	_stood_t = PsxSoftCap.now()
	_wake()


## The player brushed past: shake the crown without moving the cap (frozen caps too).
func brush(push: Vector3) -> void:
	var t_now := PsxSoftCap.now()
	if t_now - _brush_t < 0.4 or _mi == null:
		return
	_brush_t = t_now
	var l := _mi.global_basis.inverse() * push.normalized()
	_wv += Vector2(l.x, l.z) * 0.15 * preset.f("brush_strength")
	_wake()


## A hit: dent along the change of velocity (world), scaled by its size; faster than crush_min_speed, also crush.
func impact(dv: Vector3) -> void:
	var s := dv.length()
	if s < DENT_MIN_SPEED or _mi == null:
		return
	var d := (_mi.global_basis.inverse() * dv).normalized()
	_dent_dir = d
	_dent = maxf(_dent, clampf(s / preset.f("dent_full_speed"), 0.0, 1.0) * preset.f("dent_max"))
	_dent_v = 0.0
	var cmin := preset.f("crush_min_speed")
	if s > cmin:
		var cmax := preset.f("crush_max")
		var add := clampf((s - cmin) / maxf(0.1, preset.f("crush_full_speed") - cmin), 0.05, 1.0) * cmax
		if _crush.dot(d) < 0.0:
			d = -d                         # squashing along d or -d is the same crush
		_crush += d * add
		if _crush.length() > cmax:
			_crush = _crush.normalized() * cmax
		_pop_rate = 0.0
		crushed.emit(_crush.length())
	_wake()


## Set the velocity without counting the change as a hit (a launcher, a level script; setting linear_velocity
## of a cap that touches something would dent or crush it at once).
func launch(v: Vector3) -> void:
	linear_velocity = v
	_prev_v = v
	_wake()


## Game events (physics QA job 1): crushed(amount) when a hit leaves a lasting crush (amount = crush_amount());
## popped() when the crush has popped out again after a pick-up.
signal crushed(amount: float)
signal popped()


## The lasting crush amount (0 .. crush_max).
func crush_amount() -> float:
	return _crush.length()


## The current (springing) dent amount.
func dent_amount() -> float:
	return _dent


## The crown top's sway (metres).
func wobble() -> float:
	return _w.length()


func _on_body_entered(other: Node) -> void:
	if stock or not freeze or not (other is RigidBody3D) or (other as RigidBody3D).freeze:
		return
	var v := PsxStock.hit_velocity(self, other as RigidBody3D)
	if v.length() > preset.f("knock_speed"):
		set_deferred("freeze", false)
		impact(v * 0.5)
		set_deferred("linear_velocity", v * 0.3)


## The weight on the crown (kg) this step: the masses of the free bodies lying on the crown top, or the contact
## impulses pressing it down along the cap's up axis (a stack), whichever is larger; the player standing on it = full.
func _measure_load(delta: float) -> float:
	var t_now := PsxSoftCap.now()
	if t_now - _stood_t < STOOD_S:
		return preset.f("squash_full_kg")
	var ds := PhysicsServer3D.body_get_direct_state(get_rid())
	if ds == null:
		return 0.0
	var inv := _mi.global_transform.affine_inverse()
	var up := _mi.global_basis.y.normalized()
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var by_mass := 0.0
	var by_impulse := 0.0
	var on_top := {}
	_on_top.clear()
	var span := maxf(_top - _band, 0.005)
	for i in ds.get_contact_count():
		var lp := inv * ds.get_contact_local_position(i)
		if lp.y < _band + span * 0.4 * (1.0 - squash):
			continue                       # the band, the brim or the opening: not resting on the crown
		# a free body lying on top (the contact normal on the cap points down): its whole mass, once per body
		var o := ds.get_contact_collider_object(i)
		if o is RigidBody3D and not (o as RigidBody3D).freeze and ds.get_contact_local_normal(i).dot(up) < -0.5 \
				and not on_top.has(o):
			on_top[o] = true
			by_mass += (o as RigidBody3D).mass
			_on_top[o] = true
		if not freeze:
			by_impulse += maxf(0.0, -ds.get_contact_impulse(i).dot(up)) / maxf(delta, 0.0001) / g
	# the larger of the two: the masses lying on it, or the force pressing down (a stack, a pressing hand)
	return maxf(by_mass, by_impulse)


static func _spring(x: float, v: float, omega: float, zeta: float, dt: float) -> Vector2:
	v += (-omega * omega * x - 2.0 * zeta * omega * v) * dt
	x += v * dt
	return Vector2(x, v)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _mi == null:
		return
	var vel := linear_velocity
	var dv := vel - _prev_v
	_prev_v = vel
	if not freeze and not held and get_contact_count() > 0 and dv.length() > DENT_MIN_SPEED:
		impact(dv)
	# wobble: the crown top lags behind its own acceleration (moving, turning, held, landing)
	var top_w := _mi.global_transform * Vector3(0, _top, 0)
	var top_v := (top_w - _prev_top_w) / maxf(delta, 0.0001)
	if _track:
		var gain := preset.f("wobble_gain")
		var l := _mi.global_basis.inverse() * (top_v - _prev_top_v)
		_wv -= Vector2(l.x, l.z) * gain
		if absf(l.y) > DENT_MIN_SPEED:     # landing: a crown dropped straight down still sways a little
			var a := _rng.randf() * TAU
			_wv += Vector2(cos(a), sin(a)) * absf(l.y) * 0.15 * gain
	_track = true
	_prev_top_w = top_w
	_prev_top_v = top_v
	var wmax := preset.f("wobble_max_m")
	var omega := TAU * preset.f("wobble_hz")
	var zeta := clampf(3.9 / (omega * maxf(0.05, preset.f("wobble_settle_s"))), 0.05, 1.0)
	var vmax := wmax * omega * 1.5
	if _wv.length() > vmax:
		_wv = _wv.normalized() * vmax
	_wv += (-omega * omega * _w - 2.0 * zeta * omega * _wv) * delta
	_w += _wv * delta
	if _w.length() > wmax:
		_w = _w.normalized() * wmax
		_wv -= _w.normalized() * maxf(0.0, _wv.dot(_w.normalized()))
	# dent springs back
	var dw := 4.4 / maxf(0.05, preset.f("dent_spring_s"))
	var d := _spring(_dent, _dent_v, dw, 0.9, delta)
	_dent = maxf(0.0, d.x); _dent_v = d.y
	# crush pops out after a pickup
	if _pop_rate > 0.0:
		var a := maxf(0.0, _crush.length() - _pop_rate * delta)
		_crush = _crush.normalized() * a if a > 0.0 else Vector3.ZERO
		if a <= 0.0:
			_pop_rate = 0.0
			popped.emit()
	# squash under the weight on the crown
	var t_now := PsxSoftCap.now()
	var kg := 0.0 if held else _measure_load(delta)
	if kg >= load_kg:
		load_kg = kg                       # a new weight: at once
		_load_t = t_now
	elif t_now - _load_t > LOAD_HOLD_S:
		load_kg = kg                       # less weight for LOAD_HOLD_S: follow it
	var k0 := preset.f("squash_start_kg"); var k1 := maxf(k0 + 0.01, preset.f("squash_full_kg"))
	var want := clampf((load_kg - k0) / (k1 - k0), 0.0, 1.0) * preset.f("squash_full")
	var tau := preset.f("squash_press_s") / 3.0 if want > squash else preset.f("squash_spring_s") / 4.0
	squash += (want - squash) * (1.0 - exp(-delta / maxf(0.005, tau)))
	if absf(want - squash) < 0.0005:
		squash = want
	if absf(squash - _hull_s) > 0.005 or (squash == 0.0 and _hull_s != 0.0):
		_update_hull()
	if held:
		_hold(delta)
	_apply()
	var idle := absf(kg - load_kg) < 0.02 and t_now > _awake_until and _dent < 0.001 and _w.length() < 0.0003 and _wv.length() < 0.003 and _pop_rate == 0.0 \
		and squash == want and t_now - _stood_t > STOOD_S
	if idle and not held and (freeze or sleeping):
		_dent = 0.0; _w = Vector2.ZERO; _wv = Vector2.ZERO
		_track = false
		_apply()
		set_physics_process(false)
		# a weight still on top keeps the squash while both sleep; wake when it moves or goes (lifted, freed)
		for o in _on_top:
			if is_instance_valid(o):
				var b := o as RigidBody3D
				if not b.sleeping_state_changed.is_connected(_weight_moved):
					b.sleeping_state_changed.connect(_weight_moved, CONNECT_ONE_SHOT)
				if not b.tree_exiting.is_connected(_weight_moved):
					b.tree_exiting.connect(_weight_moved, CONNECT_ONE_SHOT)


## Flatten the crown hull by the current squash (the same height scale as the shader).
func _update_hull() -> void:
	_hull_s = squash
	if _hull == null:
		return
	var span := maxf(_top - _band, 0.005)
	var k := clampf(1.0 - squash * _top / span, 0.1, 1.0)
	var pts := PackedVector3Array()
	pts.resize(_hull_base.size())
	for i in _hull_base.size():
		var p := _hull_base[i]
		if p.y > _band:
			p.y = _band + (p.y - _band) * k
		pts[i] = p
	_hull.points = pts


## Held: upright, the logo (mesh +Z) towards the camera.
func _hold(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var face := Vector3.BACK
	if cam != null:
		face = cam.global_basis.z
	face.y = 0.0
	face = face.normalized() if face.length() > 0.01 else Vector3.BACK
	var goal := Basis.looking_at(-face, Vector3.UP) * _rel.basis.inverse()
	var q := (goal * global_basis.inverse()).get_rotation_quaternion()
	var ang := q.get_angle()
	if ang > PI:
		ang -= TAU
	angular_velocity = q.get_axis() * ang * preset.f("hold_face_firmness") if absf(ang) > 0.0005 else Vector3.ZERO


func _apply() -> void:
	var cd := _crush.normalized() if _crush.length() > 0.0 else Vector3.UP
	_mi.set_instance_shader_parameter("soft_dent", Vector4(_dent_dir.x, _dent_dir.y, _dent_dir.z, _dent))
	_mi.set_instance_shader_parameter("soft_crush", Vector4(cd.x, cd.y, cd.z, _crush.length()))
	_mi.set_instance_shader_parameter("soft_flap", Vector4(_w.x, _w.y, squash, 0.0))
