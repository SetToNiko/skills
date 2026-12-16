extends Node3D
## Gym of the asset pack (psx-pipeline): how the player handles the props.
## Colour code: green = easy, orange = possible, red = not possible.
## Stations (keys 1 to 6 teleport): 1 reach heights, 2 pickup distance, 3 throw lane, 4 stacking table,
## 5 open the bottle (PsxProp.open_part), 6 push and adjust (heavy props: push, lifts, swivels, casters).
## Stations 1 to 5 use the props that the player can carry (mass <= PsxPlayer.CARRY_MAX); station 6 the heavier ones.
## A multi-body asset (psx_body = "separate", a pair of shoes) spawns as one unit whose bodies are each picked up,
## thrown and stacked on their own; it counts as carryable when its heaviest body is (PsxKit.body_masses).
## Station 3 also has impact targets (a shop window and a door leaf of the building kit, B or a thrown prop breaks them).
## Station 7: vending machines (PsxVending): buy with the buttons (Q), break the glass (B), take cans (E).
## Station 8: shelving (PsxGondola) inside a PsxStoreArea: frozen stock wakes when hit; aim at an item to see its price.
## Station 9: soft bags (PsxSoftBag). Station 10 (key 0): soft caps (PsxSoftCap): squash under a 2 kg box or the
## player, crush against a wall (a launcher: the player's throw is too slow to crush).
## Station 11 (key -): containers, water and boxes (batch 7b): a wall tap with a bucket under it and a bowl beside it
## (E on the tap: they fill, the water disc rises, the mass follows; tip them to pour), a second bucket to nest, cans
## to drop in a bucket (they ride along when it is carried by its bail), a stack of crushable boxes with a button that
## drops a full crate on it, a full keg rolling down a ramp (button: again) and an empty keg to carry and throw.
## Station 12 (key =): vehicles (batch 7c, PsxVehicle): the hand trolley with a full crate on its deck and more loads
## beside it (full crates, a full and an empty keg, a box) to load and push (E grabs the handle, E lets go; it rolls
## on; turn hard and the load slides off), a wall to stand a folded trolley against (Q folds the handle when the deck
## is empty, E then stands it on its end); the bicycle parked on its kickstand with a slalom course of cones (E on
## the stand toggles it, E grabs the bars: it stays upright and steers with you, E on the bell rings it; let go
## without the stand and it falls over) and a can in its basket.
## Station 13 (Backspace): physics QA (engine-dev run A): physics doors (the store-room pair unlocked, a sliding door, the
## fridge, the breaker lid: E drives a limited motor, closed doors latch and stop you, a full crate pushed into the swing
## stalls a door), crumple zones (a box stack with the crate button, cans to stand on, the empty keg to hit with B, a
## reset button), the full bucket on its bail joints, and a board with the last game events (PsxEvents).
## Player metrics: height 1.75 m, eye height 1.6 m, pickup reach 2.2 m (PsxPlayer; live in res://psx/presets/player.tres).

const STATION_NAMES := ["1  REACH HEIGHTS", "2  PICKUP DISTANCE", "3  THROW LANE", "4  STACKING TABLE",
	"5  OPEN THE BOTTLE", "6  PUSH AND ADJUST", "7  VENDING", "8  SHELVING", "9  SOFT BAGS", "10  SOFT CAP", "11  CONTAINERS, WATER, BOXES", "12  VEHICLES", "13  PHYSICS QA"]
## Stations in a grid: GRID_COLS per row, each in a CELL (x, z) metres. The throw lane needs ~11 m of depth.
const GRID_COLS := 3
const CELL := Vector2(10.0, 14.0)
## What one station uses around its origin (x min/max, z min/max): the throw lane reaches z -11,
## the player starts at z +2.2. The floor (PsxKit.auto_floor) covers every station and what is placed plus FLOOR_MARGIN.
const STATION_EXTENT := Rect2(-4.5, -11.5, 9.0, 15.5)
const FLOOR_MARGIN := 2.0
var STATIONS: Array = []    # [name, origin], made from STATION_NAMES and the grid

var player: PsxPlayer
var assets: Array = []          # props the player can carry (stations 1 to 5)
var heavy: Array = []           # props the player pushes (station 6)
var machines: Array = []        # vending machines (station 7)
var kits: Array = []            # shelving kits (station 8)
var softs: Array = []           # soft bags (station 9)
var caps: Array = []            # soft caps (station 10, soft preset "cap")
var vehicles: Array = []        # grab-and-push vehicles (station 12: psx_vehicle, the trolley and the bike)
var state: PsxSceneState        # deterioration of the Gym ([ and ] change it)
var state_label: Label


