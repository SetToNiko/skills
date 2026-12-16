class_name PsxVending
extends PsxProp
## A vending machine (psx-pipeline 1.12). The glTF extras of the machine body describe:
## - psx_vending: the lane grid (rows, cols, depth, lane_x, shelf_z, front_y, pitch), the can family,
##   the dispense point and the display light (Blender coordinates: x, y, z with Z up and the front at -Y).
## - psx_collision_parts: named boxes. The display cavity and the tray stay open. "glass" boxes are removed
##   when the glass breaks. "button" boxes map the player's aim to a lane.
## Every lane holds real PsxProp instances of the can family (frozen, not interactive behind the glass).
## dispense(row, col) drops the front can of a lane into the tray; the lane is not refilled.
## break_glass() shatters the panes: the cans in the lanes can then be taken by hand. The impact system (PsxImpact,
## S1) calls it: the glass boxes carry the class vending_acrylic (40 -> 24 J); a thrown prop that hits them hard
## enough, or the player's B (a synthetic 1000 J hit; on a button too: take_impact), breaks them.
## Prices (psx-pipeline 1.18): no labels inside the machine; the LED shows the aimed button's price, and the
## player sees "<brand>  <price>" under the hint (price_text_at). Lane cans are not stock (PsxStock): they never
## wake when hit and have no price of their own (a can taken through broken glass is stolen).

signal dispensed(can: PsxProp, row: int, col: int, price: int)
signal sold_out(row: int, col: int)
signal glass_broken
signal glass_restored

## Physics layer of the glass shards (layer 3): they lie on the floor; the player walks over them and does not
## push them, and the aim ray ignores them. Group "psx_glass_shards", meta psx_surface = "glass" (footsteps).
const SHARD_LAYER := PsxImpact.SHARD_LAYER
## The impact class of the glass boxes (PsxImpact, S1) unless a part names its own ("impact_class").
const GLASS_CLASS := "vending_acrylic"

## Seed for the brand of each lane (one brand per lane).
@export var stock_seed: int = 1
## Optional brand per lane, "row,col" -> variant name (for example {"0,0": "funta"}). Other lanes use the seed.
@export var lane_brands: Dictionary = {}
## Cans per lane at the start (-1: the full depth of the lane).
@export var cans_per_lane: int = -1

## Cabinet skin: "" or "plain" = the texture in the glTF; another name = a skin texture of the pack
## (manifest "skins", for example "kooka_kola" or "pepzi"). Only this machine changes; works at run time.
@export var skin: String = "":
	set(v):
		skin = v
		_apply_skin()
## Skin name -> texture path (res://...), filled from the manifest by PsxKit.prop.
var skins: Dictionary = {}

@export_group("Display light")
## The light inside the display (an OmniLight3D). Change it at run time too.
@export var light_color: Color = Color(0.85, 0.95, 1.0):
	set(v):
		light_color = v
		_apply_light()
@export_range(0.0, 4.0, 0.01) var light_energy: float = 0.3:
	set(v):
		light_energy = v
		_apply_light()
## The glow of the back wall and the price cards (the emission of the interior material, per machine).
@export var glow_color: Color = Color(1, 1, 1):
	set(v):
		glow_color = v
		_apply_glow()
@export_range(0.0, 4.0, 0.01) var glow_energy: float = 0.6:
	set(v):
		glow_energy = v
		_apply_glow()

## The display light flickers (PsxFlicker: waver + fluorescent bursts). The LED price panel stays steady.
@export var flicker_on: bool = true
## Flicker settings. Empty: res://psx/presets/vending_light.tres (shared, live, blended by deterioration).
@export var flicker: PsxFlickerPreset
## 0 = random (machines side by side do not flicker in sync).
@export var flicker_seed: int = 0

@export_group("Prices")
## Price of each brand (variant name -> price), for example {"funta": 150}. Others use price_default.
@export var prices: Dictionary = {}:
	set(v):
		prices = v
		_led_lane = [-2, -2]          # the LED shows the new price next time
## Price of one lane ("row,col" -> price); it wins over the brand price.
@export var lane_prices: Dictionary = {}:
	set(v):
		lane_prices = v
		_led_lane = [-2, -2]
