class_name PsxCrumple
extends Node
## Crumple zones (physics QA pass job 3, agreed design Q1-Q3): a reusable component that PsxProp adds (internal child
## "Crumple") for a prop with the glTF extra psx_physics "crumple" (cardboard boxes, the beer keg, soda cans). It
## replaces PsxCrush on those props.
## - ZONES: psx_crumple_zone_map "box_face_grid" (default): `zones` x `zones` per face (6 faces; the box mesh has
##   loops at the thirds); "cyl_angle_z" (keg, cans): `zones` rings by height inside psx_crumple_band_z (Blender z =
##   body y) x 3 sectors of 120 deg about the axis (body y), plus one AXIAL zone (index rings x 3: the band
##   compressing along the axis). `zones` is the live preset setting (PsxCrumplePreset); the damage map is resampled
##   when it changes. Zone index: box face * n * n + v * n + u (faces +x, -x, +y, -y, +z, -z; u, v along the face's
##   other two axes in x, y, z order); cylinder ring * 3 + sector (sector k from 120 k deg about +y from +x).
## - GATED (playtest 1, I019; supersedes the log scale below): 3 stages per zone (1 dented, 2 crushed, 3 pancaked /
##   flattened), each with a load and an impact threshold per m^2 of contact (profile t1..t3, scaled by the prop's size:
##   x (size_ref / largest size) ^ size_exp). `stage` holds the zone stages (int); `damage` is the SHOWN stage that
##   snaps to it in snap_s (0.1 s). An impact at or over the next stage's threshold moves the hit zones (its contact
##   footprint) ONE stage; a load sets the zones under it (and, by load_spread per ring, their neighbours) to the
##   highest stage its stress passes. Below the next threshold nothing changes.
## - JAGGED (I020): each stage step adds a fold pattern seeded per prop (`fold_seed`; the same box folds the same way):
##   sharp alternating in / out creases (a triangle wave across the face at a random angle, `fold_creases` per zone
##   width, depth `fold` x stage share of the half size); the deformed meshes are FLAT shaded (one normal per
##   triangle). Works with any mesh density (psx_crumple_subdiv: the box export has 2 x 2 quads per zone).
## - (before run B) STAGE: a LOAD resting on the prop (the free bodies lying on it with what they carry, the player standing on it:
##   stood_on) gives a stress = kg / contact area (the smaller footprint of the two, across the load direction); an
##   IMPACT (PsxImpact, 1/2 m v_n^2; the prop measures its own contacts) gives J / contact area. Each maps on a log
##   scale from the profile's stage-1 value (stage 1) to its pancake value (the last stage). A load holds its stage
##   on the zones under it and spreads to their neighbours (load_spread per ring: the walls carry it), growing at
##   crush_rate (what rests on it sinks with it); impacts ADD UP per zone (35 % to the neighbours). A full prop is
##   full_factor stiffer. Each profile stops at its max_stage (the keg: 2 = dents only, never pancakes).
## - DEFORMATION: the mesh VERTICES move (own ArrayMesh copies, rebuilt on change): box: the top / bottom damage
##   squashes the columns under it (box_squash at the last stage) with the side walls bulging, side zones dent in
##   (box_dent of the half size); cylinder: the axial zone compresses the band (the parts above move down, the wall
##   wrinkles out), radial zones dent the wall in (dent x radius); a load from the side squeezes both sides.
##   The COLLISION follows: the prop's collider becomes the convex hull of the deformed vertices (a pancaked box
##   stacks flat; what rests on it sinks). Crumpling props get a physics material with bounce 0 and friction 0.9.
## Events (here and on PsxEvents, source = the prop): crumpled(zone, stage, energy) for each zone whose whole stage
## rises (energy = the hit's J, or for a load its kg), flattened() once at the last stage (box pancaked: the top or
## bottom face all at the last stage; can: the axial zone or a sector ring at the last stage).
## API: apply_crumple(zone, stage), get_stage(zone), zone_count(), zone_at(point, normal), apply_impact(energy,
## point, normal, area), apply_load(kg, point, down, area) (one physics step of a load), is_flattened(), reset().
## Idle costs nothing: the physics process runs only while the prop is awake (after a wake, a contact, a load).

const DEFAULT_PRESET := "res://psx/presets/crumple.tres"
const AWAKE_S := 0.4
## Face normals of the box map (zone index order).
const FACES := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const SECTORS := 3
## Assets whose profile was guessed (logged once each).
static var _guessed := {}

signal crumpled(zone: int, stage: int, energy: float)
signal flattened()

