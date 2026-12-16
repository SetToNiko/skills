@tool
class_name PsxSignLightPreset
extends PsxFlickerPreset
## A lit shop sign (psx-pipeline step 10a, S6; building_facade sign middles): the light under each sign middle
## (an OmniLight3D at its SOCKET_LIGHT), its panel glow and their PsxFlicker (waver, bursts, tint: see
## PsxFlickerPreset). Pristine: steady warm light (palette "light_warm"), no waver, no dips: the flicker does not run.
## Decrepit: dimmer and yellower ("light_warm_dim"), a slow waver and frequent stutters, and ONE panel of a building
## may go dark (dark_panel_chance: its glow off and its light off). The building's power (PsxBuilding.set_powered)
## and each piece's `lit` still switch everything off. Default file res://psx/presets/sign_light.tres (shared, live).
## The flicker defaults differ from the vending light's: they are set in _init() (a subclass cannot redeclare them).

@export_group("Light")
## The energy of each sign light (0.1 m under the sign box, 0.45 m out): it pools on the awning and the pavement.
@export_range(0.0, 8.0, 0.05) var light_energy: float = 1.6
@export_range(0.0, 8.0, 0.05) var light_energy_decrepit: float = 1.0
## The range of each sign light in metres (the socket is at 2.9 m: 5 m reaches the pavement in front of the shop).
@export_range(0.5, 20.0, 0.1) var light_range: float = 5.0
@export_range(0.5, 20.0, 0.1) var light_range_decrepit: float = 4.0
## The colour of the sign lights (snapped to the pack palette: "light_warm"; decrepit "light_warm_dim").
@export var light_colour: Color = Color(1.0, 0.88, 0.7)
@export var light_colour_decrepit: Color = Color(0.82, 0.66, 0.46)

@export_group("Panel")
## The panel glow as a factor of the pack library's emission (neon: the exported 1.5 x live / pristine). Below 1 so
## the red and blue lettering keeps its colour: 0.6 gives a glow of 0.9 (the white panel 0.68 linear, the red
## lettering (0.56, 0.06, 0.07)), with headroom for the lights on its face.
@export_range(0.0, 3.0, 0.01) var panel_glow: float = 0.6
@export_range(0.0, 3.0, 0.01) var panel_glow_decrepit: float = 0.6

@export_group("Dark panel")
## The chance (0..1) that ONE sign panel of a building is dark (glow and light off). The building's darkest-rolled
## panel is the candidate (each panel rolls once, from its place), so a rising deterioration never revives it.
@export_range(0.0, 1.0, 0.01) var dark_panel_chance: float = 0.0
@export_range(0.0, 1.0, 0.01) var dark_panel_chance_decrepit: float = 0.6


func _init() -> void:
	tint = Color(0.82, 0.66, 0.46)                 # palette light_warm_dim: a failing tube goes dim and yellow
	tint_decrepit = Color(0.82, 0.66, 0.46)
	waver_on = true
	waver_on_decrepit = true
	waver_speed = 1.5
	waver_speed_decrepit = 3.0
	waver_intensity = 0.0                          # pristine: steady
	waver_intensity_decrepit = 0.06
	waver_tone = 0.0
	waver_tone_decrepit = 0.1
	bursts_on = true
	bursts_on_decrepit = true
	burst_every_s = 60.0
	burst_every_s_decrepit = 5.0
	burst_min_s = 0.1
	burst_min_s_decrepit = 0.1
	burst_max_s = 0.3
	burst_max_s_decrepit = 0.6
	burst_rate_hz = 12.0
	burst_rate_hz_decrepit = 12.0
	burst_depth = 0.0                              # pristine: no dips
	burst_depth_decrepit = 0.85
	burst_tone = 0.0
	burst_tone_decrepit = 0.3


## The flicker changes nothing at the current deterioration (no waver, no dips, no tone): steady.
func steady() -> bool:
	var wv := bool(v("waver_on")) and (f("waver_intensity") > 0.001 or f("waver_tone") > 0.001)
	var bu := bool(v("bursts_on")) and (f("burst_depth") > 0.001 or f("burst_tone") > 0.001)
	return not wv and not bu
