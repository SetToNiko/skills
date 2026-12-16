@tool
class_name PsxBuildingPiece
extends MeshInstance3D
## One piece of a building kit inside a PsxBuilding (psx-pipeline): a MeshInstance3D that shares the kit GLB's
## mesh (`piece` names it; the mesh and materials are not saved in the scene, they come from the kit at load).
## Its pivot snaps to the kit grid (psx_grid, 0.25 m) on all axes and its rotation to 5 degree steps about every
## axis (pitch, yaw, roll: Euler angles each rounded to PsxBuilding.rotation_step(), the pack's
## grid.rotation_step_deg; tipping over is allowed; no scale) whenever it moves, in the editor (the gizmo jumps in
## steps) and in the running game; the building's boxes for it follow (they turn with it). Wall pieces (a Kit_Interior surface) have `inside`: interior (default) or exterior (Kit_Render on
## the inside face too, for walls that are outside on both sides). Decals are PsxBuildingDecal.
## The GLB child meshes of the piece (glass panes, door handles) are internal children (not saved, not pieces).
## Mounted pieces (off the grid in the GLB: door leaves, noren, window card) click onto the nearest mount of their
## host piece (PsxBuilding.nearest_mount); a leaf has `track` (the host's psx_tracks: outer / inner / main; a track
## with handle_side "shop" carries the handle on the other face) and `slide` (the open amount along its psx_axis,
## game only, PsxBuildingLeaf).
## A piece with psx_cells has `cell`: which cell of its atlas it shows (psx_cell_names), along psx_cell_axis: "u"
## (window card, cells side by side) or "v" (sign middles, rows stacked, row 0 at the top; shown as `row`). Only the
## surfaces whose material no other piece uses show the cell (the sign panel, not the sign frame).
## Facade pieces: `tint` (awning canvas + valance, materials with psx_tint; default psx_tint_default), `lit`
## (pieces with light sockets: the sign middles' steady OmniLight3D and panel glow), `grid_offset` (a fine offset
## off the grid in the piece's own axes: awning roller 2.85 m / 0.12 m out, the wall plate on a pillar face).
## Hinged doors (building_storeroom, interim until step 9): a frame with psx_hinges (Kit_HingeDoor_125) has `locked`
## (the padlock hangs on the door; default true); its leaves (psx_interact "hinge") mount on the frame's hinges
## (`track` "left" / "right": the left leaf is the same mesh turned 180 deg) and `swing` open about the hinge axis
## (degrees, outward = to the street). Each leaf shows only the fittings of its side (psx_mount_note "left leaf" /
## "right leaf", or psx_mount_side): the right leaf the hasp plate + bar (`bar`, degrees), the left leaf the staple +
## padlock (shown while the frame is `locked`). door_locked(): padlock on, or the bar not flipped past
## bar_free_angle.
## Services (building_services, interim until step 9): a tap (a child mesh with psx_interact "tap": Kit_TapHandle) has
## `tap` (the handle angle, degrees; game only: PsxBuildingTap turns it and runs the water); every SOCKET_anchor*
## empty is a PsxCableAnchor child (anchors(), group "psx_cable_anchors") for PsxCable (step 9).
## Step 10a: sliding door frames (psx_tracks) have `locked` too (default false: open for business): their leaves do
## not slide or get pushed, and a Kit_OpenSign (psx_flip_with "locked") near the frame turns 180 deg to show
## 準備中 (unlocked: 営業中 to the street). Awning pieces (canvases with psx_retract, the brackets) have `extended`
## (0 = rolled up, 1 = fully out; one value for the whole awning: awning_pieces(); PsxAwning, PsxBuildingCrank).
## Sign middles: each light has a PsxFlicker (preset res://psx/presets/sign_light.tres, PsxSignLightPreset) with the
## piece's own panel glow material; decrepit, one panel of the building may go dark (PsxBuilding.dark_sign()).

const SIGN_PRESET := "res://psx/presets/sign_light.tres"

## The kit piece (Kit_* root node of a kit GLB).
@export var piece: String = "":
	set(v):
		if v != piece:
			var b := building if building != null else PsxBuilding.of(self)
			if b != null:
				grid_offset = PsxBuilding.grid_offset_of(b.piece_info(v).get("extras", {}))
		piece = v
		if is_inside_tree():
			_apply()
			snap()
		notify_property_list_changed()
## The inside face of a wall piece: interior (Kit_Interior) or exterior (Kit_Render, outside on both sides).
@export_enum("interior", "exterior") var inside: String = "interior":
	set(v):
		inside = v
		if is_inside_tree():
			_apply()
## A sliding leaf's track in its door frame (the frame's psx_tracks: outer = handle on the street face, inner =
## handle on the shop face, main = the single track of a 1.0 m door). Set by snapping (the nearest track);
## choosing it moves the leaf into that track of its frame.
@export var track: String = "outer":
	set(v):
		if v == track:
			return
		track = v
		if is_inside_tree() and not _snapping:
			_to_track()
			_apply()
## The atlas cell of a psx_cells piece (window card: 0 dark, 1 pink_curtain, 2 beige_blind, from psx_cell_names).
## Sign middles (psx_cell_axis "v") show it as `row`.
@export var cell: int = 0:
	set(v):
		cell = v
		if is_inside_tree():
			_apply()
## The sign row of a sign middle (psx_cell_axis "v": 0 = top row of the sign texture; names from psx_cell_names).
## The same value as `cell` (not saved twice).
@export var row: int:
	get:
		return cell
	set(v):
		cell = v
## The colour of a tinted piece (awning canvas and its valance: materials with psx_tint), multiplied over the grey
## texture. Default: the piece's psx_tint_default (glTF extras, linear -> sRGB), "multi" red.
@export var tint: Color = Color(0, 0, 0, 0):
	get:
		return _tint if _tint.a > 0.0 else default_tint()
	set(v):
		_tint = v
		if is_inside_tree():
			_apply()
## A piece with light sockets (sign middles): its lights and panel glow are on. The building's `powered` (step 9
## hook) must be on too.
@export var lit: bool = true:
	set(v):
		lit = v
		if is_inside_tree():
			_apply()
## A fine offset off the grid in the piece's own axes (metres): the piece snaps with it (grid + offset, the offset
## turned with the piece: a conduit turned horizontal along a wall keeps its 0.035 m wall offset). Set from
## the kit's psx_grid_offset extra (Blender axes) when the piece is chosen; awning brackets and canvases
## (0, 0.1, 0) / (0, 0.1, 0.12) put the roller at 2.85 m and 0.12 m in front of the wall, the wall plate
## (0, 0, 0.05) sits on a pillar face.
@export var grid_offset: Vector3 = Vector3.ZERO:
	set(v):
		grid_offset = v
		if is_inside_tree():
			snap()
			if building != null:
				building.update_shape(self)
