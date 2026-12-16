@tool
class_name PsxWindPreset
extends PsxPreset
## The shared in-engine wind (S4, psx-pipeline batch 7d; decisions A5, A17, C7, C16): one wind for the whole level,
## read by PsxWind. Pristine and decrepit values (blended by PsxTuning.deterioration). Default file
## res://psx/presets/wind.tres (shared, live: edit it while the game runs). The groups after "Wind" and "Gusts" say
## how much each user moves in that wind (per m/s of wind speed).

@export_group("Wind")
## Where the wind blows TO, degrees about the vertical: 0 = toward +x (along the shop front, left to right as seen
## from the street), 90 = toward +z (out of the shop into the street).
@export_range(-180.0, 180.0, 1.0) var direction_deg: float = 20.0
@export_range(-180.0, 180.0, 1.0) var direction_deg_decrepit: float = 20.0
## The steady wind speed (m/s). 0 = still air: nothing sways.
@export_range(0.0, 20.0, 0.1) var strength: float = 1.5
@export_range(0.0, 20.0, 0.1) var strength_decrepit: float = 3.5
## How far the direction wanders (degrees, slowly, both ways).
@export_range(0.0, 90.0, 1.0) var veer_deg: float = 10.0
@export_range(0.0, 90.0, 1.0) var veer_deg_decrepit: float = 20.0

@export_group("Gusts")
## Extra speed at the top of a gust (m/s), added to the steady speed.
@export_range(0.0, 20.0, 0.1) var gust_strength: float = 1.5
@export_range(0.0, 20.0, 0.1) var gust_strength_decrepit: float = 4.0
## The mean time between two gusts (s).
@export_range(0.5, 60.0, 0.5) var gust_every_s: float = 8.0
@export_range(0.5, 60.0, 0.5) var gust_every_s_decrepit: float = 4.0
## How long one gust lasts, rise and fall (s).
@export_range(0.2, 20.0, 0.1) var gust_length_s: float = 2.5
@export_range(0.2, 20.0, 0.1) var gust_length_s_decrepit: float = 2.0

@export_group("Awning valance")
## How far the valance hem swings out per m/s of wind (m). The top edge stays on the canvas.
@export_range(0.0, 0.1, 0.001) var valance_sway_m: float = 0.012
@export_range(0.0, 0.1, 0.001) var valance_sway_m_decrepit: float = 0.018
## How fast the hem flutters (swings per second).
@export_range(0.1, 10.0, 0.1) var valance_hz: float = 1.4
@export_range(0.1, 10.0, 0.1) var valance_hz_decrepit: float = 1.8

@export_group("Noren")
## How far the noren hem swings per m/s of wind (m). The noren hangs inside the shop: keep it small.
@export_range(0.0, 0.1, 0.001) var noren_sway_m: float = 0.01
@export_range(0.0, 0.1, 0.001) var noren_sway_m_decrepit: float = 0.015
## How fast it swings (per second).
@export_range(0.1, 10.0, 0.1) var noren_hz: float = 0.7
@export_range(0.1, 10.0, 0.1) var noren_hz_decrepit: float = 0.9
## How far the panels part (sideways at the hem, m) when the player or a prop pushes through.
@export_range(0.0, 1.0, 0.01) var noren_part_m: float = 0.3
@export_range(0.0, 1.0, 0.01) var noren_part_m_decrepit: float = 0.3
## How far from the pusher the panels still part (m, sideways).
@export_range(0.05, 2.0, 0.01) var noren_part_reach_m: float = 0.55
@export_range(0.05, 2.0, 0.01) var noren_part_reach_m_decrepit: float = 0.55
## Seconds for the panels to fall back after the pusher has gone through.
@export_range(0.05, 5.0, 0.05) var noren_settle_s: float = 0.8
@export_range(0.05, 5.0, 0.05) var noren_settle_s_decrepit: float = 1.2

@export_group("Cables")
## How far a sway-mode cable swings at mid-span per m/s of wind, per metre of sag (m).
@export_range(0.0, 0.5, 0.005) var cable_sway: float = 0.04
@export_range(0.0, 0.5, 0.005) var cable_sway_decrepit: float = 0.05
## How fast cables swing (per second).
@export_range(0.05, 5.0, 0.05) var cable_hz: float = 0.45
@export_range(0.05, 5.0, 0.05) var cable_hz_decrepit: float = 0.6

@export_group("Sack ears")
## How far the knot ears of a sack flutter per m/s of wind (m, at the ear tips).
@export_range(0.0, 0.05, 0.0005) var ear_flutter_m: float = 0.004
@export_range(0.0, 0.05, 0.0005) var ear_flutter_m_decrepit: float = 0.006
## Flutter rate (per second).
@export_range(0.5, 20.0, 0.1) var ear_hz: float = 5.0
@export_range(0.5, 20.0, 0.1) var ear_hz_decrepit: float = 6.5

@export_group("Umbrella")
## Drag coefficient of an open canopy (force = 1/2 x air density x this x psx_wind_open area x relative speed^2).
@export_range(0.0, 3.0, 0.05) var umbrella_drag: float = 1.3
@export_range(0.0, 3.0, 0.05) var umbrella_drag_decrepit: float = 1.3
## How far the wind pulls an open umbrella held by the player away from the hand (m, at most).
@export_range(0.0, 0.5, 0.01) var umbrella_tug_m: float = 0.12
@export_range(0.0, 0.5, 0.01) var umbrella_tug_m_decrepit: float = 0.18
## Damping of an umbrella hanging on a hook (1/s, angular and linear; lower swings longer).
@export_range(0.0, 10.0, 0.05) var umbrella_hang_damp: float = 1.5
@export_range(0.0, 10.0, 0.05) var umbrella_hang_damp_decrepit: float = 1.0
