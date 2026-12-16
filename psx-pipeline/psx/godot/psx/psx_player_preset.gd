@tool
class_name PsxPlayerPreset
extends PsxPreset
## The player's body, reach and movement (physics QA pass, job 1, 2026-12-16; plan qa/physics_qa_plan.md Q11, Q12,
## Q14). Default file res://psx/presets/player.tres (shared, live: PsxTuning.live; edit it in the Inspector while the
## game runs). Each setting has a pristine and a decrepit twin like every preset; they are equal by default (the
## player does not deteriorate with the scene). PsxPlayer reads every value each physics frame with f().

@export_group("Reach and aim assist")
## How far the player reaches (m from the eye, along the view): the aim ray. Crouched the eye is lower, so the reach
## is measured from the lowered eye.
@export_range(0.5, 5.0, 0.05) var reach: float = 2.2
@export_range(0.5, 5.0, 0.05) var reach_decrepit: float = 2.2
## Floor aim assist: when the aim ray hits nothing usable, the nearest small loose prop whose collision shape is
## within this distance (m) of the aim point (the ray's hit point, else the end of the reach) is highlighted and
## grabbable. Not fixtures, building parts (doors, taps, cranks), vending machines or vehicles. 0 = off.
@export_range(0.0, 1.0, 0.01) var assist_radius: float = 0.25
@export_range(0.0, 1.0, 0.01) var assist_radius_decrepit: float = 0.25
## A "small" prop for the assist: its collision bounds no larger than this (m, longest side) ...
@export_range(0.05, 2.0, 0.01) var assist_max_size: float = 0.6
@export_range(0.05, 2.0, 0.01) var assist_max_size_decrepit: float = 0.6

@export_group("Walk and sprint")
## Walking speed (m/s).
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 3.0
@export_range(0.5, 10.0, 0.1) var walk_speed_decrepit: float = 3.0
## Shift (hold): the walking speed times this.
@export_range(1.0, 4.0, 0.05) var sprint_factor: float = 1.8
@export_range(1.0, 4.0, 0.05) var sprint_factor_decrepit: float = 1.8
## No sprint while carrying a prop heavier than this (kg). No sprint while pushing a vehicle (trolley, bike) either.
@export_range(0.0, 50.0, 0.5) var sprint_carry_max: float = 8.0
@export_range(0.0, 50.0, 0.5) var sprint_carry_max_decrepit: float = 8.0

@export_group("Heavy carry")
## A carried prop slows the walk by its mass (the full bucket, 10.5 kg): full speed up to slow_from_kg, then the
## speed falls linearly to slow_min (a factor) at slow_full_kg and stays there. Defaults: 4 kg -> 1.0, 12 kg -> 0.6;
## a full bucket (10.5 kg) walks at 0.675 x 3.0 = 2.03 m/s.
@export_range(0.0, 50.0, 0.5) var slow_from_kg: float = 4.0
@export_range(0.0, 50.0, 0.5) var slow_from_kg_decrepit: float = 4.0
@export_range(0.5, 60.0, 0.5) var slow_full_kg: float = 12.0
@export_range(0.5, 60.0, 0.5) var slow_full_kg_decrepit: float = 12.0
@export_range(0.1, 1.0, 0.01) var slow_min: float = 0.6
@export_range(0.1, 1.0, 0.01) var slow_min_decrepit: float = 0.6

@export_group("Body and crouch")
## Standing: eye height and capsule height (m).
@export_range(0.5, 2.5, 0.01) var stand_eye: float = 1.6
@export_range(0.5, 2.5, 0.01) var stand_eye_decrepit: float = 1.6
@export_range(0.7, 2.5, 0.01) var stand_height: float = 1.75
@export_range(0.7, 2.5, 0.01) var stand_height_decrepit: float = 1.75
## Ctrl (toggle) crouch: eye height and capsule height (m).
@export_range(0.3, 2.0, 0.01) var crouch_eye: float = 0.95
@export_range(0.3, 2.0, 0.01) var crouch_eye_decrepit: float = 0.95
@export_range(0.61, 2.0, 0.01) var crouch_height: float = 1.1
@export_range(0.61, 2.0, 0.01) var crouch_height_decrepit: float = 1.1
## Crouched walking speed: the walking speed times this.
@export_range(0.1, 1.0, 0.05) var crouch_speed_factor: float = 0.5
@export_range(0.1, 1.0, 0.05) var crouch_speed_factor_decrepit: float = 0.5
## The camera moves between the two eye heights in this time (s, linear).
@export_range(0.0, 1.0, 0.01) var crouch_ease_s: float = 0.15
@export_range(0.0, 1.0, 0.01) var crouch_ease_s_decrepit: float = 0.15

@export_group("Held and pushed bodies (Q14)")
## Anything held, carried or pushed never collides with the player (a collision exception while held). After
## letting go the exception stays at least this long (s), and until the body no longer overlaps the player.
@export_range(0.0, 5.0, 0.05) var release_delay_s: float = 0.5
@export_range(0.0, 5.0, 0.05) var release_delay_s_decrepit: float = 0.5