func _ready() -> void:
	PsxKit.environment(self)
	state = PsxSceneState.new()
	state.name = "SceneState"
	state.look_only_stock = true       # the stock model (physics QA run B): shelf stock and crate bottles look-only
	add_child(state)
	for i in STATION_NAMES.size():
		STATIONS.append([STATION_NAMES[i], Vector3((i % GRID_COLS) * CELL.x, 0, -(i / GRID_COLS) * CELL.y)])
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for s in STATIONS:
		var o: Vector3 = s[1]
		lo = lo.min(Vector2(o.x, o.z) + STATION_EXTENT.position)
		hi = hi.max(Vector2(o.x, o.z) + STATION_EXTENT.end)
	for a in PsxKit.assets():
		if a.get("vending", false):
			machines.append(a)
		elif str(a.get("kit")) == "gondola":
			kits.append(a)
		elif str(a.get("kit")) == "building":
			continue                     # a building kit (PsxBuilding, Zoo) is not a prop to carry or push
		elif PsxKit.is_pole(a):
			continue                     # a pole kit (PsxPole modules, Zoo) is not a prop to carry or push
		elif PsxKit.is_fixture(a):
			continue                     # a fixture (static PsxFixture, Zoo) is not a prop to carry or push
		elif PsxKit.is_vehicle(a):
			vehicles.append(a)           # grabbed and pushed by its grip (PsxVehicle): station 12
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
	_containers(STATIONS[10][1])
	_vehicles(STATIONS[11][1])
	_physics_qa(STATIONS[12][1])
	for s in STATIONS:
		PsxKit.label(self, String(s[0]), (s[1] as Vector3) + Vector3(-1.2, 2.9, -1.6), 40, PsxKit.ORANGE, false, 0.0, 3.0)
	# the walkable floor fits every station and what was placed (physics QA A6 / Q8): kerbs, invisible walls; one
	# reflection probe per station (A4 / Q5)
	PsxKit.auto_floor(self, PsxKit.content_rect(self).merge(Rect2(lo, hi - lo)), FLOOR_MARGIN)
	for s in STATIONS:
		var so: Vector3 = s[1]
		PsxKit.reflection_probe(self, so + Vector3(0, 3.0, STATION_EXTENT.get_center().y), Vector3(CELL.x, 6.0, CELL.y))
	player = PsxPlayer.new()
	add_child(player)
	_go(0)
	if "--psx-demo-open" in OS.get_cmdline_user_args():
		_demo_open.call_deferred()
	state_label = PsxKit.hud(self, "")
	state_label.position = Vector2(8, 1040)
	_show_state()
	PsxKit.hud(self, "GYM  |  1-9, 0, -, =, Backspace stations  |  E pick up / drop / grab a vehicle, Q open, left mouse throw, walk into heavy props to push, wheel raise / lower, shift+wheel turn  |  Tab hub")


var event_board: Label3D


## The event board of station 13: the last 10 game events.
func _on_event(n: StringName, src: Node, d: Dictionary) -> void:
	if not is_instance_valid(event_board) or n == &"struck" or n == &"impacted" and not bool(d.get("used", false)):
		return
	var lines := event_board.text.split("\n")
	lines.append("%s  %s  %s" % [n, src.name if is_instance_valid(src) else "-", str(d).left(70)])
	while lines.size() > 10:
		lines.remove_at(0)
	event_board.text = "\n".join(lines)


func _asset(i: int) -> Dictionary:
	return assets[i % assets.size()] if not assets.is_empty() else {}


func _spawn(i: int, pos: Vector3) -> void:
	var a := _asset(i)
	if a.is_empty():
		return
	var ve := PsxKit.variant_entry_at(a, i / maxi(1, assets.size()))
	var p := PsxKit.prop(a, false, ve[0], ve[1])
	add_child(p)
	p.position = pos


func _go(i: int) -> void:
	player.teleport((STATIONS[i][1] as Vector3) + Vector3(0, 0, 2.2))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var i := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL, KEY_BACKSPACE].find(event.physical_keycode)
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
		PsxKit.box(self, Vector3(0.04, 2.4, 0.4), o + Vector3(side, 1.2, -1.0), Color(0.35, 0.33, 0.3), true, "gym_rack_upright")
	var i := 0
	for b in boards:
		var h := float(b[0])
		PsxKit.box(self, Vector3(1.6, 0.04, 0.4), o + Vector3(0, h - 0.02, -1.0), (b[1] as Color).darkened(0.35), true, "gym_board_tint")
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
	PsxKit.box(self, Vector3(1.0, 0.9, 0.7), o + Vector3(-1.2, 0.45, 0.6), Color(0.42, 0.4, 0.38), true, "tpl_stand_metal_64")
	for i in 6:
		_spawn(i, o + Vector3(-1.5 + (i % 3) * 0.3, 0.92, 0.42 + (i / 3) * 0.36))
	PsxKit.label(self, "Pick up (E), aim, throw (left mouse).\nClick: %.1f m/s, hold %.1f s: %.1f m/s." % [PsxPlayer.THROW, PsxPlayer.CHARGE_TIME, PsxPlayer.THROW_MAX], o + Vector3(-1.6, 1.6, 0.6), 18, PsxKit.SIGN, false, 0.0, 2.5)
	_impact_targets.call_deferred(o)       # after the other stations (keeps their body order)


