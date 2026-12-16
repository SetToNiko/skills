@tool
class_name PsxFluorescentPreset
extends PsxFlickerPreset
## A fluorescent fitting's light (psx-pipeline step 6; PsxFixture with psx_tube meshes and a SOCKET_light): the
## PsxFlicker settings (waver, bursts, tint; see PsxFlickerPreset) plus the light itself and the dead tube.
## Pristine: steady cool white (no waver, no dips: the PsxFlicker does not even run). Decrepit: a fast buzz waver,
## frequent bursts toward the pale green "tube_green", and a chance that ONE tube is dead (its glow off, the light at
## dead_tube_energy). Default file res://psx/presets/fluorescent.tres (shared, live).
## The flicker defaults differ from the vending light's: they are set in _init() (a subclass cannot redeclare them),
## so the Inspector's revert arrow shows the vending values for the flicker settings.

@export_group("Light")
## The light's energy (one OmniLight3D at SOCKET_light).
@export_range(0.0, 8.0, 0.05) var light_energy: float = 1.0
@export_range(0.0, 8.0, 0.05) var light_energy_decrepit: float = 0.75
## The light's range in metres.
@export_range(0.5, 20.0, 0.1) var light_range: float = 5.0
@export_range(0.5, 20.0, 0.1) var light_range_decrepit: float = 4.5
## The light's colour (snapped to the pack palette: "tube_white" cool white).
@export var light_colour: Color = Color(0.85, 0.95, 1.0)
@export var light_colour_decrepit: Color = Color(0.85, 0.95, 1.0)

@export_group("Dead tube")
## The chance (0..1) that one tube of a fitting is dead. Each fitting rolls once (its seed), so a rising
## deterioration kills more fittings and never revives one below the same value.
@export_range(0.0, 1.0, 0.01) var dead_tube_chance: float = 0.0
@export_range(0.0, 1.0, 0.01) var dead_tube_chance_decrepit: float = 0.5
## The light's energy factor with one dead tube (0.5 = halved).
@export_range(0.0, 1.0, 0.01) var dead_tube_energy: float = 0.5
@export_range(0.0, 1.0, 0.01) var dead_tube_energy_decrepit: float = 0.5


func _init() -> void:
	tint = Color(0.70, 0.90, 0.72)                 # palette tube_green: an old tube drifts green
	tint_decrepit = Color(0.70, 0.90, 0.72)
	waver_on = true
	waver_on_decrepit = true
	waver_speed = 4.0                              # a fast buzz
	waver_speed_decrepit = 8.0
	waver_intensity = 0.0                          # pristine: steady
	waver_intensity_decrepit = 0.08
	waver_tone = 0.0
	waver_tone_decrepit = 0.1
	bursts_on = true
	bursts_on_decrepit = true
	burst_every_s = 60.0
	burst_every_s_decrepit = 3.0
	burst_min_s = 0.1
	burst_min_s_decrepit = 0.1
	burst_max_s = 0.3
	burst_max_s_decrepit = 0.9
	burst_rate_hz = 20.0
	burst_rate_hz_decrepit = 14.0
	burst_depth = 0.0                              # pristine: no dips
	burst_depth_decrepit = 0.9
	burst_tone = 0.0
	burst_tone_decrepit = 0.5


## The flicker changes nothing at the current deterioration (no waver, no dips, no tone): steady.
func steady() -> bool:
	var wv := bool(v("waver_on")) and (f("waver_intensity") > 0.001 or f("waver_tone") > 0.001)
	var bu := bool(v("bursts_on")) and (f("burst_depth") > 0.001 or f("burst_tone") > 0.001)
	return not wv and not bu
