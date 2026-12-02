class_name PsxSoftBag
extends PsxProp
## Soft prop, preset "bag" (psx-pipeline 1.16): a crisp bag. The filled middle is SOLID: a normal rigid body
## with a box collision, so it collides with props, shelves and the player and never folds through itself.
## Only the "soft" vertices move, in the atlas shader (psx_soft.gdshaderinc; weights in UV2 from the Blender
## vertex group "soft"): the seals flap, the corners pull in, and the middle dents on impact and springs back.
## - Held: by the top seal, hanging below the hand, swaying behind the movement (preset: Held).
## Every number is in the preset (PsxSoftPreset, res://psx/presets/soft_bag.tres): tune it in the Inspector.
## - Resting (frozen on a shelf or hook): no cost. The player brushing past makes it wobble (brush()).
##   Shelf and hook stock (PsxProp.stock, PsxGondola) wakes by the stock rules (PsxStock, PsxStockPreset); a
##   frozen bag that is not stock (a zoo exhibit, a bag frozen by game code) is knocked loose by a prop hitting
##   it faster than the preset's knock_speed. Frozen bags use FREEZE_MODE_KINEMATIC: Jolt reports no contacts
##   of a static frozen body.
## Idle bags turn their physics process off, so a shop full of bags costs nothing.
## Other soft types (plush toys, pillows) are not designed yet: see the psx-pipeline:soft-body skill.

const GROUP := "psx_soft_bags"
const DEFAULT_PRESET := "res://psx/presets/soft_bag.tres"
const DENT_MIN_SPEED := 0.8       ## below this, no dent

## How soft this bag is. Empty: res://psx/presets/soft_bag.tres (shared by every bag, live-reloaded when you
## save it in the editor, blended between pristine and decrepit by the scene's deterioration).
@export var preset: PsxSoftPreset

var held := false
var _mi: MeshInstance3D
var _cfg: Dictionary = {}
var _pin_local := Vector3.ZERO    ## the top seal (where the hand holds) in body space
var _mid := 0.1
var _zone := 0.03
# springs: value and velocity
var _dent := 0.0
var _dent_v := 0.0
var _dent_dir := Vector3.UP
var _top := 0.0
var _top_v := 0.0
var _bot := 0.0
var _bot_v := 0.0
var _prev_v := Vector3.ZERO
var _tilt := Vector3.ZERO         ## sway (axis * angle) while held
var _tilt_v := Vector3.ZERO
var _hand_prev := Vector3.ZERO
var _brush_t := -10.0


func build() -> void:
	super.build()
	add_to_group(GROUP)
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxSoftPreset
	if preset == null:
		preset = PsxSoftPreset.new()
	var c = PsxVending.extras_key(visual, "psx_soft")
	_cfg = c if c is Dictionary else {}
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		_mi = m as MeshInstance3D
		break
	if _mi == null:
		return
	var box := _mi.mesh.get_aabb()
	_mid = box.get_center().y
	_zone = float(_cfg.get("seal_m", 0.02)) * 2.0
	var hp = _cfg.get("hang_point", null)
	var pin := Vector3(0, box.end.y - _zone * 0.25, 0)
	if hp is Array and (hp as Array).size() == 3:
		pin = Vector3(float(hp[0]), float(hp[2]), -float(hp[1]))       # Blender -> Godot
	# the visual's transform relative to this body (both are built together, so the local chain is enough)
	var rel := Transform3D.IDENTITY
	var n: Node = _mi
	while n != null and n != self:
		if n is Node3D:
			rel = (n as Node3D).transform * rel
		n = n.get_parent()
	_pin_local = rel * pin
	# collision: the pillow's own shape (a convex hull of the mesh), not a box: a lying bag rests on its curved
	# face, and a leaning bag on a shelf does not poke a box corner into the shelf above
	var hull := _hull(_mi.mesh)
	for ch in get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).shape = hull
			(ch as CollisionShape3D).transform = rel
			break
	_mi.set_instance_shader_parameter("soft_dims", Vector4(_zone, 0, 0, 0))
	_apply()
	contact_monitor = true
	max_contacts_reported = 4
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC    # a frozen bag reports hits (knock_speed, stock)
	body_entered.connect(_on_body_entered)
	sleeping_state_changed.connect(func() -> void:
		if not sleeping:
			_wake())
	set_physics_process(not freeze or held)    # build() runs in _ready, after the factory set freeze