## -1: the default from the glTF (psx_vending.price_default, else 120).
@export var price_default: int = -1:
	set(v):
		price_default = v
		_led_lane = [-2, -2]
## Colour of the LED digits on the control column (they show the price of the aimed button).
## Alpha 0: the colour from the glTF (psx_vending.led.color).
@export var led_color: Color = Color(0, 0, 0, 0)

var vend: Dictionary = {}
var lanes: Array = []          # lanes[row][col] = Array of PsxProp, the front can first
var lane_brand: Array = []     # lane_brand[row][col] = variant name
var glass_intact := true
var can_asset: Dictionary = {}
var _button_of: Dictionary = {}    # CollisionShape3D -> [row, col]
var _glass_shapes: Array[CollisionShape3D] = []
var _drop_i := 0                   # spot in the tray for the next dispensed can
var _button_hl: Dictionary = {}    # button CollisionShape3D -> highlight mesh (only the aimed button lights up)
var _light: OmniLight3D
var _flicker: PsxFlicker
var _glow_mats: Array[BaseMaterial3D] = []   # this machine's own copies of the emissive materials
var _shard_nodes: Array[RigidBody3D] = []     # shards on the floor (they stay until restore_glass)
var _body_mats: Array[BaseMaterial3D] = []    # this machine's own copies of the cabinet material (skins)
var _plain_tex: Texture2D
var _led: Sprite3D                            # LED panel: the price of the aimed button
var _led_lane: Array = [-2, -2]
static var _hl_mat: StandardMaterial3D


func _init() -> void:
	interactive = true


func build() -> void:
	freeze = true                    # a machine stands still; the cans are separate bodies
	super.build()
	vend = PsxVending.extras_key(visual, "psx_vending")
	var parts = PsxVending.extras_key(visual, "psx_collision_parts")
	if parts is Array:
		_build_collision(parts)
	if vend.is_empty():
		push_warning("PsxVending %s: no psx_vending in the glTF extras" % name)
		return
	_add_light()
	_own_glow_materials()
	_apply_glow()
	_add_flicker()
	_own_body_materials()
	_apply_skin()
	_stock()
	_add_led()


## A value from the glTF extras of any node of the asset ({} if none).
static func extras_key(n: Node, key: String):
	if n == null:
		return {}
	if n.has_meta("extras"):
		var e = n.get_meta("extras")
		if e is Dictionary and e.has(key):
			return e[key]
	if n.has_meta(key):
		return n.get_meta(key)
	for c in n.get_children():
		var r = PsxVending.extras_key(c, key)
		if not (r is Dictionary and (r as Dictionary).is_empty()):
			return r
	return {}


## Blender (x, y, z), Z up, front at -Y  ->  Godot (x, z, -y), Y up, front at +Z.
static func b2g(v) -> Vector3:
	return Vector3(float(v[0]), float(v[2]), -float(v[1]))


func _build_collision(parts: Array) -> void:
	for p in parts:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var s = p["size"]
		bs.size = Vector3(float(s[0]), float(s[2]), float(s[1]))
		cs.shape = bs
		cs.transform = Transform3D(PsxFixture.part_basis(p), PsxVending.b2g(p["offset"]))
		cs.name = "col_%s" % p.get("name", "part")
		add_child(cs)
		if p.has("button"):
			_button_of[cs] = [int(p["button"][0]), int(p["button"][1])]
			_button_hl[cs] = _make_highlight(bs.size, cs.position)
		if p.has("glass"):
			_glass_shapes.append(cs)
			cs.set_meta("psx_impact_class", String(p.get("impact_class", GLASS_CLASS)))
	_add_tray_lip(parts)
	collision_info = {"shape": "parts", "count": parts.size(), "buttons": _button_of.size(), "glass": _glass_shapes.size()}


