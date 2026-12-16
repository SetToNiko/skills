class_name PsxBallistics
extends Node
## Bullets (eval fps_glock G2, decisions 2, 3, 5, 6, 32): real projectiles, gun-agnostic. Any gun calls
## PsxBallistics.fire(muzzle_transform, opts) (or fire_from(muzzle_node), or attach(mechanism, muzzle) to fire on
## FpMechanism `fired` with the shot's gas factor). One manager node (this class, made under the root on first use,
## name "PsxBallistics") steps every PsxBullet in _physics_process.
##
## FLIGHT: mass 7.45 g, muzzle speed 360 m/s x the shot's gas factor (ballistics.tres; a round may carry its own),
## gravity (project gravity x gravity_scale) and air drag (decision 41): the standard G1 drag function, ballistic
## coefficient 0.145 lb/in^2 (published G1 BCs of 115 gr 9 mm round-nose FMJ bullets: 0.14-0.15), air 1.225 kg/m^3,
## sound 340.3 m/s; deceleration rho v^2 Cd_G1(Mach) pi / (8 BC). Each physics step is cut into sweep_substeps (4),
## each integrated by the midpoint rule; a ray sweeps the chord from the last position to the new one
## (hit_back_faces off): nothing is skipped at 360 m/s (6 m per step), a 4 mm pane included; the chord is at most
## a (dt / n)^2 / 8 off the curve (~0.02 mm at 60 Hz, n = 4). Removed after max_range_m or lifetime_s.
## flight_table(speed, distances) integrates the same model finely (speed, time, drop at a distance).
##
## HIT: the surface type = the type of the hit face (surface_at: overrides, meta, the visual mesh face under the
## hit point -> its material -> psx_material_type, or for multi-type materials the listed type whose pristine
## roughness / metallic is nearest to the baked ORM texel at the hit UV; then the impact class; then fallback_type).
## Per type the library (materials.tres) gives bullet_stop_mm, ricochet_deg and decal (mark mm), pristine /
## decrepit; glTF extras psx_bullet_stop_mm / psx_ricochet_deg on the material, the mesh node, the shape or the body
## override them. Every hit goes through PsxImpact.hit with source "bullet" and the real energy 1/2 m v^2 (panes
## follow glass_rule; everything else its energy rule), and pushes a loose RigidBody3D by the momentum the bullet
## lost (m x (v_in - v_out), at the hit point).
## 1. PENETRATION (checked first, decision 40): the thickness along the path = a second ray from the far side (entry + dir x probe) back to the
##    entry, on the hit body only (a forward check catches a second part of the same body behind an air gap).
##    Energy-loss model (constant resisting force): the stop thickness S is measured at reference_energy E_ref,
##    so the material takes E_ref / S joules per mm; a part of thickness t costs E_ref x t / S. Through when
##    E_in - E_ref x t / S >= min_energy (at E_in = E_ref: t < S); it leaves at the exit with that energy, deflected
##    a little (exit_deflection_deg); entry + exit marks.
## 2. RICOCHET (not through): ricochet_deg > 0 (hard types: bare_metal, painted_metal, concrete, asphalt, ceramic)
##    and the path is flatter than it FROM THE SURFACE: it bounces (the normal part x ricochet_normal_keep,
##    renormalised, scattered), keeps ricochet_energy_keep of its energy; a streak mark. A thin sheet is shot through
##    at steep angles; at flat angles the path through it (t / sin angle) is too long and it ricochets.
## 3. STOP: otherwise it stops at the entry (removed); its mark stays. No fragments.
## Energy is never gained: every event's energy_out <= energy_in (F029).
##
## EVENTS (signals here + PsxEvents bus; source = the hit body, bullet_fired: the shooter or this node):
## bullet_fired, bullet_hit (kind entry / exit / ricochet / stop), bullet_penetrated, bullet_ricocheted,
## bullet_stopped, glass_holed. Marks: placeholder dark quads (hole, exit hole, streak; panes: hole + radial
## cracks) as INTERNAL children of the hit body, until the G3 generated decals. See res://psx/EVENTS.md "Bullets".

signal bullet_fired(bullet: PsxBullet, origin: Vector3, velocity: Vector3, energy: float, shot: int)
signal bullet_hit(bullet: PsxBullet, kind: String, surface_type: String, point: Vector3, normal: Vector3, energy: float, collider: Object)
signal bullet_penetrated(bullet: PsxBullet, surface_type: String, thickness_mm: float, energy_in: float, energy_out: float, entry: Vector3, exit: Vector3, collider: Object)
signal bullet_ricocheted(bullet: PsxBullet, surface_type: String, angle_deg: float, energy_in: float, energy_out: float, point: Vector3, collider: Object)
signal bullet_stopped(bullet: PsxBullet, surface_type: String, point: Vector3, energy: float, reason: String, collider: Object)
signal glass_holed(collider: Object, cls: String, point: Vector3, normal: Vector3, holes: int, broke: bool)

const PRESET := "res://psx/presets/ballistics.tres"
## Impact class -> surface type when nothing else names one.
const CLASS_TYPES := {"float_pane": "glass", "tempered": "glass", "vending_acrylic": "plastic", "bottle_glass": "glass",
	"terracotta": "ceramic", "ceramic": "ceramic", "padlock": "bare_metal", "breaker_box": "painted_metal"}
## Pane classes with a bullet rule (glass_rule).
const PANE_RULES := ["float_pane", "tempered", "vending_acrylic"]
const MARK_GROUP := "psx_bullet_marks"

static var _inst: PsxBallistics
static var _preset: PsxBallisticsPreset
static var _next_id := 1
static var _tris := {}          # Mesh -> [{verts, uvs}] per surface (triangle lists)
static var _imgs := {}          # Texture2D -> Image (decompressed)
static var _mark_mat: StandardMaterial3D
static var _bullet_mesh: Mesh
static var _bullet_mesh_looked := false

## Bullets in flight.
var bullets: Array[PsxBullet] = []
## Placeholder marks in the world (oldest first).
var marks: Array[Node3D] = []
## Shapes / bodies that carry bullet holes (weak refs), for clear_marks().
var _holders: Array[WeakRef] = []