## Station 3, right of the lane: impact targets (PsxImpact, S1): a shop window (float_pane) and a sliding door leaf
## (tempered) from the building kit, 4 m out. Throw at them or press B (a synthetic 1000 J hit); the blue button
## restores the glass. Skipped when the pack has no building_openings.
func _impact_targets(o: Vector3) -> void:
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_ShopWindow_100") == null or k.get("pieces", {}).get("Kit_SlideDoor_100") == null:
		return
	var b := PsxBuilding.new()
	b.name = "ImpactTargets"
	b.position = o + Vector3(1.25, 0, -4.0)
	add_child(b)
	b.add_piece("Kit_ShopWindow_100", Transform3D(Basis(), Vector3(0, 0, 0)))
	var door := b.add_piece("Kit_SlideDoor_100", Transform3D(Basis(), Vector3(1.25, 0, 0)))
	if k["pieces"].get("Kit_DoorLeaf_100") != null:
		b.add_mounted("Kit_DoorLeaf_100", door)
	var restore := PsxButton.make("Restore glass", func() -> void: b.restore_glass(), Color(0.2, 0.55, 0.85))
	add_child(restore)
	restore.position = o + Vector3(1.0, 0.0, -2.4)
	# real bottles (one per variant) and crates (one full per form, one empty to throw) beside the targets
	var x := 0
	for a in PsxKit.assets():
		if PsxKit.is_crate(a):
			var forms := {}
			var raw = a.get("variants")
			for v in (raw if raw is Array else []):
				if v is Dictionary and not forms.has(String(v.get("mesh", ""))):
					forms[String(v.get("mesh", ""))] = String(v.get("name", ""))
			for f in forms:
				var c := PsxKit.prop(a, false, forms[f], String(f))
				add_child(c)
				c.position = o + Vector3(2.0 + x * 0.6, 0.0, -1.4)
				x += 1
			var empty := PsxKit.prop(a, false, "", "") as PsxCrate
			if empty != null:
				empty.fill = 0
				add_child(empty)
				empty.position = o + Vector3(2.0 + x * 0.6, 0.0, -1.4)
				x += 1
	var y := 0
	for a in PsxKit.assets():
		if PsxKit.family_name(a) == "bottle":
			var raw = a.get("variants")
			for vi in (raw as Array).size() if raw is Array else 0:
				var ve := PsxKit.variant_entry_at(a, vi)
				var bp := PsxKit.prop(a, false, ve[0], ve[1])
				add_child(bp)
				bp.position = o + Vector3(1.2 + y * 0.2, 0.0, -0.9)
				y += 1
	var st := PsxImpact.settings()
	PsxKit.label(self, "Impact targets: shop window (float_pane %.0f J), door leaf (tempered %.0f J).\nThrow a prop at them or press B (%.0f J). Energy = 1/2 m v^2 along the normal." % [st.break_energy("float_pane"), st.break_energy("tempered"), st.f("synthetic_energy")],
		o + Vector3(1.25, 2.6, -3.9), 16, PsxKit.SIGN, false, 0.0, 3.0)


# 4: a table at counter height with props to stack.
func _stack(o: Vector3) -> void:
	PsxKit.box(self, Vector3(1.4, 0.9, 0.7), o + Vector3(0, 0.45, -0.6), Color(0.42, 0.4, 0.38), true, "tpl_stand_metal_64")
	for i in 8:
		_spawn(i, o + Vector3(-0.55 + (i % 4) * 0.3, 0.92, -0.75 + (i / 4) * 0.3))
	PsxKit.label(self, "Stack the props. Do they stand, slide or roll?\nThe collision shapes come from the glTF extras.", o + Vector3(-0.9, 1.7, -0.6), 18, PsxKit.SIGN, false, 0.0, 2.5)