## A low invisible lip at the front of the tray (3 cm), so a dispensed can stays in the tray. Only for a machine
## without a modelled catch tray (no "tray_ext_lip" part). Built from the boxes "base", "tray_left" and "tray_right".
func _add_tray_lip(parts: Array) -> void:
	var by := {}
	for p in parts:
		by[String(p.get("name", ""))] = p
	if by.has("tray_ext_lip"):
		return
	if not (by.has("base") and by.has("tray_left") and by.has("tray_right")):
		return
	var l = by["tray_left"]; var r = by["tray_right"]; var b = by["base"]
	var x0 := float(l["offset"][0]) + float(l["size"][0]) / 2.0
	var x1 := float(r["offset"][0]) - float(r["size"][0]) / 2.0
	var y0 := float(b["offset"][1]) - float(b["size"][1]) / 2.0          # the front face
	var z0 := float(b["offset"][2]) + float(b["size"][2]) / 2.0          # the tray floor
	var lip := {"name": "tray_lip", "size": [x1 - x0, 0.015, 0.03], "offset": [(x0 + x1) / 2.0, y0 + 0.0075, z0 + 0.015]}
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(float(lip["size"][0]), float(lip["size"][2]), float(lip["size"][1]))
	cs.shape = bs
	cs.position = PsxVending.b2g(lip["offset"])
	cs.name = "col_tray_lip"
	add_child(cs)


func _add_light() -> void:
	var l = vend.get("light", {})
	if not (l is Dictionary) or l.is_empty():
		return
	var o := OmniLight3D.new()
	o.name = "DisplayLight"
	o.position = PsxVending.b2g(l.get("loc", [0, 0, 1.7]))
	o.omni_range = float(l.get("range", 1.2))
	o.shadow_enabled = bool(l.get("shadow", false))
	add_child(o)
	_light = o
	_apply_light()


func _apply_light() -> void:
	if _light != null:
		_light.light_color = light_color
		_light.light_energy = light_energy
	if _flicker != null:
		_flicker.capture()


## The display light and the lit display (back wall, price cards) flicker together; the LED stays steady.
func _add_flicker() -> void:
	if not flicker_on or _light == null:
		return
	_flicker = PsxFlicker.new()
	_flicker.name = "Flicker"
	_flicker.preset = flicker
	_flicker.seed = flicker_seed
	_flicker.glow_materials = _glow_mats
	_light.add_child(_flicker)


## Give this machine its own copy of each emissive material, so glow_color / glow_energy change only this machine.
func _own_glow_materials() -> void:
	_glow_mats.clear()
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for i in m3.mesh.get_surface_count():
			var m := m3.get_active_material(i) as BaseMaterial3D
			if m != null and m.emission_enabled:
				var own := m.duplicate() as BaseMaterial3D
				PsxMaterialLibrary.track(own)     # surface layers: the copy follows the library too
				m3.set_surface_override_material(i, own)
				_glow_mats.append(own)


## Own copies of the cabinet material (the glTF material "Vending_Body"), so a skin changes only this machine.
func _own_body_materials() -> void:
	_body_mats.clear()
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for i in m3.mesh.get_surface_count():
			var m := m3.get_active_material(i) as BaseMaterial3D
			if m != null and not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
					and String(m.resource_name).begins_with("Vending_Body"):
				var own := m.duplicate() as BaseMaterial3D
				PsxMaterialLibrary.track(own)     # surface layers: the copy follows the library too
				m3.set_surface_override_material(i, own)
				_body_mats.append(own)
				if _plain_tex == null:
					_plain_tex = own.albedo_texture


## The skin names of this machine ("plain" first).
func skin_names() -> PackedStringArray:
	var out := PackedStringArray(["plain"])
	for k in skins:
		out.append(String(k))
	return out


func _apply_skin() -> void:
	if _body_mats.is_empty():
		return
	var tex: Texture2D = _plain_tex
	if skin != "" and skin != "plain":
		if skins.has(skin):
			tex = load(String(skins[skin])) as Texture2D
		else:
			push_warning("PsxVending %s: no skin '%s' (skins: %s)" % [name, skin, ", ".join(skin_names())])
	for m in _body_mats:
		m.albedo_texture = tex


func _apply_glow() -> void:
	for m in _glow_mats:
		m.emission = glow_color
		m.emission_energy_multiplier = glow_energy
	if _flicker != null:
		_flicker.capture()


