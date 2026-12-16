class_name PsxEventBus
extends Node
## The global game-event bus (physics QA pass, user rule 2026-12-16: "Game events and APIs").
## Autoload name `PsxEvents` (project.godot [autoload]; `psx-godot.sh sync --code` adds it to older projects).
## Every behaviour emits its own typed signals (past tense, snake_case) AND re-emits each one here as
## `event(name, source, data)`, so a game can listen to everything in one place:
##     PsxEvents.event.connect(func(n, src, d): if n == &"crumpled": print(src, d))
## Behaviours call the static `PsxEventBus.send(name, source, data)`: it finds the autoload (or makes one under the
## root when a script runs without the project's autoloads, e.g. a tool script), and works in the editor (no-op).
## Event names, arguments and when they fire: res://psx/EVENTS.md.

## Any behaviour event: `name` (the signal name), `source` (the emitting node), `data` (the signal's values by name).
signal event(name: StringName, source: Node, data: Dictionary)

## The last events (newest last, at most LOG_MAX), for tests and debug overlays.
var log: Array[Dictionary] = []
const LOG_MAX := 4096
## Count per event name since start (tests: "fired once").
var counts := {}


## Emit `name` on the bus. Safe anywhere (no tree: nothing happens).
static func send(name: StringName, source: Node, data: Dictionary = {}) -> void:
	var bus := get_bus()
	if bus != null:
		bus._send(name, source, data)


## The bus node (the autoload `PsxEvents`), made under the root if it is missing. Null outside a SceneTree.
static func get_bus() -> PsxEventBus:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var b := tree.root.get_node_or_null(^"PsxEvents") as PsxEventBus
	if b == null and is_instance_valid(_pending):
		return _pending
	if b == null:
		b = PsxEventBus.new()
		b.name = "PsxEvents"
		tree.root.add_child.call_deferred(b)
		# usable at once (not yet in the tree): keep it in a static so this frame's events are not lost
		_pending = b
		return b
	return b


static var _pending: PsxEventBus = null


func _send(n: StringName, source: Node, data: Dictionary) -> void:
	counts[n] = int(counts.get(n, 0)) + 1
	log.append({"name": n, "source": source, "data": data, "time": Time.get_ticks_msec()})
	if log.size() > LOG_MAX:
		log.remove_at(0)
	event.emit(n, source, data)


## Forget the log and the counts (tests, before a section).
func clear() -> void:
	log.clear()
	counts.clear()


## The logged events named `n` (optionally from `source` only).
func find(n: StringName, source = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in log:
		if e["name"] == n and (source == null or (is_instance_valid(e["source"]) and e["source"] == source)):
			out.append(e)
	return out


## Re-emit every signal of `node`'s own script (not the engine's: body_entered etc.) on the bus as
## event(signal name, `source` (default node), {arg name: value}). `only`: just these signal names. Idempotent.
## Behaviours whose signals have no bus call of their own use this in their setup.
static func forward(node: Object, only: PackedStringArray = PackedStringArray(), source: Node = null) -> void:
	if node == null or Engine.is_editor_hint():
		return
	var scr := node.get_script() as Script
	if scr == null:
		return
	var src: Node = source if source != null else node as Node
	for s in scr.get_script_signal_list():
		var n := String(s["name"])
		if not only.is_empty() and not only.has(n):
			continue
		var meta := "_psx_fwd_" + n
		if node.has_meta(meta):
			continue
		node.set_meta(meta, true)
		var names: Array = (s["args"] as Array).map(func(a): return String(a["name"]))
		var sn := StringName(n)
		match names.size():
			0: node.connect(n, func() -> void: send(sn, src, {}))
			1: node.connect(n, func(a) -> void: send(sn, src, {names[0]: a}))
			2: node.connect(n, func(a, b) -> void: send(sn, src, {names[0]: a, names[1]: b}))
			3: node.connect(n, func(a, b, c) -> void: send(sn, src, {names[0]: a, names[1]: b, names[2]: c}))
			4: node.connect(n, func(a, b, c, d) -> void: send(sn, src, {names[0]: a, names[1]: b, names[2]: c, names[3]: d}))
			_: push_warning("PsxEventBus.forward: %s has %d args (not forwarded)" % [n, names.size()])