# 5: props with moving parts on a table. Aim and press Q: open_part twists the cap off.
func _open(o: Vector3) -> void:
	PsxKit.box(self, Vector3(1.4, 0.9, 0.7), o + Vector3(0, 0.45, -0.6), Color(0.42, 0.4, 0.38), true, "tpl_stand_metal_64")
	var n := 0
	for i in assets.size() * 4:
		var a: Dictionary = assets[i % assets.size()]
		if n >= 4:
			break
		var ve := PsxKit.variant_entry_at(a, i)
		var p := PsxKit.prop(a, false, ve[0], ve[1])
		add_child(p)
		p.position = o + Vector3(-0.45 + n * 0.3, 0.9, -0.6)
		n += 1
	PsxKit.label(self, "Aim at a bottle and press Q: the cap twists off and falls.\nPick up the loose cap with E. PsxProp.open_part() reads psx_interact\n(detach, hinge, slide) from the glTF extras.", o + Vector3(-1.2, 1.75, -0.6), 18, PsxKit.SIGN, false, 0.0, 2.6)


# 6: an open floor with low kerbs and the heavy props (chairs, carts). Walk into one to push it: casters
# roll and turn to trail. Aim at it: mouse wheel (or X / Z) raises and lowers a lift, Shift + wheel (or C)
# turns a swivel. Floor marks every 0.5 m show how far it rolls; a ruler shows the lift height.
func _push_adjust(o: Vector3) -> void:
	var w := 7.0
	PsxKit.box(self, Vector3(w, 0.004, w), o + Vector3(0, 0.002, -2.0), Color(0.3, 0.32, 0.34), false, "gym_floor_rubber")
	for side in [-1.0, 1.0]:
		PsxKit.box(self, Vector3(w, 0.12, 0.15), o + Vector3(0, 0.06, -2.0 + side * w / 2.0), PsxKit.ORANGE.darkened(0.3), true, "tpl_kerb_concrete_64x16", true)
		PsxKit.box(self, Vector3(0.15, 0.12, w), o + Vector3(side * w / 2.0, 0.06, -2.0), PsxKit.ORANGE.darkened(0.3), true, "tpl_kerb_concrete_64x16", true)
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
	mi.material_override = PsxKit.surface_material("gym_concrete_cast")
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
		mi.material_override = PsxKit.surface_material("gym_cardboard")
		rb.add_child(cs); rb.add_child(mi)
		add_child(rb)
		var at: Vector3 = squash_cap.global_position if is_instance_valid(squash_cap) else spot
		# low over the crown (it settles on it instead of bouncing off the dome: the demo was fragile from 0.45 m)
		var crown := (squash_cap as PsxSoftCap).crown_height() if is_instance_valid(squash_cap) else 0.15
		rb.global_position = at + Vector3(0, crown + 0.09, 0.0)
		crate[0] = rb
	var b1 := PsxButton.make("Drop a 2 kg box", drop_box, Color(0.2, 0.55, 0.85))
	add_child(b1)
	b1.position = o + Vector3(-2.6, 0.0, -0.9)
	# crush demo
	var wall_x := 2.9
	PsxKit.box(self, Vector3(0.2, 1.2, 2.0), o + Vector3(wall_x + 0.1, 0.6, -1.6), Color(0.42, 0.4, 0.38), true, "gym_block_wall")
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


