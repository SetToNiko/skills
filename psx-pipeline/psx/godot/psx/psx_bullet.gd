class_name PsxBullet
extends Node3D
## One bullet in flight (eval fps_glock G2). Made by PsxBallistics.fire(); PsxBallistics steps it each physics frame
## (gravity, a ray sweep from the last to the new position, entry / exit / ricochet / stop). A gun never makes it
## itself: see PsxBallistics for the API, the model and the events.

## Unique per run (events carry it as `bullet`).
var id := 0
## kg (7.45 g by default).
var mass := 0.00745
## G1 ballistic coefficient (lb/in^2).
var bc := 0.145
## m/s, world.
var velocity := Vector3.ZERO
## Exact world position (the node transform follows it).
var pos := Vector3.ZERO
## Where it was fired (world) and the shot index of its gun (0 = not from a mechanism).
var origin := Vector3.ZERO
var shot := 0
## The per-shot gas factor it was fired with (speed = muzzle speed x gas).
var gas := 1.0
## Random seed (deflections, ricochet scatter, crack stars): same seed = same path.
var seed_value := 0
var rng := RandomNumberGenerator.new()
## Who fired it (a gun or player node; may be null) and the bodies its rays ignore (RIDs).
var shooter: Node = null
var exclude: Array[RID] = []
var mask := 1
## Seconds flown, metres flown.
var age := 0.0
var travelled := 0.0
var alive := true
## The flight path (world points: the start, each physics step end and every hit) and its hits (Dictionaries:
## kind entry / exit / ricochet / stop, type, point, normal, energy, collider).
var path := PackedVector3Array()
var hits: Array[Dictionary] = []
## Why it stopped ("material", "spent", "range", "lifetime", ""); set when alive turns false.
var stop_reason := ""


## Kinetic energy now (J): 1/2 m v^2.
func energy() -> float:
	return 0.5 * mass * velocity.length_squared()


func speed() -> float:
	return velocity.length()


## Points the bullet's nose (mesh +Y) along its velocity at `pos`.
func sync_node() -> void:
	var d := velocity.normalized() if velocity.length() > 0.001 else Vector3.FORWARD
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x := up.cross(d).normalized()
	var z := x.cross(d).normalized()
	global_transform = Transform3D(Basis(x, d, z), pos)
