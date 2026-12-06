class_name PsxPlayer
extends CharacterBody3D
## First-person player for the hub, zoo, gym and museum (psx-pipeline).
## Metrics (the gym shows them): height 1.75 m, eye height 1.6 m, pickup reach 1.5 m.
## Keys: WASD move, mouse look (click to capture, Esc to release), Space jump (up in fly mode),
## Ctrl down in fly mode, F fly, E pick up or drop, Q open (caps, lids, doors), left mouse throw,
## mouse wheel (or X / Z) raise / lower a lift, Shift + wheel (or C) turn a swivel,
## P resolution (full, 640 x 480, 320 x 240), Tab back to the hub.
## Props heavier than CARRY_MAX cannot be picked up: walk into them to push them.
## Vending machines (PsxVending): aim at a button and press Q to buy, B breaks the glass.
## A dot marks the centre of the screen. It turns yellow, and the aimed object gets a yellow border,
## when you can use the object. A hint under the dot shows the keys, and a price line under it shows
## "<brand>  <price>" for priced items: shelf stock (PsxProp.price_text) and vending buttons (price_text_at).
## Stock (psx-pipeline 1.18, PsxStock): walking into frozen shelf stock (bump) or pushing a held prop into it
## (touching) wakes it when fast enough (PsxStockPreset).

const HEIGHT := 1.75
const EYE := 1.6
const REACH := 1.5
const SPEED := 3.0
const FLY_SPEED := 5.0
const JUMP := 4.0
const THROW := 4.0
const CARRY_MAX := 8.0                 # kg: heavier props are pushed, not carried
const PUSH_ACCEL := 6.0                # m/s^2 that a push gives a prop (the push force grows with its mass)
const PUSH_MAX_FORCE := 120.0          # N
const LIFT_STEP := 0.01                # m for each wheel step or key press
const TURN_STEP := 15.0                # degrees for each wheel step or key press
const BORDER := 0.006                  # highlight border width in metres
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
var fly := false
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var dot: ColorRect
var hint: Label
var price_label: Label          ## the price of the aimed item ("Talkers  $1.20"), under the hint


func _ready() -> void:
	_ensure_actions()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = HEIGHT
	cs.shape = cap; cs.position = Vector3(0, HEIGHT / 2.0, 0)
	add_child(cs)
	cam = Camera3D.new(); cam.position = Vector3(0, EYE, 0); cam.fov = 70; cam.near = 0.02
	add_child(cam)
	ray = RayCast3D.new(); ray.target_position = Vector3(0, 0, -REACH); ray.add_exception(self)
	cam.add_child(ray)
	hold_point = Node3D.new(); hold_point.position = Vector3(0, -0.15, -0.6)
	cam.add_child(hold_point)
	cam.current = true
	_cursor()


func _ensure_actions() -> void:
	var keys := {"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"jump": KEY_SPACE, "down": KEY_CTRL, "fly": KEY_F, "pickup": KEY_E, "use": KEY_Q, "ps1": KEY_P, "hub": KEY_TAB,
		"raise": KEY_X, "lower": KEY_Z, "turn": KEY_C, "break": KEY_B}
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


func _update_aim() -> void:
	var target: RigidBody3D = null
	if held == null:
		ray.force_raycast_update()
		target = _usable(ray.get_collider())
	if target != hovered:
		_highlight(hovered, false)
		_highlight(target, true)
		hovered = target
	var keys: Array[String] = []
	var subject := held if held != null else hovered
	if held != null:
		keys.append("E drop"); keys.append("left mouse throw")
	elif hovered != null:
		if hovered is PsxButton:
			keys.append((hovered as PsxButton).hint())
		elif hovered is PsxVending:
			(hovered as PsxVending).highlight_button(ray.get_collider_shape())
			keys.append((hovered as PsxVending).hint_at(ray.get_collider_shape()))
		elif hovered.mass <= CARRY_MAX:
			keys.append("E pick up")
		elif not hovered.freeze:
			keys.append("walk into it to push")
	if subject is PsxProp:
		var sp := subject as PsxProp
		if not sp.closed_parts().is_empty():
			keys.append("Q open")
		if not sp.parts_with_role("lift").is_empty():
			keys.append("wheel raise / lower")
		if not sp.parts_with_role("swivel").is_empty():
			keys.append("shift+wheel turn")
	dot.color = DOT_ACTIVE if subject != null else DOT_IDLE
	hint.text = "  ·  ".join(keys)
	var price := ""
	if held == null and hovered is PsxVending:
		price = (hovered as PsxVending).price_text_at(ray.get_collider_shape())
	elif held == null and hovered is PsxProp:
		price = (hovered as PsxProp).price_text()
	price_label.text = price


