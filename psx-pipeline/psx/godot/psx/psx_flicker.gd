class_name PsxFlicker
extends Node
## Flicker for any light (psx-pipeline 1.17). Add it as a child of a Light3D (Omni, Spot, Directional): it
## drives its parent with a constant waver plus random fluorescent bursts, from a PsxFlickerPreset (pristine and
## decrepit values, blended by the scene's deterioration). Glowing (emissive) materials can flicker in sync:
## list meshes in glow_meshes, or set glow_materials from code. Every tone is snapped to the pack palette.
## Code-built lights (PsxVending) add this node themselves.

const DEFAULT_PRESET := "res://psx/presets/vending_light.tres"

## The flicker settings. Empty: res://psx/presets/vending_light.tres (shared and live-reloaded).
@export var preset: PsxFlickerPreset
## A tint for this light only. Alpha 0 = the preset's tint.
@export var tint_override: Color = Color(0, 0, 0, 0)
## Meshes whose emissive materials flicker with the light.
@export var glow_meshes: Array[NodePath] = []
## 0 = a random seed (lights side by side do not flicker in sync).
@export var seed: int = 0

## Emissive materials set from code (PsxVending passes its own glow materials).
var glow_materials: Array[BaseMaterial3D] = []
var light: Light3D
var factor := 1.0           ## current brightness factor (1 = base), for tests
var tone := 0.0             ## current shift toward the tint (0..1), for tests
var colour := Color.WHITE   ## current light colour, for tests

var _base_colour := Color.WHITE
var _base_energy := 1.0
var _glow_base: Array = []  # [Color, energy] per glow material
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _t := 0.0
var _next_burst := 0.0
var _every := 4.0
var _burst_left := 0.0
var _step_left := 0.0
var _dim := 0.0


func _ready() -> void:
	light = get_parent() as Light3D
	if preset == null:
		preset = PsxTuning.live(DEFAULT_PRESET) as PsxFlickerPreset
	if seed == 0:
		_rng.randomize()
	else:
		_rng.seed = seed
	_noise.seed = _rng.randi()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	for p in glow_meshes:
		var mi := get_node_or_null(p) as MeshInstance3D
		if mi == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null and m.emission_enabled:
				glow_materials.append(m)
	capture()
	_schedule()


## Take the light's and materials' current colour and energy as the base (call after changing them in code).
func capture() -> void:
	if light != null:
		_base_colour = light.light_color
		_base_energy = light.light_energy
	_glow_base.clear()
	for m in glow_materials:
		_glow_base.append([m.emission, m.emission_energy_multiplier])


## Game event (physics QA job 1): a burst (stutter) started; how long it lasts (s). On PsxEvents with the light.
signal burst(duration: float)


func _schedule() -> void:
	var every := maxf(0.1, preset.f("burst_every_s")) if preset != null else 4.0
	_every = every
	_next_burst = -log(maxf(_rng.randf(), 0.0001)) * every     # random, every s on average


## The wait for the next burst follows a changed burst_every_s (deterioration, preset edit) at once: the remaining
## wait is scaled by new / old (still random with the new average), so a light that just turned decrepit does not
## wait out a pristine 60 s first.
func _rescale() -> void:
	var every := maxf(0.1, preset.f("burst_every_s"))
	if absf(every - _every) > 0.001 * _every:
		_next_burst *= every / _every
		_every = every


func _process(delta: float) -> void:
	if preset == null:
		return
	_t += delta
	factor = 1.0
	tone = 0.0
	# waver: smooth random drift
	if bool(preset.v("waver_on")):
		var n := _noise.get_noise_1d(_t * preset.f("waver_speed"))
		factor += n * preset.f("waver_intensity")
		tone += absf(n) * preset.f("waver_tone")
	# bursts: random fluorescent stutters
	if bool(preset.v("bursts_on")):
		if _burst_left > 0.0:
			_burst_left -= delta
			_step_left -= delta
			if _step_left <= 0.0:
				_step_left = 1.0 / maxf(1.0, preset.f("burst_rate_hz"))
				_dim = preset.f("burst_depth") * _rng.randf_range(0.5, 1.0) if _rng.randf() < 0.6 else 0.0
			if _burst_left <= 0.0:
				_dim = 0.0
				_schedule()
		else:
			_dim = 0.0
			_rescale()
			_next_burst -= delta
			if _next_burst <= 0.0:
				var lo := preset.f("burst_min_s")
				_burst_left = _rng.randf_range(lo, maxf(lo, preset.f("burst_max_s")))
				burst.emit(_burst_left)
				PsxEventBus.send(&"burst", get_parent() if get_parent() != null else self, {"duration": _burst_left})
				_step_left = 0.0
		factor *= 1.0 - _dim
		var depth := maxf(0.01, preset.f("burst_depth"))
		tone += _dim / depth * preset.f("burst_tone")
	else:
		_dim = 0.0
	tone = clampf(tone, 0.0, 1.0)
	factor = maxf(0.0, factor)
	var tint: Color = tint_override if tint_override.a > 0.0 else preset.v("tint")
	colour = _shift(_base_colour, tint)
	if light != null:
		light.light_energy = _base_energy * factor
		light.light_color = colour
	for i in glow_materials.size():
		if i >= _glow_base.size():
			break
		var m := glow_materials[i]
		m.emission = _shift(_glow_base[i][0], tint)
		m.emission_energy_multiplier = float(_glow_base[i][1]) * factor


## The base colour shifted toward the tint by the current tone, snapped to the pack palette (no shift: the base).
func _shift(base: Color, tint: Color) -> Color:
	if tone < 0.001:
		return base
	return PsxTuning.snap(base.lerp(tint, tone))