## The local position of can k (0 = front) in a lane.
func lane_pos(row: int, col: int, k: int) -> Vector3:
	var x := float(vend["lane_x"][col])
	var y := float(vend["front_y"]) + k * float(vend["pitch"])
	var z := float(vend["shelf_z"][row]) + 0.001
	return PsxVending.b2g([x, y, z])


func _stock() -> void:
	can_asset = PsxKit.asset(String(vend.get("family", "")))
	var names := PsxKit.variant_names(can_asset)
	var rng := RandomNumberGenerator.new()
	rng.seed = stock_seed
	var depth := int(vend["depth"]) if cans_per_lane < 0 else mini(cans_per_lane, int(vend["depth"]))
	lanes.clear(); lane_brand.clear()
	for r in int(vend["rows"]):
		var row_lanes: Array = []; var row_brands: Array = []
		for c in int(vend["cols"]):
			var brand := String(lane_brands.get("%d,%d" % [r, c], ""))
			if brand == "" and not names.is_empty():
				brand = String(names[rng.randi() % names.size()])
			row_brands.append(brand)
			var lane: Array = []
			if not can_asset.is_empty():
				for k in depth:
					var can := PsxKit.prop(can_asset, true, brand)
					can.interactive = false
					add_child(can)                 # a child: it moves with the machine until it leaves the lane
					can.position = lane_pos(r, c, k)
					lane.append(can)
			row_lanes.append(lane)
		lanes.append(row_lanes); lane_brand.append(row_brands)
	if can_asset.is_empty():
		push_warning("PsxVending %s: the can family '%s' is not in the manifest" % [name, vend.get("family", "")])
	# the container wake rule (physics QA run B): an impact on the machine over disturb_energy (the glass, while
	# intact, takes the front hits first) or a hit on the lane cans through broken glass knocks them loose
	PsxContentsWake.attach(self, _lane_contents, _lane_promoted)


## Every can still in a lane (frozen).
func _lane_contents() -> Array:
	var out: Array = []
	for row in lanes:
		for lane in row:
			for can in lane:
				if is_instance_valid(can):
					out.append(can)
	return out


## A lane can knocked loose by the wake rule: out of its lane, a loose prop in the machine's parent (no price:
## like a can taken through broken glass).
func _lane_promoted(b: RigidBody3D) -> void:
	for row in lanes:
		for lane in row:
			(lane as Array).erase(b)
	var par := get_parent()
	if par != null and b.get_parent() == self:
		b.reparent(par, true)


## The price of a lane: lane_prices, else the brand price, else the default.
func price_of(row: int, col: int) -> int:
	var key := "%d,%d" % [row, col]
	if lane_prices.has(key):
		return int(lane_prices[key])
	if row < lane_brand.size() and col < (lane_brand[row] as Array).size():
		var brand := String(lane_brand[row][col])
		if prices.has(brand):
			return int(prices[brand])
	if price_default >= 0:
		return price_default
	return int(vend.get("price_default", 120))


## The cans still in a lane (a can taken by hand after the glass broke is no longer in it).
func lane_cans(row: int, col: int) -> Array:
	var out: Array = []
	for c in lanes[row][col]:
		if is_instance_valid(c) and (c as PsxProp).freeze:
			out.append(c)
	lanes[row][col] = out
	return out


func count(row: int, col: int) -> int:
	return lane_cans(row, col).size()


func total() -> int:
	var n := 0
	for r in lanes.size():
		for c in (lanes[r] as Array).size():
			n += count(r, c)
	return n


## Drop the front can of a lane into the tray. Returns the can, or null when the lane is empty.
func dispense(row: int, col: int) -> PsxProp:
	var cans := lane_cans(row, col)
	if cans.is_empty():
		sold_out.emit(row, col)
		return null
	var can: PsxProp = cans.pop_front()
	lanes[row][col] = cans
	if String(vend.get("drop", "")) == "chute":
		_drop_off_shelf(can)
	else:
		_drop_into_tray(can)
	# The cans behind it slide forward (in the chute machine a moment later, after the front can has left).
	var wait := 0.35 if String(vend.get("drop", "")) == "chute" else 0.0
	for k in cans.size():
		var c: PsxProp = cans[k]
		var tw := create_tween()
		if wait > 0.0:
			tw.tween_interval(wait)
		tw.tween_property(c, "position", lane_pos(row, col, k), 0.25)
	_led_lane = [-2, -2]          # refresh the LED (the lane may be sold out now)
	show_on_led([row, col])
	dispensed.emit(can, row, col, price_of(row, col))
	return can