# ------------------------------------------------------------------ settings, manager
## The live ballistics preset (a default instance if the file is missing).
static func settings() -> PsxBallisticsPreset:
	if _preset == null:
		_preset = PsxTuning.live(PRESET) as PsxBallisticsPreset
		if _preset == null:
			_preset = PsxBallisticsPreset.new()
	return _preset


## The manager node (made under the root on first use; a level may also add one itself).
static func instance() -> PsxBallistics:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var n := tree.root.get_node_or_null(^"PsxBallistics") as PsxBallistics
	if n == null:
		n = PsxBallistics.new()
		n.name = "PsxBallistics"
		tree.root.add_child.call_deferred(n)
	_inst = n
	return n


func _enter_tree() -> void:
	if _inst == null or not is_instance_valid(_inst) or not _inst.is_inside_tree():
		_inst = self


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _physics_process(delta: float) -> void:
	if bullets.is_empty():
		return
	for b in bullets.duplicate():
		if is_instance_valid(b) and b.alive and b.is_inside_tree():
			step_bullet(b, delta)
	bullets = bullets.filter(func(x): return is_instance_valid(x) and x.alive)


# ------------------------------------------------------------------ API: firing
## Kinetic energy of a bullet (J): 1/2 m v^2 (mass in grams).
static func bullet_energy(mass_g: float, speed: float) -> float:
	return 0.5 * mass_g / 1000.0 * speed * speed


## The drop (m) of a level shot over `distance` m at `speed` m/s IN VACUUM (no drag): 1/2 g (d / v)^2. With drag: flight_table().
static func drop_over(distance: float, speed: float) -> float:
	var t := distance / maxf(speed, 0.001)
	return 0.5 * gravity().length() * t * t


## The gravity on bullets (project gravity x gravity_scale).
static func gravity() -> Vector3:
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var gv: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector", Vector3.DOWN)
	return gv.normalized() * g * settings().f("gravity_scale")


## Fire one bullet from `muzzle` (world transform; the bullet leaves along muzzle.basis x forward, default +Z =
## Blender -Y, the pack's front and the Glock's SOCKET_muzzle "dir -Y"). opts (all optional):
##   gas (per-shot gas factor, 1.0), shot (shot index), seed (int; 0 = from shot / random), shooter (Node),
##   exclude (Array of CollisionObject3D / RID the rays ignore), mass_g, speed (muzzle speed at gas 1),
##   forward (Vector3, local), round (Dictionary: bullet_mass_g / muzzle_speed override the preset),
##   velocity (Vector3: the exact world velocity, overrides speed x gas x forward), mask.
## Returns the PsxBullet (stepped by the manager from the next physics frame).
static func fire(muzzle: Transform3D, opts: Dictionary = {}) -> PsxBullet:
	var st := settings()
	var mgr := instance()
	if mgr == null:
		return null
	var rnd: Dictionary = opts.get("round", {}) if opts.get("round", {}) is Dictionary else {}
	var b := PsxBullet.new()
	b.id = _next_id
	_next_id += 1
	b.name = "Bullet%d" % b.id
	b.mass = float(opts.get("mass_g", rnd.get("bullet_mass_g", st.f("bullet_mass_g")))) / 1000.0
	b.bc = float(opts.get("bc", rnd.get("bullet_bc", st.f("ballistic_coefficient"))))
	b.gas = float(opts.get("gas", 1.0))
	b.shot = int(opts.get("shot", 0))
	var sd := int(opts.get("seed", 0))
	if sd == 0:
		sd = hash([b.shot, b.id]) if b.shot != 0 else randi()
	b.seed_value = sd
	b.rng.seed = sd
	b.shooter = opts.get("shooter", null)
	b.mask = int(opts.get("mask", st.get("collision_mask")))
	for e in opts.get("exclude", []):
		if e is RID:
			b.exclude.append(e)
		elif e is CollisionObject3D:
			b.exclude.append((e as CollisionObject3D).get_rid())
	if b.shooter is CollisionObject3D:
		b.exclude.append((b.shooter as CollisionObject3D).get_rid())
	var fwd: Vector3 = opts.get("forward", Vector3.BACK)
	var dir := (muzzle.basis * fwd).normalized()
	var speed := float(opts.get("speed", rnd.get("muzzle_speed", st.f("muzzle_speed")))) * b.gas
	b.velocity = opts.get("velocity", dir * speed)
	b.pos = muzzle.origin
	b.origin = muzzle.origin
	b.path.append(b.pos)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = bullet_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	b.top_level = true
	if mgr.is_inside_tree():
		mgr.add_child(b)
	else:
		mgr.add_child.call_deferred(b)
	b.sync_node.call_deferred()
	mgr.bullets.append(b)
	var src: Node = b.shooter if b.shooter is Node else mgr
	mgr.bullet_fired.emit(b, b.origin, b.velocity, b.energy(), b.shot)
	PsxEventBus.send(&"bullet_fired", src, {"bullet": b.id, "origin": b.origin, "velocity": b.velocity,
		"energy": b.energy(), "shot": b.shot, "gas": b.gas, "seed": b.seed_value})
	return b


## Fire from a muzzle node (the gun's SOCKET_muzzle): its global transform; the forward axis from its extras
## psx_dir (a Blender axis such as "-Y"), else +Z (Blender -Y).
static func fire_from(muzzle: Node3D, opts: Dictionary = {}) -> PsxBullet:
	var o := opts.duplicate()
	if not o.has("forward"):
		o["forward"] = muzzle_forward(muzzle)
	return fire(muzzle.global_transform, o)


## The local forward axis of a muzzle node: extras psx_dir (Blender axis "+X", "-Y", ...) -> Godot; else +Z.
static func muzzle_forward(muzzle: Node) -> Vector3:
	var d = PsxProp.extra(muzzle, "psx_dir", null) if muzzle != null else null
	if d is String and String(d).length() == 2:
		var s := -1.0 if String(d)[0] == "-" else 1.0
		match String(d)[1].to_upper():
			"X": return Vector3(s, 0, 0)
			"Y": return Vector3(0, 0, -s)      # Blender y -> Godot -z
			"Z": return Vector3(0, s, 0)
	return Vector3.BACK


