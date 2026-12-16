@tool
class_name PsxFlickerPreset
extends PsxPreset
## A light's flicker (psx-pipeline 1.17): a constant waver plus fluorescent bursts. Pristine and decrepit
## values; the scene's deterioration blends them. Used by PsxFlicker. Edit res://psx/presets/vending_light.tres.

@export_group("Tint")
## The colour the light drifts toward (snapped to the pack palette). A PsxFlicker can override it.
@export var tint: Color = Color(0.70, 0.90, 0.72)
@export var tint_decrepit: Color = Color(0.70, 0.90, 0.72)

@export_group("Waver")
@export var waver_on: bool = true
@export var waver_on_decrepit: bool = true
## How fast the brightness drifts (drifts per second).
@export_range(0.05, 10.0, 0.05) var waver_speed: float = 0.8
@export_range(0.05, 10.0, 0.05) var waver_speed_decrepit: float = 1.2
## Brightness swing (0.05 = +-5 %).
@export_range(0.0, 1.0, 0.01) var waver_intensity: float = 0.05
@export_range(0.0, 1.0, 0.01) var waver_intensity_decrepit: float = 0.12
## How far toward the tint the waver shifts the tone (0..1).
@export_range(0.0, 1.0, 0.01) var waver_tone: float = 0.05
@export_range(0.0, 1.0, 0.01) var waver_tone_decrepit: float = 0.15

@export_group("Bursts")
@export var bursts_on: bool = true
@export var bursts_on_decrepit: bool = true
## Average seconds between bursts (randomised).
@export_range(0.1, 60.0, 0.1) var burst_every_s: float = 4.0
@export_range(0.1, 60.0, 0.1) var burst_every_s_decrepit: float = 1.5
## Shortest and longest burst (seconds).
@export_range(0.02, 3.0, 0.01) var burst_min_s: float = 0.1
@export_range(0.02, 3.0, 0.01) var burst_min_s_decrepit: float = 0.15
@export_range(0.02, 3.0, 0.01) var burst_max_s: float = 0.4
@export_range(0.02, 3.0, 0.01) var burst_max_s_decrepit: float = 0.8
## Flickers per second inside a burst.
@export_range(1.0, 60.0, 0.5) var burst_rate_hz: float = 20.0
@export_range(1.0, 60.0, 0.5) var burst_rate_hz_decrepit: float = 18.0
## How dark the dips get (0.6 = down to 40 % brightness).
@export_range(0.0, 1.0, 0.01) var burst_depth: float = 0.6
@export_range(0.0, 1.0, 0.01) var burst_depth_decrepit: float = 0.85
## How far toward the tint a full dip shifts the tone (0..1).
@export_range(0.0, 1.0, 0.01) var burst_tone: float = 0.3
@export_range(0.0, 1.0, 0.01) var burst_tone_decrepit: float = 0.6
