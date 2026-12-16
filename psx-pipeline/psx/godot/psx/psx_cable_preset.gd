@tool
class_name PsxCablePreset
extends PsxPreset
## Cables and the hose (S2, psx-pipeline batch 7d; decisions A15 Q2, A17 Q1, C13): PsxCable and PsxHose. Pristine and
## decrepit values (blended by PsxTuning.deterioration). Default file res://psx/presets/cable.tres (shared, live).
## How cables sway in the wind is in the wind preset (Cables).

@export_group("Cable")
## Segment length for an automatic segment count (m): about 1 segment per this much cable.
@export_range(0.05, 2.0, 0.01) var segment_m: float = 0.25
@export_range(0.05, 2.0, 0.01) var segment_m_decrepit: float = 0.25
## Diameter of the gauge "thin" (m): street wires, phone lines.
@export_range(0.002, 0.1, 0.001) var gauge_thin: float = 0.01
@export_range(0.002, 0.1, 0.001) var gauge_thin_decrepit: float = 0.01
## Diameter of the gauge "cable" (m): the service drop, the garden hose.
@export_range(0.002, 0.1, 0.001) var gauge_cable: float = 0.02
@export_range(0.002, 0.1, 0.001) var gauge_cable_decrepit: float = 0.02
## Diameter of the gauge "thick" (m): heavy feeders.
@export_range(0.002, 0.2, 0.001) var gauge_thick: float = 0.04
@export_range(0.002, 0.2, 0.001) var gauge_thick_decrepit: float = 0.04
## Colour of a plain cable (snapped to the pack palette).
@export var colour: Color = Color(0.1, 0.1, 0.1)
@export var colour_decrepit: Color = Color(0.16, 0.15, 0.13)

@export_group("Physical")
## Mass of one metre of a physical cable (kg).
@export_range(0.01, 5.0, 0.01) var kg_per_m: float = 0.15
@export_range(0.01, 5.0, 0.01) var kg_per_m_decrepit: float = 0.15
## Linear damping of the segments (1/s): higher = it settles sooner.
@export_range(0.0, 10.0, 0.05) var linear_damp: float = 0.4
@export_range(0.0, 10.0, 0.05) var linear_damp_decrepit: float = 0.3
## Angular damping of the segments (1/s).
@export_range(0.0, 20.0, 0.1) var angular_damp: float = 2.0
@export_range(0.0, 20.0, 0.1) var angular_damp_decrepit: float = 1.5
## A physical cable longer than this warns (physical = short cables only; the hose is the exception), m.
@export_range(0.5, 50.0, 0.5) var physical_max_m: float = 3.0
@export_range(0.5, 50.0, 0.5) var physical_max_m_decrepit: float = 3.0

@export_group("Hose")
## Mass of one metre of garden hose (kg).
@export_range(0.01, 2.0, 0.01) var hose_kg_per_m: float = 0.2
@export_range(0.01, 2.0, 0.01) var hose_kg_per_m_decrepit: float = 0.2
## Segments of the uncoiled hose (decision C13: about 32 for 8 m).
@export_range(4.0, 64.0, 1.0) var hose_segments: float = 32.0
@export_range(4.0, 64.0, 1.0) var hose_segments_decrepit: float = 32.0
## Mass of the nozzle (kg).
@export_range(0.02, 2.0, 0.01) var nozzle_mass: float = 0.15
@export_range(0.02, 2.0, 0.01) var nozzle_mass_decrepit: float = 0.15
## Mass of the nozzle while the player holds it (kg): the hand drags the hose (32 segments) behind it.
@export_range(0.1, 20.0, 0.1) var nozzle_held_mass: float = 3.0
@export_range(0.1, 20.0, 0.1) var nozzle_held_mass_decrepit: float = 3.0
## Speed of the water leaving the nozzle (m/s) while the tap is on: it fills containers at a distance.
@export_range(0.5, 15.0, 0.1) var jet_speed: float = 4.0
@export_range(0.5, 15.0, 0.1) var jet_speed_decrepit: float = 2.5
## Drops in the jet at once.
@export_range(1.0, 200.0, 1.0) var jet_drops: float = 40.0
@export_range(1.0, 200.0, 1.0) var jet_drops_decrepit: float = 18.0
## The nozzle in hand coils the hose back when the player aims at the hook within this distance (m).
@export_range(0.1, 2.0, 0.05) var coil_reach_m: float = 0.6
@export_range(0.1, 2.0, 0.05) var coil_reach_m_decrepit: float = 0.6
## A coil finds its tap (PsxBuildingTap, SOCKET_hose) within this distance of its hook point (m).
@export_range(0.2, 5.0, 0.1) var tap_reach_m: float = 1.5
@export_range(0.2, 5.0, 0.1) var tap_reach_m_decrepit: float = 1.5
