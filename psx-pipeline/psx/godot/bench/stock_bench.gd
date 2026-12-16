extends Node3D
## B0 PHYSICS STEP BENCHMARK (physics QA pass, 2026-12-16; plan qa/physics_qa_plan.md B0): the multi level's stock in
## three variants, one at a time at the same place under the same camera, each measured the same way.
## The stock is the multi level's own: every frozen shelf item (PsxGondola stock), crate bottle (PsxCrate slots) and
## fridge lane item (PsxLanes), harvested from res://levels/multi/multi.tscn at its real transforms (asset, variant,
## form) and cached in res://bench/stock_layout.json (delete it to harvest again after the level changes).
## Variants:
##   1 FROZEN: real PsxProps, frozen like today (shelf stock FREEZE_MODE_KINEMATIC + contact monitor via
##     PsxStock.tag, crate bottles kinematic, fridge lanes frozen static, look-only);
##   2 LOOK-ONLY: PsxLookStock (MultiMesh, no body or node per item); an item is promoted to a real prop at its
##     transform on aim + E (the player) or when something hits the shelf (its wake area);
##   3 SLEEPING: real PsxProps, NOT frozen, put to sleep at once (Jolt).
## All variants stand on the same static supports (one StaticBody3D, a 2 cm board under each 0.6 m group of items at
## their bottom height), so the crate walls, gondolas and fridge are not part of the measurement.
## Measured per variant (after 60 settle frames, over MEASURE_FRAMES): physics tick ms (Performance.TIME_PHYSICS_PROCESS:
## the physics step + _physics_process callbacks; median, mean and peak), the most active bodies, process ms, draw calls (0
## headless), node count, static memory delta (MB, against the empty bench), awake / total bodies, build ms, and the
## cost of promoting / waking one item (mean of PROMOTE_SAMPLES).
## Keys: 0-3 build a variant (0 = none), M measure the current one, T run all four and print the table, the usual
## player keys (E on a look-only item promotes and takes it), Tab hub. `-- --bench-auto` runs T at start and quits.

const LAYOUT_PATH := "res://bench/stock_layout.json"
const LEVEL := "res://levels/multi/multi.tscn"
const MEASURE_FRAMES := 240
const SETTLE_FRAMES := 60
const PROMOTE_SAMPLES := 20
const NAMES := ["0 none (supports only)", "1 frozen real props", "2 look-only MultiMesh", "3 sleeping real props"]

## The harvested layout: [{"asset", "variant", "form", "cat", "xf"}] (xf in the level's space).
var layout: Array = []
var counts: Dictionary = {}
var variant := -1
var variant_root: Node3D
var look: PsxLookStock
var bodies: Array[PsxProp] = []
var supports: StaticBody3D
var player: PsxPlayer
var overview: Camera3D
var hud: Label
var table: Label
## Results per variant index: Dictionary of the measured numbers.
var results: Dictionary = {}
var busy := false
var auto := false
var windowed := false
var ready_done := false
signal measured(v: int)
signal finished
var _base_mem := 0.0
var _bounds: Dictionary = {}       # key -> local AABB of the visual


func _ready() -> void:
	windowed = DisplayServer.get_name() != "headless"
	auto = auto or OS.get_cmdline_user_args().has("--bench-auto")
	PsxKit.environment(self, 0.45, 0.8)
	PsxKit.ground(self, 40.0, Vector3(3, 0, -3))
	overview = Camera3D.new()
	overview.fov = 70
	add_child(overview)
	overview.look_at_from_position(to_global(Vector3(3.2, 1.7, 1.2)), to_global(Vector3(3.2, 0.7, -3.2)))
	hud = PsxKit.hud(self, "B0 stock bench: harvesting the multi level ...")
	var cl := CanvasLayer.new()
	table = Label.new()
	table.position = Vector2(16, 60)
	table.add_theme_font_size_override("font_size", 15)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace", "DejaVu Sans Mono", "Courier New"])
	table.add_theme_font_override("font", mono)
	table.add_theme_color_override("font_color", Color(1, 1, 0.85))
	table.add_theme_color_override("font_outline_color", Color.BLACK)
	table.add_theme_constant_override("outline_size", 6)
	cl.add_child(table)
	add_child(cl)
	_start.call_deferred()


