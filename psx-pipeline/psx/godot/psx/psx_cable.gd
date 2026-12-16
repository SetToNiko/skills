@tool
class_name PsxCable
extends Node3D
## A cable between a START and an END (S2, psx-pipeline batch 7d; decisions A15 Q2, A17 Q1, C13): overhead wires, the
## service drop, loose hanging cables, the garden hose. Define the two ends, the cable is generated between them.
## - Ends: a cable anchor id (`start_anchor` / `end_anchor`: PsxCableAnchor.anchor_id(), "MultiPole/anchor_side_0",
##   "Svc_InsulatorBracket/0"; anchors of pipe-kit clamps, poles, brackets, group "psx_cable_anchors"; an anchor inside
##   the cable's parent wins over one elsewhere), a node (`start_node` / `end_node`), or a position (`start_position` /
##   `end_position`, in this node's space). The cable follows moving ends.
## - slack: the sag at mid-span below the straight line between the ends (m), a catenary (0 = taut).
## - gauge: thin 0.01 / cable 0.02 / thick 0.04 m (the cable preset), `sides` 4 or 6 (0 = thin 4, else 6).
## - segments: 0 = automatic, about 1 per segment_m (0.25 m).
## - mode "sway" (default, cheap): one generated tube mesh (UV2.x = 0..1 along it) that sways in the shared wind in the
##   vertex shader (PsxWind, mode 2: the middle swings, the ends stay); rebuilt only when an end moves.
##   mode "physical" (game only): short rigid segments (capsules, PinJoint3D between them) that hang, swing when hit and
##   can be picked up (E). Short cables only (a longer one warns), the hose (PsxHose) excepted. `end_body` (code: the
##   hose nozzle) ties the end to a body; no end at all = a free end.
## Numbers: res://psx/presets/cable.tres (PsxCablePreset); the sway: res://psx/presets/wind.tres (Cables).
## Editor: the sway shape shows in both modes (the physical segments are built when the game runs).

const GROUP := "psx_cables"
const PRESET_PATH := "res://psx/presets/cable.tres"
## Frames an unresolved anchor id is looked for (anchors are built by their pieces / poles, possibly later).
const RESOLVE_FRAMES := 240

@export_enum("sway", "physical") var mode: String = "sway":
	set(v):
		mode = v
		_queue()
@export_group("Start")
## A cable anchor id (PsxCableAnchor.anchor_id()). Wins over start_node and start_position.
@export var start_anchor: String = "":
	set(v):
		start_anchor = v
		_a = null
		_queue()
## A node as the start (used when start_anchor is empty).
@export var start_node: NodePath:
	set(v):
		start_node = v
		_a = null
		_queue()
## The start in this node's space (used when there is no anchor and no node).
@export var start_position: Vector3 = Vector3.ZERO:
	set(v):
		start_position = v
		_queue()
@export_group("End")
@export var end_anchor: String = "":
	set(v):
		end_anchor = v
		_b = null
		_queue()
@export var end_node: NodePath:
	set(v):
		end_node = v
		_b = null
		_queue()
@export var end_position: Vector3 = Vector3(1, 0, 0):
	set(v):
		end_position = v
		_queue()
@export_group("Shape")
## Sag at mid-span below the straight line between the ends (m).
@export_range(0.0, 10.0, 0.01) var slack: float = 0.3:
	set(v):
		slack = v
		_queue()
@export_enum("thin", "cable", "thick") var gauge: String = "cable":
	set(v):
		gauge = v
		_queue()
## Diameter override (m; 0 = the gauge's diameter from the preset).
@export_range(0.0, 0.2, 0.001) var gauge_m: float = 0.0:
	set(v):
		gauge_m = v
		_queue()
## Sides of the tube: 4 or 6 (0 = thin 4, the others 6).
@export_range(0, 6, 2) var sides: int = 0:
	set(v):
		sides = v
		_queue()