@export var preset: PsxCrumplePreset
var prop: PsxProp
## The stage of each zone (gated, int 0..3); `damage` is the shown stage (float) snapping toward it.
var stage := PackedInt32Array()
## The fold pattern seed (0 = random at setup, then kept: the same prop folds the same way).
var fold_seed := 0
## The quads per zone of the mesh (psx_crumple_subdiv; information).
var subdiv := 1
## "box", "keg" or "can".
var profile := "box"
## "box" or "cyl".
var zone_map := "box"
## Zones per side now.
var n := 3
## Damage per zone (stage units, float). Box: 6 x n x n; cylinder: n x 3 + 1 (the last = axial).
var damage := PackedFloat32Array()
## The load on the prop at the last measure (kg; a stack chains through crumpling props).
var load_kg := 0.0
var flat := false
## Body-space bounds of the meshes (box) / the band and radius (cylinder).
var box := AABB()
var band := Vector2.ZERO
var radius := 0.0
var centre := Vector3.ZERO

var _meshes: Array[Dictionary] = []        # {mi, xf (body), inv, arrays: [surface arrays], mesh: ArrayMesh}
var _shape: CollisionShape3D
var _shape0: Shape3D
var _xf0 := Transform3D.IDENTITY
var _hull: ConvexPolygonShape3D
var _target := PackedFloat32Array()        # this frame's load stages
var _until := 0.0
var _stood_until := 0.0
var _stood_by: Node3D
var _dirty := false
var _last_energy := 0.0
## The real mass while the solver mass is raised under a load (0 = not raised).
var _real_mass := 0.0


func settings() -> PsxCrumplePreset:
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxCrumplePreset
		if preset == null:
			preset = PsxCrumplePreset.new()
		if not preset.changed.is_connected(_on_preset):
			preset.changed.connect(_on_preset)
	return preset


## The prop's zone map / profile from its extras.
static func wants(p: Node) -> bool:
	return String(PsxProp.extras_value(p, "psx_physics", "")) == "crumple"


func setup(p: PsxProp) -> void:
	prop = p
	settings()
	zone_map = "cyl" if String(PsxProp.extras_value(p.visual, "psx_crumple_zone_map", "box_face_grid")).begins_with("cyl") else "box"
	profile = String(PsxProp.extras_value(p.visual, "psx_crumple_profile", ""))
	if profile == "":
		var me = PsxProp.extras_value(p.visual, "psx_mass_empty", null)
		var light := float(me) <= 1.0 if me != null else p.mass <= 1.0
		profile = "box" if zone_map == "box" else ("can" if light else "keg")
		var key := String(p.asset_scene.resource_path) if p.asset_scene != null else String(p.name)
		if not _guessed.has(key):
			_guessed[key] = true
			print("PsxCrumple: %s has no psx_crumple_profile extra: profile '%s' guessed (exporter: add it)" % [key, profile])
	for c in p.get_children():
		if c is CollisionShape3D and not (c as CollisionShape3D).disabled and ((c as CollisionShape3D).shape is BoxShape3D or (c as CollisionShape3D).shape is CylinderShape3D):
			_shape = c
			break
	if _shape != null:
		_shape0 = _shape.shape
		_xf0 = _shape.transform
	_collect_meshes()
	var bz = PsxProp.extras_value(p.visual, "psx_crumple_band_z", null)
	if bz is Array and (bz as Array).size() >= 2:
		band = Vector2(float(bz[0]), float(bz[1]))
	else:
		band = Vector2(box.position.y, box.end.y)
	centre = box.get_center()
	radius = 0.0
	for m in _meshes:
		for arr in m["arrays"]:
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var b: Vector3 = m["xf"] * v
				if b.y > band.x + 0.002 and b.y < band.y - 0.002:
					radius = maxf(radius, Vector2(b.x - centre.x, b.z - centre.z).length())
	if radius <= 0.0:
		radius = minf(box.size.x, box.size.z) / 2.0
	n = _zones()
	subdiv = int(PsxProp.extras_value(p.visual, "psx_crumple_subdiv", 1))
	if fold_seed == 0:
		fold_seed = randi_range(1, 0x7fffffff)
	damage = PackedFloat32Array()
	damage.resize(_count(n))
	_target = damage.duplicate()
	stage = PackedInt32Array()
	stage.resize(_count(n))
	var st := settings()
	var pm := PhysicsMaterial.new()
	pm.bounce = st.f("bounce")
	pm.friction = st.f("friction")
	pm.absorbent = true
	if p.physics_material_override == null:
		p.physics_material_override = pm
	p.contact_monitor = true
	p.max_contacts_reported = maxi(p.max_contacts_reported, 8)
	p.body_entered.connect(func(b: Node) -> void:
		_wake()
		# a heavy body landing on it: raise the solver mass at once (the first steps sink it otherwise)
		if b is RigidBody3D and not (b as RigidBody3D).freeze and (b as RigidBody3D).global_position.y > prop.global_position.y:
			load_kg = maxf(load_kg, (b as RigidBody3D).mass)
			_solver_mass())
	p.sleeping_state_changed.connect(func() -> void:
		if not prop.sleeping:
			_wake())
	_wake()