## Fire on every `fired` of a mechanism (FpMechanism or anything with that signal: shot, round, chamber, impulse,
## sample): from `muzzle` with the shot's gas factor (sample.gas), the shot index, a seed from the mechanism's
## random_seed and the shot (same seed = same paths). `opts` as fire() (shooter, exclude...). Returns the Callable
## connected (disconnect it with mechanism.fired.disconnect(c)).
static func attach(mechanism: Object, muzzle: Node3D, opts: Dictionary = {}) -> Callable:
	var c := func(shot: int, rnd: Dictionary, _chamber: String, _impulse: float, sample: Dictionary) -> void:
		if not is_instance_valid(muzzle):
			return
		var o := opts.duplicate()
		o["gas"] = float(sample.get("gas", 1.0))
		o["shot"] = shot
		o["round"] = rnd
		var base = mechanism.get("random_seed") if is_instance_valid(mechanism) else 0
		o["seed"] = hash([int(base) if base != null else 0, shot, "bullet"])
		fire_from(muzzle, o)
	mechanism.connect("fired", c)
	return c


## The bullet mesh: the node with extras psx_form "bullet" (or psx_projectile) of the preset's bullet_asset GLB,
## else a placeholder round-nose cylinder (9 x 15.5 mm, copper).
static func bullet_mesh() -> Mesh:
	if _bullet_mesh_looked:
		return _bullet_mesh
	_bullet_mesh_looked = true
	var a := PsxKit.asset(String(settings().get("bullet_asset")))
	if not a.is_empty() and ResourceLoader.exists(String(a.get("glb", ""))):
		var ps := load(String(a["glb"])) as PackedScene
		var inst := ps.instantiate() if ps != null else null
		if inst != null:
			for n in inst.find_children("*", "Node3D", true, false):
				if PsxProp.extra(n, "psx_form", "") == "bullet" or PsxProp.extra(n, "psx_projectile", false) == true:
					var mi := n as MeshInstance3D
					if mi == null:
						for k in n.find_children("*", "MeshInstance3D", true, false):
							mi = k
							break
					if mi != null and mi.mesh != null:
						_bullet_mesh = mi.mesh
						break
			inst.free()
	if _bullet_mesh == null:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0025
		cm.bottom_radius = 0.0045
		cm.height = 0.0155
		cm.radial_segments = 6
		cm.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.42, 0.22)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		cm.material = m
		_bullet_mesh = cm
	return _bullet_mesh


## Every bullet in flight.
static func in_flight() -> Array[PsxBullet]:
	var m := instance()
	var none: Array[PsxBullet] = []
	return m.bullets if m != null else none


# ------------------------------------------------------------------ flight
## Step one bullet by `dt` seconds (the manager does this each physics frame).
func step_bullet(b: PsxBullet, dt: float) -> void:
	var st := settings()
	var g := gravity()
	var t_left := dt
	var events := 0
	var max_events := int(st.f("max_events_per_step"))
	var space := b.get_world_3d().direct_space_state
	var sub := maxf(dt / maxf(st.f("sweep_substeps"), 1.0), 1e-4)   # the chord of each sub-step sweeps the curve
	var air := air_model(b)
	while t_left > 1e-7 and b.alive:
		var p0 := b.pos
		var v0 := b.velocity
		var ts := minf(t_left, sub)
		# midpoint (RK2) step of gravity + G1 drag: the acceleration at the half-step velocity
		var a := g + drag_accel(v0 + (g + drag_accel(v0, air)) * ts * 0.5, air)
		var p1 := p0 + v0 * ts + 0.5 * a * ts * ts
		var hit := _ray(space, p0, p1, b.exclude, b.mask)
		if hit.is_empty():
			b.travelled += p0.distance_to(p1)
			b.pos = p1
			b.velocity = v0 + a * ts
			t_left -= ts
			continue
		var seg := maxf(p0.distance_to(p1), 1e-9)
		var d := p0.distance_to(hit["position"])
		var th := ts * clampf(d / seg, 0.0, 1.0)
		b.velocity = v0 + a * th
		b.pos = hit["position"]
		b.travelled += d
		t_left -= th
		b.path.append(b.pos)
		_impact(b, hit, space)
		events += 1
		if events >= max_events:
			break
	b.age += dt
	if b.alive and (b.travelled >= st.f("max_range_m") or b.age >= st.f("lifetime_s")):
		_end(b, "range" if b.travelled >= st.f("max_range_m") else "lifetime", null, "", b.pos)
		return
	if b.alive:
		if b.path.size() < 4000:
			b.path.append(b.pos)
		b.sync_node()


## The standard G1 drag function: Cd of the G1 reference projectile by Mach number (the published G1 table, as in
## McCoy, "Modern Exterior Ballistics", and the JBM / GNU ballistics tables).
const G1_MACH := [0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.55, 0.6, 0.7, 0.725, 0.75, 0.775, 0.8,
	0.825, 0.85, 0.875, 0.9, 0.925, 0.95, 0.975, 1.0, 1.025, 1.05, 1.075, 1.1, 1.125, 1.15, 1.2, 1.25, 1.3, 1.35, 1.4,
	1.45, 1.5, 1.55, 1.6, 1.65, 1.7, 1.75, 1.8, 1.85, 1.9, 1.95, 2.0, 2.05, 2.1, 2.15, 2.2, 2.25, 2.3, 2.35, 2.4, 2.45,
	2.5, 2.6, 2.7, 2.8, 2.9, 3.0, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 4.0, 4.2, 4.4, 4.6, 4.8, 5.0]
const G1_CD := [0.2629, 0.2558, 0.2487, 0.2413, 0.2344, 0.2278, 0.2214, 0.2155, 0.2104, 0.2061, 0.2032, 0.2020, 0.2034,
	0.2165, 0.2230, 0.2313, 0.2417, 0.2546, 0.2706, 0.2901, 0.3136, 0.3415, 0.3734, 0.4084, 0.4448, 0.4805, 0.5136,
	0.5427, 0.5677, 0.5883, 0.6053, 0.6191, 0.6393, 0.6518, 0.6589, 0.6621, 0.6625, 0.6607, 0.6573, 0.6528, 0.6474,
	0.6413, 0.6347, 0.6280, 0.6210, 0.6141, 0.6072, 0.6003, 0.5934, 0.5867, 0.5804, 0.5743, 0.5685, 0.5630, 0.5577,
	0.5527, 0.5481, 0.5438, 0.5397, 0.5325, 0.5264, 0.5211, 0.5168, 0.5133, 0.5105, 0.5084, 0.5067, 0.5054, 0.5040,
	0.5030, 0.5022, 0.5016, 0.5010, 0.5006, 0.4998, 0.4995, 0.4992, 0.4990, 0.4988]