## Yellow border: an overlay copy of each mesh, scaled from its centre (psx/outline.gdshader).
## A vending machine is not outlined (the glass must stay see-through): only the aimed button lights up.
func _highlight(b: Node, on: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	if b is PsxVending:
		if not on:
			(b as PsxVending).clear_highlight()
		return
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not on:
			m.material_overlay = null
			continue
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
	if event.is_action_pressed("pickup"):
		_pickup_or_drop()
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var sign := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		if event.shift_pressed:
			_adjust(0.0, TURN_STEP * sign)
		else:
			_adjust(LIFT_STEP * sign, 0.0)
	if event.is_action_pressed("raise", true):
		_adjust(LIFT_STEP, 0.0)
	if event.is_action_pressed("lower", true):
		_adjust(-LIFT_STEP, 0.0)
	if event.is_action_pressed("turn", true):
		_adjust(0.0, TURN_STEP)
	if event.is_action_pressed("break") and hovered is PsxVending:
		(hovered as PsxVending).break_glass()
	if event.is_action_pressed("use") and held == null and hovered is PsxButton:
		(hovered as PsxButton).press()
	elif event.is_action_pressed("use") and held == null and hovered is PsxVending:
		ray.force_raycast_update()
		(hovered as PsxVending).use_at(ray.get_collider_shape())
	elif event.is_action_pressed("use"):
		var subject := held if held != null else hovered
		if subject is PsxProp:
			(subject as PsxProp).open_part()
	if event.is_action_pressed("throw") and held != null:
		var b := held
		var imp := -cam.global_basis.z * THROW * b.mass
		_drop(imp)
		b.apply_central_impulse(imp)
	if event.is_action_pressed("ps1"):
		PsxKit.toggle_ps1_resolution(self)
	if event.is_action_pressed("hub"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().call_deferred("change_scene_to_file", "res://hub/hub.tscn")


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
		_drop()
		return
	if hovered != null and hovered.mass <= CARRY_MAX and not hovered is PsxVending:
		held = hovered
		_highlight(hovered, false)
		hovered = null
		held.freeze = false
		held.gravity_scale = 0.0
		if held.has_method("on_pickup"):
			held.on_pickup()          # a soft bag: pin its top seal to the hand
		held.angular_damp = 8.0
		_held_time = 0.0
		_held_reached = false
		# The held prop and the player do not collide: else the physics engine pushes them apart.
		add_collision_exception_with(held)
		held.add_collision_exception_with(self)


func _drop(impulse: Vector3 = Vector3.ZERO) -> void:
	if held != null:
		var b := held
		if b.has_method("on_drop"):
			b.on_drop(impulse)        # a soft bag: let go of the top seal (and throw it)
		b.gravity_scale = 1.0
		b.angular_damp = 0.0
		held = null
		# Keep the exception a short time, so a dropped or thrown prop does not hit the player.
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			if is_instance_valid(b):
				remove_collision_exception_with(b)
				b.remove_collision_exception_with(self))


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (global_basis * Vector3(input.x, 0, input.y)).normalized()
	if fly:
		var up := float(Input.is_action_pressed("jump")) - float(Input.is_action_pressed("down"))
		var fdir := (cam.global_basis * Vector3(input.x, 0, input.y)).normalized()
		velocity = fdir * FLY_SPEED + Vector3.UP * up * FLY_SPEED
	else:
		velocity.x = dir.x * SPEED
		velocity.z = dir.z * SPEED
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
	var want := velocity
	move_and_slide()
	# walking into the shelving or its frozen stock fast enough wakes the stock (PsxStock, wake_speed_player)
	var normals: Array[Vector3] = []
	for i in get_slide_collision_count():
		normals.append(get_slide_collision(i).get_normal())
	PsxStock.bump(get_world_3d().direct_space_state, global_position, 0.3, HEIGHT, want, normals, [get_rid()])
	_push(delta)
	if held != null:
		if not is_instance_valid(held):
			held = null
		else:
			# Move the prop to the hold point (a soft bag: its top seal to the hand). The speed limit stops a
			# stuck prop from shooting away; one stuck too far behind something is dropped.
			var target := hold_point.global_position
			if held.has_method("hold_target"):
				target = held.hold_target(target)
			_held_time += delta
			var dist := held.global_position.distance_to(target)
			if dist < 0.15:
				_held_reached = true
			# dropped when stuck behind something after it reached the hand, or never arriving within 1.5 s
			if (_held_reached and dist > HOLD_DROP_DIST) or (not _held_reached and _held_time > 1.5):
				_drop()
			else:
				held.linear_velocity = ((target - held.global_position) * 15.0).limit_length(6.0)
				# pushing the held prop into frozen shelf stock fast enough wakes it (wake_speed_prop)
				PsxStock.touching(held, held.linear_velocity)
	_brush_soft()
	_update_aim()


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
func _push(delta: float) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var b := col.get_collider() as RigidBody3D
		if b == null or b == held or b.freeze:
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
