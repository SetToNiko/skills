class_name PsxStock
extends RefCounted
## Stocked items (psx-pipeline 1.18): cans and soft bags that PsxGondola places frozen on its shelves, decks
## and peg hooks. Tagged with PsxProp.stock = true and a price (PsxProp.price, from PsxGondola._price_of at
## stock time) and a brand title. Only tagged stock wakes this way; vending lane cans and loose props do not.
## - A frozen stock item is a kinematic frozen body (FREEZE_MODE_KINEMATIC): Jolt reports contacts of a
##   kinematic body with a moving one, but never of a static frozen body. Frozen stock touching the static
##   shelf or other frozen stock makes no contacts, so a full shop costs nothing while nothing moves.
## - It wakes (freeze = false, an ordinary rigid body for good; Jolt puts it to sleep) when:
##   a thrown, falling or held prop hits it at least wake_speed_prop fast (body_entered, measured with the
##   contact's collider velocity, which is the speed before the hit), a woken stock item hits it at least
##   wake_speed_cascade fast (cascade along the shelf), a held prop is pushed into it (PsxPlayer checks the
##   held prop each frame: touching() with its commanded velocity), or the player walks into the shelving or
##   the stock at least wake_speed_player fast (PsxPlayer: bump(), the walking speed into the blocking surface;
##   the items within PLAYER_REACH of the player on that side wake).
## - The speeds come from a PsxStockPreset: the PsxStoreArea that contains the item at wake time, else the
##   default res://psx/presets/stock_physics.tres (live-reloaded).
## - Hover price: PsxProp.price_text() -> "Talkers  $1.20" (money(): currency from the project setting
##   psx/store/currency_symbol, default "$").

const DEFAULT_PRESET := "res://psx/presets/stock_physics.tres"
const CURRENCY_SETTING := "psx/store/currency_symbol"
## How far beyond the player's capsule (metres) a bump reaches: the shelf lip stops the capsule a few
## centimetres in front of the front row.
const PLAYER_REACH := 0.1
## Share of the walking speed (toward the item) that a bump gives a woken item.
const PLAYER_KNOCK := 0.3

static var _fallback: PsxStockPreset


## Make a prop stock: frozen (kinematic), priced, reporting hits. Call after add_child (the prop is built).
static func tag(item: PsxProp, price: int, title: String) -> void:
	item.stock = true
	item.price = price
	item.price_title = title
	item.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	item.freeze = true
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.contact_monitor = true
	item.max_contacts_reported = maxi(item.max_contacts_reported, 4)
	item.body_entered.connect(func(other: Node) -> void: PsxStock._on_contact(item, other))


## Frozen stock that can still wake.
static func is_frozen_stock(n: Object) -> bool:
	return n is PsxProp and (n as PsxProp).stock and (n as PsxProp).freeze and is_instance_valid(n)


## The preset that rules an item at this world position: the first PsxStoreArea that contains it, else the default.
static func preset_for(world_pos: Vector3) -> PsxStockPreset:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for n in tree.get_nodes_in_group(PsxStoreArea.GROUP):
			var a := n as PsxStoreArea
			if a != null and a.stock_preset != null and a.contains(world_pos):
				return a.stock_preset
	var p := PsxTuning.live(DEFAULT_PRESET) as PsxStockPreset
	if p != null:
		return p
	if _fallback == null:
		_fallback = PsxStockPreset.new()
	return _fallback


## Wake a frozen stock item: an ordinary rigid body from now on, moving at vel. Safe inside physics callbacks.
static func wake(item: PsxProp, vel: Vector3) -> void:
	if not is_frozen_stock(item) or item.get_meta("psx_stock_waking", false):
		return
	item.set_meta("psx_stock_waking", true)
	PsxEventBus.send(&"stock_woken", item, {"item": item, "velocity": vel, "speed": vel.length()})
	item.set_deferred("freeze", false)
	item.set_deferred("linear_velocity", vel)
	if item.has_method("impact"):
		item.impact(vel)              # a soft bag dents and flaps


## A body touched a frozen stock item (body_entered). The relative speed is the collider's velocity at the
## contact as Jolt recorded it when the contact began (before the hit changed it).
static func _on_contact(item: PsxProp, other: Node) -> void:
	if not is_frozen_stock(item) or not (other is RigidBody3D):
		return
	var rb := other as RigidBody3D
	if rb.freeze:
		return
	var v := PsxStock.hit_velocity(item, rb)
	var p := preset_for(item.global_position)
	var woken := rb is PsxProp and (rb as PsxProp).stock
	var need := p.f("wake_speed_cascade") if woken else p.f("wake_speed_prop")
	if v.length() >= need:
		# a share of the hit by the masses (equal cans: half the speed)
		wake(item, v * rb.mass / (rb.mass + item.mass))


