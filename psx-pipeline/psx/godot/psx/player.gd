class_name PsxPlayer
extends CharacterBody3D
## First-person player for the hub, zoo, gym and museum (psx-pipeline).
## Metrics (the gym shows them): height 1.75 m, eye height 1.6 m, pickup reach 1.5 m.
## Keys: WASD move, mouse look (click to capture, Esc to release), Space jump (up in fly mode),
## Ctrl down in fly mode, F fly, E pick up or drop, Q open (caps, lids, doors), left mouse throw,
## (click: THROW 4 m/s; hold up to CHARGE_TIME: THROW_MAX 6.5 m/s, thrown on release),
## mouse wheel (or X / Z) raise / lower a lift, Shift + wheel (or C) turn a swivel,
## P resolution (full, 640 x 480, 320 x 240), Tab back to the hub.
## Props heavier than CARRY_MAX cannot be picked up: walk into them to push them.
## Vending machines (PsxVending): aim at a button and press Q to buy, B breaks the glass.
## B anywhere (break_aimed): a synthetic 1000 J hit through the impact system (PsxImpact) at the aimed point: glass
## panes, the padlock, the breaker box, bottles break by their class; a crate spills its bottles.
## Door leaves of a building (PsxBuildingLeaf, sliding or hinged) and other building parts (PsxBuildingPart: the
## store-room hasp bar and padlock): aim at it and press E (or Q) to use it (open / close, flip the bar); B breaks
## a padlock off (PsxBuildingPart.smash).
## A dot marks the centre of the screen. It turns yellow, and the aimed object gets a yellow border,
## when you can use the object. A hint under the dot shows the keys, and a price line under it shows
## "<brand>  <price>" for priced items: shelf stock (PsxProp.price_text) and vending buttons (price_text_at).
## Vehicles (PsxVehicle, batch 7c: the hand trolley, the bicycle): E grabs the grip and the vehicle follows on the
## ground (yaw only) by its own wheels; E again lets go (it rolls on). While grabbing, the player walks at the
## vehicle's push_speed (slower when it lags behind) and lets go when it lags past max_lag. E on a part: the trolley
## handle folds (empty), the folded trolley stands on its end; the bike's kickstand toggles, its bell rings (while
## holding). Q: the part action without grabbing.
## Prop hooks (batch 7d): pick_target(player) -> the body to hold instead (the hose coil uncoils and hands over its
## nozzle; null = nothing), pick_hint() (the aim hint), use_held(player) -> true when E was used by the held prop (the
## umbrella opens / closes, the nozzle coils the hose back on its hook) instead of dropping it, held_hint(); a prop with
## use_held is put down with Q.
## Batch 7e: PsxProp.press_at(point) / aim_hint(point): E on a part of a prop that uses it (the cash register's drawer
## toggles; E elsewhere lifts the register); Q toggles it anywhere on the prop.
## Step-up (S7, step 10a): walking into a step up to STEP_MAX (0.15 m) high climbs it (static or frozen bodies only:
## loose props are pushed, not climbed); taller steps, walls and slopes steeper than floor_max_angle (45 deg) still
## block. Method (_step_up): when the move ahead hits a steep contact no higher than STEP_MAX, a probe raised by
## STEP_MAX moves STEP_PROBE ahead and down; a walkable top no higher than STEP_MAX lifts the body onto it, and the
## camera eases back up from the old eye height (STEP_EASE), so the step does not pop.
## Hold E (step 10a): a building part with release() (the awning crank) works while E is held; the mouse wheel over a
## part with wheel(sign) (the crank) steps it.
## Sliding door leaves (PsxBuildingLeaf.push_by): walking into a leaf with a part of the walk along its track slides it.
## Stock (psx-pipeline 1.18, PsxStock): walking into frozen shelf stock (bump) or pushing a held prop into it
## (touching) wakes it when fast enough (PsxStockPreset).
## Physics QA pass (job 1, 2026-12-16; preset res://psx/presets/player.tres, PsxPlayerPreset, live):
## - reach 2.2 m from the eye (`reach`); floor aim assist: when the ray hits nothing usable, the nearest small loose
##   prop within `assist_radius` (0.25 m) of the aim point is highlighted and taken with E (`assist_target()`; not
##   fixtures, building parts / doors, vending machines or vehicles);
## - Shift (hold) sprints x1.8, not while carrying more than 8 kg or pushing a vehicle; a carried prop slows the walk by
##   its mass (full speed to 4 kg, linear to x0.6 at 12 kg: a full bucket 10.5 kg walks at 2.03 m/s; `move_speed()`);
## - Ctrl (toggle) crouches: eye 1.6 -> 0.95 m, capsule 1.75 -> 1.1 m, speed x0.5, the camera eases in 0.15 s; he
##   stands up only when a standing capsule fits (`can_stand()`); a blocked stand-up waits until there is room;
## - Q14: anything held, carried or grabbed (and what rides on it: crate bottles, container contents, the bike
##   basket, the hose segments: PsxProp.attached_bodies) never collides with the player (`shielded()`); the exception
##   stays `release_delay_s` (0.5 s) after letting go and until the body no longer overlaps him. A grabbed vehicle
##   never moves him (the former follow pull, PsxVehicle.follow_velocity, shoved him toward the grip: removed).
## - look-only stock (PsxLookStock, group "psx_look_stock"): an item on the aim ray is promoted to a real prop on E.