func _collect_meshes() -> void:
	_meshes.clear()
	var first := true
	for mi in prop.visual.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null or not (mi as Node3D).visible:
			continue
		var xf := prop.body_xf(mi)
		var arrays: Array = []
		for s in m.get_surface_count():
			arrays.append(m.surface_get_arrays(s))
		_meshes.append({"mi": mi, "xf": xf, "inv": xf.affine_inverse(), "arrays": arrays, "src": m, "mesh": null})
		var bb := xf * m.get_aabb()
		box = bb if first else box.merge(bb)
		first = false


func _zones() -> int:
	return clampi(int(roundf(settings().f("zones"))), 1, 6)


func _stages() -> int:
	return 3


func _max_stage() -> float:
	return float(clampi(int(roundf(settings().of(profile, "max_stage"))), 1, _stages()))


func _count(k: int) -> int:
	return 6 * k * k if zone_map == "box" else k * SECTORS + 1


func zone_count() -> int:
	return damage.size()


## The stage of zone `z` (0 = none .. 3; gated: the stage it is at or snapping to).
func get_stage(z: int) -> int:
	if z < 0 or z >= stage.size():
		return 0
	return stage[z]


## The highest stage of any zone.
func max_stage_now() -> int:
	var best := 0
	for z in damage.size():
		best = maxi(best, get_stage(z))
	return best


func is_flattened() -> bool:
	return flat


## The axial zone of a cylinder map (-1 for boxes).
func axial_zone() -> int:
	return damage.size() - 1 if zone_map == "cyl" else -1


# ------------------------------------------------------------------ zones
## The zone at body-space point `p` on the side facing body-space direction `nrm` (out of the prop).
func zone_at(p: Vector3, nrm: Vector3) -> int:
	if zone_map == "box":
		var f := _face_of(nrm)
		var uv := _face_uv(f, p)
		return f * n * n + clampi(int(uv.y * n), 0, n - 1) * n + clampi(int(uv.x * n), 0, n - 1)
	if absf(nrm.normalized().y) > 0.7:
		return axial_zone()
	return _ring_of(p.y) * SECTORS + _sector_of(Vector2(nrm.x, nrm.z) if Vector2(nrm.x, nrm.z).length() > 0.01 else Vector2(p.x - centre.x, p.z - centre.z))


func _face_of(nrm: Vector3) -> int:
	var a := nrm.abs()
	if a.x >= a.y and a.x >= a.z:
		return 0 if nrm.x >= 0.0 else 1
	if a.y >= a.z:
		return 2 if nrm.y >= 0.0 else 3
	return 4 if nrm.z >= 0.0 else 5


## The two other axes of face f (u, v) in x, y, z order.
static func _face_axes(f: int) -> Vector2i:
	var k := f / 2
	return Vector2i(1, 2) if k == 0 else (Vector2i(0, 2) if k == 1 else Vector2i(0, 1))


func _face_uv(f: int, p: Vector3) -> Vector2:
	var ax := _face_axes(f)
	return Vector2(clampf((p[ax.x] - box.position[ax.x]) / maxf(box.size[ax.x], 0.001), 0.0, 1.0),
		clampf((p[ax.y] - box.position[ax.y]) / maxf(box.size[ax.y], 0.001), 0.0, 1.0))


func _ring_of(y: float) -> int:
	return clampi(int((y - band.x) / maxf(band.y - band.x, 0.001) * n), 0, n - 1)


func _sector_of(d: Vector2) -> int:
	var a := fposmod(atan2(d.y, d.x), TAU)
	return clampi(int(a / (TAU / SECTORS)), 0, SECTORS - 1)


## The threshold of stage `s` (1..3) for `kind` "load" (kg/m^2) or "impact" (J/m^2): the profile's t<s> x the full
## factor (a full prop is stiffer) x the size scale (size_ref / largest size) ^ size_exp.
func threshold(s: int, kind: String) -> float:
	var st := settings()
	var full := prop != null and prop.full and (profile != "box" or bool(PsxProp.extras_value(prop.visual, "psx_full", false)) or prop.fill_state == 1)
	var k := st.of(profile, "full_factor") if full else 1.0
	var size := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var sc := pow(st.of(profile, "size_ref") / maxf(size, 0.01), st.f("size_exp")) if size > 0.0 else 1.0
	return st.of(profile, "%s_t%d" % [kind, clampi(s, 1, 3)]) * k * sc


## The stage a stress passes (0 below t1 .. at most the profile's max stage): gated, whole stages.
func stage_of(x: float, kind: String) -> float:
	var out := 0
	for s in range(1, int(_max_stage()) + 1):
		if x >= threshold(s, kind):
			out = s
	return float(out)


