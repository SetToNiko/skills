@tool
class_name PsxVehiclePreset
extends PsxPreset
## Grab-and-push vehicles (psx-pipeline batch 7c, PsxVehicle): the hand trolley and the bicycle, later carts and
## the fridge door. Pristine and decrepit values (blended by PsxTuning.deterioration). Default file
## res://psx/presets/vehicle.tres (shared, live). The per-asset numbers (mass, capacity, wheel radius, steer and fold
## limits, the parked lean) come from the glTF extras (psx_mass, psx_capacity_kg, psx_wheel_r, psx_min / psx_max).

@export_group("Grab and push")
## The largest force (N) the player's hands push or pull the grip with, along the vehicle. A heavy load accelerates
## slower (150 kg + the 12 kg trolley: 400 N / 162 kg = 2.5 m/s^2).
@export_range(10.0, 2000.0, 10.0) var grab_force: float = 400.0
@export_range(10.0, 2000.0, 10.0) var grab_force_decrepit: float = 320.0
## The largest sideways force (N) on the grip once it sits past hand_slack: the hands pull the vehicle back beside
## them (Q14: the vehicle never moves the player; 20 N before, when the player was pulled to the grip instead). A
## sharp turn at push speed makes the trolley's fixed castors skid (90 deg in 1 s at 2.6 m/s: about 1.1 m/s).
@export_range(0.0, 2000.0, 5.0) var grab_side_force: float = 150.0
@export_range(0.0, 2000.0, 5.0) var grab_side_force_decrepit: float = 150.0
## The largest yaw torque (N m) of the hands: how hard the player turns the vehicle toward the way he looks. The
## wheels decide the pivot: a trolley turns about its fixed castors (its handle end swings out), a bike by its front.
@export_range(0.0, 1000.0, 1.0) var grab_torque: float = 60.0
@export_range(0.0, 1000.0, 1.0) var grab_torque_decrepit: float = 50.0
## How fast the grip closes on the hands (1/s: the grip velocity = player velocity + gap x this).
@export_range(0.5, 40.0, 0.5) var grab_gain: float = 10.0
@export_range(0.5, 40.0, 0.5) var grab_gain_decrepit: float = 10.0
## How fast the heading follows the player's (1/s: yaw rate = heading error x this).
@export_range(0.5, 40.0, 0.5) var yaw_gain: float = 4.0
@export_range(0.5, 40.0, 0.5) var yaw_gain_decrepit: float = 4.0
## The player walks slower when the grip lags this far behind his hands (m; a heavy load) ...
@export_range(0.05, 2.0, 0.01) var slow_lag: float = 0.2
@export_range(0.05, 2.0, 0.01) var slow_lag_decrepit: float = 0.2
## ... and lets go when it lags this far (m: stuck behind something).
@export_range(0.2, 4.0, 0.05) var max_lag: float = 1.2
@export_range(0.2, 4.0, 0.05) var max_lag_decrepit: float = 1.2
## The player's walking speed while pushing (m/s; his normal speed is PsxPlayer.SPEED, 3.0).
@export_range(0.5, 6.0, 0.1) var push_speed: float = 2.6
@export_range(0.5, 6.0, 0.1) var push_speed_decrepit: float = 2.4
## How fast the player gets up to speed (and slows) while pushing (m/s^2): a loaded deck starts gently, so its load
## stays on (a crate slides past body_friction x g).
@export_range(0.5, 30.0, 0.1) var push_accel: float = 2.5
@export_range(0.5, 30.0, 0.1) var push_accel_decrepit: float = 2.0

@export_group("Wheels")
## Side grip of a fixed wheel or castor (friction coefficient across the wheel; swivel castors have none: they trail).
@export_range(0.0, 2.0, 0.01) var wheel_grip: float = 0.9
@export_range(0.0, 2.0, 0.01) var wheel_grip_decrepit: float = 0.75
## Rolling resistance (force / wheel load). A hard push rolls on and slows by this: 0.04 x 9.8 = 0.39 m/s^2
## (from walking pace 2.6 m/s it stops after about 8.6 m).
@export_range(0.0, 0.5, 0.001) var rolling_resistance: float = 0.04
@export_range(0.0, 0.5, 0.001) var rolling_resistance_decrepit: float = 0.08
## How fast a swivel castor turns to trail behind the motion (deg/s; decrepit castors stick).
@export_range(10.0, 3000.0, 10.0) var castor_swivel_rate: float = 900.0
@export_range(10.0, 3000.0, 10.0) var castor_swivel_rate_decrepit: float = 400.0
## Friction of the vehicle body (deck mat, frame): loads ride on it by this friction and slide off on fast turns
## and hits (Jolt combines it with the load's own friction).
@export_range(0.0, 2.0, 0.01) var body_friction: float = 0.45
@export_range(0.0, 2.0, 0.01) var body_friction_decrepit: float = 0.4