## Chute machine: a pusher slides the front can forward (still locked, 0.18 s) until its centre is over the chute
## (between the shelf front and the glass), then lets it go. It falls with physics into the tray, and the sloping
## catch tray rolls it out to the lip.
func _drop_off_shelf(can: PsxProp) -> void:
	if can.top_level:              # a can in world space: back to machine-local space before the pusher moves it
		var g := can.global_transform
		can.top_level = false
		can.transform = global_transform.affine_inverse() * g
	var ch = vend.get("chute", {})
	var y = ch.get("y", [-0.369, -0.29]) if ch is Dictionary else [-0.369, -0.29]
	var over_z := -(float(y[0]) + float(y[1])) / 2.0          # Blender y of the chute middle -> Godot z
	# The can lies down (axis left to right) while it slides out: lying it is 66 mm deep and drops cleanly
	# through the chute; standing (114 mm) it would wedge between the shelf front and the rail below.
	var half := 0.057; var radius := 0.033
	var ci := can.collision_info
	if not ci.is_empty() and ci.get("size") is Array and (ci["size"] as Array).size() > 1:
		radius = float(ci["size"][0]); half = float(ci["size"][1]) / 2.0
	var b0 := can.transform.basis.orthonormalized()
	var o0 := can.transform.origin
	var b1 := Basis(Vector3.BACK, PI / 2.0)                    # can axis (Y) -> along X
	var centre1 := Vector3(o0.x, o0.y + radius + 0.004, over_z)
	var o1 := centre1 - b1.y * half                              # the can origin is at its bottom
	var move := func(t: float) -> void:
		can.transform = Transform3D(Basis(b0.get_rotation_quaternion().slerp(b1.get_rotation_quaternion(), t)), o0.lerp(o1, t))
	var tw := create_tween()
	tw.tween_method(move, 0.0, 1.0, 0.22)
	tw.tween_callback(func() -> void:
		var gt := can.global_transform
		can.top_level = true           # out of the lane: its own body in the world
		can.global_transform = gt
		can.interactive = true
		can.freeze = false
		can.continuous_cd = true       # a fast fall must not pass through the tray floor
		can.lock_rotation = true       # it falls flat: a spinning can would wedge in the 79 mm chute
		can.linear_velocity = Vector3.ZERO
		can.angular_damp = 0.5
		# After the fall (top shelf: ~0.5 s) it may roll again: a nudge rolls it out to the lip of the catch tray.
		get_tree().create_timer(0.75).timeout.connect(func() -> void:
			if is_instance_valid(can) and not can.freeze:
				can.lock_rotation = false
				can.sleeping = false
				can.linear_velocity += global_basis.z * 0.6))


## Machine without a chute: the can appears lying in the tray (dispense point) and rolls out to the lip.
## Each can gets its own spot across the tray, so quick purchases do not overlap.
func _drop_into_tray(can: PsxProp) -> void:
	var d = vend.get("dispense", {}).get("point", [0, -0.33, 0.31])
	_drop_i += 1
	var side := (float(_drop_i % 5) - 2.0) * 0.06
	can.top_level = true
	can.global_transform = global_transform * Transform3D(Basis(Vector3.BACK, PI / 2.0), PsxVending.b2g(d) + Vector3(side * 0.6, 0.02, 0))
	# The can origin is at its bottom: move it back by half its height, so the can is centred in the tray.
	var half := 0.057
	var ci := can.collision_info
	if not ci.is_empty() and ci.get("size") is Array and (ci["size"] as Array).size() > 1:
		half = float(ci["size"][1]) / 2.0
	can.global_position -= can.global_basis.y * half
	can.interactive = true
	can.freeze = false
	can.linear_velocity = global_basis.z * 0.35
	can.angular_velocity = Vector3.ZERO
	can.angular_damp = 1.5