# ------------------------------------------------------------------ API
## Raise zone `z` to at least `stage` (scripted crumple; the same path as a hit). `energy` goes to the event.
func apply_crumple(z: int, to_stage: float, energy: float = 0.0) -> void:
	if z < 0 or z >= stage.size():
		return
	_raise(z, int(clampf(to_stage, 0.0, _max_stage())), energy)


## An impact of `energy` J at world `point`, `normal` out of the prop (the player's B and thrown props come here
## through PsxProp.take_impact). `area` m^2 of contact (< 0: default_area). True when a zone took damage.
func apply_impact(energy: float, point: Vector3, normal: Vector3, area: float = -1.0) -> bool:
	if prop == null:
		return false
	var inv := prop.global_transform.affine_inverse()
	var lp := inv * point
	var ln := (inv.basis * normal).normalized()
	var a := area if area > 0.0 else settings().f("default_area")
	var stress := energy / maxf(a, 0.0001)
	var z := zone_at(lp, ln)
	var zs := _covered(lp, ln, a)
	if not zs.has(z):
		zs.append(z)
	var moved := false
	for zz in zs:                                     # gated: each hit zone moves ONE stage if the hit passes the next
		var nxt := stage[zz] + 1
		if nxt <= int(_max_stage()) and stress >= threshold(nxt, "impact"):
			_raise(zz, nxt, energy)
			moved = true
	return moved


## One physics step of a LOAD of `kg` pressing at world `point` along world `down` over `area` m^2: the zones under
## it take the load's stage (spread to their neighbours), growing at crush_rate. Called by the load measure and by
## stood_on; a game may call it each frame for a scripted press.
func apply_load(kg: float, point: Vector3, down: Vector3, area: float, delta: float = 1.0 / 60.0) -> void:
	if prop == null or kg <= 0.0:
		return
	var inv := prop.global_transform.affine_inverse()
	var lp := inv * point
	var ln := -(inv.basis * down).normalized()        # out of the loaded face
	var stress := kg / maxf(area, 0.0001)
	var s := stage_of(stress, "load")
	if s <= 0.0:
		return
	var zs := _covered(lp, ln, area)
	var sp := settings().f("load_spread")
	for z in zs:
		_target[z] = maxf(_target[z], s)
	if zone_map == "cyl" and absf(ln.y) <= 0.7:
		# a squeeze: the opposite side takes it too
		var opp := _covered(lp, -ln, area)
		for z in opp:
			_target[z] = maxf(_target[z], s)
		zs.append_array(opp)
	for k in range(1, n + 1):
		var sk := stage_of(stress * pow(sp, k), "load")
		if sk <= 0.0:
			break
		for z in _neighbours_of(zs, k):
			_target[z] = maxf(_target[z], sk)
	load_kg = maxf(load_kg, kg)
	for z in stage.size():                            # gated: the zones snap to the highest stage the load passes
		if int(_target[z]) > stage[z]:
			_raise(z, int(_target[z]), kg)


## Forget every dent (restore hooks).
func reset() -> void:
	damage.fill(0.0)
	stage.fill(0)
	_target.fill(0.0)
	flat = false
	_rebuild()


## Player hook (PsxPlayer._brush_soft): standing on it is a load of player_kg over foot_area.
func stood_on(by: Node = null) -> void:
	_stood_until = PsxSoftCap.now() + 0.2
	_stood_by = by as Node3D
	_wake()


# ------------------------------------------------------------------ internals
func _add(z: int, s: float) -> void:
	if z >= 0 and z < damage.size():
		damage[z] = clampf(damage[z] + s, 0.0, _max_stage())


## The zones of the face / ring band under a square footprint of `area` at `lp` on the side `ln`.
func _covered(lp: Vector3, ln: Vector3, area: float) -> Array[int]:
	var out: Array[int] = []
	var half := sqrt(maxf(area, 0.0001)) / 2.0
	if zone_map == "box":
		var f := _face_of(ln)
		var ax := _face_axes(f)
		var u0 := _face_uv(f, lp - _axis_v(ax.x) * half).x
		var u1 := _face_uv(f, lp + _axis_v(ax.x) * half).x
		var v0 := _face_uv(f, lp - _axis_v(ax.y) * half).y
		var v1 := _face_uv(f, lp + _axis_v(ax.y) * half).y
		for v in range(clampi(int(v0 * n), 0, n - 1), clampi(int(v1 * n), 0, n - 1) + 1):
			for u in range(clampi(int(u0 * n), 0, n - 1), clampi(int(u1 * n), 0, n - 1) + 1):
				out.append(f * n * n + v * n + u)
		return out
	if absf(ln.y) > 0.7:
		out.append(axial_zone())
		return out
	var sec := _sector_of(Vector2(ln.x, ln.z))
	for r in range(_ring_of(lp.y - half), _ring_of(lp.y + half) + 1):
		out.append(r * SECTORS + sec)
	return out