## 1 lb/in^2 in kg/m^2 (a G1 ballistic coefficient in SI).
const BC_SI := 703.0696


## Cd of the G1 standard projectile at Mach `m` (linear between the table points).
static func g1_cd(m: float) -> float:
	if m <= 0.0:
		return G1_CD[0]
	var i := G1_MACH.bsearch(m)
	if i >= G1_MACH.size():
		return G1_CD[-1]
	if i == 0:
		return G1_CD[0]
	var t: float = (float(m) - float(G1_MACH[i - 1])) / (float(G1_MACH[i]) - float(G1_MACH[i - 1]))
	return lerpf(float(G1_CD[i - 1]), float(G1_CD[i]), t)


## The air values of a bullet (or the preset defaults when `b` is null): {on, k (= rho pi / (8 BC_SI)), sound}.
static func air_model(b: PsxBullet = null) -> Dictionary:
	var st := settings()
	var bc: float = b.bc if b != null and b.bc > 0.0 else st.f("ballistic_coefficient")
	var on := String(st.get("drag_model")).to_lower() == "g1" and bc > 0.0
	return {"on": on, "k": st.f("air_density") * PI / (8.0 * bc * BC_SI) if on else 0.0, "sound": st.f("speed_of_sound")}


## The drag deceleration (m/s^2, against the velocity) of the G1 model: rho v^2 Cd_G1(M) pi / (8 BC), BC in kg/m^2.
static func drag_accel(v: Vector3, air: Dictionary) -> Vector3:
	if not air.get("on", false):
		return Vector3.ZERO
	var sp := v.length()
	if sp < 1e-6:
		return Vector3.ZERO
	return -v / sp * float(air["k"]) * sp * sp * g1_cd(sp / float(air["sound"]))


## A level shot in still air, integrated finely (RK4, `dt`) with the same model as the flight (gravity + drag):
## for each distance (m) {distance, time, speed, drop, energy}. The tests and the review table use it.
static func flight_table(speed: float, distances: Array, mass_g: float = -1.0, dt: float = 1e-5) -> Array:
	var air := air_model()
	var g := gravity()
	var m := (mass_g if mass_g > 0.0 else settings().f("bullet_mass_g")) / 1000.0
	var p := Vector3.ZERO
	var v := Vector3(speed, 0, 0)
	var t := 0.0
	var out: Array = []
	var todo := distances.duplicate()
	todo.sort()
	var f := func(vel: Vector3) -> Vector3: return g + drag_accel(vel, air)
	while not todo.is_empty() and t < 30.0:
		var k1v: Vector3 = f.call(v); var k1p := v
		var k2v: Vector3 = f.call(v + k1v * dt * 0.5); var k2p := v + k1v * dt * 0.5
		var k3v: Vector3 = f.call(v + k2v * dt * 0.5); var k3p := v + k2v * dt * 0.5
		var k4v: Vector3 = f.call(v + k3v * dt); var k4p := v + k3v * dt
		var np := p + (k1p + 2.0 * k2p + 2.0 * k3p + k4p) * dt / 6.0
		var nv := v + (k1v + 2.0 * k2v + 2.0 * k3v + k4v) * dt / 6.0
		while not todo.is_empty() and np.x >= float(todo[0]):
			var w := (float(todo[0]) - p.x) / maxf(np.x - p.x, 1e-12)
			var vv := v.lerp(nv, w)
			out.append({"distance": float(todo[0]), "time": t + dt * w, "speed": vv.length(), "drop": -lerpf(p.y, np.y, w),
				"energy": 0.5 * m * vv.length_squared()})
			todo.pop_front()
		p = np
		v = nv
		t += dt
	return out


static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID], mask: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
	q.hit_back_faces = false
	q.hit_from_inside = false
	q.collide_with_areas = false
	return space.intersect_ray(q)


## The first hit on `target` along a -> b (other bodies skipped); {} if none.
static func _ray_on(space: PhysicsDirectSpaceState3D, target: Object, a: Vector3, b: Vector3, mask: int) -> Dictionary:
	var ex: Array[RID] = []
	for i in 12:
		var h := _ray(space, a, b, ex, mask | 0xFFFFFFFF)
		if h.is_empty():
			return {}
		if h["collider"] == target:
			return h
		var c = h["collider"]
		if c is CollisionObject3D:
			ex.append((c as CollisionObject3D).get_rid())
		else:
			ex.append(h["rid"])
	return {}


## The path through a thin box (a pane: its thinnest axis is the normal) from the point `p` where the bullet met the
## hit body along `dir`: {thickness (path length inside the slab), exit (on its far face), normal}; {} if not a box.
static func pane_slab(shape, p: Vector3, dir: Vector3) -> Dictionary:
	if shape == null or not is_instance_valid(shape) or not (shape is CollisionShape3D) or not ((shape as CollisionShape3D).shape is BoxShape3D):
		return {}
	var cs := shape as CollisionShape3D
	var sz := (cs.shape as BoxShape3D).size
	var thin := 0
	for k in 3:
		if sz[k] < sz[thin]:
			thin = k
	var xf := cs.global_transform
	var np := (xf.basis[thin] as Vector3).normalized()
	if np.dot(dir) < 0.0:
		np = -np
	var c := np.dot(dir)
	if c < 0.05:
		return {}
	var ht := sz[thin] * 0.5 * (xf.basis[thin] as Vector3).length()
	var s_far := (ht - (p - xf.origin).dot(np)) / c
	var s_near := (-ht - (p - xf.origin).dot(np)) / c
	return {"thickness": 2.0 * ht / c, "exit": p + dir * maxf(s_far, 0.0), "normal": np, "entry_s": s_near}