## The velocity of rb hitting the frozen body `item` (which must report contacts: contact_monitor and a
## kinematic freeze). body_entered may come after the solver changed rb's velocity, so the contact's collider
## velocity (recorded when the contact began) is used; rb's current velocity if that is larger.
static func hit_velocity(item: RigidBody3D, rb: RigidBody3D) -> Vector3:
	var v := rb.linear_velocity
	var ds := PhysicsServer3D.body_get_direct_state(item.get_rid())
	if ds == null:
		return v
	for i in ds.get_contact_count():
		if ds.get_contact_collider_id(i) == rb.get_instance_id():
			var cv := ds.get_contact_collider_velocity_at_position(i)
			if cv.length() > v.length():
				v = cv
	return v


## A held prop (moved by the player at vel) touching frozen stock wakes it when vel >= wake_speed_prop.
static func touching(held: RigidBody3D, vel: Vector3) -> void:
	if vel.length() < 0.05:
		return
	var space := held.get_world_3d().direct_space_state
	for ch in held.get_children():
		if not (ch is CollisionShape3D) or (ch as CollisionShape3D).shape == null:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = (ch as CollisionShape3D).shape
		q.transform = (ch as CollisionShape3D).global_transform
		q.margin = 0.01
		q.exclude = [held.get_rid()]
		for hit in space.intersect_shape(q, 16):
			var it = hit["collider"]
			if is_frozen_stock(it) and vel.length() >= preset_for((it as Node3D).global_position).f("wake_speed_prop"):
				wake(it as PsxProp, vel * held.mass / (held.mass + (it as PsxProp).mass))


## The player (a capsule of radius r and height h at feet position pos) tried to walk at vel (before
## move_and_slide) and was blocked by surfaces with these normals (its slide collisions after it). The speed
## into the most opposing surface, -vel . normal, is the bump speed: frozen stock within PLAYER_REACH of the
## capsule, on that side of it, wakes when the bump speed is at least wake_speed_player. Walking along a shelf
## is not blocked, so it wakes nothing. Returns the number of items woken.
static func bump(space: PhysicsDirectSpaceState3D, pos: Vector3, r: float, h: float, vel: Vector3, normals: Array[Vector3], exclude: Array[RID]) -> int:
	vel.y = 0.0
	var into := 0.0
	var n := Vector3.ZERO
	for nm in normals:
		var hn := Vector3(nm.x, 0, nm.z)
		if hn.length() < 0.5:
			continue                      # floors and ceilings
		hn = hn.normalized()
		if -vel.dot(hn) > into:
			into = -vel.dot(hn); n = hn
	if into < 0.05:
		return 0
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = r + PLAYER_REACH; cap.height = maxf(h, 2.0 * cap.radius)
	q.shape = cap
	q.transform = Transform3D(Basis(), pos + Vector3(0, h / 2.0, 0))
	q.exclude = exclude
	var woke := 0
	for hit in space.intersect_shape(q, 32):
		var it = hit["collider"]
		if not is_frozen_stock(it):
			continue
		var d := (it as Node3D).global_position - pos
		if d.dot(-n) <= 0.0:
			continue                      # behind the player, not on the side it bumped
		if into >= preset_for((it as Node3D).global_position).f("wake_speed_player"):
			wake(it as PsxProp, -n * into * PLAYER_KNOCK)
			woke += 1
	return woke


## The currency symbol (project setting psx/store/currency_symbol; registered with "$" if missing).
static func currency() -> String:
	if not ProjectSettings.has_setting(CURRENCY_SETTING):
		ProjectSettings.set_setting(CURRENCY_SETTING, "$")
		ProjectSettings.set_initial_value(CURRENCY_SETTING, "$")
	return String(ProjectSettings.get_setting(CURRENCY_SETTING, "$"))


## A stored price (an integer in cents) as text: 120 -> "$1.20".
static func money(cents: int) -> String:
	return "%s%d.%02d" % [currency(), cents / 100, absi(cents) % 100]


## The hover line of a priced item: "Talkers  $1.20".
static func price_line(title: String, cents: int) -> String:
	return "%s  %s" % [title, money(cents)]