## Standing defaults (the live values are in the preset: stand_height, stand_eye, reach, walk_speed).
const HEIGHT := 1.75
const EYE := 1.6
const REACH := 2.2
const SPEED := 3.0
const RADIUS := 0.3
const PRESET_PATH := "res://psx/presets/player.tres"
const FLY_SPEED := 5.0
const JUMP := 4.0
const THROW := 4.0                     # m/s: a quick throw (click)
const THROW_MAX := 6.5                 # m/s: a full charge (hold); an empty 1.8 kg crate then carries 38 J (impact system)
const CHARGE_TIME := 0.6               # s of holding the throw button for THROW_MAX (the first 0.15 s count as a click)
const CARRY_MAX := 8.0                 # kg: heavier props are pushed, not carried
const PUSH_ACCEL := 6.0                # m/s^2 that a push gives a prop (the push force grows with its mass)
const PUSH_MAX_FORCE := 120.0          # N
const LIFT_STEP := 0.01                # m for each wheel step or key press
const TURN_STEP := 15.0                # degrees for each wheel step or key press
const STEP_MAX := 0.15                 # m: the highest step the player walks up (Kit_Step 0.1 m)
const STEP_PROBE := 0.1                # m: how far ahead the step-up probe looks for the step top
const STEP_EASE := 14.0                # 1/s: the camera eases back up after a step
const BORDER := 0.006                 # highlight border width in metres
const DOT_IDLE := Color(1, 1, 1, 0.8)
const DOT_ACTIVE := Color(1.0, 0.85, 0.25, 1.0)
const OUTLINE := preload("res://psx/outline.gdshader")

var cam: Camera3D
var ray: RayCast3D
var hold_point: Node3D
var held: RigidBody3D
## A held prop further than this from where it should be (stuck behind something) is dropped.
const HOLD_DROP_DIST := 0.5
var _held_time := 0.0
var _held_reached := false      # the held prop has been at the hand (the auto-drop is for props stuck after that)
var hovered: RigidBody3D
## The vehicle whose grip the player holds (PsxVehicle), null if none.
var grabbed: PsxVehicle
var _push_v := Vector3.ZERO      ## the walking velocity while pushing (ramped by push_accel)
var _cam_dip := 0.0              ## m the camera is still below its eye height after a step (eases to 0)
## The building part used while E is held (PsxBuildingCrank: cranks until E is released); null if none.
var holding_part: PsxBuildingPart
var _charge_from := -1                # ticks (ms) when the throw button went down with a prop held; -1 = not charging
var fly := false
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var dot: ColorRect
var hint: Label
var price_label: Label          ## the price of the aimed item ("Talkers  $1.20"), under the hint
## The player preset (PsxPlayerPreset; default res://psx/presets/player.tres, live).
@export var preset: PsxPlayerPreset
## Crouched now (the capsule is crouch_height); `crouch_wanted` is the Ctrl toggle (standing waits for room).
var crouched := false
var crouch_wanted := false
var _eye := EYE                  ## the camera's eye height now (eases between stand_eye and crouch_eye)
var _cap: CapsuleShape3D
var _cs: CollisionShape3D
## True when `hovered` comes from the floor aim assist (the ray itself did not hit it).
var assisted := false
## Look-only stock item on the aim ray (PsxLookStock, group "psx_look_stock"): the node and its item index.
var look_stock: Node
var look_index := -1
## Q14: bodies with a collision exception against the player: instance id -> {"body", "left" (s since let go; -1 =
## still held)}.
var _shield: Dictionary = {}
const LOOK_STOCK_GROUP := "psx_look_stock"


## The live player preset.
func settings() -> PsxPlayerPreset:
	if preset == null:
		preset = PsxTuning.live(PRESET_PATH) as PsxPlayerPreset
		if preset == null:
			preset = PsxPlayerPreset.new()
	return preset


## The reach from the eye (m), live.
func reach() -> float:
	return settings().f("reach")


func _ready() -> void:
	_ensure_actions()
	var st := settings()
	_cs = CollisionShape3D.new()
	_cap = CapsuleShape3D.new(); _cap.radius = RADIUS
	_cs.shape = _cap
	add_child(_cs)
	_set_height(st.f("stand_height"))
	_eye = st.f("stand_eye")
	cam = Camera3D.new(); cam.position = Vector3(0, _eye, 0); cam.fov = 70; cam.near = 0.02
	add_child(cam)
	ray = RayCast3D.new(); ray.target_position = Vector3(0, 0, -st.f("reach")); ray.add_exception(self)
	cam.add_child(ray)
	hold_point = Node3D.new(); hold_point.position = Vector3(0, -0.15, -0.6)
	cam.add_child(hold_point)
	cam.current = true
	_cursor()


func _ensure_actions() -> void:
	var keys := {"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"jump": KEY_SPACE, "down": KEY_CTRL, "fly": KEY_F, "pickup": KEY_E, "use": KEY_Q, "ps1": KEY_P, "hub": KEY_TAB,
		"raise": KEY_X, "lower": KEY_Z, "turn": KEY_C, "break": KEY_B, "sprint": KEY_SHIFT, "crouch": KEY_CTRL}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new(); ev.physical_keycode = keys[a]
			InputMap.action_add_event(a, ev)
	if not InputMap.has_action("throw"):
		InputMap.add_action("throw")
		var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("throw", mb)


# ------------------------------------------------------------------ cursor and hint
func _cursor() -> void:
	var cl := CanvasLayer.new()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)
	dot = ColorRect.new()
	dot.size = Vector2(6, 6)
	dot.color = DOT_IDLE
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position -= Vector2(3, 3)
	root.add_child(dot)
	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", DOT_ACTIVE)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 8)
	hint.set_anchors_preset(Control.PRESET_CENTER)
	hint.size = Vector2(900, 34)
	hint.position = Vector2(-450, 18)
	root.add_child(hint)
	price_label = hint.duplicate() as Label
	price_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	price_label.position = Vector2(-450, 18 + 34)
	root.add_child(price_label)
	add_child(cl)


## A body that the player can use: a RigidBody3D, but not a non-interactive PsxProp (zoo exhibits).
func _usable(c: Object) -> RigidBody3D:
	if c is PsxProp and not (c as PsxProp).interactive:
		return null
	return c as RigidBody3D if c is RigidBody3D else null