@export_group("Trolley")
## Handle fold speed (deg/s; 0 = upright, psx_max = flat on the deck).
@export_range(10.0, 1000.0, 5.0) var fold_speed: float = 180.0
@export_range(10.0, 1000.0, 5.0) var fold_speed_decrepit: float = 120.0
## Time to tip the folded trolley up onto its end, or back down (s).
@export_range(0.1, 3.0, 0.05) var stand_time: float = 0.6
@export_range(0.1, 3.0, 0.05) var stand_time_decrepit: float = 0.8
## The deck counts as empty (the handle folds) with at most this much on it (kg).
@export_range(0.0, 5.0, 0.05) var empty_kg: float = 0.2
@export_range(0.0, 5.0, 0.05) var empty_kg_decrepit: float = 0.2
## Where the player's hands are: the grip this far in front of the player (m).
@export_range(0.2, 1.5, 0.01) var trolley_reach: float = 0.55
@export_range(0.2, 1.5, 0.01) var trolley_reach_decrepit: float = 0.55

@export_group("Bicycle")
## Assisted balance while the bars are held: roll rate = - lean x this (1/s) ...
@export_range(0.5, 40.0, 0.5) var balance_gain: float = 8.0
@export_range(0.5, 40.0, 0.5) var balance_gain_decrepit: float = 8.0
## ... with at most this torque (N m; enough to lift a fallen 18 kg bike by the bars).
@export_range(1.0, 1000.0, 1.0) var balance_torque: float = 160.0
@export_range(1.0, 1000.0, 1.0) var balance_torque_decrepit: float = 160.0
## Front steer per degree of heading error (the fork follows the player's turning; clamped to psx_min..psx_max).
@export_range(0.0, 5.0, 0.05) var steer_gain: float = 1.5
@export_range(0.0, 5.0, 0.05) var steer_gain_decrepit: float = 1.5
## How fast the fork turns (deg/s).
@export_range(10.0, 1000.0, 5.0) var steer_speed: float = 240.0
@export_range(10.0, 1000.0, 5.0) var steer_speed_decrepit: float = 240.0
## Kickstand swing speed (deg/s; 0 = down, psx_max = up).
@export_range(10.0, 2000.0, 10.0) var kickstand_speed: float = 400.0
@export_range(10.0, 2000.0, 10.0) var kickstand_speed_decrepit: float = 250.0
## A released bike without its stand gets this roll rate toward its stand side (rad/s), so it falls over and does
## not balance forever on two perfect wheels.
@export_range(0.0, 2.0, 0.01) var release_nudge: float = 0.15
@export_range(0.0, 2.0, 0.01) var release_nudge_decrepit: float = 0.25
## Where the player's hands are: the middle of the bars this far in front of the player (m) ...
@export_range(0.0, 1.5, 0.01) var bike_reach: float = 0.35
@export_range(0.0, 1.5, 0.01) var bike_reach_decrepit: float = 0.35
## ... and this far to his right (m): he walks on the bike's left, the kickstand side.
@export_range(-1.5, 1.5, 0.01) var bike_side: float = 0.45
@export_range(-1.5, 1.5, 0.01) var bike_side_decrepit: float = 0.45
## How far the grip may sit to either side of its place (m) before the hands pull it back (Q14: the vehicle never
## moves the player, his arms give instead: a turning trolley swings its handle out).
@export_range(0.0, 1.0, 0.01) var hand_slack: float = 0.5
@export_range(0.0, 1.0, 0.01) var hand_slack_decrepit: float = 0.5
## The bell swings this far (deg) when it rings (visual; the sound is the signal PsxVehicle.bell_rung).
@export_range(0.0, 90.0, 1.0) var bell_swing: float = 25.0
@export_range(0.0, 90.0, 1.0) var bell_swing_decrepit: float = 25.0
