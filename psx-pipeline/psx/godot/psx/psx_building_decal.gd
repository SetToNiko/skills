@tool
class_name PsxBuildingDecal
extends PsxBuildingPiece
## A decal of a building kit (psx-pipeline; Kit_Decal_* nodes, psx_decal = true): a quad that shares the kit
## GLB's mesh, NOT on the 0.25 m grid. Whenever it moves it sticks to the nearest wall face of its building
## (PsxBuilding.wall_faces: 5 mm off the face, facing out) and steps 1/16 m along it (PsxBuildingPreset
## decal_gap, decal_step). `mirror` flips it left/right in place (negative x scale; Godot flips the culling).
## Floor decals (glTF extra psx_decal_floor = true: painted road lines, manhole, cracks, oil of the ground kit; a
## quad lying flat, normal local +y) lie flat on the nearest floor face instead (PsxBuilding.floor_faces: floor
## tiles, steps, ground tiles; normal up, 5 mm above it), turn about that normal in rotation_step() degrees, and
## step 1/16 m in the building's axes like wall decals; `mirror` works the same.
## It fades in above its psx_decal_threshold glTF extra: hidden at or below it, full at threshold + decal_fade
## (0.1), dithered (instance uniform `fade`, psx_decal.gdshader). Threshold 0: always visible (painted lines). It follows PsxTuning.deterioration live: the
## building forwards PsxSceneState changes (game: signal, editor: the building polls). No collision.

## Flip the decal left/right (it keeps its place on the wall).
@export var mirror: bool = false:
	set(v):
		mirror = v
		if is_inside_tree():
			snap()

## The current fade, 0 (hidden) .. 1 (full).
var fade := 0.0


func _enter_tree() -> void:
	super()
	update_fade(PsxTuning.deterioration)


func is_decal() -> bool:
	return true


## The deterioration above which the decal shows (psx_decal_threshold, 0..1).
func threshold() -> float:
	return float(extras().get("psx_decal_threshold", 0.0))


## A floor decal (psx_decal_floor): lies flat on the nearest floor face, not on a wall.
func is_floor() -> bool:
	return bool(extras().get("psx_decal_floor", false))


## The fade at deterioration `det`: 0 at or below the threshold, 1 at threshold + decal_fade. Threshold 0 (or none):
## always 1 (painted road lines, the manhole).
func fade_at(det: float) -> float:
	if threshold() <= 0.0:
		return 1.0
	var w := building.settings().decal_fade if building != null else 0.1
	return clampf((det - threshold()) / maxf(w, 0.0001), 0.0, 1.0)


func update_fade(det: float) -> void:
	fade = fade_at(det)
	visible = fade > 0.0
	set_instance_shader_parameter("fade", fade)


## Width and height of the decal quad (its mesh bounds; a floor decal: width and depth, x and z).
func size2() -> Vector2:
	if mesh == null:
		return Vector2.ZERO
	var a := mesh.get_aabb()
	return Vector2(a.size.x, a.size.z) if is_floor() else Vector2(a.size.x, a.size.y)


## Stick to the nearest wall face (floor decals: lie on the nearest floor face) and step 1/16 m along it (in the
## building's space).
func snap() -> void:
	if building == null or _snapping or mesh == null:
		return
	if is_floor():
		_snap_floor()
		return
	var st := building.settings()
	var step := st.decal_step
	var m := -1.0 if mirror else 1.0
	var rel := building.relative(self)
	var sz := size2()
	var a := mesh.get_aabb()
	var c := rel * (a.position + a.size / 2.0)        # the visual centre (mirror included in rel)
	var best = null
	var bd := INF
	for f in building.wall_faces():
		var l: Vector3 = (f["xf"] as Transform3D).affine_inverse() * c
		var q := Vector3(clampf(l.x, f["x0"], f["x1"]), clampf(l.y, f["y0"], f["y1"]), f["z"])
		var d := l.distance_to(q)
		if d < bd:
			bd = d
			best = f
	if best == null:                                  # no wall: decal steps and rotation steps only
		var rb := PsxBuildingPiece.snap_basis(rel.basis * Basis.from_scale(Vector3(m, 1, 1)), building.rotation_step())
		set_relative(Transform3D(rb * Basis.from_scale(Vector3(m, 1, 1)), rel.origin.snapped(Vector3.ONE * step)))
		return
	var xf: Transform3D = best["xf"]
	var bf := xf.basis.orthonormalized()
	if float(best["n"]) < 0.0:
		bf = bf * Basis(Vector3.UP, PI)               # the back face: facing the other way
	var r := bf.x; var u := bf.y; var n := bf.z
	var plane := xf * Vector3(0, 0, best["z"])
	var cp := c - n * n.dot(c - plane)
	var o := cp - r * (sz.x / 2.0) * m - u * (sz.y / 2.0) - (r * a.position.x * m + u * a.position.y)
	o = o.snapped(Vector3.ONE * step)
	o = o - n * n.dot(o - plane) + n * st.decal_gap
	set_relative(Transform3D(bf * Basis.from_scale(Vector3(m, 1, 1)), o))


## A floor decal: lie flat on the nearest floor face (normal up, decal_gap above it), turned about the face normal
## in rotation_step() degrees (from its current heading), its origin in decal_step steps of the building's axes.
func _snap_floor() -> void:
	var st := building.settings()
	var step := st.decal_step
	var m := -1.0 if mirror else 1.0
	var mb := Basis.from_scale(Vector3(m, 1, 1))
	var rel := building.relative(self)
	var a := mesh.get_aabb()
	var ac := a.position + a.size / 2.0
	var c := rel * ac                                 # the visual centre (mirror included in rel)
	var best = null
	var bd := INF
	for f in building.floor_faces():
		var l: Vector3 = (f["xf"] as Transform3D).affine_inverse() * c
		var q := Vector3(clampf(l.x, -f["hx"], f["hx"]), 0.0, clampf(l.z, -f["hz"], f["hz"]))
		var d := l.distance_to(q)
		if d < bd:
			bd = d
			best = f
	var rs := building.rotation_step()
	var hb := rel.basis * mb                          # the unmirrored heading
	if best == null:                                  # no floor: lie flat on the building's ground plane
		best = {"xf": Transform3D.IDENTITY, "hx": INF, "hz": INF}
	var fxf: Transform3D = best["xf"]
	var fb := fxf.basis.orthonormalized()
	var n := fb.y
	# the heading: the decal's x projected on the face, as an angle about n from the face's x, in whole steps
	var hx := hb.x - n * n.dot(hb.x)
	var ang := 0.0
	if hx.length() > 0.001:
		ang = atan2(-fb.z.dot(hx), fb.x.dot(hx))
	ang = deg_to_rad(roundf(rad_to_deg(ang) / rs) * rs) if rs > 0.0 else ang
	var db := PsxBuildingPiece.snap_basis(fb * Basis(Vector3.UP, ang), 0.0)
	var plane := fxf.origin
	var cp := c - n * n.dot(c - plane)
	var off := db * mb * Vector3(ac.x, 0.0, ac.z)
	var o := (cp - off).snapped(Vector3.ONE * step)
	o = o - n * n.dot(o - plane) + n * (st.decal_gap - (a.position.y + a.size.y / 2.0))
	set_relative(Transform3D(db * mb, o))
