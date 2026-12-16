class_name PsxWaterStream
extends Node3D
## A simple visual water stream (psx-pipeline, building kit; step 3c interim until step 9): a short stream of small
## water drops falling from this node (the tap's SOCKET_water) and a small splash where it hits the floor. Visual
## only, except that it fills a container it lands in (batch 7b: PsxContainer.pour_at, water_flow L/s); no hose. CPUParticles3D (PSX look: tiny unshaded boxes, palette colour; works
## headless). PsxBuildingTap makes one at its psx_emitter "water" socket; any node can use it (set `running`).
## The floor: a ray straight down from here, at most water_stream_length metres (the preset), against every
## collision object except `exclude` (the tap's own body); no hit = the stream falls the full length, no splash.
## The ray runs again every RECAST physics frames while running (a bucket put under the tap, step 9); stopped, the
## node runs no process. Settings: the building preset "Water" (amount, speed, length, drop size, colour snapped to
## the pack palette "water"), read when the stream starts and on preset changes. Place it without pitch or roll
## (the stream falls along its parent's -y; PsxBuildingTap uses only the socket's position).
## Jet (batch 7d, the hose nozzle: PsxHose): with jet_speed > 0 the water leaves along this node's +y at that speed and
## flies a parabola; the "floor" is the first hit along it (traced in short ray steps), so it fills a container at a
## distance; the drops live for the flight time.

## Physics frames between two floor rays while running.
const RECAST := 15

signal floor_changed(hit: Dictionary)

## Settings ("Water" group). Empty: the shared res://psx/presets/building.tres.
var preset: PsxBuildingPreset
## Collision objects the floor ray ignores (RIDs; the tap's own body).
var exclude: Array[RID] = []
## The last floor ray result ({} = no floor within the stream length): "position", "collider", ...
var hit: Dictionary = {}
## Litres poured into containers so far (batch 7b: the stream fills a PsxContainer it lands in at the preset's
## water_flow, PsxContainer.pour_at).
var poured := 0.0
## Jet speed (m/s) along this node's +y; 0 = the tap stream straight down.
var jet_speed := 0.0
## Drops of a jet (0 = the preset's water_amount).
var jet_amount := 0
## The jet's flight time to its hit (s; the full trace time if it hits nothing).
var flight := 0.0
var stream: CPUParticles3D
var splash: CPUParticles3D
var _running := false
var _frame := 0


func _ready() -> void:
	set_physics_process(false)
	stream = _particles("Stream")
	splash = _particles("Splash")
	var st := settings()
	if st != null and not st.changed.is_connected(_configure):
		st.changed.connect(_configure)
	_configure()


func settings() -> PsxBuildingPreset:
	if preset != null:
		return preset
	return PsxTuning.live(PsxBuilding.PRESET_PATH) as PsxBuildingPreset


## The stream runs (true) or stops (false). Drops already falling finish their fall.
var running: bool:
	get:
		return _running
	set(v):
		if v == _running:
			return
		_running = v
		if v:
			_configure()
			_cast()
		set_physics_process(v)
		if stream != null:
			stream.emitting = v
		if splash != null:
			splash.emitting = v and not hit.is_empty()


## How far the water falls (metres): to the floor hit, else the preset's stream length.
func fall_height() -> float:
	if jet_speed > 0.0 and not hit.is_empty():
		return global_position.y - (hit["position"] as Vector3).y
	if hit.is_empty():
		return settings().f("water_stream_length")
	return global_position.y - (hit["position"] as Vector3).y


func _physics_process(delta: float) -> void:
	_frame += 1
	if _frame % (5 if jet_speed > 0.0 else RECAST) == 0:
		_cast()
	if not hit.is_empty():
		poured += PsxContainer.pour_at(hit, settings().f("water_flow") * delta)