## A hinged door frame (psx_hinges): the padlock hangs on the door (its leaves stay shut until it is broken off
## with B in the game; default true). Restore hooks: restore_padlock(), PsxBuilding.restore_padlocks().
## A sliding door frame (psx_tracks, step 10a; default false): the shop is closed: its leaves stay where they are
## (no E, no push; in the game they close first), the open sign near it (Kit_OpenSign) shows 準備中.
@export var locked: bool = true:
	get:
		return locked if _lock_set or not has_tracks() else false
	set(v):
		locked = v
		_lock_set = true
		if is_inside_tree():
			_update_door()
## An awning piece (a canvas with psx_retract, a bracket): how far the awning is out (0 = rolled up on the roller,
## 1 = fully out, "multi" starts at 1). One value for the whole awning: setting it on one piece sets every piece on
## the same roller line (awning_pieces()). The crank (PsxBuildingCrank: hold E, mouse wheel) changes it in the game.
@export_range(0.0, 1.0, 0.01) var extended: float = 1.0:
	set(v):
		extended = clampf(v, 0.0, 1.0)
		if not is_inside_tree() or _syncing:
			return
		for p in awning_pieces():
			if p != self and not is_equal_approx(p.extended, extended):
				p._syncing = true
				p.extended = extended
				p._syncing = false
				p._apply_retract()
		_apply_retract()

## The building this piece belongs to (its nearest PsxBuilding ancestor; null outside one).
var building: PsxBuilding
## How far a sliding leaf is open along its axis (metres, 0 = its rest place). Game only: PsxBuildingLeaf.
var slide: float = 0.0
## How far a hinged leaf is open about its hinge axis (degrees, 0 = shut, outward positive). Game only.
var swing: float = 0.0
## The hasp bar angle of a leaf that carries one (degrees, 0 = over the staple). Game only: PsxBuildingHasp.
var bar: float = 0.0
## A hinged door frame: the loose padlock prop after it was broken off (restore_padlock frees it).
var loose_padlock: PsxProp
## The tap handle angle of a tap piece (degrees about the handle's psx_axis, 0 = shut). Game only: PsxBuildingTap.
var tap: float = 0.0
## The broken child meshes (panes, fallen posters): name -> true (PsxBuilding.break_pane; restore_glass clears it).
var broken_kids: Dictionary = {}
var _host: PsxBuildingPiece                 # the piece this mounted piece sits on (set by snap)
var _snapping := false
var _kids: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _anchors: Array[PsxCableAnchor] = []
var _tint := Color(0, 0, 0, 0)
var _lock_set := false                      # `locked` was set (else: true for hinged, false for sliding frames)
var _syncing := false                       # an awning piece taking its awning's `extended`
var _retracted: ArrayMesh                   # this awning piece's own mesh below 100 % (PsxAwning)
var _panel: BaseMaterial3D                  # a sign middle's own panel glow material (its PsxFlicker drives it)
var _flickers: Array[PsxFlicker] = []
static var _turned: Dictionary = {}         # kit mesh -> the same turned 180 deg about y (the open sign's 準備中 face)
## The open sign (Kit_OpenSign) shows the lock of the nearest sliding door frame within this distance (metres).
const FLIP_REACH := 2.5


func _enter_tree() -> void:
	building = PsxBuilding.of(self)
	_apply()
	set_notify_local_transform(true)
	snap()
	if building != null:
		building._register(self)
		if has_hinges():
			for p in building.pieces():                  # leaves that entered the tree before their frame
				if p != self and p.is_hinge() and p._host == null:
					p.snap()
			_update_door()
		elif has_tracks():
			_update_signs()
	notify_property_list_changed()


func _exit_tree() -> void:
	if building != null:
		building._unregister(self)
	building = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and not _snapping and building != null:
		snap()
		building.update_shape(self)
	elif what == NOTIFICATION_EDITOR_PRE_SAVE:
		strip_for_save()
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_apply()


## Mesh and materials from the kit (shared mesh resource, shared pack materials), and the child meshes.
func _apply() -> void:
	if building == null:
		return
	var info := building.piece_info(piece)
	if info.is_empty():
		mesh = null
		_clear_kids()
		return
	mesh = info["mesh"]
	_set_materials(self)
	if is_cloth() and int(extras().get("psx_cloth_panels", 0)) == 0:
		PsxClothWind.attach(self, "noren", true)     # sways in the shared wind, parts when pushed (game only)
	_clear_kids()
	for kd in kid_infos():
		var mi := MeshInstance3D.new()
		mi.name = String(kd["name"])
		mi.mesh = kd["mesh"]
		mi.transform = kid_transform(kd)
		add_child(mi, false, Node.INTERNAL_MODE_BACK)
		_set_materials(mi)
		if str(kd["extras"].get("psx_cloth", "")) == "chain":
			mi.set_meta("extras", kd["extras"])
			PsxClothChain.attach(mi)                     # a noren panel: a cloth chain pushed away (physics QA job 6)
			PsxClothWind.attach(mi, "noren", false)      # and the shared wind sway on top (GPU)
		elif bool(kd["extras"].get("psx_wind", false)):
			PsxClothWind.attach(mi, "valance")           # the awning valance sways in the shared wind (game only)
		if PsxBuildingPiece.kid_kind(kd) == "padlock":
			mi.visible = padlocked()
		if broken_kids.has(String(kd["name"])):
			mi.visible = false
		_kids.append(mi)
	var ai := 0
	for sk in info.get("sockets", []):
		if String(sk["kind"]) == "omni":
			_make_light(sk)
		elif String(sk["kind"]) == "anchor":
			_make_anchor(sk, ai)
			ai += 1
	update_lights()
	_apply_cell()
	_apply_retract()
	_apply_flip()
	var own: Object = building.piece_bodies.get(self)
	if own != null and is_instance_valid(own) and own.has_method("setup"):
		own.setup(self)                     # a leaf's boxes follow its handle (track change)


func _set_materials(mi: MeshInstance3D) -> void:
	var cells := is_cells() and mi == self
	var t := tint if is_tinted() else Color(0, 0, 0, 0)
	for s in mi.mesh.get_surface_count():
		var m: Material
		var src := mi.mesh.surface_get_material(s)
		if cells and building.is_cell_surface(src):
			m = building.cell_material(src, cell_offset(), true)
			if m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled and not socket("omni").is_empty():
				_panel = (m as BaseMaterial3D).duplicate() as BaseMaterial3D    # own glow (flicker, dark panel; library info kept)
				m = _panel
		else:
			m = building.surface_material(mi.mesh, s, inside == "exterior", is_decal(), is_cloth(), t)
		mi.set_surface_override_material(s, m)


## The UV offset of the current cell (Godot UV axes): (cell / cells, 0) for psx_cell_axis "u", (0, cell / cells)
## for "v" (glTF flips V: Blender row r at v - r / cells arrives as y + r / cells).
func cell_offset() -> Vector2:
	var n := maxi(1, int(extras().get("psx_cells", 1)))
	var k := float(clampi(cell, 0, n - 1)) / float(n)
	return Vector2(0.0, k) if cell_axis() == "v" else Vector2(k, 0.0)