## Segments (0 = automatic: about one per segment_m of the preset).
@export_range(0, 256, 1) var segments: int = 0:
	set(v):
		segments = v
		_queue()
## Physical mode: the rope length (m; 0 = the length of the sagging curve).
@export_range(0.0, 50.0, 0.01) var length: float = 0.0
## Colour of the tube (alpha 0 = the preset colour).
@export var colour: Color = Color(0, 0, 0, 0):
	set(v):
		colour = v
		_queue()
## Phase seed of the sway (0 = from the position).
@export var seed: float = 0.0

var preset: PsxCablePreset
## The tube (sway mode), an internal child.
var tube: MeshInstance3D
## Physical mode: the segment bodies (start to end) and their joints.
var bodies: Array[RigidBody3D] = []
var joints: Array[Joint3D] = []
## Physical mode: a body the end is tied to (the hose nozzle) and the tie point in its space. Set before it builds.
var end_body: RigidBody3D
var end_body_point := Vector3.ZERO
## Physical mode: a mesh for each segment (along +y, centred; the hose's HoseSegment) and its material; else a tube.
var segment_mesh: Mesh
var segment_material: Material
## Physical mode: a polyline (global) to lay the segments along at build (the hose pile); else the sagging curve.
var layout: PackedVector3Array = PackedVector3Array()
## Physical mode: the segments' mass per metre (0 = the preset kg_per_m).
var kg_per_m := 0.0
var _a: Node3D
var _b: Node3D
var _last_a := Vector3.INF
var _last_b := Vector3.INF
var _queued := false
var _tries := 0
var _anchor_bodies: Array = [null, null]
var _frame := 0
## False after clear(): nothing is built or followed until build().
var active := true


func _init() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if preset == null:
		preset = PsxTuning.live(PRESET_PATH) as PsxCablePreset
	if preset == null:
		preset = PsxCablePreset.new()
	if seed == 0.0:
		seed = fposmod(global_position.x * 1.3 + global_position.z * 0.7 + float(get_instance_id() % 97), TAU)
	set_process(true)
	set_physics_process(not Engine.is_editor_hint())
	_queue()


func _queue() -> void:
	if _queued or not is_inside_tree() or not active:
		return
	_queued = true
	_rebuild.call_deferred()


func settings() -> PsxCablePreset:
	if preset == null:
		preset = PsxTuning.live(PRESET_PATH) as PsxCablePreset
	return preset if preset != null else PsxCablePreset.new()


## The tube diameter (m).
func diameter() -> float:
	if gauge_m > 0.0:
		return gauge_m
	return settings().f("gauge_" + gauge)


func side_count() -> int:
	if sides == 4 or sides == 6:
		return sides
	return 4 if gauge == "thin" else 6


# ------------------------------------------------------------------ ends
## The start node (anchor or node), null if the start is a position or not found yet.
func start_target() -> Node3D:
	if _a == null or not is_instance_valid(_a):
		_a = _resolve(start_anchor, start_node)
	return _a


func end_target() -> Node3D:
	if _b == null or not is_instance_valid(_b):
		_b = _resolve(end_anchor, end_node)
	return _b


func _resolve(id: String, path: NodePath) -> Node3D:
	if id != "":
		return PsxCable.find_anchor(self, id)
	if not path.is_empty() and has_node(path):
		return get_node(path) as Node3D
	return null


## The cable anchor with this id (PsxCableAnchor.anchor_id()); one inside `from`'s parent first. null if none.
static func find_anchor(from: Node, id: String) -> PsxCableAnchor:
	if from == null or not from.is_inside_tree():
		return null
	var scope := from.get_parent()
	var other: PsxCableAnchor = null
	for n in from.get_tree().get_nodes_in_group(PsxCableAnchor.GROUP):
		var a := n as PsxCableAnchor
		if a == null or a.anchor_id() != id:
			continue
		if scope != null and scope.is_ancestor_of(a):
			return a
		if other == null:
			other = a
	return other


