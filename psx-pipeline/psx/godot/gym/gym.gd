extends Node3D
## Gym of the asset pack (psx-pipeline): how the player handles the props.
## Colour code: green = easy, orange = possible, red = not possible.
## Stations (keys 1 to 6 teleport): 1 reach heights, 2 pickup distance, 3 throw lane, 4 stacking table,
## 5 open the bottle (PsxProp.open_part), 6 push and adjust (heavy props: push, lifts, swivels, casters).
## Stations 1 to 5 use the props that the player can carry (mass <= PsxPlayer.CARRY_MAX); station 6 the heavier ones.
## Player metrics: height 1.75 m, eye height 1.6 m, pickup reach 1.5 m (PsxPlayer).

const STATIONS := [
	["1  REACH HEIGHTS", Vector3(0, 0, 0)],
	["2  PICKUP DISTANCE", Vector3(6, 0, 0)],
	["3  THROW LANE", Vector3(12, 0, 0)],
	["4  STACKING TABLE", Vector3(18, 0, 0)],
	["5  OPEN THE BOTTLE", Vector3(24, 0, 0)],
	["6  PUSH AND ADJUST", Vector3(31, 0, 0)],
]

var player: PsxPlayer
var assets: Array = []          # props the player can carry (stations 1 to 5)
var heavy: Array = []           # props the player pushes (station 6)


func _ready() -> void:
	PsxKit.environment(self)
	PsxKit.ground(self, 60.0)
	for a in PsxKit.assets():
		if float(a.get("mass", 0.3)) <= PsxPlayer.CARRY_MAX:
			assets.append(a)
		else:
			heavy.append(a)
	_reach(STATIONS[0][1])
	_pickup(STATIONS[1][1])
	_throw(STATIONS[2][1])
	_stack(STATIONS[3][1])
	_open(STATIONS[4][1])
	_push_adjust(STATIONS[5][1])
	for s in STATIONS:
		PsxKit.label(self, String(s[0]), (s[1] as Vector3) + Vector3(-1.2, 2.9, -1.6), 40, PsxKit.ORANGE, false, 0.0, 3.0)
	player = PsxPlayer.new()
	add_child(player)
	_go(0)
	if "--psx-demo-open" in OS.get_cmdline_user_args():
		_demo_open.call_deferred()
	PsxKit.hud(self, "GYM  |  1-6 stations  |  E pick up / drop, Q open, left mouse throw, walk into heavy props to push, wheel raise / lower, shift+wheel turn  |  Tab hub")


func _asset(i: int) -> Dictionary:
	return assets[i % assets.size()] if not assets.is_empty() else {}


func _spawn(i: int, pos: Vector3) -> void:
	var a := _asset(i)
	if a.is_empty():
		return
	var p := PsxKit.prop(a)
	add_child(p)
	p.position = pos


func _go(i: int) -> void:
	player.teleport((STATIONS[i][1] as Vector3) + Vector3(0, 0, 2.2))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6].find(event.physical_keycode)
		if i >= 0:
			_go(i)


# 1: shelf boards at real heights, colour-coded for reach from the standing eye height (1.6 m).
func _reach(o: Vector3) -> void:
	var boards := [[0.3, PsxKit.ORANGE, "0.3 m  crouch"], [0.9, PsxKit.GREEN, "0.9 m  counter"],
		[1.5, PsxKit.GREEN, "1.5 m  eye level"], [1.9, PsxKit.ORANGE, "1.9 m  stretch"], [2.3, PsxKit.RED, "2.3 m  out of reach"]]
	for side in [-0.82, 0.82]:
		PsxKit.box(self, Vector3(0.04, 2.4, 0.4), o + Vector3(side, 1.2, -1.0), Color(0.35, 0.33, 0.3))
	var i := 0
	for b in boards:
		var h := float(b[0])
		PsxKit.box(self, Vector3(1.6, 0.04, 0.4), o + Vector3(0, h - 0.02, -1.0), (b[1] as Color).darkened(0.35))
		PsxKit.label(self, String(b[2]), o + Vector3(0.9, h + 0.14, -0.78), 26, b[1], false, 0.0, 1.5)
		_spawn(i, o + Vector3(-0.3, h + 0.01, -1.0))
		i += 1


# 2: props on the floor at 1.0 m (green), 1.5 m (orange, the reach limit) and 2.0 m (red).
func _pickup(o: Vector3) -> void:
	var marks := [[1.0, PsxKit.GREEN], [1.5, PsxKit.ORANGE], [2.0, PsxKit.RED]]
	var i := 0
	for m in marks:
		var d := float(m[0])
		PsxKit.box(self, Vector3(2.0, 0.005, 0.04), o + Vector3(0, 0.003, 1.2 - d), m[1], false)
		PsxKit.label(self, "%.1f m" % d, o + Vector3(1.05, 0.25, 1.2 - d), 20, m[1], true, 0.0, 0.6)
		_spawn(i, o + Vector3(0, 0.0, 1.2 - d - 0.05))
		i += 1
	PsxKit.label(self, "Stand on the white line.\nThe pickup reach is %.1f m from the eye." % PsxPlayer.REACH, o + Vector3(-1.0, 1.4, 1.2), 18, PsxKit.SIGN, false, 0.0, 2.5)
	PsxKit.box(self, Vector3(2.0, 0.005, 0.04), o + Vector3(0, 0.003, 1.2), Color.WHITE, false)