## The cell axis of a psx_cells piece: "u" (default, side by side) or "v" (rows stacked, row 0 at the top).
func cell_axis() -> String:
	return String(extras().get("psx_cell_axis", "u")).to_lower()


func _apply_cell() -> void:
	if not is_cells() or mesh == null:
		return
	set_instance_shader_parameter("cell_offset", cell_offset())     # atlas-shader surfaces (window card)


func _clear_kids() -> void:
	for k in _kids:
		if is_instance_valid(k):
			remove_child(k)
			k.queue_free()
	_kids.clear()
	for l in _lights:
		if is_instance_valid(l):
			remove_child(l)
			l.queue_free()
	_lights.clear()
	for a in _anchors:
		if is_instance_valid(a):
			remove_child(a)
			a.queue_free()
	_anchors.clear()
	_flickers.clear()                               # children of the lights


## A sign light at a light socket (internal child, not saved): OmniLight3D, no shadow; energy, range and colour
## from the sign light preset (update_lights). In the game it has a PsxFlicker (preset sign_light, seeded from the
## piece's place) driving the light and this piece's own panel material; pristine the flicker does not run.
func _make_light(sk: Dictionary) -> void:
	var l := OmniLight3D.new()
	l.name = "Light_%s" % String(sk["name"])
	l.transform = sk["xf"]
	l.shadow_enabled = false
	l.set_meta("psx_light", String(sk["kind"]))
	if not Engine.is_editor_hint():
		var fl := PsxFlicker.new()
		fl.name = "Flicker"
		fl.preset = sign_settings()
		fl.seed = 1 + int(roll() * 1000003.0)
		fl.set_process(false)
		l.add_child(fl)
		_flickers.append(fl)
	add_child(l, false, Node.INTERNAL_MODE_BACK)
	_lights.append(l)


## The sign light preset (res://psx/presets/sign_light.tres, shared and live).
static func sign_settings() -> PsxSignLightPreset:
	return PsxTuning.live(SIGN_PRESET) as PsxSignLightPreset


