@tool
class_name PsxFixturePreset
extends PsxPreset
## The moving parts and power of fixtures (psx-pipeline step 6, PsxFixture): breaker box lid, main lever, wall switch
## rocker, the meter dial, and how far a fixture looks for the building that powers it. Default file
## res://psx/presets/fixture.tres (shared, live). The light of a fluorescent fitting is in PsxFluorescentPreset.

@export_group("Moving parts")
## A hinged part (psx_interact "hinge": the breaker lid, 0..110 deg) turns at this speed (deg/s).
@export_range(10.0, 1000.0, 5.0) var hinge_speed: float = 220.0
@export_range(10.0, 1000.0, 5.0) var hinge_speed_decrepit: float = 110.0
## A toggle (psx_interact "toggle": the main lever -30..30 deg, the wall switch rocker) flips at this speed (deg/s).
@export_range(10.0, 2000.0, 5.0) var toggle_speed: float = 400.0
@export_range(10.0, 2000.0, 5.0) var toggle_speed_decrepit: float = 200.0

@export_group("Meter")
## The meter dial (psx_spin) turns at this speed while the building is powered (deg/s).
@export_range(0.0, 1000.0, 1.0) var dial_speed: float = 120.0
@export_range(0.0, 1000.0, 1.0) var dial_speed_decrepit: float = 40.0

@export_group("Power")
## A fixture not placed inside a PsxBuilding takes its power from the nearest building whose bounds, grown by this
## many metres, contain it (single value: placement, not a look).
@export_range(0.0, 10.0, 0.05) var building_reach: float = 1.0

@export_group("Self-closing doors")
## A door with psx_self_close (the drinks fridge, 0..100 deg) opens and closes on E at this speed (deg/s).
@export_range(10.0, 1000.0, 5.0) var door_speed: float = 160.0
@export_range(10.0, 1000.0, 5.0) var door_speed_decrepit: float = 100.0
## It swings shut by itself this many seconds after it opened (s).
@export_range(0.5, 60.0, 0.5) var self_close_delay: float = 4.0
@export_range(0.5, 60.0, 0.5) var self_close_delay_decrepit: float = 6.0
## The speed it swings shut by itself (deg/s): slower than a push (a worn closer spring is slower still).
@export_range(5.0, 500.0, 5.0) var self_close_speed: float = 70.0
@export_range(5.0, 500.0, 5.0) var self_close_speed_decrepit: float = 35.0

@export_group("Strip light")
## A strip light (psx_light "strip": the fridge's inside light) shines this bright (the flicker comes from its
## psx_flicker_preset, e.g. fluorescent.tres; the colour from that preset's light_colour).
@export_range(0.0, 8.0, 0.05) var strip_energy: float = 0.6
@export_range(0.0, 8.0, 0.05) var strip_energy_decrepit: float = 0.45
## Its reach (m): a small light inside a cabinet.
@export_range(0.1, 10.0, 0.05) var strip_range: float = 1.4
@export_range(0.1, 10.0, 0.05) var strip_range_decrepit: float = 1.2