## The lane of the button that a ray hit (the shape index from RayCast3D.get_collider_shape()), or [].
func button_at(shape_index: int) -> Array:
	if shape_index < 0:
		return []
	var owner_id := shape_find_owner(shape_index)
	var node = shape_owner_get_owner(owner_id)
	return _button_of.get(node, [])


func _make_highlight(size: Vector3, pos: Vector3) -> MeshInstance3D:
	if _hl_mat == null:
		_hl_mat = StandardMaterial3D.new()
		_hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hl_mat.albedo_color = Color(1.0, 0.85, 0.25, 0.55)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size + Vector3(0.008, 0.008, 0.008)
	mi.mesh = bm
	mi.material_override = _hl_mat
	mi.position = pos
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Light up the button that a ray hit (only that one); -1 or a non-button shape turns all off.
## The player calls it instead of outlining the whole machine, so the glass stays see-through.
func highlight_button(shape_index: int) -> void:
	var node = null
	if shape_index >= 0:
		node = shape_owner_get_owner(shape_find_owner(shape_index))
	for cs in _button_hl:
		(_button_hl[cs] as MeshInstance3D).visible = (cs == node)
	show_on_led(_button_of.get(node, []) if node != null else [])


func clear_highlight() -> void:
	highlight_button(-1)


## The LED panel of the control column (psx_vending.led from the glTF): pixel digits, scaled to fill the panel.
func _add_led() -> void:
	var led = vend.get("led", {})
	if not (led is Dictionary) or led.is_empty():
		return
	var tp = led.get("text_px", [11, 5])
	var scale := maxi(1, floori(minf(float(tp[0]) / 11.0, float(tp[1]) / 5.0)))   # 3 digits are 11 x 5 glyph px
	var px := float(vend.get("pixel_m", 1.0 / 128.0)) * scale
	_led = PsxPixelText.sprite("", px, _led_colour())
	_led.name = "LED"
	_led.position = PsxVending.b2g(led["center"]) + Vector3(0, 0, 0.002)    # a hair in front of the panel
	add_child(_led)


func _led_colour() -> Color:
	if led_color.a > 0.0:
		return led_color
	var c = vend.get("led", {}).get("color", [0.25, 0.85, 0.35])
	return Color(float(c[0]), float(c[1]), float(c[2]))


## Show the price of a lane on the LED ("---" when it is sold out); an empty lane array clears it.
func show_on_led(lane: Array) -> void:
	if _led == null or lane == _led_lane:
		return
	_led_lane = lane
	var t := ""
	if not lane.is_empty():
		t = str(price_of(int(lane[0]), int(lane[1]))) if count(int(lane[0]), int(lane[1])) > 0 else "---"
	PsxPixelText.set_text(_led, t, _led_colour())


## The player pressed Q while aiming at this machine. Returns the dispensed can or null.
func use_at(shape_index: int) -> PsxProp:
	var lane := button_at(shape_index)
	if lane.is_empty():
		return null
	return dispense(int(lane[0]), int(lane[1]))


## The display name of a can variant ("nineup" -> "9UP"), from the glTF extras of the family.
func title_of(variant_name: String) -> String:
	for row in lanes:
		for lane in row:
			for can in lane:
				if is_instance_valid(can):
					var t = PsxProp.family_meta((can as PsxProp).visual).get("psx_variant_titles", {})
					return String(t.get(variant_name, variant_name)) if t is Dictionary else variant_name
	return variant_name


## The key hint for the shape that the player aims at.
func hint_at(shape_index: int) -> String:
	var lane := button_at(shape_index)
	var parts: Array[String] = []
	if not lane.is_empty():
		var r := int(lane[0]); var c := int(lane[1])
		var n := count(r, c)
		var title := title_of(String(lane_brand[r][c]))
		parts.append("Q buy %s  (%d left)" % [title, n] if n > 0 else "%s: sold out" % title)
	else:
		parts.append("aim at a button to buy")
	if glass_intact:
		parts.append("B break glass")
	return "  ·  ".join(parts)


