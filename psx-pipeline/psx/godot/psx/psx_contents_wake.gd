class_name PsxContentsWake
extends Node
## The container wake rule for REAL contents (physics QA run B, user rule "one wake-on-hit rule for every container";
## godot-behaviours "Container wake rule"). The twin of PsxLookStock's impact rule for containers whose contents are
## real props, frozen or asleep at rest: the vending lanes (frozen cans behind the glass), the counter baskets and
## other PsxHolders, PsxContainer props (bucket, bike basket) and the trolley deck. One component (Rule 2), added by
## the host with a `source` Callable that returns the contents (Array of RigidBody3D, frozen ones included).
## The rule (the same numbers and signals as PsxLookStock: PsxStockPreset disturb_energy / disturb_radius /
## disturb_radius_max / disturb_push, pristine / decrepit): a hit routed by PsxImpact to the host body (set_holder:
## the meta psx_look_stocks, asked on the hit body and its ancestors) with energy along the normal >= disturb_energy
## PROMOTES the contents within radius_for(E) of the hit point and the ones resting on them: a frozen body unfreezes,
## a sleeping one wakes, a captured one leaves its container, each pushed along the hitter's travel. Glass-fronted
## hosts (vending) protect the contents while the glass is intact: only an impact on the BODY over the threshold
## counts there (the glass box breaks first or stops the hitter).
## Events: stock_disturbed(point, energy, promoted), promoted(item, index) (index = -1), on this node and PsxEvents.
## API: disturb(point, energy, dir), promote_area(point, radius, push), promote_all(velocity), promote_one(body),
## threshold(), radius_for(e). Idle: no process.

signal promoted(item: PsxProp, index: int)
signal stock_disturbed(point: Vector3, energy: float, promoted: Array)

## Returns the contents (Array of RigidBody3D).
var source: Callable
## Called with each promoted body (the vending machine drops the can from its lane).
var on_promote: Callable
var holder: Node
var preset: PsxStockPreset


func _ready() -> void:
	if preset == null:
		preset = PsxTuning.live("res://psx/presets/stock_physics.tres") as PsxStockPreset
	PsxEventBus.forward(self)


## Add the rule to `host` (the body hits are routed to); `src` returns its contents.
static func attach(host: Node, src: Callable, promote_cb: Callable = Callable()) -> PsxContentsWake:
	for c in host.get_children(true):
		if c is PsxContentsWake:
			return c
	var w := PsxContentsWake.new()
	w.name = "ContentsWake"
	w.source = src
	w.on_promote = promote_cb
	host.add_child(w, false, Node.INTERNAL_MODE_BACK)
	w.set_holder(host)
	return w


func set_holder(n: Node) -> void:
	holder = n
	var arr: Array = n.get_meta("psx_look_stocks", [])
	if not arr.has(self):
		arr.append(self)
	n.set_meta("psx_look_stocks", arr)


func contents() -> Array:
	if not source.is_valid():
		return []
	var out: Array = []
	for b in source.call():
		if is_instance_valid(b) and b is RigidBody3D and b != holder:
			out.append(b)
	return out


func threshold() -> float:
	return (preset.f("disturb_energy") if preset != null else 4.0)


func radius_for(energy: float) -> float:
	var th := threshold()
	if energy < th:
		return 0.0
	var r0 := preset.f("disturb_radius") if preset != null else 0.15
	var rmax := preset.f("disturb_radius_max") if preset != null else 0.6
	return minf(r0 * sqrt(energy / th), rmax)


## Receiver (PsxImpact.hit through the holder's meta).
func take_impact(h: Dictionary) -> bool:
	return not disturb(h.get("point", Vector3.ZERO), float(h.get("energy", 0.0)), h.get("dir", Vector3.ZERO)).is_empty()


## The rule from code (the same path as a hit). Returns the promoted bodies (empty below the threshold).
func disturb(point: Vector3, energy: float, dir: Vector3 = Vector3.ZERO) -> Array:
	var r := radius_for(energy)
	if r <= 0.0:
		return []
	var push := (dir.normalized() if dir.length() > 0.001 else Vector3.ZERO) * (preset.f("disturb_push") if preset != null else 0.6)
	var out := promote_area(point, r, push)
	stock_disturbed.emit(point, energy, out)
	return out


## Promote the contents whose collision bounds come within `radius` of `point` and those resting on them.
func promote_area(point: Vector3, radius: float, push: Vector3 = Vector3.ZERO) -> Array:
	var all := contents()
	var hit: Array = []
	var dist := {}
	for b in all:
		var bb := PsxPlayer.body_aabb(b as CollisionObject3D)
		var d := point.clamp(bb.position, bb.end).distance_to(point)
		if d <= radius:
			hit.append(b)
			dist[b] = d
	var k := 0
	while k < hit.size():                   # what rests on a promoted body falls with it
		var bj := PsxPlayer.body_aabb(hit[k] as CollisionObject3D)
		for b in all:
			if hit.has(b):
				continue
			var bi := PsxPlayer.body_aabb(b as CollisionObject3D)
			if bi.position.y >= bj.end.y - 0.02 and bi.position.y <= bj.end.y + 0.03 and bi.grow(0.005).intersects(bj.grow(0.03)):
				hit.append(b)
				dist[b] = radius
		k += 1
	var out: Array = []
	for b in hit:
		if promote_one(b, push * clampf(1.0 - float(dist[b]) / maxf(radius, 0.001), 0.2, 1.0)):
			out.append(b)
	return out


func promote_all(velocity: Vector3 = Vector3.ZERO) -> Array:
	var out: Array = []
	for b in contents():
		if promote_one(b, velocity):
			out.append(b)
	return out


## One body: unfrozen / woken / out of its container, with velocity `vel` added. True when it changed.
func promote_one(b: RigidBody3D, vel: Vector3 = Vector3.ZERO) -> bool:
	if not is_instance_valid(b):
		return false
	var was := b.freeze or b.sleeping
	if b is PsxProp and (b as PsxProp).carrier != null and is_instance_valid((b as PsxProp).carrier):
		(b as PsxProp).carrier.release(b, true)
		was = true
	if on_promote.is_valid():
		on_promote.call(b)
	b.freeze = false
	b.sleeping = false
	b.linear_velocity += vel
	if b is PsxProp:
		(b as PsxProp).interactive = true
		promoted.emit(b, -1)
	return was or vel != Vector3.ZERO