static func _axis_v(i: int) -> Vector3:
	return Vector3(1, 0, 0) if i == 0 else (Vector3(0, 1, 0) if i == 1 else Vector3(0, 0, 1))


## The zones at ring distance k (Chebyshev, same face / band) from zone z.
func _neighbours(z: int, k: int) -> Array[int]:
	return _neighbours_of([z] as Array[int], k)


func _neighbours_of(zs: Array[int], k: int) -> Array[int]:
	var out: Array[int] = []
	var seen := {}
	for z in zs:
		seen[z] = true
	for z in zs:
		if zone_map == "box":
			var f := z / (n * n)
			var r := z % (n * n)
			var u := r % n
			var v := r / n
			for dv in range(-k, k + 1):
				for du in range(-k, k + 1):
					if maxi(absi(du), absi(dv)) != k:
						continue
					var uu := u + du
					var vv := v + dv
					if uu < 0 or vv < 0 or uu >= n or vv >= n:
						continue
					var zz := f * n * n + vv * n + uu
					if not seen.has(zz):
						seen[zz] = true
						out.append(zz)
		elif z != axial_zone():
			var ring := z / SECTORS
			var sec := z % SECTORS
			for dr in range(-k, k + 1):
				for ds in range(-k, k + 1):
					if maxi(absi(dr), absi(ds)) != k:
						continue
					var rr := ring + dr
					if rr < 0 or rr >= n:
						continue
					var zz := rr * SECTORS + posmod(sec + ds, SECTORS)
					if not seen.has(zz):
						seen[zz] = true
						out.append(zz)
	return out


## Raise zone z to stage `to` (gated): the events now, the shown stage snaps there in snap_s.
func _raise(z: int, to: int, energy: float) -> void:
	if to <= stage[z]:
		return
	var s0 := stage[z]
	stage[z] = to
	_last_energy = energy
	for s in range(s0 + 1, to + 1):
		crumpled.emit(z, s, energy)
		PsxEventBus.send(&"crumpled", prop, {"zone": z, "stage": s, "energy": energy, "profile": profile})
	if not flat and _is_flat():
		flat = true
		flattened.emit()
		PsxEventBus.send(&"flattened", prop, {"profile": profile})
	if prop != null:
		prop.sleeping = false
	_wake()


## The shown stages snap toward the zone stages (one stage per snap_s); the mesh and hull follow.
func _snap(delta: float) -> bool:
	var st := settings()
	var rate := 1.0 / maxf(st.f("snap_s"), 0.001)
	if load_kg > 0.0 and zone_map == "box":
		# under a load the box gives way at most at collapse_speed (m/s of height): what rests on it settles, a heavy
		# crate does not free-fall onto the next stage (Jolt then sinks the stack into the floor and spills the crate)
		var per := maxf(box.size.y * st.of(profile, "squash") / float(_stages()), 0.001)
		rate = minf(rate, st.f("collapse_speed") / per)
	var moved := false
	for z in damage.size():
		var want := float(stage[z])
		if absf(damage[z] - want) > 0.0001:
			damage[z] = move_toward(damage[z], want, rate * delta)
			moved = true
	if moved:
		_rebuild()
	return moved


## (Before run B) after a damage change: events, flattened, the mesh and the hull. Kept for scripted callers.
func _after(old: PackedFloat32Array, energy: float) -> void:
	for z in damage.size():
		_raise(z, int(floorf(damage[z] + 0.0001)), energy)
	_rebuild()


func _is_flat() -> bool:
	var last := _stages()
	if int(_max_stage()) < last:
		return false
	if zone_map == "box":
		for f in [2, 3]:
			var all := true
			for i in n * n:
				if stage[f * n * n + i] < last:
					all = false
			if all:
				return true
		return false
	if stage[axial_zone()] >= last:
		return true
	for sec in SECTORS:
		var all := true
		for r in n:
			if stage[r * SECTORS + sec] < last:
				all = false
		if all:
			return true
	return false


func _wake() -> void:
	_until = PsxSoftCap.now() + AWAKE_S
	set_physics_process(true)


func _on_preset() -> void:
	var k := _zones()
	if k != n and not damage.is_empty():
		_resample(k)


## Resample the damage map to `k` zones per side (live setting).
func _resample(k: int) -> void:
	var old := stage.duplicate()
	var ko := n
	n = k
	stage = PackedInt32Array()
	stage.resize(_count(k))
	_target = PackedFloat32Array()
	_target.resize(_count(k))
	if zone_map == "box":
		for f in 6:
			for v in k:
				for u in k:
					var fu := (u + 0.5) / k
					var fv := (v + 0.5) / k
					stage[f * k * k + v * k + u] = old[f * ko * ko + clampi(int(fv * ko), 0, ko - 1) * ko + clampi(int(fu * ko), 0, ko - 1)]
	else:
		for r in k:
			for s in SECTORS:
				stage[r * SECTORS + s] = old[clampi(int((r + 0.5) / k * ko), 0, ko - 1) * SECTORS + s]
		stage[stage.size() - 1] = old[old.size() - 1]
	damage = PackedFloat32Array()
	for z in stage.size():
		damage.append(float(stage[z]))
	_rebuild()