func _start() -> void:
	layout = load_layout()
	if layout.is_empty():
		layout = await harvest(self)
		save_layout(layout)
	PsxTuning.deterioration = 0.0
	for r in layout:
		counts[r["cat"]] = int(counts.get(r["cat"], 0)) + 1
	await _supports()
	player = PsxPlayer.new()
	add_child(player)
	player.teleport(to_global(Vector3(2.1, 0.05, 1.0)), 0.0, -8.0)
	overview.current = auto
	for i in 10:
		await get_tree().physics_frame
	_base_mem = Performance.get_monitor(Performance.MEMORY_STATIC)
	ready_done = true
	if auto:
		await run_all()
		print(table_text())
		finished.emit()
		if OS.get_cmdline_user_args().has("--bench-auto"):
			get_tree().quit()
	else:
		await build_variant(2)


# ------------------------------------------------------------------ layout
static func load_layout() -> Array:
	if not FileAccess.file_exists(LAYOUT_PATH):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	return data if data is Array else []


static func save_layout(rows: Array) -> void:
	var f := FileAccess.open(LAYOUT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rows))


static func _xf_arr(t: Transform3D) -> Array:
	var b := t.basis
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z]


static func _arr_xf(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


## Load the multi level far away, wait until it is dressed, record every frozen shelf item, crate bottle and fridge
## lane item (asset, variant, form, category, transform in the level's space), free the level.
static func harvest(host: Node) -> Array:
	var rows: Array = []
	if not ResourceLoader.exists(LEVEL):
		push_warning("stock bench: no %s" % LEVEL)
		return rows
	var lvl := (load(LEVEL) as PackedScene).instantiate() as Node3D
	lvl.position = Vector3(400, 0, 400)
	host.add_child(lvl)
	var waited := 0
	while not bool(lvl.get("ready_done")) and waited < 1200:
		await host.get_tree().physics_frame
		waited += 1
	for i in 5:
		await host.get_tree().physics_frame
	var inv := lvl.global_transform.affine_inverse()
	for n in lvl.find_children("*", "PsxProp", true, false):
		var p := n as PsxProp
		if not p.freeze or p.asset_scene == null:
			continue
		var cat := ""
		if p.stock:
			cat = "stock"
		elif p.get_parent() is PsxCrate:
			cat = "crate"
		elif p.get_parent() is PsxLanes:
			cat = "lanes"
		else:
			continue
		rows.append({"asset": p.asset_scene.resource_path.get_file().get_basename(), "variant": p.variant, "form": p.form,
			"cat": cat, "xf": _xf_arr(inv * p.global_transform)})
	# the levels' look-only stock (physics QA run B): its items are not props
	for n in lvl.find_children("*", "PsxLookStock", true, false):
		var ls := n as PsxLookStock
		var par := ls.get_parent()
		var cat := "crate" if par is PsxCrate else ("lanes" if par is PsxLanes else "stock")
		for i in ls.items.size():
			var it: Dictionary = ls.items[i]
			if it["alive"]:
				rows.append({"asset": String((it["asset"] as Dictionary).get("name", "")), "variant": String(it["variant"]), "form": String(it["form"]),
					"cat": cat, "xf": _xf_arr(inv * ls.item_xf(i))})
	lvl.queue_free()
	for i in 5:
		await host.get_tree().physics_frame
	PsxTuning.deterioration = 0.0
	return rows


## The local bounds of an item's visual (one template per asset / variant / form, cached).
func bounds_of(r: Dictionary) -> AABB:
	var key := "%s|%s|%s" % [r["asset"], r["variant"], r["form"]]
	if _bounds.has(key):
		return _bounds[key]
	var p := PsxKit.prop(PsxKit.asset(String(r["asset"])), true, String(r["variant"]), String(r["form"]))
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.collision_layer = 0
	add_child(p)
	var inv := p.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var b := (inv * m.global_transform) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	remove_child(p)
	p.free()
	_bounds[key] = box
	return box


## One static body with a 2 cm board under each group of items (same bottom height to 1 cm, same 0.6 m cell).
func _supports() -> void:
	supports = StaticBody3D.new()
	supports.name = "Supports"
	add_child(supports)
	var boards: Dictionary = {}
	for r in layout:
		var wb := _arr_xf(r["xf"]) * bounds_of(r)
		var key := Vector3i(roundi(wb.position.y / 0.01), floori(wb.get_center().x / 0.6), floori(wb.get_center().z / 0.6))
		var foot := AABB(Vector3(wb.position.x, wb.position.y - 0.02, wb.position.z), Vector3(wb.size.x, 0.02, wb.size.z))
		boards[key] = foot if not boards.has(key) else (boards[key] as AABB).merge(foot)
	for k in boards:
		var b: AABB = boards[k]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b.size
		cs.shape = bs
		cs.position = b.get_center()
		supports.add_child(cs)
	await get_tree().physics_frame


# ------------------------------------------------------------------ variants
func clear_variant() -> void:
	if variant_root != null and is_instance_valid(variant_root):
		variant_root.free()
	for b in get_children():
		if b is PsxProp:          # promoted / dropped props
			b.free()
	variant_root = null
	look = null
	bodies.clear()
	variant = -1


## Build variant v (0 none, 1 frozen, 2 look-only, 3 sleeping); returns the build time (ms).
func build_variant(v: int) -> float:
	busy = true
	clear_variant()
	for i in 5:
		await get_tree().physics_frame
	variant = v
	variant_root = Node3D.new()
	variant_root.name = "Variant%d" % v
	add_child(variant_root)
	var t0 := Time.get_ticks_usec()
	if v == 2:
		look = PsxLookStock.new()
		look.name = "LookStock"
		variant_root.add_child(look)
		look.promote_parent = self
		for r in layout:
			look.add_item(PsxKit.asset(String(r["asset"])), String(r["variant"]), String(r["form"]), _arr_xf(r["xf"]))
		look.build()
	elif v == 1 or v == 3:
		for r in layout:
			var p := PsxKit.prop(PsxKit.asset(String(r["asset"])), v == 1, String(r["variant"]), String(r["form"]))
			p.transform = _arr_xf(r["xf"])
			if v == 1:
				match String(r["cat"]):
					"stock":
						PsxStock.tag(p, 100, "")
					"crate":
						p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					"lanes":
						p.interactive = false
			variant_root.add_child(p)
			bodies.append(p)
		if v == 3:
			for p in bodies:
				p.sleeping = true
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var prev: Dictionary = results.get(v, {})
	if not prev.has("physics_ms"):
		results[v] = {"build_ms": ms}         # a measured row keeps its numbers when the variant is rebuilt
	busy = false
	return ms


## Measure the current variant: settle, then average the monitors over MEASURE_FRAMES physics frames.
func measure() -> Dictionary:
	busy = true
	var r: Dictionary = (results.get(variant, {}) as Dictionary).duplicate()
	for i in SETTLE_FRAMES:
		await get_tree().physics_frame
	var phys := 0.0
	var samples: Array[float] = []
	var active_max := 0.0
	var proc := 0.0
	var draws := 0.0
	var fps := 0.0
	var peak := 0.0
	var t0 := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		await get_tree().physics_frame
		var ph := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		phys += ph
		samples.append(ph)
		peak = maxf(peak, ph)
		active_max = maxf(active_max, Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		fps += Engine.get_frames_per_second()
	var wall := (Time.get_ticks_usec() - t0) / 1000.0 / MEASURE_FRAMES
	samples.sort()
	r["physics_ms"] = samples[samples.size() / 2]           # median: a single slow frame does not hide the steady cost
	r["physics_mean_ms"] = phys / MEASURE_FRAMES
	r["active_max"] = int(active_max)
	r["physics_peak_ms"] = peak
	r["process_ms"] = proc / MEASURE_FRAMES
	r["draw_calls"] = draws / MEASURE_FRAMES
	r["fps"] = fps / MEASURE_FRAMES
	r["frame_wall_ms"] = wall
	r["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	r["mem_mb"] = (Performance.get_monitor(Performance.MEMORY_STATIC) - _base_mem) / 1048576.0
	r["active_bodies"] = int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	r["pairs"] = int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	var awake := 0
	for p in bodies:
		if is_instance_valid(p) and not p.freeze and not p.sleeping:
			awake += 1
	r["awake"] = awake
	r["items"] = bodies.size() if variant != 2 else (look.alive_count() if look != null else 0)
	r["item_bodies"] = bodies.size()
	r["promote_ms"] = await _promote_cost()
	results[variant] = r
	busy = false
	measured.emit(variant)
	return r


## The cost of turning one item into a moving prop (ms, mean of PROMOTE_SAMPLES spread over the layout): 2 builds a
## real prop (promote); 1 unfreezes a frozen one; 3 wakes a sleeping one. The touched items are put back (1, 3) or
## stay promoted (2: they are removed again after).
func _promote_cost() -> float:
	if variant == 0 or layout.is_empty():
		return 0.0
	var total := 0
	var n := 0
	var step := maxi(1, layout.size() / PROMOTE_SAMPLES)
	var made: Array[Node] = []
	for k in PROMOTE_SAMPLES:
		var i := (k * step + 7) % layout.size()
		if variant == 2:
			var p := look.promote(i)
			if p != null:
				total += look.last_promote_us
				n += 1
				made.append(p)
		else:
			var p := bodies[i]
			var t0 := Time.get_ticks_usec()
			if variant == 1:
				p.freeze = false
			else:
				p.sleeping = false
			total += Time.get_ticks_usec() - t0
			n += 1
	await get_tree().physics_frame
	for k in PROMOTE_SAMPLES:          # put them back as they were
		var i := (k * step + 7) % layout.size()
		if variant == 1:
			bodies[i].freeze = true
			bodies[i].transform = _arr_xf(layout[i]["xf"])
		elif variant == 3:
			bodies[i].transform = _arr_xf(layout[i]["xf"])
			bodies[i].linear_velocity = Vector3.ZERO
			bodies[i].sleeping = true
	return total / 1000.0 / maxf(n, 1)


func run_all() -> void:
	for v in [0, 1, 2, 3]:
		await build_variant(v)
		await measure()
	await build_variant(2)


func table_text() -> String:
	var mode := "windowed" if windowed else "headless"
	var lines: Array[String] = []
	lines.append("B0 STOCK BENCH (%s): %d items = %d shelf stock + %d crate bottles + %d fridge lanes (multi level)" % [
		mode, layout.size(), int(counts.get("stock", 0)), int(counts.get("crate", 0)), int(counts.get("lanes", 0))])
	lines.append("%-26s %8s %8s %8s %8s %8s %6s %5s %6s %7s %7s %10s %10s" % ["variant", "build ms", "phys md", "phys avg",
		"phys pk", "proc ms", "draws", "fps", "nodes", "mem MB", "active", "awake", "promote ms"])
	for v in [0, 1, 2, 3]:
		if not results.has(v) or not (results[v] as Dictionary).has("physics_ms"):
			continue
		var r: Dictionary = results[v]
		if not r.has("promote_ms"):
			continue
		lines.append("%-26s %8.1f %8.3f %8.3f %8.2f %8.3f %6.0f %5.0f %6d %7.2f %7d %5d/%-4d %10.3f" % [NAMES[v], r["build_ms"],
			r["physics_ms"], r["physics_mean_ms"], r["physics_peak_ms"], r["process_ms"], r["draw_calls"], r["fps"], r["nodes"],
			r["mem_mb"], r["active_max"], r["awake"], r["item_bodies"], r["promote_ms"]])
	return "\n".join(lines)


# ------------------------------------------------------------------ live
func _process(_d: float) -> void:
	if hud == null:
		return
	var live := "phys %.2f ms  proc %.2f ms  draws %d  nodes %d  fps %d  active bodies %d" % [
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)]
	var promoted := "  promoted %d" % look.promoted_count if look != null else ""
	hud.text = "B0 STOCK BENCH  variant %s%s%s  |  %s  |  0-3 build, M measure, T run all, Tab hub" % [
		NAMES[variant] if variant >= 0 else "-", "  (busy)" if busy else "", promoted, live]
	table.text = table_text() if not results.is_empty() else ""


func _unhandled_input(event: InputEvent) -> void:
	if busy or not ready_done or not event is InputEventKey or not event.pressed:
		return
	var k := (event as InputEventKey).physical_keycode
	if k >= KEY_0 and k <= KEY_3:
		build_variant(k - KEY_0)
	elif k == KEY_M:
		measure()
	elif k == KEY_T:
		run_all()