static var _hulls: Dictionary = {}
static func _hull(mesh: Mesh) -> Shape3D:
	var k := mesh.get_rid().get_id()
	if not _hulls.has(k):
		_hulls[k] = mesh.create_convex_shape(true, false)
	return _hulls[k]


func _wake() -> void:
	set_physics_process(true)


## Where the body origin must go so the top seal is at the hand (the player moves the bag there).
func hold_target(hand: Vector3) -> Vector3:
	return hand - global_basis * _pin_local


func on_pickup() -> void:
	held = true
	_tilt = Vector3.ZERO
	_tilt_v = Vector3.ZERO
	_hand_prev = global_transform * _pin_local
	_kick(0.3, 1.0)
	_wake()


func on_drop(_impulse: Vector3 = Vector3.ZERO) -> void:
	held = false
	_wake()


## The player brushed past: wobble the seals and corners without moving (frozen bags too).
func brush(push: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _brush_t < 0.4 or _mi == null:
		return
	_brush_t = now
	var local := _mi.global_basis.inverse() * push
	var k := clampf(-local.z * 0.3, -0.8, 0.8)
	if absf(k) < 0.3:
		k = 0.4 if k >= 0.0 else -0.4
	_kick(k, 0.6 * preset.f("brush_strength"))
	_wake()


## A hit: dent along the change of velocity (world), scaled by its size.
func impact(dv: Vector3) -> void:
	var s := dv.length()
	if s < DENT_MIN_SPEED or _mi == null:
		return
	_dent_dir = (_mi.global_basis.inverse() * dv).normalized()
	_dent = maxf(_dent, clampf(s / preset.f("dent_full_speed"), 0.0, 1.0) * preset.f("dent_max"))
	_dent_v = 0.0
	var local := _mi.global_basis.inverse() * dv
	_kick(clampf(local.z * 0.25 + 0.3, -1.0, 1.0), 1.0)
	_wake()


## A frozen bag that is not stock: knocked loose by a prop faster than knock_speed (stock: PsxStock decides).
func _on_body_entered(other: Node) -> void:
	if stock or not freeze or not (other is RigidBody3D) or (other as RigidBody3D).freeze:
		return
	var v := PsxStock.hit_velocity(self, other as RigidBody3D)
	if v.length() > preset.f("knock_speed"):
		set_deferred("freeze", false)
		impact(v * 0.5)
		set_deferred("linear_velocity", v * 0.3)


## Give the seals a push (their angular velocity, rad/s).
func _kick(amount: float, scale: float) -> void:
	var m := preset.f("seal_max_deg") / 20.0       # kicks scale with how far the seals may bend
	_top_v += amount * 8.0 * scale * m
	_bot_v -= amount * 10.0 * scale * m


static func _spring(x: float, v: float, omega: float, zeta: float, dt: float) -> Vector2:
	v += (-omega * omega * x - 2.0 * zeta * omega * v) * dt
	x += v * dt
	return Vector2(x, v)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _mi == null:
		return
	# impacts: a sudden change of velocity while touching something
	var vel := linear_velocity
	var dv := vel - _prev_v
	if not freeze and not held and get_contact_count() > 0 and dv.length() > DENT_MIN_SPEED:
		impact(dv)
	# movement and turning flap the seals
	var acc_local := _mi.global_basis.inverse() * (dv / maxf(delta, 0.001))
	var ang_local := _mi.global_basis.inverse() * angular_velocity
	# (tuned: walking off and stopping flaps the bottom seal ~10-15 deg; clamped at seal_max_deg)
	var mf := preset.f("seal_movement_flap") * preset.f("seal_max_deg") / 20.0
	_top_v += (-acc_local.z * 0.15 - ang_local.x * 0.6) * delta * 10.0 * mf
	_bot_v += (acc_local.z * 0.25 + ang_local.x * 0.8) * delta * 10.0 * mf
	_prev_v = vel
	if held:
		_hold(delta)
	# springs (preset): the dent springs back in dent_spring_s, the seals swing at seal_wobble_hz and settle in
	# seal_settle_s (a damped spring decays to 2 % in about 3.9 / (zeta * omega) seconds)
	var dw := 4.4 / maxf(0.05, preset.f("dent_spring_s"))
	var d := _spring(_dent, _dent_v, dw, 0.9, delta)
	_dent = maxf(0.0, d.x); _dent_v = d.y
	var flap_max := deg_to_rad(preset.f("seal_max_deg"))
	var sw := TAU * preset.f("seal_wobble_hz")
	var sz := clampf(3.9 / (sw * maxf(0.05, preset.f("seal_settle_s"))), 0.05, 1.0)
	var t := _spring(_top, _top_v, sw, sz, delta)
	_top = clampf(t.x, -flap_max, flap_max); _top_v = t.y
	var b := _spring(_bot, _bot_v, sw, sz, delta)
	_bot = clampf(b.x, -flap_max, flap_max); _bot_v = b.y
	if held:
		_top = 0.0; _top_v = 0.0           # the hand holds the top seal
	_apply()
	var idle := _dent < 0.001 and absf(_top) + absf(_bot) < 0.002 and absf(_top_v) + absf(_bot_v) < 0.01
	if idle and not held and (freeze or sleeping):
		_dent = 0.0; _top = 0.0; _bot = 0.0
		_apply()
		set_physics_process(false)


## Held: face the camera, hang below the hand, sway at most hold_sway_max_deg behind the hand's movement.
func _hold(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var hand := global_transform * _pin_local
	var hv := (hand - _hand_prev) / maxf(delta, 0.001)
	_hand_prev = hand
	hv.y = 0.0
	var tilt_max := deg_to_rad(preset.f("hold_sway_max_deg"))
	var want := Vector3.ZERO
	if hv.length() > 0.05:
		want = Vector3.UP.cross(hv.normalized()) * minf(hv.length() * deg_to_rad(preset.f("hold_sway_per_speed")), tilt_max)
	# a spring toward the wanted sway: hold_sway_follow = how snappy, hold_overshoot = how much it swings past
	var w := preset.f("hold_sway_follow")
	var z := 1.0 - preset.f("hold_overshoot")
	_tilt_v += ((want - _tilt) * w * w - _tilt_v * 2.0 * z * w) * delta
	_tilt += _tilt_v * delta
	if _tilt.length() > tilt_max:
		_tilt = _tilt.normalized() * tilt_max
	var face := Vector3.BACK
	if cam != null:
		face = cam.global_basis.z
	face.y = 0.0
	face = face.normalized() if face.length() > 0.01 else Vector3.BACK
	var goal := Basis.looking_at(-face, Vector3.UP)
	if _tilt.length() > 0.0001:
		goal = Basis(_tilt.normalized(), _tilt.length()) * goal
	var q := (goal * global_basis.inverse()).get_rotation_quaternion()
	var ang := q.get_angle()
	if ang > PI:
		ang -= TAU
	angular_velocity = q.get_axis() * ang * preset.f("hold_face_firmness") if absf(ang) > 0.0005 else Vector3.ZERO


## The tilt of a held bag from hanging straight down (radians), for tests.
func hang_tilt() -> float:
	return global_basis.y.angle_to(Vector3.UP)


func _apply() -> void:
	_mi.set_instance_shader_parameter("soft_dent", Vector4(_dent_dir.x, _dent_dir.y, _dent_dir.z, _dent))
	var dm := maxf(0.01, preset.f("dent_max")); var fm := maxf(0.01, deg_to_rad(preset.f("seal_max_deg")))
	var corner := clampf(_dent / dm + (absf(_top) + absf(_bot)) / (2.0 * fm) * 0.5, 0.0, 1.0) * preset.f("corner_max_m")
	_mi.set_instance_shader_parameter("soft_flap", Vector4(_top, _bot, corner, _mid))