func _physics_process(delta: float) -> void:
	if prop == null or not is_instance_valid(prop) or prop.freeze:
		set_physics_process(false)
		return
	_snap(delta)
	_target.fill(0.0)
	load_kg = 0.0
	_measure_load(delta)
	if PsxSoftCap.now() < _stood_until and is_instance_valid(_stood_by):
		var st := settings()
		var fa := minf(st.f("foot_area"), _footprint(PsxPlayer.body_aabb(prop), Vector3.DOWN))
		apply_load(st.f("player_kg"), _stood_by.global_position, Vector3.DOWN, fa, delta)
		_until = PsxSoftCap.now() + AWAKE_S
	_solver_mass()
	var snapping := false
	for z in damage.size():
		if absf(damage[z] - float(stage[z])) > 0.0001:
			snapping = true
	if prop.sleeping and PsxSoftCap.now() > _until and not snapping:
		set_physics_process(false)


## Under a load the prop weighs at least load / load_mass_ratio in the solver (no sinking under a heavy crate).
func _solver_mass() -> void:
	var want := load_kg / maxf(settings().f("load_mass_ratio"), 0.25)
	if _real_mass <= 0.0:
		if want > prop.mass * 1.05:
			_real_mass = prop.mass
			prop.mass = want
	elif want > _real_mass:
		prop.mass = want
	else:
		prop.mass = _real_mass
		_real_mass = 0.0


## The real mass (the solver mass is raised while a load rests on it).
func real_mass() -> float:
	return _real_mass if _real_mass > 0.0 else prop.mass


## The bodies lying on the prop (contact normal into it pointing down), with what they carry, as loads.
func _measure_load(delta: float) -> void:
	var ds := PhysicsServer3D.body_get_direct_state(prop.get_rid())
	if ds == null:
		return
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var loads := {}
	for i in ds.get_contact_count():
		if ds.get_contact_local_normal(i).dot(Vector3.UP) > -0.5:
			continue                                   # not pressing down on us
		var o := ds.get_contact_collider_object(i)
		if not o is RigidBody3D:
			continue
		var rb := o as RigidBody3D
		if rb.freeze and not (rb is PsxProp and (rb as PsxProp).carrier != null):
			continue
		var e: Dictionary = loads.get(rb, {"imp": 0.0, "pt": Vector3.ZERO, "k": 0})
		e["imp"] = float(e["imp"]) + maxf(0.0, -ds.get_contact_impulse(i).dot(Vector3.UP))
		e["pt"] = (e["pt"] as Vector3) + ds.get_contact_collider_position(i)
		e["k"] = int(e["k"]) + 1
		loads[rb] = e
	for rb in loads:
		var e: Dictionary = loads[rb]
		var kg: float = (rb as RigidBody3D).mass
		if rb is PsxProp:
			var pp := rb as PsxProp
			if pp.crumple != null:
				kg += pp.crumple.load_kg
			elif pp.crush != null:
				kg += pp.crush.load_kg
		kg = maxf(kg, float(e["imp"]) / maxf(delta, 0.0001) / g)
		var pt: Vector3 = (e["pt"] as Vector3) / float(e["k"])
		apply_load(kg, pt, Vector3.DOWN, contact_area(rb, Vector3.DOWN), delta)
		_until = PsxSoftCap.now() + AWAKE_S


## The contact area between the prop and body `o` across direction `dir` (world): the smaller footprint of the two
## (their world collision bounds), at least 1 cm^2.
func contact_area(o: Object, dir: Vector3) -> float:
	var a_self := _footprint(PsxPlayer.body_aabb(prop), dir)
	if o is CollisionObject3D:
		var bb := PsxPlayer.body_aabb(o as CollisionObject3D)
		if bb.size.length() > 0.0 and bb.size.length() < 50.0:
			return maxf(minf(a_self, _footprint(bb, dir)), 0.0001)
	return maxf(a_self, 0.0001)


static func _footprint(bb: AABB, dir: Vector3) -> float:
	var d := dir.normalized().abs()
	var s := bb.size
	var along := d.x * s.x + d.y * s.y + d.z * s.z
	return s.x * s.y * s.z / maxf(along, 0.001)


# ------------------------------------------------------------------ deformation
## The deformed body-space position of rest vertex `p`.
func deform(p: Vector3) -> Vector3:
	return _deform_box(p) if zone_map == "box" else _deform_cyl(p)