## A prop can vanish under the player's hand or aim (a bottle shatters): forget it.
func _forget_freed() -> void:
	if not is_instance_valid(hovered):        # a freed object compares equal to null but fails `is`
		hovered = null
	if not is_instance_valid(held):
		held = null
	if grabbed != null and (not is_instance_valid(grabbed) or grabbed.grabber != self):
		_end_grab()


func _update_aim() -> void:
	_forget_freed()
	var target: RigidBody3D = null
	ray.target_position = Vector3(0, 0, -reach())
	var was_look := look_stock
	look_stock = null
	look_index = -1
	assisted = false
	if held == null:
		ray.force_raycast_update()
		target = _usable(ray.get_collider())
		if grabbed == null:
			# look-only stock in front of what the ray hit wins (bottles above a crate's walls, items on a shelf)
			var from := ray.global_position
			var to := ray.get_collision_point() if ray.is_colliding() else ray.to_global(ray.target_position)
			_aim_look_stock(from, to)
			if look_stock != null:
				target = null
			elif target == null:
				target = assist_target(to)
				assisted = target != null
	if was_look != null and is_instance_valid(was_look) and (was_look != look_stock) and was_look.has_method("highlight"):
		was_look.call("highlight", -1)
	if look_stock != null and look_stock.has_method("highlight"):
		look_stock.call("highlight", look_index)
	if target != hovered:
		_highlight(hovered, false)
		_highlight(target, true)
		hovered = target
	var keys: Array[String] = []
	var subject := held if held != null else hovered
	if held != null:
		keys.append(String(held.call("held_hint")) if held.has_method("held_hint") else "E drop")
		keys.append("left mouse throw (hold: harder)" if _charge_from < 0 else "release: throw %.1f m/s" % throw_speed())
	elif grabbed != null:
		var on_it := hovered != null and hovered == grabbed.prop
		keys.append(grabbed.hint_at(ray.get_collision_point(), true) if on_it else "E let go")
	elif hovered != null:
		if hovered is PsxProp and (hovered as PsxProp).vehicle != null:
			var hv := (hovered as PsxProp).vehicle.hint_at(ray.get_collision_point(), false)
			if hv != "":
				keys.append(hv)
		elif hovered is PsxButton:
			keys.append((hovered as PsxButton).hint())
		elif hovered is PsxBuildingPart:
			keys.append((hovered as PsxBuildingPart).hint())
		elif hovered is PsxVending:
			(hovered as PsxVending).highlight_button(ray.get_collider_shape())
			keys.append((hovered as PsxVending).hint_at(ray.get_collider_shape()))
		elif hovered is PsxProp and (hovered as PsxProp).aim_hint(ray.get_collision_point()) != "":
			keys.append((hovered as PsxProp).aim_hint(ray.get_collision_point()))     # the register drawer
		elif PsxPlayer.carryable(hovered):
			keys.append(String(hovered.call("pick_hint")) if hovered.has_method("pick_hint") else "E pick up")
		elif not hovered.freeze:
			keys.append("walk into it to push")
	elif held == null and look_stock != null:
		keys.append("E take")
	if subject is PsxProp:
		var sp := subject as PsxProp
		if not sp.closed_parts().is_empty():
			keys.append("Q open")
		if not sp.parts_with_role("lift").is_empty():
			keys.append("wheel raise / lower")
		if not sp.parts_with_role("swivel").is_empty():
			keys.append("shift+wheel turn")
	if held == null and not hovered is PsxVending and not hovered is PsxBuildingPart and ray.is_colliding():
		var cls := PsxImpact.class_of(ray.get_collider(), PsxImpact.shape_of(ray.get_collider(), ray.get_collider_shape()))
		if cls != "" and not (hovered is PsxProp and (hovered as PsxProp).crate != null):
			keys.append("B break")
	dot.color = DOT_ACTIVE if subject != null or look_stock != null else DOT_IDLE
	hint.text = "  ·  ".join(keys)
	var price := ""
	if held == null and hovered is PsxVending:
		price = (hovered as PsxVending).price_text_at(ray.get_collider_shape())
	elif held == null and hovered is PsxProp:
		price = (hovered as PsxProp).price_text()
		if price == "":
			price = (hovered as PsxProp).hover_name()     # the English in-game name (psx_hover_name)
	elif held == null and look_stock != null and is_instance_valid(look_stock) and look_stock.has_method("price_text"):
		price = String(look_stock.call("price_text", look_index))
	price_label.text = price


## Floor aim assist (Q11): the nearest small loose prop whose collision shape lies within assist_radius of `aim_point`
## (exact shape overlap of a sphere; nearest by its collision bounds), in reach of the eye and in sight. Null if none.
func assist_target(aim_point: Vector3) -> RigidBody3D:
	var st := settings()
	var r := st.f("assist_radius")
	if r <= 0.0 or not is_inside_tree():
		return null
	var space := get_world_3d().direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.transform = Transform3D(Basis(), aim_point)
	q.collision_mask = ray.collision_mask
	q.exclude = [get_rid()]
	var best: RigidBody3D = null
	var best_d := INF
	var eye := ray.global_position
	var max_size := st.f("assist_max_size")
	var lim := st.f("reach") + 0.05
	for h in space.intersect_shape(q, 32):
		var b := _usable(h.get("collider")) as RigidBody3D
		if b == null or not _assistable(b, max_size):
			continue
		var box := PsxPlayer.body_aabb(b)
		var closest := aim_point.clamp(box.position, box.end)
		if eye.distance_to(eye.clamp(box.position, box.end)) > lim:
			continue
		var d := aim_point.distance_to(closest)
		if d >= best_d:
			continue
		var los := PhysicsRayQueryParameters3D.create(eye, box.get_center(), ray.collision_mask, [get_rid(), b.get_rid()])
		var hit := space.intersect_ray(los)
		if not hit.is_empty() and eye.distance_to(hit["position"]) < eye.distance_to(box.get_center()) - 0.05 \
				and not (hit["collider"] is RigidBody3D and not (hit["collider"] as RigidBody3D).freeze):
			continue                                   # behind a wall or a shelf (another loose prop does not hide it)
		best = b
		best_d = d
	return best