## The hover price line for the shape the player aims at: "<brand>  <price>" for a button (sold out too: the
## price stays on the button), "" for any other part of the machine.
func price_text_at(shape_index: int) -> String:
	var lane := button_at(shape_index)
	if lane.is_empty():
		return ""
	var r := int(lane[0]); var c := int(lane[1])
	return PsxStock.price_line(title_of(String(lane_brand[r][c])), price_of(r, c))


## Put the glass back: remove the shards from the floor, show the panes and their collision again, and return
## the cans that are still on the shelves to their lanes behind the glass. Cans taken out stay where they are.
func restore_glass() -> void:
	for b in _shard_nodes:
		if is_instance_valid(b):
			b.queue_free()
	_shard_nodes.clear()
	for cs in _glass_shapes:
		cs.set_deferred("disabled", false)
	for gn in vend.get("glass_nodes", ["Vending_Glass"]):
		for g in visual.find_children(String(gn) + "*", "Node3D", true, false):
			(g as Node3D).visible = true
	for r in lanes.size():
		for c in (lanes[r] as Array).size():
			var cans := lane_cans(r, c)
			for k in cans.size():
				var can := cans[k] as PsxProp
				can.top_level = false
				can.transform = Transform3D(Basis(), lane_pos(r, c, k))
				can.interactive = false
	glass_intact = true
	glass_restored.emit()


## Receiver (PsxImpact.hit): a hit on the front (a glass box, a rail between the panes, a button) at or above the
## glass class's break energy breaks the glass. A synthetic hit (B) on any other part goes to the nearest glass box.
func take_impact(h: Dictionary) -> bool:
	if h.get("collider") != self or not glass_intact or _glass_shapes.is_empty():
		return false
	var sh: Object = h.get("shape")
	if not _glass_shapes.has(sh):
		# the front: glass, the rails between the panes and the buttons on them; B anywhere on the machine
		var front := sh is Node and (String((sh as Node).name).begins_with("col_rail") or _button_of.has(sh))
		if not bool(h.get("synthetic", false)) and not front:
			return false
		var at: Vector3 = h.get("point", global_position)
		var best: CollisionShape3D = _glass_shapes[0]
		for g in _glass_shapes:
			if g.global_position.distance_to(at) < best.global_position.distance_to(at):
				best = g
		PsxImpact.reclassify(h, best)
	if not bool(h.get("break", false)):
		return false
	break_glass(h.get("dir", Vector3.ZERO))
	return true


## Shatter the glass: hide the panes, remove their collision, throw shards, free the cans for the taking.
## `hit_dir` = the hitter's travel direction (the shards fall on the side the hit came from; zero = the front).
func break_glass(hit_dir: Vector3 = Vector3.ZERO) -> void:
	if not glass_intact:
		return
	glass_intact = false
	for cs in _glass_shapes:
		cs.set_deferred("disabled", true)
	var glass_names = vend.get("glass_nodes", ["Vending_Glass"])
	for gn in glass_names:
		for g in visual.find_children(String(gn) + "*", "Node3D", true, false):
			(g as Node3D).visible = false
	_shards(hit_dir)
	for r in lanes.size():
		for c in (lanes[r] as Array).size():
			for can in lane_cans(r, c):
				# The cans stay children of the machine (machine-local positions keep working for the pusher);
				# picking one up unfreezes it, and the machine itself never moves.
				(can as PsxProp).interactive = true
	glass_broken.emit()


func _shards(hit_dir: Vector3 = Vector3.ZERO) -> void:
	var toward := -hit_dir.normalized() if hit_dir.length() > 0.001 else global_basis.z
	for cs in _glass_shapes:
		var cls := String(cs.get_meta("psx_impact_class", GLASS_CLASS))
		var xf := global_transform * cs.transform
		for b in PsxImpact.shatter_box(self, xf, (cs.shape as BoxShape3D).size, cls, toward, stock_seed + 99 + _shard_nodes.size()):
			_shard_nodes.append(b)
