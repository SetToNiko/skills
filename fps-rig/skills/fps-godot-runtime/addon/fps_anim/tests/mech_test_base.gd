extends SceneTree
## Shared helpers of the FpMechanism tests (headless; parts as simple boxes, away from the world origin).
## Each test extends this file, overrides _test() and ends with "<NAME> TEST: PASS|FAIL (n)".

const MECH_DIR := "res://addons/fps_anim/mechanisms/"
const RIG_AT := Vector3(37.0, 1.5, -23.0)

var fails := 0
var checks := 0
var test_name := "MECHANISM"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test()
	print("%s TEST: %s (%d)" % [test_name, "PASS" if fails == 0 else "FAIL", checks if fails == 0 else fails])
	quit(1 if fails > 0 else 0)


func _test() -> void:
	pass


func check(ok: bool, msg: String) -> bool:
	checks += 1
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + msg)
	return ok


## A mechanism with one box node per definition "node" (meta psx_part), under a rig root away from the origin.
## auto_step off: the test steps it (60 Hz frames unless it says otherwise).
func make(def_file: String, auto := false) -> FpMechanism:
	var rig := Node3D.new()
	rig.name = "Rig_" + def_file.get_basename()
	rig.position = RIG_AT
	root.add_child(rig)
	var frame := _box(rig, "Frame", Vector3(0.03, 0.12, 0.18))
	var m := FpMechanism.new()
	m.auto_step = auto
	m.live_reload = false
	rig.add_child(m)
	var errs := m.load_definition(MECH_DIR + def_file)
	check(errs.is_empty(), "%s loads without errors %s" % [def_file, errs])
	var made := {}
	for pn in m.def.part_order:
		var key := String(m.def.parts[pn].get("node", pn))
		if made.has(key):
			continue
		var b := _box(frame, key.capitalize().replace(" ", ""), Vector3(0.02, 0.02, 0.06))
		b.set_meta("extras", {"psx_part": key})
		made[key] = b
	m.set_meta("test_nodes", made)
	var n := m.bind_from_extras(rig)
	check(n == made.size(), "%s: bind_from_extras bound %d of %d part nodes" % [def_file, n, made.size()])
	return m


func _box(parent: Node, n: String, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.name = n
	parent.add_child(mi)
	return mi


## The bound node of a part (by its "node" key).
func node_of(m: FpMechanism, part: String) -> Node3D:
	return m.get_meta("test_nodes", {}).get(String(m.def.parts[part].get("node", part)))


## Pull the trigger, hold it `hold` s, release it, wait `after` s (60 Hz frames).
func shoot(m: FpMechanism, hold := 0.1, after := 0.1) -> void:
	m.pull_trigger()
	m.advance(hold)
	m.release_trigger()
	m.advance(after)


func names(m: FpMechanism, from_t := -1.0) -> Array:
	return m.event_log.filter(func(e): return e["t"] >= from_t).map(func(e): return e["name"])


## Time of the first event `n` at or after `from_t` (-1 if none).
func t_of(m: FpMechanism, n: String, from_t := -1.0) -> float:
	for e in m.event_log:
		if e["name"] == n and e["t"] >= from_t:
			return e["t"]
	return -1.0


## True if the events appear in this order (first occurrence of each after `from_t`).
func in_order(m: FpMechanism, seq: Array, from_t := -1.0) -> bool:
	var last := -1.0
	for n in seq:
		var t := t_of(m, n, from_t)
		if t < 0.0 or t < last:
			return false
		last = t
	return true