## A prop the aim assist may offer: small, loose, carryable; not a building part (doors, taps), a vending machine, a
## vehicle or frozen stock / showcase props.
func _assistable(b: RigidBody3D, max_size: float) -> bool:
	if b.freeze or b is PsxBuildingPart or b is PsxVending or b == held:
		return false
	if b is PsxProp and ((b as PsxProp).vehicle != null or not (b as PsxProp).interactive):
		return false
	if not PsxPlayer.carryable(b):
		return false
	var s := PsxPlayer.body_aabb(b).size
	return maxf(s.x, maxf(s.y, s.z)) <= max_size


## The world bounds of a body's collision shapes (the body origin when it has none).
static func body_aabb(b: CollisionObject3D) -> AABB:
	var out := AABB()
	var first := true
	for c in b.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.disabled or cs.shape == null:
			continue
		var bx := cs.global_transform * PsxPlayer.shape_aabb(cs.shape)
		out = bx if first else out.merge(bx)
		first = false
	return AABB(b.global_position, Vector3.ZERO) if first else out


## The local bounds of a shape (box, sphere, cylinder, capsule analytically; others from their debug mesh).
static func shape_aabb(s: Shape3D) -> AABB:
	if s is BoxShape3D:
		var e := (s as BoxShape3D).size
		return AABB(-e / 2.0, e)
	if s is SphereShape3D:
		var r := (s as SphereShape3D).radius
		return AABB(-Vector3.ONE * r, Vector3.ONE * 2.0 * r)
	if s is CylinderShape3D:
		var c := s as CylinderShape3D
		return AABB(Vector3(-c.radius, -c.height / 2.0, -c.radius), Vector3(2.0 * c.radius, c.height, 2.0 * c.radius))
	if s is CapsuleShape3D:
		var k := s as CapsuleShape3D
		return AABB(Vector3(-k.radius, -k.height / 2.0, -k.radius), Vector3(2.0 * k.radius, k.height, 2.0 * k.radius))
	if s is ConvexPolygonShape3D:
		var pts := (s as ConvexPolygonShape3D).points
		if pts.size() > 0:
			var a := AABB(pts[0], Vector3.ZERO)
			for p in pts:
				a = a.expand(p)
			return a
	return s.get_debug_mesh().get_aabb()


## Look-only stock (PsxLookStock) on the aim segment, nearer than anything the ray hit: look_stock / look_index.
func _aim_look_stock(from: Vector3, to: Vector3) -> void:
	var best_d := INF
	for n in get_tree().get_nodes_in_group(LOOK_STOCK_GROUP):
		if not n.has_method("aim_item"):
			continue
		var hit: Dictionary = n.call("aim_item", from, to)
		if hit.is_empty() or float(hit["distance"]) >= best_d:
			continue
		best_d = float(hit["distance"])
		look_stock = n
		look_index = int(hit["index"])