# 3: a lane with distance marks every metre, and props to throw.
func _throw(o: Vector3) -> void:
	for d in range(1, 11):
		var c: Color = PsxKit.GREEN if d <= 4 else (PsxKit.ORANGE if d <= 7 else PsxKit.RED)
		PsxKit.box(self, Vector3(1.2, 0.005, 0.05), o + Vector3(0, 0.003, -float(d)), c, false)
		PsxKit.label(self, "%d m" % d, o + Vector3(0.7, 0.2, -float(d)), 18, c, true, 0.0, 0.5)
	PsxKit.box(self, Vector3(0.8, 0.9, 0.5), o + Vector3(-1.2, 0.45, 0.6), Color(0.42, 0.4, 0.38))
	for i in 6:
		_spawn(i, o + Vector3(-1.45 + (i % 3) * 0.2, 0.92, 0.5 + (i / 3) * 0.2))
	PsxKit.label(self, "Pick up (E), aim, throw (left mouse).\nThrow impulse %.1f x mass." % PsxPlayer.THROW, o + Vector3(-1.6, 1.6, 0.6), 18, PsxKit.SIGN, false, 0.0, 2.5)


# 4: a table at counter height with props to stack.
func _stack(o: Vector3) -> void:
	PsxKit.box(self, Vector3(1.4, 0.9, 0.7), o + Vector3(0, 0.45, -0.6), Color(0.42, 0.4, 0.38))
	for i in 8:
		_spawn(i, o + Vector3(-0.55 + (i % 4) * 0.3, 0.92, -0.75 + (i / 4) * 0.3))
	PsxKit.label(self, "Stack the props. Do they stand, slide or roll?\nThe collision shapes come from the glTF extras.", o + Vector3(-0.9, 1.7, -0.6), 18, PsxKit.SIGN, false, 0.0, 2.5)


# 5: props with moving parts on a table. Aim and press Q: open_part twists the cap off.
func _open(o: Vector3) -> void:
	PsxKit.box(self, Vector3(1.4, 0.9, 0.7), o + Vector3(0, 0.45, -0.6), Color(0.42, 0.4, 0.38))
	var n := 0
	for i in assets.size() * 4:
		var a: Dictionary = assets[i % assets.size()]
		if n >= 4:
			break
		var p := PsxKit.prop(a)
		add_child(p)
		p.position = o + Vector3(-0.45 + n * 0.3, 0.9, -0.6)
		n += 1
	PsxKit.label(self, "Aim at a bottle and press Q: the cap twists off and falls.\nPick up the loose cap with E. PsxProp.open_part() reads psx_interact\n(detach, hinge, slide) from the glTF extras.", o + Vector3(-1.2, 1.75, -0.6), 18, PsxKit.SIGN, false, 0.0, 2.6)


# 6: an open floor with low kerbs and the heavy props (chairs, carts). Walk into one to push it: casters
# roll and turn to trail. Aim at it: mouse wheel (or X / Z) raises and lowers a lift, Shift + wheel (or C)
# turns a swivel. Floor marks every 0.5 m show how far it rolls; a ruler shows the lift height.
func _push_adjust(o: Vector3) -> void:
	var w := 7.0
	PsxKit.box(self, Vector3(w, 0.004, w), o + Vector3(0, 0.002, -2.0), Color(0.3, 0.32, 0.34), false)
	for side in [-1.0, 1.0]:
		PsxKit.box(self, Vector3(w, 0.12, 0.15), o + Vector3(0, 0.06, -2.0 + side * w / 2.0), PsxKit.ORANGE.darkened(0.3))
		PsxKit.box(self, Vector3(0.15, 0.12, w), o + Vector3(side * w / 2.0, 0.06, -2.0), PsxKit.ORANGE.darkened(0.3))
	for k in range(-6, 7):
		PsxKit.box(self, Vector3(0.03, 0.005, 0.5), o + Vector3(k * 0.5, 0.004, 1.2), Color(0.8, 0.8, 0.8), false)
	# Ruler: seat heights 0.40 to 0.60 m in 5 cm steps.
	for h in [0.40, 0.45, 0.50, 0.55, 0.60]:
		PsxKit.box(self, Vector3(0.4, 0.01, 0.03), o + Vector3(-3.0, h, -3.2), PsxKit.GREEN if h <= 0.5 else PsxKit.ORANGE, false)
		PsxKit.label(self, "%.2f m" % h, o + Vector3(-2.6, h + 0.03, -3.2), 16, PsxKit.SIGN, false, 0.0, 0.5)
	if heavy.is_empty():
		PsxKit.label(self, "No heavy props in the pack yet\n(mass > %.0f kg)." % PsxPlayer.CARRY_MAX, o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	var n := 0
	for a in heavy:
		var p := PsxKit.prop(a)
		add_child(p)
		p.position = o + Vector3(-1.5 + n * 1.5, 0.0, -2.0)
		n += 1
		if n >= 3:
			break
	PsxKit.label(self, "Heavy props (> %.0f kg): walk into one to push it.\nAim at it: mouse wheel or X / Z raise and lower,\nShift + wheel or C turn the seat. Casters trail." % PsxPlayer.CARRY_MAX,
		o + Vector3(-1.6, 1.9, -0.2), 18, PsxKit.SIGN, false, 0.0, 3.0)


## Demo for screenshots: godot --path <project> res://gym/gym.tscn -- --psx-demo-open
## The player aims at a bottle at station 5. After 1 s the bottle opens.
func _demo_open() -> void:
	var o: Vector3 = STATIONS[4][1]
	player.teleport(o + Vector3(-0.45, 0, 0.35), 0.0, -33.0)
	await get_tree().create_timer(1.0).timeout
	var target := player.hovered
	if target is PsxProp:
		(target as PsxProp).open_part()
