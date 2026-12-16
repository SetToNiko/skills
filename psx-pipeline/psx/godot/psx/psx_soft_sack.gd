class_name PsxSoftSack
extends PsxProp
## Soft prop, preset "sack" (psx-pipeline:soft-body, agreed 2026-12-15; batch 7d: multi C7 plastic_sack). Tied plastic
## bags (later bin bags, rice sacks). The same method as the bag and the cap: a normal rigid body, no SoftBody3D.
## - Body: the rigid lumpy middle = the psx_collision box of the extras (0.45 x 0.35 x 0.30 m), psx_mass (2 kg).
## - Skin: dents in the shader (psx_soft.gdshaderinc, soft_dims.y = 3; UV2 x = skin weight from the Blender UV map
##   "soft") along a landing / hit (dent_max at dent_full_speed of change of speed) and springs back (dent_spring_s);
##   the player brushing past presses it a little.
## - Held: by the tied knot (glTF extra psx_soft.hang_point, Blender axes; the knot node has psx_hold "knot"): it hangs
##   below the hand and swings (PsxBail.setup_point: a damped pendulum from the hand's acceleration, swing_damping,
##   swing_max_deg).
## - Wind: the knot ears (the child mesh with psx_wind, Sack_Knot) flutter in the shared wind (PsxWind, mode 3: the
##   upper part of the knot, weight rising to the tips; the wind preset "Sack ears"). No process: the GPU does it.
## - No tearing for now.
## Numbers: res://psx/presets/soft_sack.tres (PsxSoftSackPreset, live). Idle sacks turn their physics process off.

const DEFAULT_PRESET := "res://psx/presets/soft_sack.tres"
const DENT_MIN_SPEED := 0.6       ## below this change of speed (m/s), no dent

@export var preset: PsxSoftSackPreset

var held := false
## The skin mesh and the knot mesh (null if missing).
var skin: MeshInstance3D
var knot: MeshInstance3D
## The hang point (the knot, body space).
var hang_local := Vector3.ZERO
## The current dent (fraction) and its direction (skin mesh space).
var dent := 0.0
var dent_dir := Vector3.UP
var _dent_v := 0.0
var _prev_v := Vector3.ZERO
var _brush_t := -10.0


func build() -> void:
	super.build()
	add_to_group(PsxSoftBag.GROUP)            # the player brushes past it
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxSoftSackPreset
	if preset == null:
		preset = PsxSoftSackPreset.new()
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if bool(PsxProp.extra(mi, "psx_wind", false)) or String(PsxProp.extra(mi, "psx_hold", "")) != "":
			knot = mi
		elif skin == null:
			skin = mi
	if PsxProp.family_meta(visual).is_empty():
		PsxProp.use_atlas_materials(visual, lighting)     # the shader deform and the wind need the atlas shader
	var cfg = PsxVending.extras_key(visual, "psx_soft")
	var hp = cfg.get("hang_point") if cfg is Dictionary else null
	var top := Vector3(0, 0.3, 0)
	if skin != null:
		top = Vector3(0, skin.mesh.get_aabb().end.y, 0)
	if knot != null:
		top = body_xf(knot) * Vector3(0, knot.mesh.get_aabb().end.y, 0)
	hang_local = top
	if hp is Array and (hp as Array).size() == 3:
		hang_local = body_xf(skin if skin != null else visual) * PsxVending.b2g(hp)
	if skin != null:
		var box := skin.mesh.get_aabb()
		skin.set_instance_shader_parameter("soft_dims", Vector4(1.0, 3.0, box.get_center().y, 0.0))
	if knot != null:
		_wind_knot()
	bail = PsxBail.new()
	bail.name = "Hang"
	add_child(bail, false, Node.INTERNAL_MODE_BACK)
	bail.setup_point(self, hang_local, preset)
	_apply()
	contact_monitor = true
	max_contacts_reported = maxi(max_contacts_reported, 4)
	sleeping_state_changed.connect(func() -> void:
		if not sleeping:
			set_physics_process(true))
	set_physics_process(not freeze)


## The knot ears in the wind (mode 3): the upper 70 % of the knot flutters, most at the tips.
func _wind_knot() -> void:
	var box := knot.mesh.get_aabb()
	var from := box.position.y + box.size.y * 0.3
	var st := PsxWind.settings()
	knot.set_instance_shader_parameter("wind_span", Vector4(3.0, from, maxf(box.end.y - from, 0.01), st.f("ear_flutter_m")))
	knot.set_instance_shader_parameter("wind_wave", Vector4(st.f("ear_hz"), fposmod(float(get_instance_id() % 1000) * 0.37, TAU), 0.0, 0.0))
	for s in knot.mesh.get_surface_count():
		PsxWind.register(knot.get_active_material(s))
	if not st.changed.is_connected(_wind_knot):
		st.changed.connect(_wind_knot)


func on_pickup() -> void:
	held = true
	super.on_pickup()
	set_physics_process(true)


func on_drop(impulse: Vector3 = Vector3.ZERO) -> void:
	held = false
	super.on_drop(impulse)
	set_physics_process(true)


## The player brushed past: a small press of the skin.
func brush(push: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _brush_t < 0.4 or skin == null:
		return
	_brush_t = now
	press(push.normalized(), preset.f("brush_dent") * preset.f("dent_max"))


## Game event (physics QA job 1): dented(amount) when a hit (not a brush) presses the skin in.
signal dented(amount: float)


## Press the skin in along `world_dir` by `amount` (fraction; it springs back).
func press(world_dir: Vector3, amount: float) -> void:
	if skin == null or world_dir.length() < 0.001:
		return
	if amount >= 0.08:
		dented.emit(amount)
	dent_dir = (skin.global_basis.inverse() * world_dir).normalized()
	dent = maxf(dent, clampf(amount, 0.0, 0.6))
	_dent_v = 0.0
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if skin == null:
		set_physics_process(false)
		return
	var dv := linear_velocity - _prev_v
	_prev_v = linear_velocity
	if not freeze and not held and get_contact_count() > 0 and dv.length() > DENT_MIN_SPEED:
		press(dv, dv.length() / preset.f("dent_full_speed") * preset.f("dent_max"))
	var w := 4.4 / maxf(0.05, preset.f("dent_spring_s"))
	_dent_v += (-w * w * dent - 2.0 * 0.9 * w * _dent_v) * delta
	dent = maxf(0.0, dent + _dent_v * delta)
	_apply()
	if dent < 0.001 and not held and (sleeping or freeze):
		dent = 0.0
		_dent_v = 0.0
		_apply()
		set_physics_process(false)


func _apply() -> void:
	if skin != null:
		skin.set_instance_shader_parameter("soft_dent", Vector4(dent_dir.x, dent_dir.y, dent_dir.z, dent))


## The knot (hang point) in global space.
func hang_point() -> Vector3:
	return global_transform * hang_local


## The swing from straight down while held (deg).
func swing_deg() -> float:
	return bail.swing_deg() if bail != null else 0.0
