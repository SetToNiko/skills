extends Node3D
## Gym of the asset pack (psx-pipeline): how the player handles the props.
## Colour code: green = easy, orange = possible, red = not possible.
## Stations (keys 1 to 6 teleport): 1 reach heights, 2 pickup distance, 3 throw lane, 4 stacking table,
## 5 open the bottle (PsxProp.open_part), 6 push and adjust (heavy props: push, lifts, swivels, casters).
## Stations 1 to 5 use the props that the player can carry (mass <= PsxPlayer.CARRY_MAX); station 6 the heavier ones.
## A multi-body asset (psx_body = "separate", a pair of shoes) spawns as one unit whose bodies are each picked up,
## thrown and stacked on their own; it counts as carryable when its heaviest body is (PsxKit.body_masses).
## Station 7: vending machines (PsxVending): buy with the buttons (Q), break the glass (B), take cans (E).
## Station 8: shelving (PsxGondola) inside a PsxStoreArea: frozen stock wakes when hit; aim at an item to see its price.
## Station 9: soft bags (PsxSoftBag). Station 10 (key 0): soft caps (PsxSoftCap): squash under a 2 kg box or the
## player, crush against a wall (a launcher: the player's throw is too slow to crush).
## Player metrics: height 1.75 m, eye height 1.6 m, pickup reach 1.5 m (PsxPlayer).

const STATION_NAMES := ["1  REACH HEIGHTS", "2  PICKUP DISTANCE", "3  THROW LANE", "4  STACKING TABLE",
	"5  OPEN THE BOTTLE", "6  PUSH AND ADJUST", "7  VENDING", "8  SHELVING", "9  SOFT BAGS", "10  SOFT CAP"]
## Stations in a grid: GRID_COLS per row, each in a CELL (x, z) metres. The throw lane needs ~11 m of depth.
const GRID_COLS := 3
const CELL := Vector2(10.0, 14.0)
## What one station uses around its origin (x min/max, z min/max): the throw lane reaches z -11,
## the player starts at z +2.2. The floor covers every station plus FLOOR_MARGIN.
const STATION_EXTENT := Rect2(-4.5, -11.5, 9.0, 15.5)
const FLOOR_MARGIN := 6.0
var STATIONS: Array = []    # [name, origin], made from STATION_NAMES and the grid

var player: PsxPlayer
var assets: Array = []          # props the player can carry (stations 1 to 5)
var heavy: Array = []           # props the player pushes (station 6)
var machines: Array = []        # vending machines (station 7)
var kits: Array = []            # shelving kits (station 8)
var softs: Array = []           # soft bags (station 9)
var caps: Array = []            # soft caps (station 10, soft preset "cap")
var state: PsxSceneState        # deterioration of the Gym ([ and ] change it)
var state_label: Label


func _ready() -> void:
	PsxKit.environment(self)
	state = PsxSceneState.new()
	state.name = "SceneState"
	add_child(state)
	for i in STATION_NAMES.size():
		STATIONS.append([STATION_NAMES[i], Vector3((i % GRID_COLS) * CELL.x, 0, -(i / GRID_COLS) * CELL.y)])
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for s in STATIONS:
		var o: Vector3 = s[1]
		lo = lo.min(Vector2(o.x, o.z) + STATION_EXTENT.position)
		hi = hi.max(Vector2(o.x, o.z) + STATION_EXTENT.end)
	var size := maxf(hi.x - lo.x, hi.y - lo.y) + 2.0 * FLOOR_MARGIN
	var mid := (lo + hi) / 2.0
	PsxKit.ground(self, size, Vector3(mid.x, 0, mid.y))
	for a in PsxKit.assets():
		if a.get("vending", false):
			machines.append(a)
		elif str(a.get("kit")) == "gondola":
			kits.append(a)
		elif PsxKit.body_masses(a).max() <= PsxPlayer.CARRY_MAX:     # multi-body assets: each body carried on its own
			assets.append(a)
			match PsxKit.soft_preset(a):
				"bag":
					softs.append(a)
				"cap":
					caps.append(a)
		else:
			heavy.append(a)
	_reach(STATIONS[0][1])
	_pickup(STATIONS[1][1])
	_throw(STATIONS[2][1])
	_stack(STATIONS[3][1])
	_open(STATIONS[4][1])
	_push_adjust(STATIONS[5][1])
	_vending(STATIONS[6][1])
	_shelving(STATIONS[7][1])
	_soft_bags(STATIONS[8][1])
	_soft_cap(STATIONS[9][1])
	for s in STATIONS:
		PsxKit.label(self, String(s[0]), (s[1] as Vector3) + Vector3(-1.2, 2.9, -1.6), 40, PsxKit.ORANGE, false, 0.0, 3.0)
	player = PsxPlayer.new()
	add_child(player)
	_go(0)
	if "--psx-demo-open" in OS.get_cmdline_user_args():
		_demo_open.call_deferred()
	state_label = PsxKit.hud(self, "")
	state_label.position = Vector2(8, 1040)
	_show_state()
	PsxKit.hud(self, "GYM  |  1-9, 0 stations  |  E pick up / drop, Q open, left mouse throw, walk into heavy props to push, wheel raise / lower, shift+wheel turn  |  Tab hub")