## Damage at face f, bilinear between the zone centres at face coordinates uv.
func _face_damage(f: int, uv: Vector2) -> float:
	var x := clampf(uv.x * n - 0.5, 0.0, n - 1.0)
	var y := clampf(uv.y * n - 0.5, 0.0, n - 1.0)
	var x0 := int(floorf(x))
	var y0 := int(floorf(y))
	var x1 := mini(x0 + 1, n - 1)
	var y1 := mini(y0 + 1, n - 1)
	var tx := x - x0
	var ty := y - y0
	var b := f * n * n
	var a0 := lerpf(damage[b + y0 * n + x0], damage[b + y0 * n + x1], tx)
	var a1 := lerpf(damage[b + y1 * n + x0], damage[b + y1 * n + x1], tx)
	return lerpf(a0, a1, ty)


func _deform_box(p: Vector3) -> Vector3:
	var st := settings()
	var last := float(_stages())
	var q := p
	var eps := 0.002
	var h := maxf(box.size.y, 0.001)
	# top and bottom: the columns squash (the uv of the top face is x, z)
	var uvt := _face_uv(2, p)
	var s := clampf((_face_damage(2, uvt) + _face_damage(3, uvt)) / last, 0.0, 1.0) * st.of(profile, "squash")
	var t := (p.y - box.position.y) / h
	q.y = box.position.y + (p.y - box.position.y) * (1.0 - s)
	# side faces: dents in (along -normal), and the bulge of a squashed wall
	for f in [0, 1, 4, 5]:
		var k: int = f / 2
		var nrm: Vector3 = FACES[f]
		var plane: float = box.end[k] if nrm[k] > 0.0 else box.position[k]
		if absf(p[k] - plane) > eps:
			continue
		var dmg := _face_damage(f, _face_uv(f, p))
		var d := clampf(dmg / last, 0.0, 1.0) * st.of(profile, "dent") * box.size[k] / 2.0
		var bulge := s * 0.18 * box.size[k] / 2.0 * sin(PI * clampf(t, 0.0, 1.0))
		var fold := _fold(f, p, dmg) * box.size[k] / 2.0
		q -= nrm * (d - bulge + fold)
	# top and bottom faces fold too (their creases run across the squash)
	for f in [2, 3]:
		var plane2: float = box.end.y if f == 2 else box.position.y
		if absf(p.y - plane2) <= eps:
			var dmg2 := _face_damage(f, _face_uv(f, p))
			# inward only: the top never rises under its load, the bottom never sinks into the floor
			var fy := absf(_fold(f, p, dmg2)) * box.size.y / 2.0 * (1.0 - s * 0.5)
			q.y = q.y - fy if f == 2 else maxf(q.y, plane2) + fy
	return q


## The fold offset (share of the half size, + = in) at body point p of face f with shown damage `dmg`: one seeded
## triangle-wave crease pattern per stage step (random angle and phase per face and step), added up by how far the
## shown stage is past that step; depth = the profile's fold x step / 3.
func _fold(f: int, p: Vector3, dmg: float) -> float:
	if dmg <= 0.001:
		return 0.0
	var st := settings()
	var depth := st.of(profile, "fold")
	var ax := _face_axes(f)
	var u := p[ax.x] - box.position[ax.x]
	var v := p[ax.y] - box.position[ax.y]
	var zw := maxf(minf(box.size[ax.x], box.size[ax.y]) / float(n), 0.005)
	var period := 2.0 * zw / maxf(st.f("fold_creases"), 0.5)
	var out := 0.0
	for s in range(1, 4):
		var w := clampf(dmg - float(s - 1), 0.0, 1.0)
		if w <= 0.0:
			break
		var h := hash(Vector3i(fold_seed, f, s))
		var ang := float(h % 6283) / 1000.0
		var ph := float((h / 6283) % 1000) / 1000.0
		var x := (u * cos(ang) + v * sin(ang)) / period + ph
		var tri := 4.0 * absf(x - floorf(x + 0.5)) - 1.0           # -1 .. 1, sharp creases
		out += w * tri * depth * float(s) / 3.0
	return out


## Damage of a cylinder's radial zones at band height t (0..1) and angle a (rad), bilinear (circular in angle).
func _ring_damage(t: float, a: float) -> float:
	var r := clampf(t * n - 0.5, 0.0, n - 1.0)
	var r0 := int(floorf(r))
	var r1 := mini(r0 + 1, n - 1)
	var sx := fposmod(a / (TAU / SECTORS) - 0.5, float(SECTORS))
	var s0 := int(floorf(sx)) % SECTORS
	var s1 := (s0 + 1) % SECTORS
	var ts := sx - floorf(sx)
	var d0 := lerpf(damage[r0 * SECTORS + s0], damage[r0 * SECTORS + s1], ts)
	var d1 := lerpf(damage[r1 * SECTORS + s0], damage[r1 * SECTORS + s1], ts)
	return lerpf(d0, d1, r - r0)