## The start point (global). A missing anchor: the cable's own origin.
func start_point() -> Vector3:
	var n := start_target()
	if n != null:
		return n.global_position
	if start_anchor != "" or not start_node.is_empty():
		return global_position
	return to_global(start_position)


## The end point (global). Physical mode with an end_body: its tie point.
func end_point() -> Vector3:
	if end_body != null and is_instance_valid(end_body):
		return end_body.global_transform * end_body_point
	var n := end_target()
	if n != null:
		return n.global_position
	if end_anchor != "" or not end_node.is_empty():
		return global_position
	return to_global(end_position)


## Both anchor ids / nodes found (or not used).
func resolved() -> bool:
	return (start_anchor == "" and start_node.is_empty() or start_target() != null) \
		and (end_anchor == "" and end_node.is_empty() or end_target() != null or end_body != null)


# ------------------------------------------------------------------ the curve
## The drop below the chord at t (0..1) for a cable of horizontal span `span` sagging `sag` at the middle (m): a
## catenary y = a cosh(x / a) through both ends (a found by bisection), scaled so the middle drops exactly `sag`.
static func catenary_drop(t: float, span: float, sag: float) -> float:
	if sag <= 0.0:
		return 0.0
	var s := maxf(span, 0.01)
	var lo := s * 0.001
	var hi := s * 1000.0
	for i in 60:
		var a := sqrt(lo * hi)
		if a * (cosh(s / (2.0 * a)) - 1.0) > sag:
			lo = a
		else:
			hi = a
	var aa := sqrt(lo * hi)
	var k := s / (2.0 * aa)
	var den := cosh(k) - 1.0
	if den < 1e-9:
		return sag * 4.0 * t * (1.0 - t)           # nearly taut: the parabola
	return sag * (cosh(k) - cosh(k * (2.0 * t - 1.0))) / den


## Points of the sagging cable between global a and b (n + 1 points, global).
static func curve(a: Vector3, b: Vector3, sag: float, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var span := Vector2(b.x - a.x, b.z - a.z).length()
	if span < 0.01:
		span = a.distance_to(b)
	for i in n + 1:
		var t := float(i) / float(n)
		out.append(a.lerp(b, t) + Vector3.DOWN * catenary_drop(t, span, sag))
	return out


## Length of a polyline (m).
static func polyline_length(pts: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l


## The polyline resampled into n equal steps of `step` metres (a shorter polyline continues along its last direction).
static func resample(pts: PackedVector3Array, n: int, step: float) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	var seg := 0
	var pos := pts[0]
	for i in n:
		var need := step
		while need > 0.0:
			if seg >= pts.size() - 1:
				var d := (pts[pts.size() - 1] - pts[maxi(0, pts.size() - 2)]).normalized()
				if d == Vector3.ZERO:
					d = Vector3.DOWN
				pos += d * need
				need = 0.0
				break
			var to := pts[seg + 1]
			var left := pos.distance_to(to)
			if left >= need:
				pos = pos.move_toward(to, need)
				need = 0.0
			else:
				need -= left
				pos = to
				seg += 1
		out.append(pos)
	return out


## The number of segments (automatic: about one per segment_m).
func segment_count() -> int:
	if segments > 0:
		return segments
	var l := maxf(rest_length(), start_point().distance_to(end_point()))
	return maxi(2, int(ceil(l / maxf(settings().f("segment_m"), 0.02))))


## The length of the cable at rest (m): `length`, else the sagging curve's length.
func rest_length() -> float:
	if length > 0.0:
		return length
	return PsxCable.polyline_length(PsxCable.curve(start_point(), end_point(), slack, 32))


## The current points of the cable (global, start to end): the curve (sway) or the segment ends (physical).
func points() -> PackedVector3Array:
	if not bodies.is_empty():
		var out := PackedVector3Array([start_point()])
		for b in bodies:
			if is_instance_valid(b):
				out.append(b.global_transform * Vector3(0, (b.get_meta("psx_seg_len", 0.25) as float) * 0.5, 0))
		return out
	return PsxCable.curve(start_point(), end_point(), slack, segment_count())


## The deepest drop of the cable below the straight line between its ends (m), measured on points().
func measured_sag() -> float:
	var pts := points()
	if pts.size() < 3:
		return 0.0
	var a := pts[0]
	var b := pts[pts.size() - 1]
	var best := 0.0
	for p in pts:
		var span := Vector2(b.x - a.x, b.z - a.z).length()
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).length() / span, 0.0, 1.0) if span > 0.01 else 0.5
		best = maxf(best, a.lerp(b, t).y - p.y)
	return best


