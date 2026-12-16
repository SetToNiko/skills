@tool
class_name PsxContainerPreset
extends PsxPreset
## Containers (psx-pipeline batch 7b, PsxContainer): water, ride-along contents, nesting and carrying by a bail.
## Pristine and decrepit values (blended by PsxTuning.deterioration). Default file res://psx/presets/container.tres
## (shared, live). The per-asset numbers (capacity, spill angle, nest offset) come from the glTF extras
## (psx_capacity_l, psx_spill_deg, psx_nest_offset); the tap's flow is in the building preset (water_flow).

@export_group("Water")
## Mass of one litre of water (kg). Mass = empty mass + water x this (+ the contents riding inside).
@export_range(0.1, 2.0, 0.01) var water_density: float = 1.0
@export_range(0.1, 2.0, 0.01) var water_density_decrepit: float = 1.0
## Litres per second that pour out just past the spill angle (psx_spill_deg) ...
@export_range(0.0, 20.0, 0.1) var spill_rate: float = 1.5
@export_range(0.0, 20.0, 0.1) var spill_rate_decrepit: float = 2.5
## ... rising to this when the container is upside down (L/s).
@export_range(0.0, 50.0, 0.5) var spill_rate_max: float = 8.0
@export_range(0.0, 50.0, 0.5) var spill_rate_max_decrepit: float = 8.0
## Drops in the pour at once (CPUParticles3D, the pack palette colour "water").
@export_range(1.0, 200.0, 1.0) var spill_drops: float = 24.0
@export_range(1.0, 200.0, 1.0) var spill_drops_decrepit: float = 24.0
## Size of one drop (an unshaded cube, metres).
@export_range(0.002, 0.05, 0.001) var spill_drop_size: float = 0.012
@export_range(0.002, 0.05, 0.001) var spill_drop_size_decrepit: float = 0.012

@export_group("Ride along")
## Props resting inside (slower than this relative to the container, m/s) ride along when it is carried or moved.
@export_range(0.0, 3.0, 0.05) var ride_capture_speed: float = 0.4
@export_range(0.0, 3.0, 0.05) var ride_capture_speed_decrepit: float = 0.4
## A jolt harder than this (m/s^2: a landing, a hit) throws the contents loose; tipping past the spill angle too.
## Not checked while the player carries the container (carrying counts as gentle).
@export_range(1.0, 500.0, 1.0) var ride_max_accel: float = 40.0
@export_range(1.0, 500.0, 1.0) var ride_max_accel_decrepit: float = 30.0

@export_group("Nesting")
## A nesting container (psx_nest) dropped into another one snaps in at psx_nest_offset when its base is within this
## distance (m) of the other's axis, both upright.
@export_range(0.0, 0.3, 0.005) var nest_reach: float = 0.08
@export_range(0.0, 0.3, 0.005) var nest_reach_decrepit: float = 0.08

@export_group("Carry by the bail")
## A container with a bail (psx_interact "bail") is carried up to this mass, water included (kg; the player's own
## limit for other props is PsxPlayer.CARRY_MAX, 8 kg).
@export_range(1.0, 50.0, 0.5) var carry_max: float = 12.0
@export_range(1.0, 50.0, 0.5) var carry_max_decrepit: float = 12.0
## Swing damping of a container hanging from the hand (1/s; higher = it settles sooner).
@export_range(0.0, 20.0, 0.05) var swing_damping: float = 1.2
@export_range(0.0, 20.0, 0.05) var swing_damping_decrepit: float = 0.6
## The largest swing from straight down (deg).
@export_range(5.0, 120.0, 1.0) var swing_max_deg: float = 75.0
@export_range(5.0, 120.0, 1.0) var swing_max_deg_decrepit: float = 75.0