func _asset(i: int) -> Dictionary:
	return assets[i % assets.size()] if not assets.is_empty() else {}


func _spawn(i: int, pos: Vector3) -> void:
	var a := _asset(i)
	if a.is_empty():
		return
	var p := PsxKit.prop(a, false, PsxKit.variant_at(a, i / maxi(1, assets.size())))
	add_child(p)
	p.position = pos


func _go(i: int) -> void:
	player.teleport((STATIONS[i][1] as Vector3) + Vector3(0, 0, 2.2))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0].find(event.physical_keycode)
		if i >= 0:
			_go(i)
		elif event.physical_keycode == KEY_BRACKETLEFT or event.physical_keycode == KEY_BRACKETRIGHT:
			var step := 0.1 if event.physical_keycode == KEY_BRACKETRIGHT else -0.1
			state.deterioration = snappedf(state.deterioration + step, 0.1)
			_show_state()


func _show_state() -> void:
	state_label.text = "Deterioration %.1f  ([ / ] to change)   presets: res://psx/presets/ (edit and save in the editor, live)" % state.deterioration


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
	# 0.3 m apart (x and z): room for a multi-body asset (a shoe pair is about 0.25 x 0.29 m)
	PsxKit.box(self, Vector3(1.0, 0.9, 0.7), o + Vector3(-1.2, 0.45, 0.6), Color(0.42, 0.4, 0.38))
	for i in 6:
		_spawn(i, o + Vector3(-1.5 + (i % 3) * 0.3, 0.92, 0.42 + (i / 3) * 0.36))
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
		var p := PsxKit.prop(a, false, PsxKit.variant_at(a, i))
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


