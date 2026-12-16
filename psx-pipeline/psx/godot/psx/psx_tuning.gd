@tool
class_name PsxTuning
extends Node
## Live tuning (psx-pipeline 1.17).
## - Presets: Resource files in res://psx/presets/ (PsxPreset subclasses). Edit one in the Godot editor's
##   Inspector and save (Ctrl+S): a running game (Zoo, Gym) reloads it within POLL seconds. Every user of a
##   preset shares the same instance, so all of them change together.
## - Deterioration: 0 = pristine .. 1 = decrepit, set by a PsxSceneState node in the level. Every preset value
##   blends between its pristine value and its "_decrepit" value by it.
## - Palette: PsxTuning.snap(colour) gives the nearest colour of the pack palette (pack.json style.palette,
##   copied into psx_manifest.json by psx-godot.sh sync).

signal deterioration_changed(value: float)

const POLL := 0.5
static var deterioration: float = 0.0:
	set(v):
		var changed := not is_equal_approx(deterioration, clampf(v, 0.0, 1.0))
		deterioration = clampf(v, 0.0, 1.0)
		if changed:
			PsxMaterialLibrary.refresh_all()   # the pack materials follow (bump, roughness, ...)
		if _watcher != null and is_instance_valid(_watcher):
			_watcher.deterioration_changed.emit(deterioration)
static var _cache: Dictionary = {}
static var _mtime: Dictionary = {}
static var _watcher: PsxTuning
static var _palette: Array = []
static var _palette_loaded := false
var _t := 0.0


## The shared, live instance of a preset file (null if it does not exist).
static func live(path: String) -> Resource:
	if not _cache.has(path):
		if not ResourceLoader.exists(path):
			return null
		var r := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if r == null:
			return null
		_cache[path] = r
		_mtime[path] = FileAccess.get_modified_time(path)
	_ensure_watcher()
	return _cache[path]


## The node that polls the preset files (one per game, made on first use).
static func watcher() -> PsxTuning:
	_ensure_watcher()
	return _watcher


static func _ensure_watcher() -> void:
	if Engine.is_editor_hint():           # @tool (PsxSceneState drives the editor): no polling node in the editor
		return
	if _watcher != null and is_instance_valid(_watcher):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_watcher = PsxTuning.new()
	_watcher.name = "PsxTuning"
	_watcher.deterioration_changed.connect(func(v: float) -> void: PsxEventBus.send(&"deterioration_changed", _watcher, {"value": v}))
	tree.root.add_child.call_deferred(_watcher)


func _process(delta: float) -> void:
	_t += delta
	if _t < POLL:
		return
	_t = 0.0
	for path in _cache:
		var m := FileAccess.get_modified_time(path)
		if m == _mtime[path]:
			continue
		_mtime[path] = m
		var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if fresh == null:
			continue
		var live_r: Resource = _cache[path]
		for p in fresh.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				live_r.set(p["name"], fresh.get(p["name"]))
		live_r.emit_changed()
		print("PsxTuning: reloaded ", path)


## The nearest colour of the pack palette (RGB distance). Alpha is kept. No palette: the colour itself.
static func snap(c: Color) -> Color:
	if not _palette_loaded:
		_palette_loaded = true
		var pal = PsxKit.manifest().get("pack", {}).get("palette", {})
		if pal is Dictionary:
			for k in pal:
				var v = pal[k]
				if v is Array and (v as Array).size() >= 3:
					_palette.append(Color(float(v[0]), float(v[1]), float(v[2])))
	if _palette.is_empty():
		return c
	var best: Color = _palette[0]
	var bd := INF
	for p in _palette:
		var d := Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length_squared()
		if d < bd:
			bd = d
			best = p
	return Color(best.r, best.g, best.b, c.a)