## This piece's own roll (0..1) from its place in the building: the same every run, different per piece (the dark
## sign panel, the flicker seed).
func roll() -> float:
	var o := building.relative(self).origin if building != null and is_inside_tree() else position
	return fposmod(sin(o.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)


## The sign panel of this piece is dark (decrepit: PsxBuilding.dark_sign(), at most one per building).
func panel_dark() -> bool:
	return building != null and building.dark_sign() == self


## The sign lights of this piece (OmniLight3D at its sockets; empty for pieces without sockets).
func lights() -> Array[OmniLight3D]:
	return _lights


## A cable anchor at a SOCKET_anchor* socket (internal child, not saved; editor and game): a PsxCableAnchor in the
## group "psx_cable_anchors" with this piece and its index (socket order in the GLB).
func _make_anchor(sk: Dictionary, index: int) -> void:
	var a := PsxCableAnchor.new()
	a.piece = self
	a.index = index
	a.socket = String(sk["name"])
	a.name = "Anchor%d" % index
	a.transform = sk["xf"]
	add_child(a, false, Node.INTERNAL_MODE_BACK)
	_anchors.append(a)


## The cable anchors of this piece (PsxCableAnchor; empty for pieces without SOCKET_anchor* sockets).
func anchors() -> Array[PsxCableAnchor]:
	return _anchors


## The first socket of a kind ("omni", "anchor", "emitter", "hose"; PsxBuilding._sockets_of): {"name", "xf" (in
## the piece's space), "kind", "extras"}, {} if none.
func socket(kind: String) -> Dictionary:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return {}
	for sk in b.piece_info(piece).get("sockets", []):
		if String(sk["kind"]) == kind:
			return sk
	return {}


## The lights and the panel glow are on: `lit` and the building powered.
func glowing() -> bool:
	return lit and (building == null or building.powered)


## Set the lights and the panel glow from the sign light preset (blended by deterioration; colour snapped to the
## pack palette) and lit / powered / the dark panel; start the flicker only when it changes something (decrepit).
func update_lights() -> void:
	if _lights.is_empty() or building == null:
		return
	var sp := sign_settings()
	var on := glowing() and not panel_dark()
	var none: Array[BaseMaterial3D] = []
	for i in _lights.size():
		var l := _lights[i]
		l.visible = on
		l.light_energy = sp.f("light_energy")
		l.omni_range = sp.f("light_range")
		l.light_color = PsxTuning.snap(sp.v("light_colour"))
		if i < _flickers.size():
			var fl := _flickers[i]
			fl.glow_materials = none
			if i == 0 and _panel != null and on:
				fl.glow_materials = [_panel] as Array[BaseMaterial3D]
	if _panel != null:
		var ge := PsxMaterialLibrary.glow_energy(_panel)
		_panel.emission_energy_multiplier = ((ge if ge >= 0.0 else 1.5) * sp.f("panel_glow")) if on else 0.0
	for fl in _flickers:
		if fl.is_node_ready():
			fl.capture()
			fl.set_process(on and not sp.steady())


## The panel glow energy of a sign middle now (0 = dark; -1 = no panel).
func panel_glow() -> float:
	return _panel.emission_energy_multiplier if _panel != null else -1.0


## A tinted piece: one of its (or its child meshes') materials has the extra psx_tint (awning canvas, valance).
func is_tinted() -> bool:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return false
	var info := b.piece_info(piece)
	if info.is_empty():
		return false
	var meshes: Array = [info["mesh"]]
	for kd in info.get("children", []):
		meshes.append(kd["mesh"])
	for m in meshes:
		for s in (m as Mesh).get_surface_count():
			if PsxBuilding._extras((m as Mesh).surface_get_material(s)).has("psx_tint"):
				return true
	return false


## The kit's tint of this piece: psx_tint_default (else the material's psx_tint), linear (Blender) -> sRGB.
## Untinted pieces: white.
func default_tint() -> Color:
	var e := extras()
	var t = e.get("psx_tint_default")
	if not t is Array:
		var b := building if building != null else PsxBuilding.of(self)
		if b != null and not b.piece_info(piece).is_empty():
			var m := (b.piece_info(piece)["mesh"] as Mesh)
			for s in m.get_surface_count():
				var mt = PsxBuilding._extras(m.surface_get_material(s)).get("psx_tint")
				if mt is Array:
					t = mt
	if t is Array and (t as Array).size() >= 3:
		return Color(float(t[0]), float(t[1]), float(t[2])).linear_to_srgb()
	return Color.WHITE


## HOOKS of the awning: psx_retract (the canvas rolls up; fixed at 100 % extended now), the crank child
## (psx_interact "crank": winds it; step 10), psx_wind (the valance: it sways in the shared wind, PsxClothWind, 7d).
func awning_hooks() -> Dictionary:
	var e := extras()
	var crank := ""
	var wind := ""
	var b := building if building != null else PsxBuilding.of(self)
	if b != null:
		for kd in b.piece_info(piece).get("children", []):
			if String(kd["extras"].get("psx_interact", "")) == "crank":
				crank = String(kd["name"])
			if bool(kd["extras"].get("psx_wind", false)):
				wind = String(kd["name"])
	return {"retract": bool(e.get("psx_retract", false)), "crank": crank, "wind": wind}


## The child meshes of the piece (glass panes, handles; internal children).
func kids() -> Array[MeshInstance3D]:
	return _kids


## Where a GLB child mesh sits in this piece. On the inner track a leaf's handle (a child named *Handle*) goes to
## the other face: turned 180 degrees about the leaf's vertical centre line (box centre), as the exporter notes.
func kid_transform(kd: Dictionary) -> Transform3D:
	var xf: Transform3D = kd["xf"]
	if bar != 0.0 and PsxBuildingPiece.kid_kind(kd) == "bar":
		var e: Dictionary = kd["extras"]
		var ax := PsxProp.blender_axis(String(e.get("psx_axis", "Z")))
		var out := (_track_basis() * xf.basis).inverse() * Vector3(0, 0, 1)
		var bb := PsxBuildingPiece.box_of(e, "bar")
		var c: Vector3 = bb["center"] if not bb.is_empty() else Vector3(-1, 0, 0)
		var sg := 1.0 if ax.cross(c).dot(out) >= 0.0 else -1.0
		xf = xf * Transform3D(Basis(ax, sg * deg_to_rad(bar)), Vector3.ZERO)
	if String(kd["extras"].get("psx_interact", "")) == "crank" and extended < 1.0:
		xf = xf * Transform3D(Basis(Vector3.UP, deg_to_rad(crank_angle())), Vector3.ZERO)
	if extended < 1.0 and bool(kd["extras"].get("psx_wind", false)) and is_retract():
		var k := 1.0 - extended
		var d := reach()
		xf = Transform3D(Basis(), Vector3(0.0, -d.x * k, -d.y * k)) * xf * Transform3D(Basis.from_scale(Vector3(1.0, maxf(extended, 0.01), 1.0)), Vector3.ZERO)
	if tap != 0.0 and String(kd["extras"].get("psx_interact", "")) == "tap":
		var tax := PsxProp.blender_axis(String(kd["extras"].get("psx_axis", "Z")))
		xf = xf * Transform3D(Basis(tax, deg_to_rad(tap)), Vector3.ZERO)      # anticlockwise seen from +axis: opens
	if is_slide() and String(kd["name"]).contains("Handle") and String(track_info().get("handle_side", "street")) == "shop":
		var b := box()
		if not b.is_empty():
			var c: Vector3 = b["center"]
			xf = Transform3D(Basis(Vector3.UP, PI), Vector3(2.0 * c.x, 0.0, 2.0 * c.z)) * xf
	return xf


## Drop the kit materials before the scene is saved (MeshInstance3D lists the per-surface overrides
## dynamically, so _validate_property cannot keep them out of the file). The editor calls it on save
## (NOTIFICATION_EDITOR_PRE_SAVE, put back on POST_SAVE); code that packs a building uses PsxBuilding.pack_scene().
func strip_for_save() -> void:
	for s in get_surface_override_material_count():
		set_surface_override_material(s, null)


func is_decal() -> bool:
	return false


## The glTF extras of the piece ({} if unknown).
func extras() -> Dictionary:
	var b := building if building != null else PsxBuilding.of(self)     # also before this piece entered the tree
	if b == null:
		return {}
	return b.piece_info(piece).get("extras", {})


## A wall-type piece: one of its surfaces is the interior material (walls, corners, opening frames).
func is_wall() -> bool:
	var b := building if building != null else PsxBuilding.of(self)
	var km: Mesh = b.piece_info(piece).get("mesh") if b != null else null
	if km == null:
		return false
	for s in km.get_surface_count():
		var m := km.surface_get_material(s)
		if m != null and m.resource_name == PsxBuilding.INTERIOR_MAT:
			return true
	return false


## An interactive piece: psx_interact or psx_body = "separate" in its extras. It gets no box in the building's
## static body (PsxBuilding._register: a leaf its own body, cloth none).
func own_body() -> bool:
	var e := extras()
	return e.has("psx_interact") or String(e.get("psx_body", "")) == "separate" or is_tap()


## A water tap: one of its child meshes has psx_interact "tap" (Kit_Tap with Kit_TapHandle). It gets its own body
## (PsxBuildingTap: E turns the handle, the water runs) in place of its box in the static body.
func is_tap() -> bool:
	return tap_kid() != ""


## The name of the tap handle child mesh (psx_interact "tap"), "" if none.
func tap_kid() -> String:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return ""
	for kd in b.piece_info(piece).get("children", []):
		if String(kd["extras"].get("psx_interact", "")) == "tap":
			return String(kd["name"])
	return ""


## The tap handle's range in degrees (its psx_min .. psx_max: 0..90).
func tap_range() -> Vector2:
	var e: Dictionary = kid_info(tap_kid()).get("extras", {})
	return Vector2(float(e.get("psx_min", 0.0)), float(e.get("psx_max", 90.0)))


## Set the tap handle angle (game: PsxBuildingTap): the handle mesh turns about its psx_axis.
func set_tap(v: float) -> void:
	tap = v
	var kn := tap_kid()
	var kd := kid_info(kn)
	var mi := kid(kn)
	if mi != null and not kd.is_empty():
		mi.transform = kid_transform(kd)


## A sliding leaf (psx_interact "slide").
func is_slide() -> bool:
	return String(extras().get("psx_interact", "")) == "slide"


## Cloth (psx_cloth: the noren; QA re-export: a rod root with psx_cloth_panels and panel children with psx_cloth
## "chain"): no collision, walk through (interim until the cloth chains of physics QA job 6).
func is_cloth() -> bool:
	var e := extras()
	var c = e.get("psx_cloth", false)
	return (c is bool and c) or int(e.get("psx_cloth_panels", 0)) > 0


## An atlas-cell piece (psx_cells: the window card).
func is_cells() -> bool:
	return int(extras().get("psx_cells", 0)) > 1


## The cell names of a psx_cells piece (psx_cell_names, else "0", "1", ...).
func cell_names() -> PackedStringArray:
	var e := extras()
	var names := PackedStringArray()
	for n in String(e.get("psx_cell_names", "")).split(",", false):
		names.append(n.strip_edges())
	while names.size() < int(e.get("psx_cells", 0)):
		names.append(str(names.size()))
	return names


## A sliding leaf's slide axis in the piece's space (psx_axis, Blender -> Godot).
func slide_axis() -> Vector3:
	return PsxProp.blender_axis(String(extras().get("psx_axis", "X")))


## A sliding leaf's range on its track: Vector2(min, max) along slide_axis (metres; the host's psx_tracks "slide",
## else outer: psx_slide_outer or psx_min..psx_max, inner: psx_slide_inner).
func slide_range() -> Vector2:
	var ti = track_info().get("slide")
	if ti is Vector2:
		return ti                            # the frame's psx_tracks slide range of this track
	var e := extras()
	var r = e.get("psx_slide_inner") if track == "inner" else e.get("psx_slide_outer")
	if r is Array and r.size() >= 2:
		return Vector2(float(r[0]), float(r[1]))
	return Vector2(float(e.get("psx_min", 0.0)), float(e.get("psx_max", 0.0)))


## Where a sliding leaf rests (psx_rest, 0 = closed).
func slide_rest() -> float:
	return float(extras().get("psx_rest", 0.0))


## Set the slide amount (game: PsxBuildingLeaf) and move the leaf along its track.
func set_slide(v: float) -> void:
	slide = v
	snap()


## The data of this leaf's track ({"slide": Vector2 or null, "handle_side"}; {} when its host has no psx_tracks).
func track_info() -> Dictionary:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return {}
	return b.piece_info(piece).get("mount", {}).get("track_info", {}).get(track, {})


## The track names of this piece's host (mounted pieces; [] otherwise).
func track_names() -> PackedStringArray:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return PackedStringArray()
	return PackedStringArray((b.piece_info(piece).get("mount", {}).get("tracks", {}) as Dictionary).keys())


# ------------------------------------------------------------------ hinged doors (store room, interim)
## A hinged leaf (psx_interact "hinge").
func is_hinge() -> bool:
	return String(extras().get("psx_interact", "")) == "hinge"


## A hinged door frame (psx_hinges: one entry per leaf).
func has_hinges() -> bool:
	return extras().get("psx_hinges") is Array


## The side of a hinged leaf: its track ("left" / "right"); "right" when it is not on a frame (the GLB layout leaf).
func hinge_side() -> String:
	return track if track == "left" or track == "right" else "right"


## The hinge axis in the leaf's space (the frame's psx_hinges axis, else psx_axis; Blender -> Godot).
func hinge_axis() -> Vector3:
	var h = track_info().get("hinge", {})
	return PsxProp.blender_axis(String(h.get("axis", extras().get("psx_axis", "Z"))))


## The hinge range in degrees: Vector2(min, max) (psx_hinges, else psx_min..psx_max).
func hinge_range() -> Vector2:
	var h = track_info().get("hinge", {})
	var e := extras()
	return Vector2(float(h.get("min", e.get("psx_min", 0.0))), float(h.get("max", e.get("psx_max", 90.0))))


## +1 or -1: the turn direction about hinge_axis() that swings the free edge outward (psx_swing "outward": to the
## street, the frame's +z) or inward.
func hinge_sign() -> float:
	var h = track_info().get("hinge", {})
	var way := String(h.get("swing", extras().get("psx_swing", "outward")))
	var out := _track_basis().inverse() * Vector3(0, 0, 1)
	var b := box()
	var c: Vector3 = b["center"] if not b.is_empty() else Vector3(-1, 0, 0)
	var sg := 1.0 if hinge_axis().cross(c).dot(out) >= 0.0 else -1.0
	return sg if way != "inward" else -sg


## The basis of this leaf's track in its host (identity when it has none).
func _track_basis() -> Basis:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return Basis()
	var t = b.piece_info(piece).get("mount", {}).get("tracks", {}).get(track)
	return (t as Transform3D).basis if t is Transform3D else Basis()


## Set the swing (game: PsxBuildingLeaf) and turn the leaf about its hinge.
func set_swing(v: float) -> void:
	swing = v
	snap()


## Set the hasp bar angle (game: PsxBuildingHasp): the bar mesh and its body turn.
func set_bar(v: float) -> void:
	bar = v
	for kd in kid_infos():
		if PsxBuildingPiece.kid_kind(kd) == "bar":
			var mi := kid(String(kd["name"]))
			if mi != null:
				mi.transform = kid_transform(kd)
			for a in _attachments():
				if a.kid_name == String(kd["name"]):
					a.transform = kid_transform(kd)


## The angle the hasp bar must reach before the leaves open (preset bar_free_angle, 90 deg).
func bar_free_angle() -> float:
	return building.settings().f("bar_free_angle") if building != null else 90.0


## The GLB child meshes of this piece that it shows: every one, except fittings of the other side of a hinged
## leaf ({"name", "mesh", "xf", "extras", "side"}).
func kid_infos() -> Array:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return []
	var out: Array = []
	var side := hinge_side() if is_hinge() else ""
	for kd in b.piece_info(piece).get("children", []):
		var s := String(kd.get("side", ""))
		if s == "" or side == "" or s == side:
			out.append(kd)
	return out


## One child mesh's data by name ({} if this piece does not show it).
func kid_info(kid_name: String) -> Dictionary:
	for kd in kid_infos():
		if String(kd["name"]) == kid_name:
			return kd
	return {}


## A child mesh broke (a pane, PsxBuilding.break_pane) or fell (a poster).
func is_kid_broken(kid_name: String) -> bool:
	return broken_kids.has(kid_name)


## One child mesh by name (null if none).
func kid(kid_name: String) -> MeshInstance3D:
	for k in _kids:
		if is_instance_valid(k) and String(k.name) == kid_name:
			return k
	return null


## "bar" (a child with psx_interact "hinge": the hasp bar), "padlock" (a fitting root node with psx_body
## "separate", PsxBuilding._absorb), else "" (glass panes with psx_impact_class stay ordinary child meshes).
static func kid_kind(kd: Dictionary) -> String:
	var e: Dictionary = kd.get("extras", {})
	if String(e.get("psx_interact", "")) == "hinge":
		return "bar"
	if String(e.get("psx_interact", "")) == "crank":
		return "crank"                       # the awning crank rod: its own body (PsxBuildingCrank)
	if kd.get("fitting", false) and String(e.get("psx_body", "")) == "separate":
		return "padlock"
	return ""


## The hinged door frame this piece belongs to: itself (a frame), or the frame its leaf is mounted on; else null.
func door() -> PsxBuildingPiece:
	if has_hinges():
		return self
	return _host if _host != null and is_instance_valid(_host) and _host.has_hinges() else null


## The hinged leaves of this piece's door (empty when it has none).
func door_leaves() -> Array[PsxBuildingPiece]:
	var out: Array[PsxBuildingPiece] = []
	var d := door()
	if d == null or building == null:
		return out
	for p in building.pieces():
		if p.is_hinge() and p._host == d:
			out.append(p)
	return out


## The padlock hangs on this piece's door: the frame is `locked` and one of its leaves shows a padlock.
func padlocked() -> bool:
	var d := door()
	if d == null or not d.locked:
		return false
	for l in door_leaves():
		for kd in l.kid_infos():
			if PsxBuildingPiece.kid_kind(kd) == "padlock":
				return true
	return false


## The hasp bar holds the door shut: a door of two or more leaves with a bar not flipped past bar_free_angle.
func barred() -> bool:
	var ls := door_leaves()
	if ls.size() < 2:
		return false
	for l in ls:
		for kd in l.kid_infos():
			if PsxBuildingPiece.kid_kind(kd) == "bar" and l.bar < bar_free_angle():
				return true
	return false


## The leaves of this door stay shut (padlock on, the bar over the staple, or a locked sliding door frame).
func door_locked() -> bool:
	return padlocked() or barred() or slide_locked()


func lock_hint() -> String:
	if padlocked() or slide_locked():
		return "locked"
	return "barred: flip the hasp bar" if barred() else ""


# ------------------------------------------------------------------ sliding doors: lock and open sign (step 10a)
## A sliding door frame (psx_tracks: its leaves slide in its tracks).
func has_tracks() -> bool:
	return extras().get("psx_tracks") is Array


## The sliding door frame this leaf slides in (its host with psx_tracks; itself for a frame), else null.
func slide_frame() -> PsxBuildingPiece:
	if has_tracks():
		return self
	return _host if _host != null and is_instance_valid(_host) and _host.has_tracks() else null


## This sliding leaf's frame is locked (the shop is closed).
func slide_locked() -> bool:
	var f := slide_frame()
	return f != null and f.locked


## The sliding leaves of this frame.
func slide_leaves() -> Array[PsxBuildingPiece]:
	var out: Array[PsxBuildingPiece] = []
	if building == null:
		return out
	for p in building.pieces():
		if p.is_slide() and p._host == self:
			out.append(p)
	return out


## An open / closed plate (psx_flip_with "locked": Kit_OpenSign; face A 営業中 to the street, face B 準備中).
func is_flip_sign() -> bool:
	return String(extras().get("psx_flip_with", "")) == "locked"


## The sliding door frame whose `locked` this plate shows: the nearest frame with psx_tracks within FLIP_REACH of
## its hook (to the frame's box centre, building space); null = none (the plate stays as exported).
func flip_frame() -> PsxBuildingPiece:
	if building == null:
		return null
	var at := building.relative(self).origin
	var best: PsxBuildingPiece = null
	var bd := FLIP_REACH
	for p in building.pieces():
		if p == self or not p.has_tracks():
			continue
		var b := p.box()
		var c: Vector3 = building.relative(p) * (b["center"] as Vector3) if not b.is_empty() else building.relative(p).origin
		var d := c.distance_to(at)
		if d < bd:
			bd = d
			best = p
	return best


## The plate shows 準備中 (turned 180 deg about its hook): its frame is locked.
func flipped() -> bool:
	var f := flip_frame() if is_flip_sign() else null
	return f != null and f.locked


## Turn the plate's mesh 180 deg about its vertical hook line when flipped (a turned copy of the kit mesh, shared per
## kit mesh; the node's transform and its box stay).
func _apply_flip() -> void:
	if not is_flip_sign() or building == null:
		return
	var km: Mesh = building.piece_info(piece).get("mesh")
	if km == null:
		return
	if not flipped():
		mesh = km
		return
	if not _turned.has(km):
		var am := ArrayMesh.new()
		var turn := Basis(Vector3.UP, PI)
		PsxAwning._rebuild(km, am, func(v: Vector3, _c: bool) -> Array: return [turn * v, turn])
		_turned[km] = am
	mesh = _turned[km]


## A frame's `locked` changed: the plates near it flip, and (game) its leaves close when it locks.
func _update_signs() -> void:
	if building == null:
		return
	for p in building.pieces():
		if p.is_flip_sign():
			p._apply_flip()
	if locked and not Engine.is_editor_hint():
		for l in slide_leaves():
			var lb: Object = building.piece_bodies.get(l)
			if lb is PsxBuildingLeaf and not is_equal_approx((lb as PsxBuildingLeaf).value(), (lb as PsxBuildingLeaf).rest()):
				(lb as PsxBuildingLeaf).shut()


# ------------------------------------------------------------------ awning (S5, step 10a)
## An awning canvas (psx_retract: it rolls up onto its roller).
func is_retract() -> bool:
	return bool(extras().get("psx_retract", false))


## A piece of an awning: a canvas (psx_retract), the crank bracket (a psx_interact "crank" child) or another awning
## bracket (piece name Kit_AwningBracket*: the kit has no extra for it yet).
func is_awning() -> bool:
	return is_retract() or crank_kid() != "" or piece.begins_with("Kit_AwningBracket")


## The name of the crank rod child mesh (psx_interact "crank"), "" if none.
func crank_kid() -> String:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return ""
	for kd in b.piece_info(piece).get("children", []):
		if String(kd["extras"].get("psx_interact", "")) == "crank":
			return String(kd["name"])
	return ""


## The awning this piece belongs to: the awning pieces of the building that sit on its roller line (same rotation,
## same height within 5 cm, within 0.3 m front to back) and touch along it (gaps under 0.35 m), this one included.
func awning_pieces() -> Array[PsxBuildingPiece]:
	var out: Array[PsxBuildingPiece] = []
	if building == null or not is_awning():
		return out
	var me := building.relative(self)
	var inv := me.affine_inverse()
	var line: Array = []
	for p in building.pieces():
		if not p.is_awning():
			continue
		var r := building.relative(p)
		if not r.basis.is_equal_approx(me.basis):
			continue
		var l := inv * r.origin
		if absf(l.y) > 0.05 or absf(l.z) > 0.3:
			continue
		var km: Mesh = building.piece_info(p.piece).get("mesh")
		var w := km.get_aabb().size.x if km != null else 0.1
		line.append([l.x, l.x + w, p])
	line.sort_custom(func(a, b): return a[0] < b[0])
	var i0 := -1
	for i in line.size():
		if line[i][2] == self:
			i0 = i
	if i0 < 0:
		return out
	var lo := i0
	while lo > 0 and float(line[lo][0]) - float(line[lo - 1][1]) < 0.35:
		lo -= 1
	var hi := i0
	while hi < line.size() - 1 and float(line[hi + 1][0]) - float(line[hi][1]) < 0.35:
		hi += 1
	for i in range(lo, hi + 1):
		out.append(line[i][2])
	return out


## The roller -> front bar vector of this awning (piece y, z): a canvas's own, a bracket's from a canvas of its
## awning (else its own arm, so it folds to the shoulder).
func reach() -> Vector2:
	var b := building if building != null else PsxBuilding.of(self)
	if b == null:
		return Vector2.ZERO
	if is_retract():
		return PsxAwning.reach_of(b.piece_info(piece).get("mesh"))
	for p in awning_pieces():
		if p.is_retract():
			return PsxAwning.reach_of(b.piece_info(p.piece).get("mesh"))
	var arm := PsxAwning.arm_of(b.piece_info(piece).get("mesh"))
	return (arm["front"] - arm["shoulder"]) if not arm.is_empty() else Vector2.ZERO


## The crank rod's turn in degrees (it turns crank_turns times from fully out to rolled up).
func crank_angle() -> float:
	var turns := building.settings().f("crank_turns") if building != null else 12.0
	return (1.0 - extended) * turns * 360.0


## Show `extended`: the canvas / bracket mesh (the kit mesh at 100 %, else its own retracted copy), the valance and
## crank rod transforms, the valance wind (x extended), the collision boxes.
func _apply_retract() -> void:
	if building == null or not is_awning():
		return
	var info := building.piece_info(piece)
	var km: Mesh = info.get("mesh")
	if km == null:
		return
	if extended >= 0.999:
		mesh = km
	else:
		if _retracted == null:
			_retracted = ArrayMesh.new()
		if is_retract():
			PsxAwning.retract_canvas(km, extended, _retracted)
		else:
			PsxAwning.retract_bracket(km, extended, reach(), _retracted)
		mesh = _retracted
	for kd in kid_infos():
		var mi := kid(String(kd["name"]))
		if mi == null:
			continue
		var wind := bool(kd["extras"].get("psx_wind", false))
		if wind or String(kd["extras"].get("psx_interact", "")) == "crank":
			mi.transform = kid_transform(kd)
		if wind:
			mi.visible = extended > 0.01
			for c in mi.get_children(true):
				if c is PsxClothWind:
					(c as PsxClothWind).amount = extended
	building.refresh_boxes(self)


## Break the padlock off this door (the player's B on it): a loose PsxProp padlock (preset padlock_mass) takes its
## place and drops; the frame's `locked` turns off. Returns the prop (null if no padlock hangs there).
## Step 9 calls this when a hit on the padlock box (psx_impact_class "padlock") is hard enough.
func pop_padlock() -> PsxProp:
	if not padlocked():
		return null
	var d := door()
	var mi: MeshInstance3D = null
	var kd := {}
	for l in door_leaves():
		for k in l.kid_infos():
			if PsxBuildingPiece.kid_kind(k) == "padlock" and l.kid(String(k["name"])) != null:
				mi = l.kid(String(k["name"]))
				kd = k
	if mi == null:
		return null
	var src := MeshInstance3D.new()
	src.name = String(kd["name"])
	src.mesh = mi.mesh
	for s in mi.get_surface_override_material_count():
		src.set_surface_override_material(s, mi.get_surface_override_material(s))
	src.set_meta("extras", kd["extras"])
	var st := building.settings()
	var prop := PsxProp.from_node(src, st.f("padlock_mass"), building.lighting())
	prop.name = "LoosePadlock"
	prop.set_meta("psx_impact_class", String(kd["extras"].get("psx_impact_class", "padlock")))
	var parent: Node = building.get_parent() if building.get_parent() != null else building
	var gx := mi.global_transform
	prop.transform = (parent as Node3D).global_transform.affine_inverse() * gx if parent is Node3D else gx
	parent.add_child(prop)
	prop.linear_velocity = (d.global_basis * Vector3(0, 0, 1)).normalized() * st.f("padlock_pop_speed")
	if d.loose_padlock != null and is_instance_valid(d.loose_padlock):
		d.loose_padlock.queue_free()
	d.loose_padlock = prop
	d.locked = false
	if building != null:
		building.padlock_popped.emit(d)
	return prop


## Put the padlock back on this door: leaves shut, bar down, the loose padlock removed, `locked` on (Gym, Zoo).
func restore_padlock() -> void:
	var d := door()
	if d == null:
		return
	for l in door_leaves():
		var lb: Object = building.piece_bodies.get(l) if building != null else null
		if lb is PsxBuildingLeaf:
			(lb as PsxBuildingLeaf).close_now()
		for a in l._attachments():
			if a is PsxBuildingHasp:
				(a as PsxBuildingHasp).close_now()
		l.set_bar(0.0)
	if d.loose_padlock != null and is_instance_valid(d.loose_padlock):
		d.loose_padlock.queue_free()
	d.loose_padlock = null
	d.locked = true


## The fitting bodies of this leaf (hasp bar, padlock; game only).
func _attachments() -> Array[PsxBuildingPart]:
	var out: Array[PsxBuildingPart] = []
	var lb: Object = building.piece_bodies.get(self) if building != null else null
	if lb is PsxBuildingLeaf:
		for a in (lb as PsxBuildingLeaf).attachments:
			if is_instance_valid(a):
				out.append(a)
	return out


## Show or hide this leaf's padlock (mesh and body) from its door's state.
func _update_fittings() -> void:
	var on := padlocked()
	for kd in kid_infos():
		if PsxBuildingPiece.kid_kind(kd) == "padlock":
			var mi := kid(String(kd["name"]))
			if mi != null:
				mi.visible = on
	for a in _attachments():
		if a is PsxBuildingPadlock:
			(a as PsxBuildingPadlock).sync()


## A door frame's `locked` changed: its leaves show or hide the padlock; a sliding frame flips its open sign.
func _update_door() -> void:
	for l in door_leaves():
		l._update_fittings()
	if has_tracks():
		_update_signs()


## The bounds box in the piece's space from psx_collision: {"size", "center", "xf", "name"} (Godot axes), {} if none.
func box() -> Dictionary:
	return PsxBuildingPiece.box_of(extras(), "bounds")


## A psx_collision box (Blender axes -> Godot: size (x, z, y), centre (x, z, -y)).
static func box_of(e: Dictionary, label: String) -> Dictionary:
	if not e.has("psx_collision") or String(e["psx_collision"]) != "box":
		return {}
	return PsxBuildingPiece._part(e.get("psx_collision_size", [0, 0, 0]), e.get("psx_collision_offset", [0, 0, 0]), label)


static func _part(s, o, label: String) -> Dictionary:
	var c := Vector3(float(o[0]), float(o[2]), -float(o[1]))
	return {"size": Vector3(float(s[0]), float(s[2]), float(s[1])), "center": c, "xf": Transform3D(Basis(), c), "name": label}


## The collision boxes of the piece itself: one per psx_collision_parts entry (door frames: jambs, head,
## threshold, so the opening stays free), else the bounds box. [] if none.
func boxes() -> Array:
	var e := extras()
	var parts = e.get("psx_collision_parts")
	var out: Array = []
	if parts is Array and not (parts as Array).is_empty():
		for pt in parts:
			var pb := PsxBuildingPiece._part(pt.get("size", [0, 0, 0]), pt.get("offset", [0, 0, 0]), String(pt.get("name", "part")))
			pb["xf"] = Transform3D(PsxFixture.part_basis(pt), pb["center"])     # rot_deg / rot_z (decision 33)
			out.append(pb)
	else:
		var b := box()
		out = [] if b.is_empty() else [b]
	if extended < 0.999 and is_awning():
		var d := reach()
		out = out.map(func(b): return PsxAwning.retract_box(b, extended, d))     # the box follows the front bar
	return out


## The boxes of the child meshes with psx_collision (glass panes: thin, with "impact_class"; handles), in the
## piece's space.
func kid_boxes() -> Array:
	var out: Array = []
	if building == null:
		return out
	for kd in kid_infos():
		if PsxBuildingPiece.kid_kind(kd) != "":
			continue                             # the hasp bar and the padlock have their own small bodies
		var e: Dictionary = kd["extras"]
		var b := PsxBuildingPiece.box_of(e, String(kd["name"]))
		if b.is_empty():
			continue
		b["xf"] = kid_transform(kd) * (b["xf"] as Transform3D)
		if e.has("psx_impact_class"):
			b["impact_class"] = String(e["psx_impact_class"])
		out.append(b)
	return out


## The grid step of this piece (its psx_grid extra, else the building preset).
func grid() -> float:
	var g = extras().get("psx_grid", null)
	if g != null and float(g) > 0.0:
		return float(g)
	return building.settings().grid if building != null else 0.25


## Snap the pivot to the grid (plus grid_offset in the piece's own turned axes) and the rotation to
## rotation_step() degrees about every axis (snap_basis; in the building's space). A mounted piece near a host clicks onto
## the nearest mount instead (and takes its track); a sliding leaf adds its `slide` along its axis.
func snap() -> void:
	if building == null or _snapping:
		return
	var rel := building.relative(self)
	var base := Transform3D(Basis(), Vector3.ZERO)
	if slide != 0.0:
		base = Transform3D(Basis(), slide_axis() * slide)
	elif swing != 0.0:
		base = Transform3D(Basis(hinge_axis(), hinge_sign() * deg_to_rad(swing)), Vector3.ZERO)
	# the closed place (without the slide or swing) decides the mount
	var closed := rel * base.affine_inverse()
	var m := building.nearest_mount(piece, closed.origin)
	var host: PsxBuildingPiece = m[0] if not m.is_empty() else null
	var new_host := host != _host
	_host = host
	if not m.is_empty():
		if String(m[1]) != track:
			_snapping = true
			track = String(m[1])
			_snapping = false
			_apply()
		set_relative((m[2] as Transform3D) * base)
		if new_host and is_hinge():
			_update_fittings()
		return
	var g := grid()
	var rb := PsxBuildingPiece.snap_basis(closed.basis, building.rotation_step())
	var off := rb * grid_offset                  # the fine offset turns with the piece
	var want := Transform3D(rb, (closed.origin - off).snapped(Vector3(g, g, g)) + off)
	set_relative(want * base)


## A rotation snapped to `step_deg` degree steps about every axis: the Euler angles (Godot's YXZ order: yaw, pitch,
## roll) of the orthonormalised basis, each rounded to a whole number of steps, rebuilt, then cleaned (entries within
## 1e-6 of -1, 0 or 1 become exact), so 90 / 180 / 270 degrees are exact and snapping again gives the same basis
## (no drift; Euler ambiguities such as pitch past 90 degrees give another triple of whole steps for the same
## rotation). Scale is dropped. step_deg <= 0: only orthonormalised.
static func snap_basis(b: Basis, step_deg: float) -> Basis:
	var o := b.orthonormalized()
	if step_deg <= 0.0:
		return o
	var e := o.get_euler()
	var q := Vector3.ZERO
	for i in 3:
		q[i] = deg_to_rad(roundf(rad_to_deg(e[i]) / step_deg) * step_deg)
	var r := Basis.from_euler(q)
	for c in 3:
		var v := r[c]
		for i in 3:
			var k := roundf(v[i])
			if absf(v[i] - k) < 1e-6:
				v[i] = k
		r[c] = v
	return r


## Move into the `track` of the host this piece is mounted on (the track setter).
func _to_track() -> void:
	if building == null:
		return
	var m: Dictionary = building.piece_info(piece).get("mount", {})
	if m.is_empty() or not (m["tracks"] as Dictionary).has(track):
		return
	var near := building.nearest_mount(piece, building.relative(self).origin)
	if near.is_empty():
		return
	var host: PsxBuildingPiece = near[0]
	set_relative(building.relative(host) * (m["tracks"][track] as Transform3D))
	building.update_shape(self)


## The yaw of a basis (its local +z projected on the ground), in radians.
static func yaw_of(b: Basis) -> float:
	var z := b.z
	if Vector2(z.x, z.z).length() < 0.001:      # pitched straight up or down: use x
		var x := b.x
		return atan2(-x.z, x.x)
	return atan2(z.x, z.z)


## Set the transform in the building's space (without snapping again).
func set_relative(want: Transform3D) -> void:
	var rel := building.relative(self)
	if rel.is_equal_approx(want):
		return
	var parent_rel := building.relative(get_parent()) if get_parent() != building else Transform3D.IDENTITY
	_snapping = true
	transform = parent_rel.affine_inverse() * want
	_snapping = false


func _validate_property(property: Dictionary) -> void:
	var pn := String(property["name"])
	if pn == "mesh" or pn.begins_with("surface_material_override/") or pn.begins_with("instance_shader_parameters/"):
		property["usage"] = int(property["usage"]) & ~PROPERTY_USAGE_STORAGE    # from the kit at load, never saved
		if pn == "mesh":
			property["usage"] = int(property["usage"]) | PROPERTY_USAGE_READ_ONLY
	elif pn == "piece" and building != null:
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = ",".join(building.piece_names(1 if is_decal() else 0))
	elif pn == "inside" and not is_wall():
		property["usage"] = PROPERTY_USAGE_STORAGE           # only wall pieces show it
	elif pn == "track":
		if (is_slide() or is_hinge()) and track_names().size() > 1:
			property["hint"] = PROPERTY_HINT_ENUM
			property["hint_string"] = ",".join(track_names())
		else:
			property["usage"] = PROPERTY_USAGE_STORAGE       # only leaves with two tracks show it
	elif pn == "cell":
		if is_cells() and cell_axis() != "v":
			property["hint"] = PROPERTY_HINT_ENUM
			property["hint_string"] = ",".join(cell_names())
		elif is_cells():
			property["usage"] = PROPERTY_USAGE_STORAGE       # sign middles show it as `row`
		else:
			property["usage"] = PROPERTY_USAGE_STORAGE
	elif pn == "row":
		if is_cells() and cell_axis() == "v":
			property["hint"] = PROPERTY_HINT_ENUM
			property["hint_string"] = ",".join(cell_names())
			property["usage"] = PROPERTY_USAGE_EDITOR         # stored as `cell`
		else:
			property["usage"] = PROPERTY_USAGE_NONE
	elif pn == "tint":
		if not is_tinted():
			property["usage"] = PROPERTY_USAGE_NONE
	elif pn == "locked":
		if not has_hinges() and not has_tracks():
			property["usage"] = PROPERTY_USAGE_STORAGE           # only hinged and sliding door frames show it
	elif pn == "extended":
		if not is_awning():
			property["usage"] = PROPERTY_USAGE_STORAGE           # only awning pieces show it
	elif pn == "lit":
		var b := building if building != null else PsxBuilding.of(self)
		if b == null or not (b.piece_info(piece).get("sockets", []) as Array).any(func(sk): return String(sk["kind"]) == "omni"):
			property["usage"] = PROPERTY_USAGE_STORAGE


func _property_can_revert(property: StringName) -> bool:
	return property == &"tint" or property == &"grid_offset"


func _property_get_revert(property: StringName) -> Variant:
	if property == &"tint":
		return default_tint()
	if property == &"grid_offset":
		return PsxBuilding.grid_offset_of(extras())
	return null