# ------------------------------------------------------------------ build
func _rebuild() -> void:
	_queued = false
	if not is_inside_tree():
		return
	if not resolved() and _tries < RESOLVE_FRAMES:
		return                                     # an anchor not built yet: _process tries again
	_clear()
	if mode == "physical" and not Engine.is_editor_hint():
		_build_physical()
	else:
		_build_tube()
	_last_a = start_point()
	_last_b = end_point()


func _clear() -> void:
	for j in joints:
		if is_instance_valid(j):
			j.queue_free()
	joints.clear()
	for b in bodies:
		if is_instance_valid(b):
			b.queue_free()
	bodies.clear()
	for ab in _anchor_bodies:
		if ab != null and is_instance_valid(ab):
			(ab as Node).queue_free()
	_anchor_bodies = [null, null]
	if tube != null and is_instance_valid(tube):
		tube.queue_free()
	tube = null


## Remove the tube or the segments and stay empty (active false) until build() (the hose coils back).
func clear() -> void:
	active = false
	_clear()


## Build again now (and keep following the ends).
func build() -> void:
	active = true
	_queued = false
	_tries = RESOLVE_FRAMES
	_rebuild()


func _process(_delta: float) -> void:
	if not active:
		return
	if tube == null and bodies.is_empty():
		if resolved() or _tries >= RESOLVE_FRAMES:
			if not _queued:
				_queue()
		else:
			_tries += 1
			if _tries == RESOLVE_FRAMES and not Engine.is_editor_hint():
				push_warning("PsxCable %s: anchor '%s' / '%s' not found" % [name, start_anchor, end_anchor])
		return
	if mode == "physical" and not Engine.is_editor_hint():
		return
	# follow moving ends: rebuild the tube when an end moved (anchors on static pieces: checked every 30 frames)
	_frame += 1
	if _frame % (30 if _static_ends() else 1) != 0:
		return
	if start_point().distance_to(_last_a) > 0.001 or end_point().distance_to(_last_b) > 0.001:
		_rebuild()


func _static_ends() -> bool:
	for n in [start_target(), end_target()]:
		if n != null and not (n is PsxCableAnchor and (n as PsxCableAnchor).piece != null):
			return false
	return not Engine.is_editor_hint()


func _build_tube() -> void:
	var n := segment_count()
	var pts := PsxCable.curve(start_point(), end_point(), slack, n)
	var local := PackedVector3Array()
	for p in pts:
		local.append(to_local(p))
	tube = MeshInstance3D.new()
	tube.name = "Tube"
	tube.mesh = PsxCable.tube_mesh(local, diameter() * 0.5, side_count())
	tube.extra_cull_margin = 2.0                  # the wind moves the vertices past the mesh bounds
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tube, false, Node.INTERNAL_MODE_BACK)
	var mat := wire_material(_colour(), "hybrid")
	tube.set_surface_override_material(0, mat)
	if mode == "sway":
		_sway_uniforms()
		if not Engine.is_editor_hint():
			var st := PsxWind.settings()
			if not st.changed.is_connected(_sway_uniforms):
				st.changed.connect(_sway_uniforms)