## The thickness (m) of `collider` along `dir` from the entry point `entry`, measured with a ray from the far side
## (entry + dir x max_m) back to the entry; INF when the part is thicker than max_m (or the far end is inside it).
## A second (forward) ray catches another part of the same body behind an air gap. {thickness, exit, normal}.
static func thickness_along(space: PhysicsDirectSpaceState3D, collider: Object, entry: Vector3, dir: Vector3, max_m: float) -> Dictionary:
	var eps := 0.0005
	var far := entry + dir * max_m
	for i in 6:
		var back := _ray_on(space, collider, far, entry - dir * eps, 0xFFFFFFFF)
		if back.is_empty():
			return {"thickness": INF}
		var x: Vector3 = back["position"]
		var fwd := _ray_on(space, collider, entry + dir * eps, x - dir * eps, 0xFFFFFFFF)
		if fwd.is_empty():
			return {"thickness": entry.distance_to(x), "exit": x, "normal": back["normal"]}
		far = (fwd["position"] as Vector3) - dir * eps
	return {"thickness": INF}


func _impact(b: PsxBullet, hit: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	var st := settings()
	var collider: Object = hit["collider"]
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	var p: Vector3 = hit["position"]
	var dir := b.velocity.normalized()
	if n.dot(dir) > 0.0:
		n = -n
	var e_in := b.energy()
	var cs := PsxImpact.shape_of(collider, int(hit.get("shape", -1)))
	var surf := surface_at(collider, cs, p, dir)
	var stype := String(surf["type"])
	var angle := rad_to_deg(asin(clampf(-dir.dot(n), 0.0, 1.0)))
	var e_ref := st.f("reference_energy")
	var min_e := st.f("min_energy")
	var kind := "stop"
	var th := {"thickness": INF}
	var e_out := 0.0
	var stop_m := float(surf["stop_mm"]) / 1000.0
	if e_in < min_e:
		kind = "spent"
	else:
		# penetration first (decision 40): a thin sheet is shot through at steep angles; the path through it grows
		# as 1 / sin(angle), so at flat angles it is too thick and the ricochet rule decides
		if stop_m > 0.0:
			var probe := stop_m * e_in / e_ref + st.f("probe_margin_mm") / 1000.0
			th = thickness_along(space, collider, p, dir, probe)
			if is_finite(float(th["thickness"])):
				e_out = e_in - e_ref * float(th["thickness"]) / stop_m
				if e_out >= min_e:
					kind = "through"
		if kind != "through":
			e_out = 0.0
			if float(surf["ricochet_deg"]) > 0.0 and angle < float(surf["ricochet_deg"]):
				kind = "ricochet"
				e_out = e_in * st.f("ricochet_energy_keep")
	e_out = clampf(e_out, 0.0, e_in)
	# the impact system first (thickness already measured: a pane may turn off, a bottle may be freed)
	var h := {"collider": collider, "shape": cs, "point": p, "normal": n, "dir": dir, "energy": e_in,
		"source": "bullet", "synthetic": false, "bullet": b.id, "bullet_kind": kind, "surface_type": stype}
	PsxImpact.hit(h)
	var pane := String(h.get("bullet_glass", ""))
	var pane_broke := pane != "" and bool(h.get("break", false)) and bool(h.get("used", false))
	if pane != "" and kind != "ricochet" and kind != "spent":
		# a pane (also one a receiver re-aimed the hit at: a leaf's box, a vending rail): the glass slab decides
		var slab := pane_slab(h.get("shape"), p, dir)
		if not slab.is_empty():
			stype = String(CLASS_TYPES.get(pane, stype))
			surf = type_values(stype)
			var sm := float(surf["stop_mm"]) / 1000.0
			th = slab
			e_out = clampf(e_in - e_ref * float(slab["thickness"]) / maxf(sm, 1e-6), 0.0, e_in)
			kind = "through" if e_out >= min_e else "stop"
			if kind == "stop":
				e_out = 0.0
	var src: Node = collider as Node if collider is Node and is_instance_valid(collider) else self
	if pane != "":
		var holes := int(h.get("bullet_holes", 0))
		glass_holed.emit(collider, pane, p, n, holes, pane_broke)
		PsxEventBus.send(&"glass_holed", src, {"cls": pane, "point": p, "normal": n, "holes": holes, "broke": pane_broke, "bullet": b.id})
		if pane_broke:
			_unmark_shape(cs)
	var v_in := b.velocity
	var size := float(surf["decal"]) / 1000.0
	match kind:
		"ricochet":
			var vn := dir.dot(n) * n
			var nd := (dir - vn) - vn * st.f("ricochet_normal_keep")
			nd = _scatter(b, nd.normalized(), st.f("ricochet_scatter_deg"))
			if nd.dot(n) < 0.02:
				nd = (nd - n * (nd.dot(n) - 0.02)).normalized()
			b.velocity = nd * sqrt(2.0 * e_out / b.mass)
			b.pos = p + n * 0.001
			if pane == "" or not pane_broke:
				_mark(collider, cs, p, n, size, "streak", dir, "", b)
			_record(b, "ricochet", stype, p, n, e_in, collider, src)
			bullet_ricocheted.emit(b, stype, angle, e_in, e_out, p, collider)
			PsxEventBus.send(&"bullet_ricocheted", src, {"bullet": b.id, "surface_type": stype, "angle_deg": angle,
				"energy_in": e_in, "energy_out": e_out, "point": p})
		"through":
			var x: Vector3 = th["exit"]
			var xn: Vector3 = (th["normal"] as Vector3).normalized()
			if xn.dot(dir) < 0.0:
				xn = -xn
			if not pane_broke:
				if pane != "" and pane != "tempered":
					_glass_mark(collider, cs, p, n, size, pane, b)
				else:
					_mark(collider, cs, p, n, size, "entry", dir, "", b)
			_record(b, "entry", stype, p, n, e_in, collider, src)
			var nd2 := _scatter(b, dir, st.f("exit_deflection_deg"))
			b.velocity = nd2 * sqrt(2.0 * e_out / b.mass)
			b.pos = x + dir * 0.0005
			b.travelled += p.distance_to(x)
			b.path.append(x)
			if not pane_broke and is_instance_valid(collider):
				_mark(collider, cs, x, xn, size * st.f("exit_scale"), "exit", dir, "", b)
			_record(b, "exit", stype, x, xn, e_out, collider, src)
			var tmm := float(th["thickness"]) * 1000.0
			bullet_penetrated.emit(b, stype, tmm, e_in, e_out, p, x, collider)
			PsxEventBus.send(&"bullet_penetrated", src, {"bullet": b.id, "surface_type": stype, "thickness_mm": tmm,
				"energy_in": e_in, "energy_out": e_out, "entry": p, "exit": x})
		_:
			if not pane_broke:
				if pane != "" and pane != "tempered":
					_glass_mark(collider, cs, p, n, size, pane, b)
				else:
					_mark(collider, cs, p, n, size, "entry", dir, "", b)
			_record(b, "stop", stype, p, n, e_in, collider, src)
			b.velocity = Vector3.ZERO
			_end(b, "material" if kind == "stop" else "spent", collider, stype, p, e_in, src)
	# the momentum the bullet lost goes into a loose body
	if collider is RigidBody3D and is_instance_valid(collider) and not (collider as RigidBody3D).freeze and (collider as Node).is_inside_tree():
		var rb := collider as RigidBody3D
		rb.apply_impulse((v_in - b.velocity) * b.mass, p - rb.global_position)


func _record(b: PsxBullet, kind: String, stype: String, p: Vector3, n: Vector3, e: float, collider: Object, src: Node) -> void:
	b.hits.append({"kind": kind, "type": stype, "point": p, "normal": n, "energy": e, "collider": collider})
	bullet_hit.emit(b, kind, stype, p, n, e, collider)
	PsxEventBus.send(&"bullet_hit", src, {"bullet": b.id, "kind": kind, "surface_type": stype, "point": p, "normal": n, "energy": e})


func _end(b: PsxBullet, reason: String, collider: Object, stype: String, p: Vector3, e: float = -1.0, src: Node = null) -> void:
	b.alive = false
	b.stop_reason = reason
	if e < 0.0:
		e = b.energy()
	if src == null:
		src = self
	bullet_stopped.emit(b, stype, p, e, reason, collider)
	PsxEventBus.send(&"bullet_stopped", src, {"bullet": b.id, "surface_type": stype, "point": p, "energy": e, "reason": reason})
	bullets.erase(b)
	b.queue_free()


## A direction turned by a random angle (gaussian, sigma `deg`, clamped at 2.5 sigma) about a random axis.
static func _scatter(b: PsxBullet, d: Vector3, deg: float) -> Vector3:
	if deg <= 0.0:
		return d
	var ang := deg_to_rad(deg) * clampf(b.rng.randfn(0.0, 1.0), -2.5, 2.5)
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var a := up.cross(d).normalized().rotated(d, b.rng.randf() * TAU)
	return d.rotated(a, ang).normalized()


# ------------------------------------------------------------------ the bullet rule on panes (PsxImpact hook)
## Whether a hit Dictionary comes from a bullet (h.source "bullet").
static func is_bullet(h: Dictionary) -> bool:
	var s = h.get("source")
	return s is String and s == "bullet" or s is StringName and s == &"bullet"


## Called by PsxImpact.hit / reclassify for bullet hits: the pane classes follow decision 3 instead of the energy
## rule. float_pane: a hole (+ radial cracks), the pane stays; the hole that reaches float_pane_bullet_holes
## (impact.tres, 4 / 2) breaks it (large jagged shards). tempered: one bullet shatters the whole pane (cubes).
## vending_acrylic: a hole + a small crack star, never shatters. Uses the <class>_damage / psx_holes hook: the holes
## are listed in the meta psx_holes of the hit shape (else the body), psx_damage adds the energies. Sets h.break,
## h.damage, h.bullet_glass (the class), h.bullet_holes. Other classes: untouched (energy rule).
static func glass_rule(h: Dictionary) -> void:
	var cls := String(h.get("class", ""))
	if not cls in PANE_RULES:
		return
	var sh: Object = h.get("shape")
	var holder: Object = sh if sh != null and is_instance_valid(sh) else h.get("collider")
	if holder == null or not is_instance_valid(holder):
		return
	if h.get("bullet_ruled") == holder:
		return                                 # already counted (a receiver re-aimed the hit at the same pane)
	h["bullet_ruled"] = holder
	h["bullet_glass"] = cls
	if cls == "tempered":
		h["break"] = true
		h["damage"] = false
		h["bullet_holes"] = 0
		return
	var holes: Array = holder.get_meta("psx_holes", [])
	if not bool(h.get("damage", false)):        # the energy rule's damage block did not count it already
		holes.append(h.get("point", Vector3.ZERO))
		holder.set_meta("psx_holes", holes)
		holder.set_meta("psx_damage", float(holder.get_meta("psx_damage", 0.0)) + float(h.get("energy", 0.0)))
	h["damage"] = true
	h["bullet_holes"] = holes.size()
	var inst := instance()
	if inst != null:
		inst._holders.append(weakref(holder))
	if cls == "float_pane":
		var need := maxi(1, int(round(PsxImpact.settings().f("float_pane_bullet_holes"))))
		h["break"] = holes.size() >= need
		if h["break"]:
			holder.remove_meta("psx_holes")        # the restored pane starts without holes
			holder.remove_meta("psx_damage")
	else:
		h["break"] = false                     # vending_acrylic: never shatters from bullets


## The bullet holes counted on a pane shape (or body) now.
static func holes_of(holder: Object) -> int:
	return (holder.get_meta("psx_holes", []) as Array).size() if holder != null and is_instance_valid(holder) else 0


## API: the entry of a bullet of `energy` J at `point` on `collider` (normal out of the surface, dir = travel)
## without a flight: the same rule as a flying bullet (a bullet is fired at the point from 0.5 m out, with the speed
## for that energy). Returns the PsxBullet (its hits after the next physics frame).
static func apply_bullet_hit(collider: Object, point: Vector3, normal: Vector3, dir: Vector3, energy: float, opts: Dictionary = {}) -> PsxBullet:
	var o := opts.duplicate()
	var m := float(o.get("mass_g", settings().f("bullet_mass_g"))) / 1000.0
	var d := dir.normalized()
	o["velocity"] = d * sqrt(2.0 * energy / m)
	var ex: Array = o.get("exclude", [])
	o["exclude"] = ex
	return fire(Transform3D(Basis(), point - d * 0.5), o)


# ------------------------------------------------------------------ surface types
## The bullet values of a type now (library, live): {type, stop_mm, ricochet_deg, decal}.
static func type_values(t: String) -> Dictionary:
	var l := PsxMaterialLibrary.lib()
	if not PsxMaterialLibrary.has_type(t):
		return {"type": t, "stop_mm": 0.0, "ricochet_deg": 0.0, "decal": 10.0}
	return {"type": t, "stop_mm": l.value(t, "bullet_stop_mm"), "ricochet_deg": l.value(t, "ricochet_deg"), "decal": l.value(t, "decal")}


## The surface of a hit: {type, stop_mm, ricochet_deg, decal, via, mesh, surface, uv}. See the class comment.
static func surface_at(collider: Object, shape: Object, point: Vector3, dir: Vector3) -> Dictionary:
	var over := {}
	var t := ""
	var via := ""
	var nodes: Array = []
	if shape != null and is_instance_valid(shape):
		nodes.append(shape)
	if collider is Node and is_instance_valid(collider):
		nodes.append(collider)
	for n in nodes:
		_overrides(n, over)
		if t == "":
			var mt = PsxProp.extra(n, "psx_material_type", null)
			if mt is String and PsxMaterialLibrary.has_type(mt):
				t = mt
				via = "meta"
	var face := {}
	if collider is Node and is_instance_valid(collider):
		face = face_at(collider as Node, point, dir)
	if not face.is_empty():
		var mi: MeshInstance3D = face["mesh"]
		var walk: Node = mi
		while walk != null and walk != collider:
			_overrides(walk, over)
			walk = walk.get_parent()
		var mat: Material = face.get("material")
		if mat != null:
			var ex = mat.get_meta("extras", {})
			if ex is Dictionary:
				for k in ["psx_bullet_stop_mm", "psx_ricochet_deg"]:
					if ex.has(k) and not over.has(k):
						over[k] = float(ex[k])
			if t == "":
				t = type_of_material(mat, face.get("uv", Vector2.ZERO))
				if t != "":
					via = "face"
	if t == "":
		var cls := PsxImpact.class_of(collider, shape)
		if CLASS_TYPES.has(cls):
			t = CLASS_TYPES[cls]
			via = "class"
	if t == "":
		t = String(settings().get("fallback_type"))
		via = "fallback"
	var out := type_values(t)
	if over.has("psx_bullet_stop_mm"):
		out["stop_mm"] = float(over["psx_bullet_stop_mm"])
		via += "+stop_override"
	if over.has("psx_ricochet_deg"):
		out["ricochet_deg"] = float(over["psx_ricochet_deg"])
		via += "+ricochet_override"
	out["via"] = via
	out["face"] = face
	return out


static func _overrides(n: Object, over: Dictionary) -> void:
	if not n is Node:
		return
	for k in ["psx_bullet_stop_mm", "psx_ricochet_deg"]:
		if over.has(k):
			continue
		var v = PsxProp.extra(n as Node, k, null)
		if v is float or v is int:
			over[k] = float(v)


## The library type of a material at a UV: psx_material_type (one type); a multi-type material: the listed type
## whose pristine roughness / metallic is nearest to the baked ORM texel (G, B) at `uv` (no readable ORM: the first
## listed type). "" = no library data.
static func type_of_material(mat: Material, uv: Vector2) -> String:
	var info := PsxMaterialLibrary.info_of(mat)
	if info.is_empty():
		return ""
	var single := String(info.get("single", ""))
	if single != "":
		return single
	var ts: Array = info.get("types", [])
	if ts.is_empty():
		return ""
	var orm: Texture2D = info.get("orm", null)
	var img := _image(orm)
	if img == null or ts.size() == 1:
		return String(ts[0])
	var x := clampi(int(fposmod(uv.x, 1.0) * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int(fposmod(uv.y, 1.0) * img.get_height()), 0, img.get_height() - 1)
	var c := img.get_pixel(x, y)
	var best := ""
	var bd := INF
	for t in ts:
		var dd := pow(PsxMaterialLibrary.baked(t, "roughness") - c.g, 2) + pow(PsxMaterialLibrary.baked(t, "metallic") - c.b, 2)
		if dd < bd - 1e-6:
			bd = dd
			best = String(t)
	return best


static func _image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	if not _imgs.has(tex):
		var img := tex.get_image()
		if img != null and img.is_compressed():
			if img.decompress() != OK:
				img = null
		_imgs[tex] = img
	return _imgs[tex]


## The visual face under a hit point: the MeshInstance3D (under the body, else under the body's parent: a building's
## static body sits beside its pieces) whose triangle the line point -/+ 5 cm along `dir` crosses nearest to the
## point. {mesh, surface, uv, material, distance}; {} if none.
static func face_at(body: Node, point: Vector3, dir: Vector3) -> Dictionary:
	var cands := body.find_children("*", "MeshInstance3D", true, false)
	var par := body.get_parent()
	if cands.is_empty() and par != null and par != body.get_tree().root:
		cands = par.find_children("*", "MeshInstance3D", true, false)
	var best := {}
	var bd := INF
	var reach := 0.05
	var n := 0
	for c in cands:
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree() or mi.is_in_group(MARK_GROUP) or mi.is_queued_for_deletion():
			continue
		var gx := mi.global_transform
		var box := gx * mi.get_aabb()
		if not box.grow(reach).has_point(point):
			continue
		n += 1
		if n > 64:
			break
		var inv := gx.affine_inverse()
		var a := inv * (point - dir * reach)
		var bb := inv * (point + dir * reach)
		var lp := inv * point
		var surfs := _mesh_tris(mi.mesh)
		for s in surfs.size():
			var verts: PackedVector3Array = surfs[s]["verts"]
			var uvs: PackedVector2Array = surfs[s]["uvs"]
			for i in range(0, verts.size() - 2, 3):
				var hp = Geometry3D.segment_intersects_triangle(a, bb, verts[i], verts[i + 1], verts[i + 2])
				if hp == null:
					continue
				var dist := (gx * (hp as Vector3)).distance_to(point)
				if dist < bd:
					bd = dist
					var uv := Vector2.ZERO
					if uvs.size() == verts.size():
						var w := _bary(hp, verts[i], verts[i + 1], verts[i + 2])
						uv = uvs[i] * w.x + uvs[i + 1] * w.y + uvs[i + 2] * w.z
					best = {"mesh": mi, "surface": s, "uv": uv, "material": mi.get_active_material(s), "distance": dist, "local": lp}
	return best


static func _bary(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var d00 := v0.dot(v0); var d01 := v0.dot(v1); var d11 := v1.dot(v1)
	var d20 := v2.dot(v0); var d21 := v2.dot(v1)
	var den := d00 * d11 - d01 * d01
	if absf(den) < 1e-12:
		return Vector3(1, 0, 0)
	var v := (d11 * d20 - d01 * d21) / den
	var w := (d00 * d21 - d01 * d20) / den
	return Vector3(1.0 - v - w, v, w)


## Triangle lists per surface of a mesh (cached): [{verts, uvs}].
static func _mesh_tris(m: Mesh) -> Array:
	if _tris.has(m):
		return _tris[m]
	var out: Array = []
	for s in m.get_surface_count():
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var prim := Mesh.PRIMITIVE_TRIANGLES
		if m is ArrayMesh:
			prim = (m as ArrayMesh).surface_get_primitive_type(s)
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			var arr := m.surface_get_arrays(s)
			var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null else PackedVector3Array()
			var pu = arr[Mesh.ARRAY_TEX_UV] if arr.size() > Mesh.ARRAY_TEX_UV else null
			var idx = arr[Mesh.ARRAY_INDEX] if arr.size() > Mesh.ARRAY_INDEX else null
			if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
				for i in idx:
					verts.append(pv[i])
					if pu is PackedVector2Array and (pu as PackedVector2Array).size() == pv.size():
						uvs.append(pu[i])
			else:
				verts = pv
				if pu is PackedVector2Array:
					uvs = pu
		out.append({"verts": verts, "uvs": uvs})
	_tris[m] = out
	return out


# ------------------------------------------------------------------ marks (placeholders for the G3 decals)
static func _material() -> StandardMaterial3D:
	if _mark_mat == null:
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mark_mat.albedo_color = PsxTuning.snap(settings().v("mark_colour"))
	return _mark_mat


## A basis with z = the surface normal and y along `along` projected on the surface.
static func _surface_basis(n: Vector3, along: Vector3) -> Basis:
	var y := along - n * along.dot(n)
	if y.length() < 0.001:
		y = Vector3.UP - n * Vector3.UP.dot(n)
		if y.length() < 0.001:
			y = Vector3.FORWARD - n * Vector3.FORWARD.dot(n)
	y = y.normalized()
	var x := y.cross(n).normalized()
	return Basis(x, y, n)


func _attach(body: Object, mark: Node3D, xf: Transform3D, shape: Object, kind: String) -> void:
	mark.add_to_group(MARK_GROUP)
	mark.set_meta("psx_mark_kind", kind)
	if shape != null and is_instance_valid(shape):
		mark.set_meta("psx_mark_shape", shape.get_instance_id())
	var parent: Node = body as Node if body is Node and is_instance_valid(body) and (body as Node).is_inside_tree() else self
	parent.add_child(mark, false, Node.INTERNAL_MODE_BACK)
	mark.global_transform = xf
	marks.append(mark)
	var limit := int(settings().f("mark_limit"))
	while marks.size() > limit:
		var old = marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _quad(size: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group(MARK_GROUP)
	return mi


## A hole / exit hole (square, `size` m) or a streak (size wide, streak_length sizes long along the travel).
func _mark(body: Object, shape: Object, p: Vector3, n: Vector3, size: float, kind: String, along: Vector3, _cls: String, _b: PsxBullet) -> Node3D:
	var sz := Vector2(size, size)
	if kind == "streak":
		sz = Vector2(size, size * settings().f("streak_length"))
	var mi := _quad(sz)
	mi.name = "Bullet_" + kind
	var bas := _surface_basis(n, along)
	var at := p + n * 0.001
	if kind == "streak":
		var yy := bas.y
		at += yy * sz.y * 0.5 - yy * size * 0.5           # starts at the hit, runs along the travel
	_attach(body, mi, Transform3D(bas, at), shape, kind)
	return mi


## A pane hole + radial cracks (count and length per class from the preset; a seeded star per bullet).
func _glass_mark(body: Object, shape: Object, p: Vector3, n: Vector3, size: float, cls: String, b: PsxBullet) -> Node3D:
	var st := settings()
	var root := _quad(Vector2(size, size))
	root.name = "Bullet_hole_" + cls
	var count := int(round(st.f(cls + "_cracks"))) if st.get(cls + "_cracks") != null else 0
	var length := st.f(cls + "_crack_m") if st.get(cls + "_crack_m") != null else 0.0
	for i in count:
		var ln := length * b.rng.randf_range(0.5, 1.0)
		var ang := TAU * (float(i) + b.rng.randf_range(-0.35, 0.35)) / maxf(count, 1)
		var c := _quad(Vector2(0.0015, ln))
		c.name = "Crack%d" % i
		var dirv := Vector3(cos(ang), sin(ang), 0.0)
		c.transform = Transform3D(Basis(Vector3.BACK, ang - PI / 2.0), dirv * (size * 0.4 + ln * 0.5) + Vector3(0, 0, 0.0002))
		root.add_child(c)
	_attach(body, root, Transform3D(_surface_basis(n, Vector3.UP), p + n * 0.001), shape, "glass_hole")
	return root


## Remove the marks on a shape (its pane broke).
func _unmark_shape(shape: Object) -> void:
	if shape == null:
		return
	var sid := shape.get_instance_id()
	for m in marks.duplicate():
		if is_instance_valid(m) and int(m.get_meta("psx_mark_shape", 0)) == sid:
			marks.erase(m)
			m.queue_free()


## Every placeholder mark now (live ones).
static func all_marks() -> Array[Node3D]:
	var m := instance()
	var out: Array[Node3D] = []
	if m != null:
		for k in m.marks:
			if is_instance_valid(k):
				out.append(k)
	return out


## API (the range's restore button): remove every mark and the bullet hole counts of every pane (psx_holes /
## psx_damage metas the bullets added). Broken panes come back with each owner's restore_glass().
static func clear_marks() -> void:
	var m := instance()
	if m == null:
		return
	for k in m.marks:
		if is_instance_valid(k):
			k.queue_free()
	m.marks.clear()
	for w in m._holders:
		var h = (w as WeakRef).get_ref()
		if h != null:
			if h.has_meta("psx_holes"):
				h.remove_meta("psx_holes")
			if h.has_meta("psx_damage"):
				h.remove_meta("psx_damage")
	m._holders.clear()
