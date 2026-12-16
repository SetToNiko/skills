class_name PsxClothWind
extends Node
## Hanging cloth in the shared wind (S4, psx-pipeline batch 7d): a reusable component, child of a MeshInstance3D
## (Rule 2). Its double-sided surfaces (the cloth: cull disabled in the pack material) get the wind version of their
## material (PsxWind.cloth_material: the atlas shader, double-sided, surface layers kept, registered with PsxWind) and
## the instance uniforms of mode 1 (psx_wind.gdshaderinc): the top edge stays, the hem swings with the wind.
## Other surfaces (the noren's rod) stay as they are. A tint (albedo colour of the pack copy: the awning red) goes to
## the instance uniform tint_color.
## - kind "valance" (awning valance: building_facade Kit_AwningValance_*, glTF extra psx_wind) or "noren" (the noren
##   piece, psx_cloth): the swing per m/s of wind and its rate come from the wind preset (Awning valance / Noren).
## - partable (the noren): an Area3D around the cloth notices the player or a prop going through (the noren has no
##   collision: walk through); the panels part sideways away from the pusher (noren_part_m within
##   noren_part_reach_m), pushed along the way it goes, and fall back over noren_settle_s after it has gone. The
##   physics process runs only while something is inside or the panels are still moving.
## PsxBuildingPiece adds it in the game (not in the editor). Idle cost: none (the GPU sways the hem).

@export_enum("valance", "noren") var kind: String = "valance"
## The panels part when the player or a prop pushes through (an Area3D notices them).
@export var partable := false
## Phase seed of the swing (0 = from the position).
@export var seed := 0.0
## How much of the sway shows (0..1): the awning valance rolls up with its canvas (step 10a: x `extended`).
@export_range(0.0, 1.0, 0.01) var amount := 1.0:
	set(v):
		amount = clampf(v, 0.0, 1.0)
		_uniforms()

var mesh: MeshInstance3D
var area: Area3D
## How far the panels are parted now (m at the hem) and the pusher's place (mesh space).
var part := 0.0
var push_local := Vector3.ZERO
var _part_v := 0.0
var _sign := 1.0
var _top := 0.0
var _len := 0.25
var _box := AABB()


## Add (or refresh) the component on mesh `mi`.
static func attach(mi: MeshInstance3D, cloth_kind: String, parts: bool = false) -> PsxClothWind:
	if mi == null or Engine.is_editor_hint():
		return null
	for c in mi.get_children(true):
		if c is PsxClothWind:
			(c as PsxClothWind).apply()
			return c
	var cw := PsxClothWind.new()
	cw.name = "ClothWind"
	cw.kind = cloth_kind
	cw.partable = parts
	mi.add_child(cw, false, Node.INTERNAL_MODE_BACK)
	return cw


func _ready() -> void:
	mesh = get_parent() as MeshInstance3D
	set_physics_process(false)
	apply()
	var st := PsxWind.settings()
	if not st.changed.is_connected(_uniforms):
		st.changed.connect(_uniforms)
	var w := PsxTuning.watcher()
	if w != null and not w.deterioration_changed.is_connected(_on_det):
		w.deterioration_changed.connect(_on_det)
	if partable and area == null:
		_make_area()


func _on_det(_d: float) -> void:
	_uniforms()


## Swap the cloth surfaces to their wind materials (again after the piece reset its materials) and set the uniforms.
func apply() -> void:
	if mesh == null:
		mesh = get_parent() as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return
	var top := -INF
	var bottom := INF
	var have := false
	var first := true
	for s in mesh.mesh.get_surface_count():
		var m := mesh.get_active_material(s)
		if m is BaseMaterial3D and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
			var mode := "painted" if (m as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else "hybrid"
			mesh.set_surface_override_material(s, PsxWind.cloth_material(m, mode))
			mesh.set_instance_shader_parameter("tint_color", PsxWind.cloth_tint(m))
		if PsxWind.sways(mesh.get_active_material(s)):
			have = true
			var vs: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in vs:
				top = maxf(top, v.y)
				bottom = minf(bottom, v.y)
				_box = AABB(v, Vector3.ZERO) if first else _box.expand(v)
				first = false
	if not have:
		return
	_top = top
	_len = maxf(top - bottom, 0.01)
	if seed == 0.0:
		var p := mesh.global_position if mesh.is_inside_tree() else mesh.position
		seed = fposmod(p.x * 1.7 + p.z * 2.3, TAU)
	_uniforms()


## The instance uniforms from the wind preset (on preset edits and deterioration changes).
func _uniforms() -> void:
	if mesh == null or not is_instance_valid(mesh):
		return
	var st := PsxWind.settings()
	var amp := (st.f("noren_sway_m") if kind == "noren" else st.f("valance_sway_m")) * amount
	var hz := st.f("noren_hz") if kind == "noren" else st.f("valance_hz")
	mesh.set_instance_shader_parameter("wind_span", Vector4(1.0, _top, _len, amp))
	mesh.set_instance_shader_parameter("wind_wave", Vector4(hz, seed, st.f("noren_part_reach_m"), _sign))
	mesh.set_instance_shader_parameter("wind_push", Vector4(push_local.x, push_local.y, push_local.z, part))


func _make_area() -> void:
	area = Area3D.new()
	area.name = "PushArea"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(_box.size.x, 0.1) + 0.1, maxf(_box.size.y, 0.1), 0.5)
	cs.shape = bs
	cs.position = _box.get_center()
	area.add_child(cs)
	mesh.add_child.call_deferred(area, false, Node.INTERNAL_MODE_BACK)
	area.body_entered.connect(func(_b: Node) -> void: set_physics_process(true))


## The bodies going through now (the player, loose props; not static or frozen bodies).
func pushers() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if area == null or not area.is_inside_tree():
		return out
	for b in area.get_overlapping_bodies():
		if b is CharacterBody3D or (b is RigidBody3D and not (b as RigidBody3D).freeze):
			out.append(b as Node3D)
	return out


func _physics_process(delta: float) -> void:
	if mesh == null or not is_instance_valid(mesh):
		set_physics_process(false)
		return
	var st := PsxWind.settings()
	var ps := pushers()
	var target := 0.0
	var omega := 4.4 / maxf(st.f("noren_settle_s"), 0.05)
	if not ps.is_empty():
		var b := ps[0]
		var c := b.global_position + Vector3(0, 0.9, 0) if b is CharacterBody3D else PsxContainer.centre_of(b)
		var l := mesh.global_transform.affine_inverse() * c
		push_local = Vector3(l.x, _top, l.z)
		var vel: Vector3 = (b as CharacterBody3D).velocity if b is CharacterBody3D else (b as RigidBody3D).linear_velocity
		var lv := mesh.global_basis.inverse() * vel
		if absf(lv.z) > 0.05:
			_sign = signf(lv.z)
		elif absf(l.z) > 0.02:
			_sign = signf(-l.z)                       # still: pushed away from where it stands
		target = st.f("noren_part_m")
		omega *= 3.0                                  # parting is quick, falling back slow
	_part_v += (omega * omega * (target - part) - 2.0 * omega * _part_v) * delta
	part = maxf(0.0, part + _part_v * delta)
	_uniforms()
	if ps.is_empty() and part < 0.002 and absf(_part_v) < 0.01:
		part = 0.0
		_part_v = 0.0
		_uniforms()
		set_physics_process(false)