func _cast() -> void:
	if not is_inside_tree():
		return
	if jet_speed > 0.0:
		_cast_jet()
		return
	var st := settings()
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * st.f("water_stream_length"))
	q.exclude = exclude
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var moved: bool = h.is_empty() != hit.is_empty() or (not h.is_empty() and (h["position"] as Vector3).distance_to(hit["position"]) > 0.01)
	hit = h
	if moved:
		_configure()
		floor_changed.emit(hit)


## The jet: a parabola from here along +y at jet_speed, traced in 0.03 s ray steps for at most 2 s.
func _cast_jet() -> void:
	var space := get_world_3d().direct_space_state
	var p := global_position
	var v := global_basis.y.normalized() * jet_speed
	var g := Vector3(0, -9.8, 0)
	var h := {}
	var t := 0.0
	var dt := 0.03
	while t < 2.0:
		var np := p + v * dt + g * (0.5 * dt * dt)
		var q := PhysicsRayQueryParameters3D.create(p, np)
		q.exclude = exclude
		var r := space.intersect_ray(q)
		if not r.is_empty():
			h = r
			t += dt * p.distance_to(r["position"]) / maxf(p.distance_to(np), 0.0001)
			break
		v += g * dt
		p = np
		t += dt
	flight = t
	var moved: bool = h.is_empty() != hit.is_empty() or (not h.is_empty() and (h["position"] as Vector3).distance_to(hit["position"]) > 0.02)
	hit = h
	if moved:
		_configure()
		floor_changed.emit(hit)


## Particles from the preset and the floor: drop count, start speed, lifetime = the fall time to the floor.
func _configure() -> void:
	if stream == null:
		return
	var st := settings()
	var col := PsxTuning.snap(st.v("water_colour"))
	var v0 := st.f("water_speed")
	var h := maxf(fall_height(), 0.02)
	var g := 9.8
	var t := (-v0 + sqrt(v0 * v0 + 2.0 * g * h)) / g          # fall time from v0 down over h
	var amount := maxi(1, int(round(st.f("water_amount"))))
	if jet_speed > 0.0:
		amount = jet_amount if jet_amount > 0 else amount
		t = maxf(flight, 0.05)
		v0 = jet_speed
	if stream.amount != amount:
		stream.amount = amount
	stream.lifetime = maxf(t, 0.02)
	stream.direction = Vector3.UP if jet_speed > 0.0 else Vector3.DOWN
	stream.spread = 2.0
	stream.initial_velocity_min = v0 * 0.9
	stream.initial_velocity_max = v0
	stream.gravity = Vector3(0, -g, 0)
	stream.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stream.emission_sphere_radius = 0.004
	_style(stream, col, st.f("water_drop_size"))
	var samount := maxi(1, int(round(st.f("water_splash_amount"))))
	if splash.amount != samount:
		splash.amount = samount
	splash.lifetime = 0.35
	splash.direction = Vector3.UP
	splash.spread = 55.0
	splash.initial_velocity_min = 0.4
	splash.initial_velocity_max = 0.9
	splash.gravity = Vector3(0, -g, 0)
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	splash.emission_sphere_radius = 0.02
	_style(splash, col, st.f("water_drop_size") * 0.75)
	splash.position = Vector3(0, -h + 0.01, 0) if not hit.is_empty() else Vector3.ZERO
	if jet_speed > 0.0 and not hit.is_empty() and splash.is_inside_tree():
		splash.global_position = (hit["position"] as Vector3) + Vector3.UP * 0.01
	splash.emitting = _running and not hit.is_empty()


func _particles(n: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = n
	p.emitting = false
	p.local_coords = false
	p.top_level = false
	add_child(p, false, Node.INTERNAL_MODE_BACK)
	return p


func _style(p: CPUParticles3D, col: Color, size: float) -> void:
	var m := p.mesh as BoxMesh
	if m == null:
		m = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		m.material = mat
		p.mesh = m
	m.size = Vector3.ONE * size
	(m.material as StandardMaterial3D).albedo_color = col