func _deform_cyl(p: Vector3) -> Vector3:
	var st := settings()
	var last := float(_stages())
	var q := p
	var hb := maxf(band.y - band.x, 0.001)
	var ax := clampf(damage[axial_zone()] / last, 0.0, 1.0) * st.of(profile, "squash")
	var dx := p.x - centre.x
	var dz := p.z - centre.z
	var a := atan2(dz, dx)
	if p.y > band.y:
		q.y = p.y - hb * ax
	elif p.y >= band.x:
		var t := (p.y - band.x) / hb
		q.y = band.x + (p.y - band.x) * (1.0 - ax)
		var inner := t > 0.001 and t < 0.999
		if inner:
			var rd := clampf(_ring_damage(t, a) / last, 0.0, 1.0) * st.of(profile, "dent")
			var bulge := ax * 0.25 * sin(PI * t) * (1.0 + 0.5 * cos(6.0 * a))
			var dmgc := _ring_damage(t, a)
			var fold := 0.0
			if dmgc > 0.001:
				for s in range(1, 4):
					var w := clampf(dmgc - float(s - 1), 0.0, 1.0)
					if w <= 0.0:
						break
					var h := hash(Vector3i(fold_seed, 9, s))
					var x := (a * radius * cos(float(h % 628) / 100.0) + p.y * sin(float(h % 628) / 100.0)) / maxf(radius * 0.7, 0.005) + float(h % 97) / 97.0
					fold += w * (4.0 * absf(x - floorf(x + 0.5)) - 1.0) * st.of(profile, "fold") * float(s) / 3.0
			var k := 1.0 - rd + bulge - fold
			q.x = centre.x + dx * k
			q.z = centre.z + dz * k
	return q


## Rebuild the deformed meshes and the collision hull.
func _rebuild() -> void:
	if prop == null:
		return
	var any := false
	for z in damage.size():
		if damage[z] > 0.0001:
			any = true
			break
	var pts := PackedVector3Array()
	for m in _meshes:
		var mi := m["mi"] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if not any:
			mi.mesh = m["src"]
			continue
		var xf: Transform3D = m["xf"]
		var inv: Transform3D = m["inv"]
		var am := ArrayMesh.new()
		var src: Mesh = m["src"]
		var si := 0
		for arr in m["arrays"]:
			var vs := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for i in vs.size():
				var b := deform(xf * vs[i])
				pts.append(b)
				vs[i] = inv * b
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, PsxCrumple.flat_arrays(arr, vs))
			am.surface_set_material(si, src.surface_get_material(si))
			si += 1
		am.resource_name = src.resource_name
		mi.mesh = am
		m["mesh"] = am
	if _shape == null:
		return
	if not any:
		_shape.shape = _shape0
		_shape.transform = _xf0
		return
	if _hull == null:
		_hull = ConvexPolygonShape3D.new()
		_hull.margin = 0.002                 # Jolt's convex radius (default 0.04) rounds a thin pancake into the floor
	_hull.points = pts
	_shape.shape = _hull
	_shape.transform = Transform3D.IDENTITY


## Flat-shaded surface arrays (one normal per triangle, no index): the crumpled faces read as sharp folds (I020).
static func flat_arrays(arr: Array, vs: PackedVector3Array) -> Array:
	var idx = arr[Mesh.ARRAY_INDEX]
	var ix: PackedInt32Array = idx if idx != null else PackedInt32Array(range(vs.size()))
	var uv = arr[Mesh.ARRAY_TEX_UV]
	var uv2 = arr[Mesh.ARRAY_TEX_UV2]
	var col = arr[Mesh.ARRAY_COLOR]
	var ov := PackedVector3Array(); var on := PackedVector3Array()
	var ou := PackedVector2Array(); var ou2 := PackedVector2Array(); var oc := PackedColorArray()
	for t in range(0, ix.size() - 2, 3):
		var a := vs[ix[t]]; var b := vs[ix[t + 1]]; var c := vs[ix[t + 2]]
		var nn := (c - a).cross(b - a)
		nn = nn.normalized() if nn.length() > 1e-9 else Vector3.UP
		for j in 3:
			var k := ix[t + j]
			ov.append(vs[k]); on.append(nn)
			if uv != null:
				ou.append((uv as PackedVector2Array)[k])
			if uv2 != null:
				ou2.append((uv2 as PackedVector2Array)[k])
			if col != null:
				oc.append((col as PackedColorArray)[k])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	if uv != null:
		out[Mesh.ARRAY_TEX_UV] = ou
	if uv2 != null:
		out[Mesh.ARRAY_TEX_UV2] = ou2
	if col != null:
		out[Mesh.ARRAY_COLOR] = oc
	return out