# 11: containers, water and boxes (batch 7b). Left: a wall with the services tap (0.6 m), a bucket under its spout and
# the pot and bowl beside it; E on the tap fills what stands under it (water_flow, building preset), tip a container
# past its spill angle to pour. A second bucket nests in the first; cans ride in a bucket carried by its bail.
# Middle: a stack of empty cardboard boxes and a button that drops a full crate on it (lasting crush: the stack gets
# lower), loose boxes to throw (a hard throw dents). Right: a full keg rolling down a ramp (button: again) and an
# empty keg to pick up and throw.
func _containers(o: Vector3) -> void:
	var bucket_a := PsxKit.asset("plastic_bucket")
	var pot_a := PsxKit.asset("pot_and_bowl")
	var box_a := PsxKit.asset("cardboard_box")
	var keg_a := PsxKit.asset("beer_keg")
	if bucket_a.is_empty() and box_a.is_empty() and keg_a.is_empty() and pot_a.is_empty():
		PsxKit.label(self, "No containers, boxes or kegs in the pack yet.", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	# the tap on a wall (building_services): its spout 0.145 m out of the wall face at z -3.0, x -2.25
	var spout := o + Vector3(-2.25, 0, -3.0 + 0.145)
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_Tap") != null and k.get("pieces", {}).get("Kit_WallG_200") != null:
		var b := PsxBuilding.new()
		b.name = "TapWall"
		b.position = o + Vector3(-3.0, 0, -3.0)
		add_child(b)
		b.add_piece("Kit_WallG_200", Transform3D(Basis(), Vector3.ZERO))
		var tp := b.add_piece("Kit_Tap", Transform3D(Basis(), Vector3(0.75, 0.6, 0)))
		tp.grid_offset = Vector3(0, 0.1, 0)
	else:
		PsxKit.label(self, "(no building_services tap in the pack: fill with code, PsxContainer.add_water)", spout + Vector3(0, 1.0, 0), 14, PsxKit.RED, false, 0.0, 2.0)
	if not bucket_a.is_empty():
		var bk := PsxKit.prop(bucket_a)
		bk.name = "BucketUnderTap"
		add_child(bk)
		bk.position = spout
		var bk2 := PsxKit.prop(bucket_a)
		bk2.name = "BucketToNest"
		add_child(bk2)
		bk2.position = o + Vector3(-1.0, 0, -2.0)
		var can_a := PsxKit.asset("soda_can_330")
		for ci in (3 if not can_a.is_empty() else 0):
			var c := PsxKit.prop(can_a, false, PsxKit.variant_at(can_a, ci))
			add_child(c)
			c.position = o + Vector3(-1.6 + ci * 0.12, 0, -1.4)
	if not pot_a.is_empty():
		var pb := PsxKit.prop(pot_a)           # the bowl body stands 0.4 m right of the pot (GLB layout)
		pb.name = "PotAndBowl"
		add_child(pb)
		pb.position = spout + Vector3(0.45, 0, 0.35)
	# crushable boxes: three empties stacked, a full crate dropped on them by the button; loose ones to throw
	var stack_at := o + Vector3(0.3, 0, -2.4)
	var stack: Array[PsxProp] = []
	if not box_a.is_empty():
		for bi in 3:
			var bx := PsxKit.prop(box_a, false, PsxKit.variant_at(box_a, bi), "Box_Large")
			bx.name = "StackBox%d" % bi
			add_child(bx)
			bx.position = stack_at + Vector3(0, bi * 0.4 + 0.002, 0)
			stack.append(bx)
		for bi in 3:
			for fi in 2:
				var lb := PsxKit.prop(box_a, false, PsxKit.variant_at(box_a, bi), "Box_Small" if fi == 0 else "Box_Medium")
				add_child(lb)
				lb.position = o + Vector3(-0.4 + bi * 0.5, 0, -0.9 - fi * 0.45)
	var crate_a := {}
	for a in PsxKit.assets():
		if PsxKit.is_crate(a):
			crate_a = a
	if not crate_a.is_empty() and not box_a.is_empty():
		var dropped: Array = [null]
		var drop_crate := func() -> void:
			if dropped[0] != null and is_instance_valid(dropped[0]):
				for bb in (dropped[0] as PsxCrate).bottles():
					bb.queue_free()
				dropped[0].queue_free()
			var c := PsxKit.prop(crate_a, false, "", "Crate_TallBeer") as PsxCrate
			var top := stack_at.y
			for sb in stack:                                 # set down on the stack's top (dropped from higher it topples it)
				if is_instance_valid(sb):
					top = maxf(top, PsxPlayer.body_aabb(sb).end.y)      # its collision top (crumpled boxes are lower)
			c.position = Vector3(stack_at.x, top + 0.02, stack_at.z)   # before add_child: its bottles fill at the end of the frame
			add_child(c)
			dropped[0] = c
		var b1 := PsxButton.make("Full crate onto the boxes", drop_crate, Color(0.2, 0.55, 0.85))
		add_child(b1)
		b1.position = o + Vector3(1.3, 0, -1.2)
	# the keg: a full one rolls down a ramp (button: again), an empty one to carry
	if not keg_a.is_empty():
		var ramp := StaticBody3D.new()
		ramp.name = "KegRamp"
		var rcs := CollisionShape3D.new(); var rbs := BoxShape3D.new(); rbs.size = Vector3(2.0, 0.06, 0.8); rcs.shape = rbs
		var rmi := MeshInstance3D.new()
		rmi.name = "RampPlate"
		rmi.mesh = PsxKit.relief_mesh("gym_ramp_plate", rbs.size)      # material relief: the tread ribs (collision: the box)
		if rmi.mesh == null:
			var rbm := BoxMesh.new(); rbm.size = rbs.size; rmi.mesh = rbm
			rmi.material_override = PsxKit.surface_material("gym_ramp_plate")
		ramp.add_child(rcs); ramp.add_child(rmi)
		add_child(ramp)
		ramp.global_transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(10.0)), o + Vector3(2.6, 0.18, -3.2))
		PsxKit.box(self, Vector3(0.15, 0.2, 1.2), o + Vector3(-0.4, 0.1, -3.2), PsxKit.ORANGE.darkened(0.3), true, "tpl_kerb_concrete_64x16", true)   # a kerb stops it
		var keg := PsxKit.prop(keg_a)
		keg.name = "RollingKeg"
		var top := o + Vector3(3.3, 0.5, -3.2)
		var place := func() -> void:
			if not is_instance_valid(keg) or (player != null and keg == player.held):
				return
			keg.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), top)     # on its side, axis along z
			keg.linear_velocity = Vector3.ZERO
			keg.angular_velocity = Vector3.ZERO
			keg.sleeping = false
		add_child(keg)
		place.call()
		var b2 := PsxButton.make("Roll the keg again", place)
		add_child(b2)
		b2.position = o + Vector3(3.2, 0, -1.6)
		var empty_keg := PsxKit.prop(keg_a)
		empty_keg.fill_state = 0
		empty_keg.name = "EmptyKeg"
		add_child(empty_keg)
		empty_keg.position = o + Vector3(2.2, 0, -1.3)
	var flow := 0.25
	var bp := PsxTuning.live(PsxBuilding.PRESET_PATH) as PsxBuildingPreset
	if bp != null:
		flow = bp.f("water_flow")
	PsxKit.label(self, "Containers (PsxContainer): E on the tap fills the bucket / bowl under it (%.2f L/s); the water rises and weighs.\nTip one past its spill angle (bucket 60, bowl 25 deg) to pour. E on a bucket carries it by its bail: it hangs and swings\n(up to %.0f kg). Cans in a bucket ride along; a bucket dropped onto another nests. Boxes (PsxCrush): the blue button puts a\nfull crate on the stack (a lasting crush: it stays lower); a hard throw dents a box. Full keg (14.5 kg): push it, it rolls on its\nside (the ramp); the empty one (4.5 kg) you can carry and throw." % [flow, (PsxTuning.live(PsxContainer.DEFAULT_PRESET) as PsxContainerPreset).f("carry_max")],
		o + Vector3(-1.9, 2.4, -0.6), 16, PsxKit.SIGN, false, 0.0, 3.8)