# 7: vending machines. Buttons under each shelf (Q) drop a can into the tray; each lane runs out.
# B breaks the glass; then the cans in the lanes can be taken by hand (E).
func _vending(o: Vector3) -> void:
	if machines.is_empty():
		PsxKit.label(self, "No vending machine in the pack yet.", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	# One machine for each look (the plain cabinet and each skin), side by side, up to 3.
	var n := 0
	var placed: Array[PsxVending] = []
	for a in machines:
		var looks: Array = ["plain"]
		if a.get("skins") is Dictionary:
			looks += (a["skins"] as Dictionary).keys()
		for look in looks:
			if n >= 3:
				break
			var p := PsxKit.prop(a, true, "" if look == "plain" else String(look))
			(p as PsxVending).stock_seed = 7 + n
			add_child(p)
			p.position = o + Vector3(-1.5 + n * 1.5, 0.0, -1.6)
			placed.append(p as PsxVending)
			n += 1
	# Restore glass: the shards leave the floor and the panes come back (the stock stays as it is).
	var restore_all := func() -> void:
		for m in placed:
			if is_instance_valid(m):
				m.restore_glass()
	var restore := PsxButton.make("Restore glass", restore_all, Color(0.2, 0.55, 0.85))
	add_child(restore)
	restore.position = o + Vector3(2.9, 0.0, -0.4)
	PsxKit.label(self, "Aim at a button under a shelf: Q buys that can (the lane runs out).\nPick it up from the tray with E. B breaks the glass: take the cans by hand.\nThe shards stay on the floor; the blue button restores the glass.",
		o + Vector3(-1.6, 2.3, -0.4), 18, PsxKit.SIGN, false, 0.0, 3.0)


# 8: shelving from the gondola kit: a 2-bay island with end caps (one peg bay) and a 2-bay wall unit,
# stocked with cans and bags (E takes one; aim at one to see its price). A PsxStoreArea around the station
# (default preset, res://psx/presets/stock_physics.tres) shows how a store area sets how easily the frozen stock
# wakes: throw a can at the shelves, push a held can into them or walk into them. Its layout is left empty, so
# the shelves use the default res://psx/presets/store_layout.tres (5 facings per bay, 1 family bag, fill 0.5;
# edit it while the Gym runs and the shelves restock).
func _shelving(o: Vector3) -> void:
	if kits.is_empty():
		PsxKit.label(self, "No shelving kit in the pack yet.", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	var a: Dictionary = kits[0]
	# the runs are centred on the station from the kit's own sizes (bay_width, end caps; 0.60 m bays in 1.19)
	var asm := PsxGondola.assembly_of(a)
	var isl := PsxGondola.run_span(asm, 2, 2)
	var wal := PsxGondola.run_span(asm, 2, 0)
	# placed before add_child: the frozen stock is kinematic, and moving it after the build would sweep it
	var island := PsxKit.gondola(a, {"bays": 2, "double_sided": true, "end_caps": 2, "peg_bays": PackedInt32Array([1]), "stock_seed": 11})
	island.position = o + Vector3(-(isl.x + isl.y) / 2.0, 0, -2.6)
	add_child(island)
	var wall := PsxKit.gondola(a, {"bays": 2, "double_sided": false, "stock_seed": 12})
	wall.position = o + Vector3((wal.x + wal.y) / 2.0, 0, -5.6)       # turned 180 deg: its run goes to -x
	wall.rotation_degrees = Vector3(0, 180, 0)
	add_child(wall)
	# the store area: a box around both units with a 1.2 m aisle each side (its preset empty = the default
	# stock_physics.tres; its layout empty = the default store_layout.tres); a thin outline on the floor shows it
	var area := PsxStoreArea.new()
	area.name = "StoreArea"
	area.size = Vector3(maxf(isl.y - isl.x, wal.y - wal.x) + 2.4, 3.0, 5.4)
	area.position = o + Vector3(0, 1.5, -4.0)
	add_child(area)
	var outline := Color(0.3, 0.75, 0.95)
	for e in [[Vector3(area.size.x, 0.004, 0.03), Vector3(0, 0, -area.size.z / 2.0)], [Vector3(area.size.x, 0.004, 0.03), Vector3(0, 0, area.size.z / 2.0)],
			[Vector3(0.03, 0.004, area.size.z), Vector3(-area.size.x / 2.0, 0, 0)], [Vector3(0.03, 0.004, area.size.z), Vector3(area.size.x / 2.0, 0, 0)]]:
		PsxKit.box(self, e[0], o + Vector3(0, 0.003, -4.0) + e[1], outline, false)
	PsxKit.label(self, "Shelving kit: island (2 bays, end caps, a peg bay) and a wall unit.\nTake a can with E; aim at one to see its price. PsxKit.gondola(asset, {bays, double_sided, end_caps, peg_bays, ...}).\nStore area (blue outline, PsxStoreArea): the stock stays frozen until a prop, a woken item or you hit it\nfaster than its preset (stock_physics.tres: 0.5 m/s). Throw a can at the shelves or walk into them.\nFacings and fill: store_layout.tres (PsxStoreLayout; a store area can have its own).",
		o + Vector3(-1.8, 2.3, -0.6), 18, PsxKit.SIGN, false, 0.0, 3.2)


# 9: soft bags (psx-pipeline 1.16). Bags rest as cheap rigid props; picked up (E) they turn into soft bodies
# that dangle from the hand, flop when thrown (left mouse) and settle where they land. A 1 m ledge to knock
# them off, every brand and size on the floor, and a peg-hook bay of small bags.
func _soft_bags(o: Vector3) -> void:
	if softs.is_empty():
		PsxKit.label(self, "No soft bags in the pack yet.", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	var ledge := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(2.4, 1.0, 0.6); cs.shape = bx
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.35, 0.33, 0.30); mi.material_override = mat
	ledge.add_child(cs); ledge.add_child(mi); add_child(ledge)
	ledge.position = o + Vector3(-1.5, 0.5, -3.0)
	var x := 0
	for a in softs:
		for v in PsxKit.variant_names(a):
			var on_ledge := PsxKit.prop(a, false, String(v))
			add_child(on_ledge)
			on_ledge.position = o + Vector3(-2.5 + x * 0.27, 1.0, -3.0)
			var floor_bag := PsxKit.prop(a, false, String(v))
			add_child(floor_bag)
			floor_bag.position = o + Vector3(-2.5 + x * 0.32, 0.0, -1.2)
			x += 1
	if not kits.is_empty():
		var bay := PsxKit.gondola(kits[0], {"bays": 1, "double_sided": false, "peg_bays": PackedInt32Array([0]), "stock_seed": 21})
		bay.position = o + Vector3(1.4, 0, -4.2)
		add_child(bay)
	PsxKit.label(self, "Soft bags: E picks one up (it dangles from your hand), left mouse throws it.\nKnock the bags off the ledge. Resting bags cost no physics; only moved ones simulate.",
		o + Vector3(-1.8, 2.3, -0.6), 18, PsxKit.SIGN, false, 0.0, 3.2)


# 10: soft caps (PsxSoftCap, soft preset "cap"). Left: a cap on the floor and a button that drops a 2 kg box on
# it (the crown squashes and the box sinks with it; stand on the cap: full squash). Right: a cap and a wall; the
# button launches the cap at the wall at 9 m/s (faster than crush_min_speed 6.5 m/s: a lasting crush that adds up
# over hits). Pick the crushed cap up (E): it pops out. The player's own throw (about 4 m/s) only dents.
func _soft_cap(o: Vector3) -> void:
	if caps.is_empty():
		PsxKit.label(self, "No soft caps in the pack yet.", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	var a: Dictionary = caps[0]
	# squash demo
	var spot := o + Vector3(-1.4, 0.0, -1.6)
	var squash_cap := PsxKit.prop(a)
	add_child(squash_cap)
	squash_cap.position = spot
	PsxKit.box(self, Vector3(0.5, 0.005, 0.5), spot + Vector3(0, 0.002, 0.05), PsxKit.GREEN.darkened(0.4), false)
	var crate: Array = [null]
	var drop_box := func() -> void:
		if crate[0] != null and is_instance_valid(crate[0]) and crate[0] != player.held:
			crate[0].queue_free()
		var rb := RigidBody3D.new()
		rb.name = "Box2kg"
		rb.mass = 2.0
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.16, 0.12, 0.16); cs.shape = bs
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size; mi.mesh = bm
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.55, 0.42, 0.25)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		mi.material_override = mat
		rb.add_child(cs); rb.add_child(mi)
		add_child(rb)
		var at: Vector3 = squash_cap.global_position if is_instance_valid(squash_cap) else spot
		rb.global_position = at + Vector3(0, 0.45, 0.0)
		crate[0] = rb
	var b1 := PsxButton.make("Drop a 2 kg box", drop_box, Color(0.2, 0.55, 0.85))
	add_child(b1)
	b1.position = o + Vector3(-2.6, 0.0, -0.9)
	# crush demo
	var wall_x := 2.9
	PsxKit.box(self, Vector3(0.2, 1.2, 2.0), o + Vector3(wall_x + 0.1, 0.6, -1.6), Color(0.42, 0.4, 0.38))
	var crush_cap := PsxKit.prop(a) as PsxSoftCap
	add_child(crush_cap)
	crush_cap.position = o + Vector3(1.2, 0.0, -1.6)
	var launch := func() -> void:
		if not is_instance_valid(crush_cap) or crush_cap == player.held:
			return
		crush_cap.freeze = false
		crush_cap.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), o + Vector3(wall_x - 1.0, 0.45, -1.6))
		crush_cap.angular_velocity = Vector3.ZERO
		crush_cap.launch(Vector3(9.0, 0.0, 0.0))
	var b2 := PsxButton.make("Launch the cap at the wall (9 m/s)", launch)
	add_child(b2)
	b2.position = o + Vector3(0.6, 0.0, -0.6)
	PsxKit.label(self, "Soft cap (PsxSoftCap, soft_cap.tres): only the crown deforms.\nLeft: Q on the blue button drops a 2 kg box: the crown squashes (40 %) and the box sinks with it.\nStand on the cap: full squash. Right: Q launches the cap at the wall at 9 m/s: a lasting crush\n(only above 6.5 m/s, adds up). Pick it up (E): it pops out. Your throw (4 m/s) only dents.",
		o + Vector3(-1.8, 2.3, -0.6), 18, PsxKit.SIGN, false, 0.0, 3.4)


## Demo for screenshots: godot --path <project> res://gym/gym.tscn -- --psx-demo-open
## The player aims at a bottle at station 5. After 1 s the bottle opens.
func _demo_open() -> void:
	var o: Vector3 = STATIONS[4][1]
	player.teleport(o + Vector3(-0.45, 0, 0.35), 0.0, -33.0)
	await get_tree().create_timer(1.0).timeout
	var target := player.hovered
	if target is PsxProp:
		(target as PsxProp).open_part()