## Yellow border: an overlay copy of each mesh, scaled from its centre (psx/outline.gdshader).
## A vending machine is not outlined (the glass must stay see-through): only the aimed button lights up.
func _highlight(b: Variant, on: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	if b is PsxVending:
		if not on:
			(b as PsxVending).clear_highlight()
		return
	if b is PsxBuildingPart:
		b = (b as PsxBuildingPart).outline_root()      # the leaf piece with its glass and handle, or a fitting mesh
		if b == null or not is_instance_valid(b):
			return
		if b is MeshInstance3D:
			_outline(b as MeshInstance3D, on)
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		_outline(mi as MeshInstance3D, on)


func _outline(m: MeshInstance3D, on: bool) -> void:
	if not on:
		m.material_overlay = null
		return
	if not m.has_meta("psx_outline"):
		var aabb := m.get_aabb()
		var sz := aabb.size
		var sm := ShaderMaterial.new()
		sm.shader = OUTLINE
		sm.set_shader_parameter("center", aabb.get_center())
		# Border of BORDER metres, but at most 30 % of the size, so small parts (a cap) get a thin border.
		var g := func(s: float) -> float: return 1.0 + min(2.0 * BORDER / max(s, 0.001), 0.3)
		sm.set_shader_parameter("grow", Vector3(g.call(sz.x), g.call(sz.y), g.call(sz.z)))
		m.set_meta("psx_outline", sm)
	m.material_overlay = m.get_meta("psx_outline")


# ------------------------------------------------------------------ input
func teleport(pos: Vector3, yaw_deg: float = 0.0, pitch_deg: float = 0.0) -> void:
	global_position = pos
	rotation.y = deg_to_rad(yaw_deg)
	cam.rotation.x = deg_to_rad(pitch_deg)
	velocity = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	_forget_freed()
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * 0.003
		cam.rotation.x = clamp(cam.rotation.x - event.relative.y * 0.003, -1.5, 1.5)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event.is_action_pressed("fly"):
		fly = not fly
	if event.is_action_pressed("crouch") and not fly:
		crouch_wanted = not crouch_wanted
	if event.is_action_pressed("pickup"):
		_pickup_or_drop()
	if event.is_action_released("pickup"):
		release_part()
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var sign := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		if wheel(sign):
			pass                                   # the aimed building part took it (the awning crank)
		elif event.shift_pressed:
			_adjust(0.0, TURN_STEP * sign)
		else:
			_adjust(LIFT_STEP * sign, 0.0)
	if event.is_action_pressed("raise", true):
		_adjust(LIFT_STEP, 0.0)
	if event.is_action_pressed("lower", true):
		_adjust(-LIFT_STEP, 0.0)
	if event.is_action_pressed("turn", true):
		_adjust(0.0, TURN_STEP)
	if event.is_action_pressed("break") and held == null:
		break_aimed()
	if event.is_action_pressed("use") and held == null and hovered is PsxButton:
		(hovered as PsxButton).press()
	elif event.is_action_pressed("use") and held == null and hovered is PsxBuildingPart:
		(hovered as PsxBuildingPart).use()
	elif event.is_action_pressed("use") and held == null and hovered is PsxVending:
		ray.force_raycast_update()
		(hovered as PsxVending).use_at(ray.get_collider_shape())
	elif event.is_action_pressed("use") and held == null and hovered is PsxProp and (hovered as PsxProp).vehicle != null:
		ray.force_raycast_update()
		(hovered as PsxProp).vehicle.use_at(self, ray.get_collision_point(), true)
	elif event.is_action_pressed("use") and held != null and held.has_method("use_held"):
		_drop()                                   # a tool (E is its action: the umbrella opens): Q puts it down
	elif event.is_action_pressed("use"):
		var subject := held if held != null else hovered
		if subject is PsxProp:
			if not (subject as PsxProp).press_at(Vector3.ZERO, true):
				(subject as PsxProp).open_part()
	if event.is_action_pressed("throw") and held != null:
		_charge_from = Time.get_ticks_msec()          # hold to throw harder; the throw goes on release
	elif event.is_action_released("throw") and held != null and _charge_from >= 0:
		throw_held(throw_speed())
		_charge_from = -1
	if event.is_action_pressed("ps1"):
		PsxKit.toggle_ps1_resolution(self)
	if event.is_action_pressed("hub"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().call_deferred("change_scene_to_file", "res://hub/hub.tscn")


## B: a synthetic hit (PsxImpact, synthetic_energy 1000 J) at the aimed point, along the view. It goes through the
## same path as a thrown prop's hit: the aimed part breaks if its impact class allows it (glass, padlock, breaker
## box, bottles; a crate spills). Showcase props (interactive false) are skipped. True if something used it.
func break_aimed() -> bool:
	ray.force_raycast_update()
	if not ray.is_colliding():
		return false
	var c := ray.get_collider()
	if c is PsxProp and not (c as PsxProp).interactive:
		return false
	return PsxImpact.synthetic(c, ray.get_collider_shape(), ray.get_collision_point(), ray.get_collision_normal(),
		-cam.global_basis.z, self)


## The throw speed for the current charge: THROW for a click, up to THROW_MAX after CHARGE_TIME of holding.
func throw_speed() -> float:
	if _charge_from < 0:
		return THROW
	var t := (Time.get_ticks_msec() - _charge_from) / 1000.0
	return lerpf(THROW, THROW_MAX, clampf((t - 0.15) / maxf(CHARGE_TIME - 0.15, 0.01), 0.0, 1.0))


## Throw the held prop along the view at `speed` m/s (impulse = speed x mass).
## Game events (physics QA job 1; the prop gets picked_up / dropped / thrown too, and PsxEvents with the prop as
## the source): the player picked a body up, put it down, threw it (its launch velocity).
signal picked_up(body: RigidBody3D)
signal dropped(body: RigidBody3D)
signal thrown(body: RigidBody3D, velocity: Vector3)


## Emit `sig` on `b` when it has that signal (PsxProp: then also on PsxEvents through its forward).
func _emit_on(b: Object, sig: String, args: Array) -> void:
	if b != null and is_instance_valid(b) and b.has_signal(sig):
		b.callv("emit_signal", [sig] + args)
	elif b is Node:
		PsxEventBus.send(StringName(sig), b as Node, {"by": self})


## API (physics QA job 1): pick `b` up from code (the same path as E on it). True if it is held now.
func pick_up(b: RigidBody3D) -> bool:
	if b == null or held != null or not PsxPlayer.carryable(b):
		return false
	hovered = b
	assisted = true                     # skip the part press (E on a drawer)
	_pickup_or_drop()
	assisted = false
	return held == b or (held != null and b.has_method("pick_target"))


## API: put the held body down (no impulse).
func drop() -> void:
	_drop()


func throw_held(speed: float = THROW) -> void:
	if held == null:
		return
	var b := held
	var imp := -cam.global_basis.z * speed * b.mass
	_drop(imp)
	b.apply_central_impulse(imp)


## A prop the player can carry: up to CARRY_MAX, and its own limit (PsxCrate.carryable: full crates are pushed).
## A prop may raise the limit (PsxProp.carry_max: a bucket carried by its bail, full of water).
static func carryable(b: RigidBody3D) -> bool:
	var lim := float(b.call("carry_max")) if b.has_method("carry_max") else CARRY_MAX
	return b.mass <= lim and (not b.has_method("carryable") or bool(b.call("carryable")))


## Raise or lower the lifts and turn the swivels of the held or aimed prop.
func _adjust(lift: float, turn_deg: float) -> void:
	var subject := held if held != null else hovered
	if not subject is PsxProp:
		return
	var sp := subject as PsxProp
	if lift != 0.0:
		sp.adjust_lift(lift)
	if turn_deg != 0.0:
		sp.turn_swivel(turn_deg)


func _pickup_or_drop() -> void:
	if held != null:
		if held.has_method("use_held") and bool(held.call("use_held", self)):
			return                                # the held prop used E (the umbrella opens, the nozzle coils back)
		_drop()
		return
	if grabbed != null:                       # E while grabbing: ring the bell / kick the stand, else let go
		ray.force_raycast_update()
		var at := ray.get_collision_point() if ray.get_collider() == grabbed.prop else grabbed.grip_point()
		if ray.get_collider() != grabbed.prop:
			let_go()
		else:
			grabbed.use_at(self, at)
			if grabbed != null and grabbed.grabber != self:
				_end_grab()
		return
	if hovered is PsxProp and (hovered as PsxProp).vehicle != null:
		ray.force_raycast_update()
		var v := (hovered as PsxProp).vehicle
		if v.use_at(self, ray.get_collision_point()) == "grab":
			_start_grab(v)
		return
	if hovered is PsxBuildingPart:
		(hovered as PsxBuildingPart).use()
		if hovered.has_method("release"):
			holding_part = hovered               # works while E is held (the crank); release_part() on E up
		return
	if hovered == null and look_stock != null and is_instance_valid(look_stock):
		var got = look_stock.call("promote", look_index)     # look-only stock: a real prop at the item's place
		look_stock.call("highlight", -1)
		look_stock = null
		if got is RigidBody3D:
			hovered = got as RigidBody3D
	if hovered is PsxProp and not assisted:
		ray.force_raycast_update()
		if ray.get_collider() == hovered and (hovered as PsxProp).press_at(ray.get_collision_point()):
			return                                # a part used E (the register drawer) instead of a pick-up
	if hovered != null and PsxPlayer.carryable(hovered) and not hovered is PsxVending:
		var take: RigidBody3D = hovered
		if hovered.has_method("pick_target"):
			take = hovered.call("pick_target", self) as RigidBody3D     # the hose coil hands over its nozzle
			if take == null:
				return
		_highlight(hovered, false)
		held = take
		hovered = null
		held.freeze = false
		held.gravity_scale = 0.0
		if held.has_method("on_pickup"):
			held.on_pickup()          # a soft bag: pin its top seal to the hand
		_emit_on(held, "picked_up", [self])
		picked_up.emit(held)
		held.angular_damp = 8.0
		_held_time = 0.0
		_held_reached = false
		# Q14: the held prop (and what rides on it) and the player do not collide: else the physics engine pushes
		# them apart and a held prop shoves the player.
		_update_shield(0.0)


## E released: stop the part used while E was held (the awning crank stops turning).
func release_part() -> void:
	if holding_part != null and is_instance_valid(holding_part):
		holding_part.call("release")
	holding_part = null


## The mouse wheel over a building part that takes it (wheel(sign): the awning crank steps; +1 = wheel up). True if
## the aimed part used it (then lifts and swivels do not move).
func wheel(sign: float) -> bool:
	_forget_freed()
	if held == null and hovered is PsxBuildingPart and hovered.has_method("wheel"):
		hovered.call("wheel", sign)
		return true
	return false


## Grab a vehicle's grip (PsxVehicle.grab) and keep it until let_go(). True if it was grabbed.
func grab_vehicle(v: PsxVehicle) -> bool:
	if v == null or held != null or grabbed != null or not v.grab(self):
		return false
	_start_grab(v)
	return true


func _start_grab(v: PsxVehicle) -> void:
	grabbed = v
	_push_v = Vector3(velocity.x, 0, velocity.z)
	_update_shield(0.0)                       # Q14: the player walks behind the handle / beside the bike


## Let go of the grabbed vehicle (it keeps its velocity and rolls on).
func let_go() -> void:
	if grabbed != null and is_instance_valid(grabbed) and grabbed.grabber == self:
		grabbed.release()
	_end_grab()


func _end_grab() -> void:
	if grabbed == null:
		return
	grabbed = null
	_update_shield(0.0)                       # the exception stays release_delay_s and while it overlaps him


func _drop(impulse: Vector3 = Vector3.ZERO) -> void:
	if held != null:
		var b := held
		if b.has_method("on_drop"):
			b.on_drop(impulse)        # a soft bag: let go of the top seal (and throw it)
		if impulse.length() > 0.001:
			var vel := impulse / maxf(b.mass, 0.01)
			_emit_on(b, "thrown", [self, vel])
			thrown.emit(b, vel)
		else:
			_emit_on(b, "dropped", [self, impulse])
			dropped.emit(b)
		b.gravity_scale = 1.0
		b.angular_damp = 0.0
		held = null
		_update_shield(0.0)           # Q14: a dropped or thrown prop does not hit the player for release_delay_s


# ------------------------------------------------------------------ Q14: held and pushed bodies never touch the player
## The bodies the player holds or pushes now, with what rides on them (PsxProp.attached_bodies: crate bottles,
## container contents, the bike basket, the hose segments) and their collision children.
func attached_bodies() -> Array[CollisionObject3D]:
	var out: Array[CollisionObject3D] = []
	var roots: Array = []
	if held != null and is_instance_valid(held):
		roots.append(held)
	if grabbed != null and is_instance_valid(grabbed) and is_instance_valid(grabbed.prop):
		roots.append(grabbed.prop)
	var i := 0
	while i < roots.size():
		var b = roots[i]
		i += 1
		if not is_instance_valid(b) or not b is CollisionObject3D or b is Area3D or out.has(b) or b == self:
			continue
		out.append(b)
		for c in (b as Node).find_children("*", "CollisionObject3D", true, false):
			if not c is Area3D:
				roots.append(c)
		if b.has_method("attached_bodies"):
			roots.append_array(b.call("attached_bodies"))
	return out


## True while `b` has the Q14 collision exception with the player (held, or let go less than release_delay_s ago or
## still overlapping him).
func shielded(b: Object) -> bool:
	return b != null and is_instance_valid(b) and _shield.has(b.get_instance_id())


## Keep the Q14 exceptions: add one for every attached body; a body let go keeps it release_delay_s and until it no
## longer overlaps the player's capsule (removing it inside him would shove him out). Called each physics frame
## (dt) and at once (dt 0) on pick-up, drop, grab and let go.
func _update_shield(dt: float) -> void:
	var now: Dictionary = {}
	for b in attached_bodies():
		var id := b.get_instance_id()
		now[id] = true
		if not _shield.has(id):
			add_collision_exception_with(b)
			b.add_collision_exception_with(self)
		_shield[id] = {"body": b, "left": -1.0}
	if _shield.size() == now.size():
		return
	var delay := settings().f("release_delay_s")
	for id in _shield.keys():
		if now.has(id):
			continue
		var e: Dictionary = _shield[id]
		var b = e["body"]
		if not is_instance_valid(b):
			_shield.erase(id)
			continue
		e["left"] = maxf(float(e["left"]), 0.0) + dt
		if float(e["left"]) >= delay and not overlaps(b):
			remove_collision_exception_with(b)
			(b as PhysicsBody3D).remove_collision_exception_with(self)
			_shield.erase(id)


## True if body `b` overlaps the player's capsule (a 1 cm margin).
func overlaps(b: CollisionObject3D) -> bool:
	if not is_inside_tree() or not b.is_inside_tree():
		return false
	var s := CapsuleShape3D.new()
	s.radius = _cap.radius + 0.01
	s.height = _cap.height + 0.02
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = _cs.global_transform
	q.collision_mask = b.collision_layer
	q.exclude = [get_rid()]
	for h in get_world_3d().direct_space_state.intersect_shape(q, 64):
		if h.get("collider") == b:
			return true
	return false


# ------------------------------------------------------------------ speed, sprint, crouch
## Shift sprint is allowed: standing, not pushing a vehicle, not carrying more than sprint_carry_max.
func can_sprint() -> bool:
	return not crouched and grabbed == null and (held == null or held.mass <= settings().f("sprint_carry_max"))


func sprinting() -> bool:
	return InputMap.has_action("sprint") and Input.is_action_pressed("sprint") and can_sprint()


## The carried prop's slowdown (a factor): 1 up to slow_from_kg, linear to slow_min at slow_full_kg.
func carry_factor() -> float:
	if held == null or not is_instance_valid(held):
		return 1.0
	var st := settings()
	var lo := st.f("slow_from_kg")
	var hi := maxf(st.f("slow_full_kg"), lo + 0.01)
	return lerpf(1.0, st.f("slow_min"), clampf((held.mass - lo) / (hi - lo), 0.0, 1.0))


## The walking speed now (m/s): walk_speed x (sprint or crouch) x the carry factor.
func move_speed() -> float:
	var st := settings()
	var s := st.f("walk_speed")
	if crouched:
		s *= st.f("crouch_speed_factor")
	elif sprinting():
		s *= st.f("sprint_factor")
	return s * carry_factor()


func _set_height(h: float) -> void:
	_cap.height = maxf(h, 2.0 * _cap.radius + 0.01)
	_cs.position = Vector3(0, _cap.height / 2.0, 0)


## Room to stand up here: a standing capsule (1 cm narrower, 2 cm above the feet) hits nothing but the bodies the
## player holds (Q14) and loose props he may push.
func can_stand() -> bool:
	if not is_inside_tree():
		return true
	var h := settings().f("stand_height")
	var s := CapsuleShape3D.new()
	s.radius = _cap.radius - 0.01
	s.height = maxf(h - 0.02, 2.0 * s.radius + 0.01)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (0.02 + s.height / 2.0))
	q.collision_mask = collision_mask
	var ex: Array[RID] = [get_rid()]
	for id in _shield:
		var b = _shield[id]["body"]
		if is_instance_valid(b):
			ex.append((b as CollisionObject3D).get_rid())
	q.exclude = ex
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c = hit.get("collider")
		if c is RigidBody3D and not (c as RigidBody3D).freeze:
			continue                                  # a loose prop on him does not keep him down
		return false
	return true


## Crouch / stand by the toggle (stand only with room), keep the capsule at the preset heights and ease the eye.
func _update_crouch(delta: float) -> void:
	var st := settings()
	if crouch_wanted and not crouched:
		crouched = true
	elif not crouch_wanted and crouched and can_stand():
		crouched = false
	var h := st.f("crouch_height") if crouched else st.f("stand_height")
	if not is_equal_approx(_cap.height, h):
		_set_height(h)
	var lo := st.f("crouch_eye")
	var hi := st.f("stand_eye")
	var want := lo if crouched else hi
	var ease := st.f("crouch_ease_s")
	_eye = want if ease <= 0.0 else move_toward(_eye, want, absf(hi - lo) / ease * delta)


## The camera's eye height now (m above the feet; eases while crouching / standing up).
func eye_height() -> float:
	return _eye


func _physics_process(delta: float) -> void:
	_forget_freed()
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (global_basis * Vector3(input.x, 0, input.y)).normalized()
	if fly:
		var up := float(Input.is_action_pressed("jump")) - float(Input.is_action_pressed("down"))
		var fdir := (cam.global_basis * Vector3(input.x, 0, input.y)).normalized()
		velocity = fdir * FLY_SPEED + Vector3.UP * up * FLY_SPEED
	else:
		var spd := move_speed()
		if grabbed != null and grabbed.lag() > grabbed.settings().f("max_lag"):
			let_go()                               # stuck behind something: the hands slip off
		if grabbed != null:
			# pushing: walk at the vehicle's push_speed (slower when it lags) and speed up / slow down gently.
			# Q14: the vehicle never moves the player (no pull toward the grip: the vehicle follows his hands).
			var want_v := dir * minf(grabbed.walk_speed(), spd)
			_push_v = _push_v.move_toward(want_v, grabbed.settings().f("push_accel") * delta)
			velocity.x = _push_v.x
			velocity.z = _push_v.z
		else:
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
		_cam_dip += _step_up(delta)
	_update_shield(delta)
	_update_crouch(delta)
	var want := velocity
	move_and_slide()
	_cam_dip = 0.0 if _cam_dip < 0.001 else _cam_dip * exp(-STEP_EASE * delta)
	cam.position.y = _eye - _cam_dip
	# walking into the shelving or its frozen stock fast enough wakes the stock (PsxStock, wake_speed_player)
	var normals: Array[Vector3] = []
	for i in get_slide_collision_count():
		normals.append(get_slide_collision(i).get_normal())
	PsxStock.bump(get_world_3d().direct_space_state, global_position, RADIUS, _cap.height, want, normals, [get_rid()])
	_push(delta, want)
	if held != null:
		if not is_instance_valid(held):
			held = null
		else:
			# Move the prop to the hold point (a soft bag: its top seal to the hand). The speed limit stops a
			# stuck prop from shooting away; one stuck too far behind something is dropped.
			var target := hold_point.global_position
			# physics QA job 4: a prop hanging on joints (the bucket by its bail) follows the hand through them
			var jd: float = held.call("carry_by_joint", target, delta) if held.has_method("carry_by_joint") else -1.0
			if held.has_method("hold_target"):
				target = held.hold_target(target)
			_held_time += delta
			var dist := held.global_position.distance_to(target)
			if jd >= 0.0:
				dist = jd
			if dist < 0.15:
				_held_reached = true
			# dropped when stuck behind something after it reached the hand, or never arriving within 1.5 s
			if (_held_reached and dist > HOLD_DROP_DIST) or (not _held_reached and _held_time > 1.5):
				_drop()
			elif jd >= 0.0:
				PsxStock.touching(held, held.linear_velocity)
			else:
				held.linear_velocity = ((target - held.global_position) * 15.0).limit_length(6.0)
				# pushing the held prop into frozen shelf stock fast enough wakes it (wake_speed_prop)
				PsxStock.touching(held, held.linear_velocity)
	_brush_soft()
	_update_aim()


## S7 step-up: before the move, if the walk ahead hits a step (a steep contact on a static or frozen body, no higher
## than STEP_MAX above the feet), probe from STEP_MAX higher: free STEP_PROBE ahead, then down onto a walkable top
## (normal within floor_max_angle) no higher than STEP_MAX. Then the body is lifted onto it (move_and_slide does
## the walk) and the height is returned (the camera dip). 0 = no step (walls, taller steps, steep slopes, props).
func _step_up(delta: float) -> float:
	if not is_on_floor() or velocity.y > 0.01:
		return 0.0
	var h := Vector3(velocity.x, 0.0, velocity.z) * delta
	var hl := h.length()
	if hl < 0.0005:
		return 0.0
	var dir := h / hl
	var xf := global_transform
	var col := KinematicCollision3D.new()
	if not test_move(xf, dir * (hl + 0.02), col, 0.001, true, 4):
		return 0.0
	var step := false
	for i in col.get_collision_count():
		var n := col.get_normal(i)
		var hy := col.get_position(i).y - xf.origin.y
		if n.angle_to(Vector3.UP) > floor_max_angle + 0.01 and n.dot(dir) < -0.05 and hy <= STEP_MAX + 0.005 \
				and _stands_still(col.get_collider(i)):
			step = true
	if not step:
		return 0.0
	var up := Vector3.UP * (STEP_MAX + 0.01)
	if test_move(xf, up):
		return 0.0                                   # no head room
	var raised := xf.translated(up)
	var fwd := dir * maxf(hl, STEP_PROBE)
	if test_move(raised, fwd):
		return 0.0                                   # still blocked higher up: a wall or a taller step
	var down := KinematicCollision3D.new()
	if not test_move(raised.translated(fwd), Vector3.DOWN * (STEP_MAX + 0.04), down):
		return 0.0
	var top := down.get_position().y - xf.origin.y
	if top < 0.005 or top > STEP_MAX + 0.001 or down.get_normal().angle_to(Vector3.UP) > floor_max_angle \
			or not _stands_still(down.get_collider()):
		return 0.0
	global_position.y += top + 0.002
	velocity.y = 0.0
	return top


## A body the player may step onto: not a loose (moving) rigid body or another character.
func _stands_still(o: Object) -> bool:
	if o is RigidBody3D:
		return (o as RigidBody3D).freeze
	return o is StaticBody3D or o is AnimatableBody3D or o is CSGShape3D or o is GridMap


## Walking past resting soft props makes them wobble (PsxSoftBag.brush, PsxSoftCap.brush), without moving them.
## Standing on one tells it (stood_on: a PsxSoftCap squashes under the player).
func _brush_soft() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var o := col.get_collider()
		if o != null and o != held and col.get_normal().y > 0.7 and o.has_method("stood_on"):
			o.stood_on(self)
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() < 0.5:
		return
	for b in get_tree().get_nodes_in_group(PsxSoftBag.GROUP):
		var bag := b as Node3D
		if bag == null or bag == held or not bag.has_method("brush"):
			continue
		var d := bag.global_position - global_position
		if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < 0.55:
			bag.brush(v)


## Push the props that the player walks into: horizontal only, with a force that grows with the mass of
## the prop (PUSH_ACCEL), up to PUSH_MAX_FORCE. No push when the prop already moves at walking speed.
func _push(delta: float, want: Vector3 = Vector3.ZERO) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var b := col.get_collider() as RigidBody3D
		if b is PsxBuildingLeaf:
			(b as PsxBuildingLeaf).push_by(want, delta, col.get_position())    # a sliding leaf follows the walk; an unlatched hinged leaf is pushed
			continue
		if b == null or b == held or b.freeze or shielded(b) or (grabbed != null and b == grabbed.prop):
			continue
		if b is PsxProp and not (b as PsxProp).interactive:
			continue
		var n := -col.get_normal()
		n.y = 0.0
		if n.length() < 0.2:
			continue
		n = n.normalized()
		if b.linear_velocity.dot(n) >= SPEED:
			continue
		b.sleeping = false
		b.apply_central_impulse(n * minf(b.mass * PUSH_ACCEL, PUSH_MAX_FORCE) * delta)