## Demo for screenshots: godot --path <project> res://gym/gym.tscn -- --psx-demo-open
## The player aims at a bottle at station 5. After 1 s the bottle opens.
func _demo_open() -> void:
	var o: Vector3 = STATIONS[4][1]
	player.teleport(o + Vector3(-0.45, 0, 0.35), 0.0, -33.0)
	await get_tree().create_timer(1.0).timeout
	var target := player.hovered
	if target is PsxProp:
		(target as PsxProp).open_part()


# 12: vehicles (PsxVehicle). The trolley (a full crate on the deck, more loads beside it, a wall to stand it against)
# and the bicycle (parked on its kickstand, a can in the basket) with a slalom course of cones.
func _vehicles(o: Vector3) -> void:
	if vehicles.is_empty():
		PsxKit.label(self, "No vehicles in the pack yet (glTF extra psx_vehicle).", o + Vector3(-1.0, 1.4, -1.5), 24, PsxKit.RED, false, 0.0, 2.5)
		return
	PsxKit.box(self, Vector3(8.0, 0.004, 11.0), o + Vector3(0, 0.002, -4.0), Color(0.3, 0.32, 0.34), false, "gym_floor_rubber")
	var trolleys: Array[PsxProp] = []
	var bikes: Array[PsxProp] = []
	var trolley_a := {}
	var n := 0
	for a in vehicles:
		var p := PsxKit.prop(a)
		add_child(p)
		match p.vehicle.kind:
			"trolley":
				trolley_a = a
				p.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), o + Vector3(-1.6, 0.01, -0.6))    # push dir -z
				trolleys.append(p)
			"bicycle":
				p.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), o + Vector3(2.2, 0.01, -0.4))
				bikes.append(p)
			_:
				p.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), o + Vector3(0.3 + n * 0.8, 0.01, -0.6))
				n += 1
	# the trolley: a full crate on its deck, loads beside it, a wall with a second trolley standing on its end
	if not trolleys.is_empty():
		var t := trolleys[0]
		var crate_a := {}
		for a in PsxKit.assets():
			if PsxKit.is_crate(a):
				crate_a = a
		var deck := t.global_transform * Vector3(0.1, t.vehicle.deck_top + 0.01, 0)
		if not crate_a.is_empty():
			for k in 3:
				var c := PsxKit.prop(crate_a)
				c.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), deck if k == 0 else o + Vector3(-3.2, 0.01, -0.4 - k * 0.6))   # before add_child (bottles)
				add_child(c)
		var keg_a := PsxKit.asset("beer_keg")
		if not keg_a.is_empty():
			for full in [true, false]:
				var keg := PsxKit.prop(keg_a)
				keg.fill_state = 1 if full else 0
				add_child(keg)
				keg.position = o + Vector3(-3.2 + (0.0 if full else -0.5), 0.0, -2.2)
		var box_a := PsxKit.asset("cardboard_box")
		if not box_a.is_empty():
			var bx := PsxKit.prop(box_a, false, PsxKit.variant_at(box_a, 0), "Box_Medium")
			add_child(bx)
			bx.position = o + Vector3(-3.2, 0.0, -2.9)
		PsxKit.box(self, Vector3(2.4, 1.5, 0.2), o + Vector3(-1.8, 0.75, -4.6), Color(0.55, 0.53, 0.5), true, "gym_block_wall")
		if trolleys.size() == 1:
			var t2 := PsxKit.prop(trolley_a)           # a second one, folded and standing on its end at the wall
			t2.name = "%s_stood" % trolley_a["name"]
			add_child(t2)
			t2.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), o + Vector3(-1.2, 0.01, -3.75))
			t2.vehicle.set_stood(true, true)
		PsxKit.label(self, "Hand trolley (%.0f kg, capacity %.0f kg): E on the handle grabs it, walk to push, E lets go (it rolls on).\nTurn hard at speed and the load slides off. Q folds the handle (empty deck only); folded, E stands it on its end\n(against the wall), E lays it down. Full crates and the full keg are too heavy to carry: push them, or load the\nempty keg and the box by hand." % [t.mass, t.vehicle.capacity_kg],
			o + Vector3(-3.9, 2.3, -0.3), 16, PsxKit.SIGN, false, 0.0, 3.6)
	# the bike: parked, a can in the basket, a slalom of cones ahead
	if not bikes.is_empty():
		var b := bikes[0]
		var can_a := PsxKit.asset("soda_can_330")
		if not can_a.is_empty() and b.container != null:
			var can := PsxKit.prop(can_a)
			add_child(can)
			can.global_position = b.global_transform * (b.container.inner.get_center() + Vector3(0, 0.02, 0))
		for k in 5:
			var side := 0.8 if k % 2 == 0 else -0.8
			PsxKit.box(self, Vector3(0.2, 0.35, 0.2), o + Vector3(2.2 + side, 0.175, -2.0 - k * 1.6), PsxKit.ORANGE)
		PsxKit.box(self, Vector3(1.2, 0.05, 0.3), o + Vector3(2.2, 0.025, -10.2), PsxKit.GREEN, false)
		PsxKit.label(self, "Bicycle (%.0f kg): parked on its kickstand (E on the stand toggles it). E on the bars grabs it:\nassisted balance keeps it up, the front steers with your turning; E on the bell rings it. Let go without the\nstand and it falls over. The basket carries what you put in it. Slalom the cones and turn at the green line." % b.mass,
			o + Vector3(0.6, 2.3, 0.4), 16, PsxKit.SIGN, false, 0.0, 3.4)



