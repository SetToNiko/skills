@tool
class_name PsxDoorPreset
extends PsxPreset
## Physics doors (physics QA pass job 2, PsxJointDoor): every swinging or sliding door is a rigid body on a
## HingeJoint3D / SliderJoint3D. E drives a limited-torque motor; a closed door latches (frozen at rest, it stops the
## player and props, costs nothing); a prop in the way stalls it; the fridge door closes on a spring.
## The motor SPEEDS stay where they were: the building preset (hinge_speed, leaf_speed) and the fixture preset
## (hinge_speed, door_speed). Pristine / decrepit values (old doors are weaker and swing freer).
## Default file res://psx/presets/door.tres (shared, live).

@export_group("Hinged leaves (store room)")
## Mass of a hinged door leaf (kg).
@export_range(1.0, 200.0, 0.5) var leaf_mass: float = 15.0
@export_range(1.0, 200.0, 0.5) var leaf_mass_decrepit: float = 15.0
## The most torque the hand / motor gives about the hinge (N m). A prop that needs more stops the door.
@export_range(1.0, 500.0, 1.0) var leaf_torque: float = 60.0
@export_range(1.0, 500.0, 1.0) var leaf_torque_decrepit: float = 45.0
## Angular damping of a free-swinging leaf (1/s).
@export_range(0.0, 20.0, 0.1) var leaf_damping: float = 3.0
@export_range(0.0, 20.0, 0.1) var leaf_damping_decrepit: float = 1.5

@export_group("Sliding leaves (shop front)")
## Mass of a sliding leaf (kg).
@export_range(1.0, 200.0, 0.5) var slide_mass: float = 20.0
@export_range(1.0, 200.0, 0.5) var slide_mass_decrepit: float = 20.0
## The most force the hand / motor gives along the track (N).
@export_range(1.0, 1000.0, 1.0) var slide_force: float = 150.0
@export_range(1.0, 1000.0, 1.0) var slide_force_decrepit: float = 110.0
## Linear damping of a sliding leaf (1/s: rolling friction of the track).
@export_range(0.0, 20.0, 0.1) var slide_damping: float = 1.5
@export_range(0.0, 20.0, 0.1) var slide_damping_decrepit: float = 3.0

@export_group("Fixture doors (fridge, breaker lid)")
## Mass of the fridge door (kg) and of a small lid (kg).
@export_range(0.5, 100.0, 0.5) var fridge_mass: float = 8.0
@export_range(0.5, 100.0, 0.5) var fridge_mass_decrepit: float = 8.0
@export_range(0.05, 10.0, 0.05) var lid_mass: float = 0.5
@export_range(0.05, 10.0, 0.05) var lid_mass_decrepit: float = 0.5
## Motor torque of the fridge door and of a lid (N m).
@export_range(0.5, 200.0, 0.5) var fridge_torque: float = 30.0
@export_range(0.5, 200.0, 0.5) var fridge_torque_decrepit: float = 20.0
@export_range(0.05, 50.0, 0.05) var lid_torque: float = 3.0
@export_range(0.05, 50.0, 0.05) var lid_torque_decrepit: float = 2.0
## Fridge spring (the door stays open for the fixture preset self_close_delay after it got there, then the spring
## pulls it shut):
## Spring stiffness (N m per rad from closed) and its damping (N m s per rad).
@export_range(0.0, 200.0, 0.5) var spring_stiffness: float = 12.0
@export_range(0.0, 200.0, 0.5) var spring_stiffness_decrepit: float = 6.0
@export_range(0.0, 100.0, 0.1) var spring_damping: float = 4.0
@export_range(0.0, 100.0, 0.1) var spring_damping_decrepit: float = 2.0
## Angular damping of a free fixture door (1/s).
@export_range(0.0, 20.0, 0.1) var fixture_damping: float = 4.0
@export_range(0.0, 20.0, 0.1) var fixture_damping_decrepit: float = 2.0

@export_group("Latch and stall")
## A door coming back within this of closed (deg for hinges, x 0.01 m for slides: 2 -> 2 cm) latches.
@export_range(0.1, 10.0, 0.1) var latch_tolerance: float = 2.0
@export_range(0.1, 10.0, 0.1) var latch_tolerance_decrepit: float = 2.0
## The motor slows down this far before its target (deg / x 0.01 m): no bang into the stop.
@export_range(0.5, 45.0, 0.5) var ease_range: float = 10.0
@export_range(0.5, 45.0, 0.5) var ease_range_decrepit: float = 10.0
## Driven but slower than this share of its speed for blocked_s seconds: blocked (event), the motor gives up after
## give_up_s more (the door stays where it stalled).
@export_range(0.01, 0.9, 0.01) var blocked_speed: float = 0.15
@export_range(0.01, 0.9, 0.01) var blocked_speed_decrepit: float = 0.15
@export_range(0.05, 3.0, 0.05) var blocked_s: float = 0.25
@export_range(0.05, 3.0, 0.05) var blocked_s_decrepit: float = 0.25
@export_range(0.0, 10.0, 0.1) var give_up_s: float = 1.0
@export_range(0.0, 10.0, 0.1) var give_up_s_decrepit: float = 1.0
## Walking into an unlatched door: the push the player gives it (N, at the contact).
@export_range(0.0, 500.0, 1.0) var player_push: float = 300.0
@export_range(0.0, 500.0, 1.0) var player_push_decrepit: float = 300.0
