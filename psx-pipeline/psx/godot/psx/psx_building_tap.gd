class_name PsxBuildingTap
extends PsxBuildingPart
## The body of a water tap in a PsxBuilding (psx-pipeline, building_services; step 3c interim until step 9).
## PsxBuilding._make_piece_body makes it for a piece with a child mesh with psx_interact "tap" (Kit_Tap: handle
## Kit_TapHandle, psx_axis "Z", psx_min 0, psx_max 90): an internal child of the tap piece with the tap's boxes (in
## place of its box in the static body), frozen kinematic like the leaves. The player aims anywhere at the tap.
## E (or Q) turns the handle to psx_max (open) or back to psx_min (shut) at the preset's tap_speed (deg/s); again
## while it turns reverses it. While the handle is open (past 0.5 deg) the water runs: a PsxWaterStream at the
## SOCKET_water socket (psx_emitter "water"), straight down to the floor with a splash. Visual only.
## HOOKS (step 9): the signal water_toggled(on) and is_running() (containers under the tap fill, the hose), hit()
## (what the stream lands on), hose_socket() (SOCKET_hose, psx_hose_start: where the hose attaches; the connector
## Kit_TapConnector is a static child mesh). Every tap is in the group GROUP ("psx_water_taps").

const GROUP := "psx_water_taps"
## The handle counts as open above this angle (degrees): the water runs.
const OPEN_EPS := 0.5

## The water started (true) or stopped (false). HOOK (step 9: containers, hose).
signal water_toggled(on: bool)

## The tap is open (or opening).
var is_open := false
## The water stream (null when the piece has no psx_emitter "water" socket).
var stream: PsxWaterStream
var _tw: Tween
var _water := false


func _init() -> void:
	super()                                   # PsxBuildingPart: frozen kinematic, mass 1000 (an override does not chain)
	add_to_group(GROUP)


func setup(p: PsxBuildingPiece) -> void:
	PsxEventBus.forward(self)
	piece = p
	clear_boxes()
	for b in p.boxes() + p.kid_boxes():
		add_box(b)
	var sk := p.socket("emitter")
	if sk.is_empty() or String(sk["extras"].get("psx_emitter", "")) != "water":
		return
	if stream == null:
		stream = PsxWaterStream.new()
		stream.name = "Water"
		add_child(stream, false, Node.INTERNAL_MODE_BACK)
	stream.transform = Transform3D(Basis(), (sk["xf"] as Transform3D).origin)    # no pitch: the stream falls down
	stream.exclude = [get_rid()]
	if p.building != null and p.building.preset != null:
		stream.preset = p.building.preset


## The handle's open angle (psx_max) and shut angle (psx_min).
func open_angle() -> float:
	return piece.tap_range().y


func shut_angle() -> float:
	return piece.tap_range().x


## Open or shut (the player's E / Q).
func use() -> void:
	is_open = not is_open
	turn_to(open_angle() if is_open else shut_angle())


## Turn the handle to `target` degrees (clamped to its range) at the preset speed.
func turn_to(target: float) -> void:
	var r := piece.tap_range()
	target = clampf(target, minf(r.x, r.y), maxf(r.x, r.y))
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var speed := 180.0
	if piece.building != null:
		speed = maxf(piece.building.settings().f("tap_speed"), 1.0)
	var t := absf(target - piece.tap) / speed
	if t <= 0.0:
		_apply_angle(target)
		return
	_tw = create_tween()
	_tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tw.tween_method(_apply_angle, piece.tap, target, t)


func _apply_angle(v: float) -> void:
	piece.set_tap(v)
	var on := absf(v - shut_angle()) > OPEN_EPS
	if on != _water:
		_water = on
		if stream != null:
			stream.running = on
		water_toggled.emit(on)


## API: turn the water on (true) or off at the tap speed (the same as E).
func set_running(on: bool) -> void:
	if on != is_open:
		use()


## Shut at once (restore hooks: the Gym, the Zoo).
func close_now() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	is_open = false
	_apply_angle(shut_angle())


## The handle is turning.
func moving() -> bool:
	return _tw != null and _tw.is_valid() and _tw.is_running()


## HOOK (step 9): the water runs.
func is_running() -> bool:
	return _water


## HOOK (step 9): what the stream lands on (the floor ray: "position", "collider", ...; {} = nothing within reach).
func hit() -> Dictionary:
	return stream.hit if stream != null else {}


## HOOK (step 9): the hose socket in global space (SOCKET_hose), or null if the tap has none.
func hose_socket() -> Variant:
	var sk := piece.socket("hose")
	return null if sk.is_empty() else piece.global_transform * (sk["xf"] as Transform3D)


func hint() -> String:
	return "E turn off the tap" if is_open else "E turn on the tap"


func outline_root() -> Node:
	return piece