# 13 (Backspace): physics QA, engine-dev run A: physics doors, crumple zones, the bail carry, the event board.
func _physics_qa(o: Vector3) -> void:
	PsxKit.label(self, "Doors: E opens / closes (a motor; it stalls on you or a heavy crate). Closed doors latch.\nCrumple: stand on a can, B the keg, the button drops a crate on the boxes.\nBucket: E carries it by the bail (it swings).",
		o + Vector3(-1.2, 2.4, -1.6), 18, PsxKit.SIGN, false, 0.0, 4.0)
	var k := PsxBuilding.load_kit("")
	if k.get("pieces", {}).get("Kit_HingeDoor_125") != null:
		var b := PsxBuilding.new()
		b.name = "QaDoors"
		b.position = o + Vector3(-3.75, 0, -4.0)
		add_child(b)
		var door := b.add_piece("Kit_HingeDoor_125")
		b.add_mounted("Kit_PlankLeaf_0625", door, "left")
		var lr := b.add_mounted("Kit_PlankLeaf_0625", door, "right")
		door.locked = false                       # no padlock here
		lr.set_bar(170.0)                         # the hasp bar flipped: the leaves open
		for w in [["Kit_WallG_100", Vector3(-0.25, 0, -1.75), -90.0], ["Kit_WallG_050", Vector3(-0.25, 0, -0.75), -90.0],
				["Kit_WallG_100", Vector3(1.5, 0, -1.75), 90.0], ["Kit_WallG_050", Vector3(1.5, 0, -0.75), 90.0],
				["Kit_WallG_100", Vector3(1.5, 0, -1.75), 180.0], ["Kit_WallG_050", Vector3(0.5, 0, -1.75), 180.0], ["Kit_WallG_025", Vector3(0.0, 0, -1.75), 180.0]]:
			if k.get("pieces", {}).get(w[0]) != null:
				b.add_piece(w[0], Transform3D(Basis(Vector3.UP, deg_to_rad(w[2])), w[1]))
		if k.get("pieces", {}).get("Kit_SlideDoor_150") != null:
			var fr := b.add_piece("Kit_SlideDoor_150", Transform3D(Basis(), Vector3(3.0, 0, 0)))
			b.add_mounted("Kit_DoorLeaf_075", fr, "outer")
			b.add_mounted("Kit_DoorLeaf_075", fr, "inner")
		var ca := {}
		for a in PsxKit.assets():
			if PsxKit.is_crate(a):
				ca = a
		if not ca.is_empty():
			var c := PsxKit.prop(ca, false, "", "Crate_TallBeer")
			c.position = o + Vector3(-1.6, 0.002, -2.2)       # push it into the right leaf's swing
			add_child(c)
	for f in [["drinks_fridge", Vector3(2.2, 0, -4.2), 0.0], ["breaker_box", Vector3(3.6, 1.2, -4.5), 0.0]]:
		if not PsxKit.asset(f[0]).is_empty():
			var fx := PsxKit.fixture(PsxKit.asset(f[0]))
			fx.position = o + (f[1] as Vector3)
			add_child(fx)
	# crumple corner: a box stack and the crate button, cans to stand on, the empty keg (B), a reset button
	var box_a := PsxKit.asset("cardboard_box")
	var can_a := PsxKit.asset("soda_can_330")
	var keg_a := PsxKit.asset("beer_keg")
	var made: Array = []
	var stack_at := o + Vector3(1.6, 0, -1.6)
	var reset := func() -> void:
		for n in made:
			if is_instance_valid(n):
				if n is PsxCrate:
					for bb in (n as PsxCrate).bottles():
						bb.queue_free()
				n.queue_free()
		made.clear()
		if not box_a.is_empty():
			for bi in 3:
				var bx := PsxKit.prop(box_a, false, PsxKit.variant_at(box_a, bi), "Box_Large")
				bx.position = stack_at + Vector3(0, bi * 0.401 + 0.002, 0)
				add_child(bx)
				made.append(bx)
		if not can_a.is_empty():
			for ci in 5:
				var cn := PsxKit.prop(can_a, false, PsxKit.variant_at(can_a, ci))
				cn.position = o + Vector3(-0.6 + ci * 0.3, 0.002, -0.6)
				add_child(cn)
				made.append(cn)
		if not keg_a.is_empty():
			var kg := PsxKit.prop(keg_a)
			kg.fill_state = 0
			kg.position = o + Vector3(2.8, 0.002, -0.6)
			add_child(kg)
			made.append(kg)
	reset.call()
	var b2 := PsxButton.make("New boxes, cans, keg", reset, Color(0.3, 0.6, 0.3))
	add_child(b2)
	b2.position = o + Vector3(3.2, 0, 0.4)
	var crate_a := {}
	for a in PsxKit.assets():
		if PsxKit.is_crate(a):
			crate_a = a
	if not crate_a.is_empty():
		var drop := func() -> void:
			var top := stack_at.y
			for n in made:
				if is_instance_valid(n) and n is PsxProp and (n as PsxProp).crumple != null and (n as PsxProp).crumple.profile == "box":
					top = maxf(top, PsxPlayer.body_aabb(n).end.y)
			var c := PsxKit.prop(crate_a, false, "", "Crate_TallBeer") as PsxCrate
			c.position = Vector3(stack_at.x, top + 0.02, stack_at.z)
			add_child(c)
			made.append(c)
		var b1 := PsxButton.make("Full crate onto the boxes", drop, Color(0.2, 0.55, 0.85))
		add_child(b1)
		b1.position = o + Vector3(2.4, 0, 0.4)
	# the full bucket, carried by its bail joints
	var bucket_a := PsxKit.asset("plastic_bucket")
	if not bucket_a.is_empty():
		var bk := PsxKit.prop(bucket_a)
		bk.name = "QaBucket"
		bk.position = o + Vector3(-2.6, 0.002, 0.2)
		add_child(bk)
		(func() -> void:
			if is_instance_valid(bk) and bk.container != null:
				bk.container.add_water(bk.container.capacity_l)).call_deferred()
	# the event board: the last game events (PsxEvents)
	event_board = PsxKit.label(self, "events", o + Vector3(-4.3, 1.6, -0.5), 16, PsxKit.GREEN, false, 90.0, 3.0)
	var bus := PsxEventBus.get_bus()
	if bus != null:
		bus.event.connect(_on_event)        # a method: the connection goes with the Gym (a lambda outlived it)