## The sway uniforms (mode 2): swing per m/s of wind = cable_sway x slack (m of sag).
func _sway_uniforms() -> void:
	if tube == null or not is_instance_valid(tube):
		return
	var st := PsxWind.settings()
	tube.set_instance_shader_parameter("wind_span", Vector4(2.0, 0.0, 0.0, st.f("cable_sway") * maxf(slack, 0.02)))
	tube.set_instance_shader_parameter("wind_wave", Vector4(st.f("cable_hz"), seed, 0.0, 0.0))


func _colour() -> Color:
	var c: Color = colour if colour.a > 0.0 else settings().v("colour")
	return PsxTuning.snap(c)


static var _wire_mats: Dictionary = {}


## The shared plain material of a cable colour: the atlas shader on a 1 x 1 texture (so it takes the wind), registered.
static func wire_material(c: Color, lighting: String) -> Material:
	var key := "%s|%s" % [c.to_html(false), lighting]
	if _wire_mats.has(key):
		return _wire_mats[key]
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(c.r, c.g, c.b, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var m := PsxProp.atlas_material(tex, lighting)
	PsxWind.register(m)
	_wire_mats[key] = m
	return m


## A tube mesh along points `pts` (local), radius r, `sides` sides: rings with parallel-transported frames, UV.x =
## metres / 0.5 along it, UV.y around, UV2.x = 0..1 along it (the wind weight), outward normals, capped ends open.
static func tube_mesh(pts: PackedVector3Array, r: float, sides: int) -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var total := maxf(PsxCable.polyline_length(pts), 0.0001)
	var along := 0.0
	var prev_n := Vector3.ZERO
	for i in pts.size():
		var tng: Vector3
		if i == 0:
			tng = pts[1] - pts[0]
		elif i == pts.size() - 1:
			tng = pts[i] - pts[i - 1]
		else:
			tng = pts[i + 1] - pts[i - 1]
		tng = tng.normalized()
		if i > 0:
			along += pts[i].distance_to(pts[i - 1])
		var nrm := prev_n
		if nrm == Vector3.ZERO:
			nrm = tng.cross(Vector3.UP if absf(tng.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
		nrm = (nrm - tng * nrm.dot(tng)).normalized()
		prev_n = nrm
		var bin := tng.cross(nrm)
		for k in sides + 1:
			var ang := TAU * float(k) / float(sides) + PI / float(sides)
			var d := nrm * cos(ang) + bin * sin(ang)
			vs.append(pts[i] + d * r)
			ns.append(d)
			uv.append(Vector2(along / 0.5, float(k) / float(sides)))
			uv2.append(Vector2(along / total, 0.0))
	var ring := sides + 1
	for i in pts.size() - 1:
		for k in sides:
			var a := i * ring + k
			var b := a + ring
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# ------------------------------------------------------------------ physical mode
func _build_physical() -> void:
	var st := settings()
	var n := segment_count()
	var l := rest_length()
	if l > st.f("physical_max_m") + 0.001 and not has_meta("psx_long_ok"):
		push_warning("PsxCable %s: physical cable %.1f m is longer than physical_max_m %.1f m (short cables only)" % [name, l, st.f("physical_max_m")])
	var step := l / float(n)
	var path := layout if layout.size() >= 2 else PsxCable.curve(start_point(), end_point(), slack, 64)
	var pts := PsxCable.resample(path, n, step)
	var r := maxf(diameter() * 0.5, 0.008)
	var kg := (kg_per_m if kg_per_m > 0.0 else st.f("kg_per_m")) * step
	var seg_mesh := segment_mesh
	if seg_mesh == null:
		seg_mesh = PsxCable.tube_mesh(PackedVector3Array([Vector3(0, -step * 0.5, 0), Vector3(0, step * 0.5, 0)]), diameter() * 0.5, side_count())
	var mesh_len := maxf(seg_mesh.get_aabb().size.y, 0.001)
	for i in n:
		var a := pts[i]
		var b := pts[i + 1]
		var seg := RigidBody3D.new()
		seg.name = "Segment%d" % i
		seg.mass = maxf(kg, 0.005)
		seg.linear_damp = st.f("linear_damp")
		seg.angular_damp = st.f("angular_damp")
		seg.continuous_cd = true
		seg.set_meta("psx_cable", self)
		seg.set_meta("psx_seg_len", step)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = r
		cap.height = maxf(step, 2.0 * r + 0.001)
		cs.shape = cap
		seg.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = seg_mesh
		mi.scale = Vector3(1, step / mesh_len * 1.06, 1)     # a little overlap hides the joints
		if segment_material != null:
			mi.material_override = segment_material
		else:
			mi.material_override = wire_material(_colour(), "hybrid")
		seg.add_child(mi)
		var dir := (b - a).normalized()
		var basis := Basis(Quaternion(Vector3.UP, dir)) if dir.length() > 0.5 else Basis()
		seg.transform = global_transform.affine_inverse() * Transform3D(basis, (a + b) * 0.5)
		add_child(seg, false, Node.INTERNAL_MODE_BACK)
		bodies.append(seg)
	for i in n - 1:
		_pin(bodies[i], bodies[i + 1], pts[i + 1])
	# the ends: an anchor / node / position (a kinematic body that follows it), the end body, or free
	_anchor_bodies[0] = _end_anchor_body(start_point(), "StartAnchor")
	_pin(bodies[0], _anchor_bodies[0], pts[0])
	if end_body != null and is_instance_valid(end_body):
		# the end body's tie point onto the last segment's end (the layout may end elsewhere)
		end_body.global_position += pts[n] - end_body.global_transform * end_body_point
		_pin(bodies[n - 1], end_body, pts[n])
	elif end_anchor != "" or not end_node.is_empty() or has_meta("psx_end_fixed"):
		_anchor_bodies[1] = _end_anchor_body(end_point(), "EndAnchor")
		_pin(bodies[n - 1], _anchor_bodies[1], pts[n])


func _end_anchor_body(at: Vector3, nm: String) -> AnimatableBody3D:
	var ab := AnimatableBody3D.new()
	ab.name = nm
	ab.sync_to_physics = false
	ab.collision_layer = 0
	ab.collision_mask = 0
	ab.transform = global_transform.affine_inverse() * Transform3D(Basis(), at)
	add_child(ab, false, Node.INTERNAL_MODE_BACK)
	return ab


func _pin(a: PhysicsBody3D, b: PhysicsBody3D, at: Vector3) -> void:
	var j := PinJoint3D.new()
	j.name = "Pin%d" % joints.size()
	add_child(j, false, Node.INTERNAL_MODE_BACK)
	j.global_position = at
	j.node_a = j.get_path_to(a)
	if b != null:
		j.node_b = j.get_path_to(b)
	joints.append(j)


func _physics_process(_delta: float) -> void:
	if bodies.is_empty():
		return
	# the kinematic end bodies follow their anchors
	if _anchor_bodies[0] != null and is_instance_valid(_anchor_bodies[0]):
		(_anchor_bodies[0] as Node3D).global_position = start_point()
	if _anchor_bodies[1] != null and is_instance_valid(_anchor_bodies[1]):
		var nb := end_target()
		if nb != null:
			(_anchor_bodies[1] as Node3D).global_position = nb.global_position


## Physical mode: the segment nearest to a global point (null if none).
func segment_near(p: Vector3) -> RigidBody3D:
	var best: RigidBody3D = null
	var bd := INF
	for b in bodies:
		if is_instance_valid(b) and b.global_position.distance_to(p) < bd:
			bd = b.global_position.distance_to(p)
			best = b
	return best


## Physical mode: the tip of the last segment (global), else the end point.
func tip() -> Vector3:
	if bodies.is_empty():
		return end_point()
	var b := bodies[bodies.size() - 1]
	return b.global_transform * Vector3(0, (b.get_meta("psx_seg_len", 0.25) as float) * 0.5, 0)
