class_name PsxBuildingCrank
extends PsxBuildingPart
## The awning crank (S5, psx-pipeline step 10a): the body of a child mesh with psx_interact "crank"
## (Kit_AwningCrank on Kit_AwningBracket_L), frozen kinematic, an internal child of the bracket piece, with the rod's
## box grown by a 3 cm pick margin (PsxBuilding._register makes it; the rod has no box in the static body).
## Hold E on it: the awning rolls up (from fully out or after rolling out) or out (from rolled up or after rolling up)
## at the preset crank_speed (fraction per second) until E is released (PsxPlayer.release_part -> release()) or it
## reaches the end. The mouse wheel over it steps it by crank_wheel_step (wheel up rolls it up). Q cranks to the end.
## The whole awning moves (PsxBuildingPiece.awning_pieces(): canvases, both brackets; `extended`, PsxAwning).
## Physics process only while cranking.

## The way the crank turns now: -1 rolling up, +1 rolling out, 0 still.
var dir := 0.0
var _last := 1.0                    # the last way it turned (the next hold goes the other way)


func setup(p: PsxBuildingPiece) -> void:
	PsxEventBus.forward(self)
	piece = p
	clear_boxes()
	var kd := p.kid_info(p.crank_kid())
	if kd.is_empty():
		return
	var b := PsxBuildingPiece.box_of(kd["extras"], String(kd["name"]))
	if b.is_empty():
		return
	b["xf"] = (kd["xf"] as Transform3D) * (b["xf"] as Transform3D)     # the rod's rest place (its turn does not matter)
	add_box(b, 0.03)
	set_physics_process(false)


## E (or Q) pressed: start cranking, the other way than last time (rolled up: out; fully out: up).
func use() -> void:
	var e := piece.extended
	if e >= 0.999:
		dir = -1.0
	elif e <= 0.001:
		dir = 1.0
	else:
		dir = -_last
	_last = dir
	set_physics_process(true)


## Game event (physics QA job 1): the awning stopped at `extended` (0 rolled up .. 1 out) after cranking, a wheel step or Q.
signal extended_changed(extended: float)


## API: crank the awning to `e` (0..1) at once (the same as many wheel steps).
func set_extended(e: float) -> void:
	piece.extended = clampf(e, 0.0, 1.0)
	extended_changed.emit(piece.extended)


## E released: stop.
func release() -> void:
	if dir != 0.0:
		extended_changed.emit(piece.extended)
	dir = 0.0
	set_physics_process(false)


## One mouse-wheel step: +1 (wheel up) rolls the awning up by crank_wheel_step, -1 rolls it out.
func wheel(sign: float) -> void:
	var st := piece.building.settings() if piece.building != null else null
	var step := st.f("crank_wheel_step") if st != null else 0.05
	piece.extended = clampf(piece.extended - sign * step, 0.0, 1.0)
	extended_changed.emit(piece.extended)
	_last = -signf(sign) if sign != 0.0 else _last


func _physics_process(delta: float) -> void:
	if dir == 0.0 or piece == null:
		set_physics_process(false)
		return
	var st := piece.building.settings() if piece.building != null else null
	var speed := st.f("crank_speed") if st != null else 0.25
	var e := clampf(piece.extended + dir * speed * delta, 0.0, 1.0)
	piece.extended = e
	if (dir < 0.0 and e <= 0.0) or (dir > 0.0 and e >= 1.0):
		dir = 0.0                         # at the end: stop (E still held does nothing more)
		extended_changed.emit(e)
		set_physics_process(false)


## The crank is turning.
func cranking() -> bool:
	return dir != 0.0


func hint() -> String:
	var e := piece.extended if piece != null else 1.0
	var what := "roll up" if e >= 0.999 else ("roll out" if e <= 0.001 else "crank")
	return "hold E %s  ·  wheel up / down  (%d %%)" % [what, roundi(e * 100.0)]


func outline_root() -> Node:
	return piece.kid(piece.crank_kid()) if piece != null else null
