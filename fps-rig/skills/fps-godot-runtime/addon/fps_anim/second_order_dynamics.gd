class_name SecondOrderDynamics
extends RefCounted
## Second-order dynamics (t3ssel8r, "Giving Personality to Procedural Animations using Math").
##   y + k1*y' + k2*y'' = x + k3*x'
## f    natural frequency in Hz: response speed / wobble frequency
## zeta damping: 0 = never settles, 0..1 bouncy, 1 = critical (like SmoothDamp), >1 sluggish
## r    initial response: 0 eases in, >0 immediate, >1 overshoots, <0 anticipates (2 = mechanical)
## Works with float, Vector2, Vector3 (anything that supports + - * /).
## Same maths as fpslib.SOD in Blender, so previews there match the game.

enum Method { CLAMP, POLE_ZERO }

## Incremented on every update; read by FpRig's performance monitors.
static var total_updates: int = 0

var method: Method = Method.CLAMP
var k1: float
var k2: float
var k3: float
var _w: float
var _z: float
var _d: float
var _xp
var y
var yd


func _init(f: float, zeta: float, r: float, x0, p_method: Method = Method.CLAMP) -> void:
	method = p_method
	set_params(f, zeta, r)
	reset(x0)


func set_params(f: float, zeta: float, r: float) -> void:
	f = maxf(f, 0.001)
	_w = TAU * f
	_z = zeta
	_d = _w * sqrt(absf(zeta * zeta - 1.0))
	k1 = zeta / (PI * f)
	k2 = 1.0 / (_w * _w)
	k3 = r * zeta / _w


func reset(x0) -> void:
	_xp = x0
	y = x0
	yd = x0 * 0.0


## Largest time step that the plain semi-implicit Euler stays stable at.
func t_crit() -> float:
	return sqrt(4.0 * k2 + k1 * k1) - k1


func update(T: float, x, xd = null):
	if T <= 0.0:
		return y
	if xd == null:
		xd = (x - _xp) / T
	_xp = x
	var k1s: float = k1
	var k2s: float
	if method == Method.POLE_ZERO and _w * T >= _z:
		var t1: float = exp(-_z * _w * T)
		var a: float = 2.0 * t1 * (cos(T * _d) if _z <= 1.0 else cosh(T * _d))
		var b: float = t1 * t1
		var t2: float = T / (1.0 + b - a)
		k1s = (1.0 - b) * t2
		k2s = T * t2
	else:
		# clamp: not physically exact, but can't explode on lag spikes
		k2s = maxf(k2, maxf(T * T / 2.0 + T * k1 / 2.0, T * k1))
	y = y + T * yd
	yd = yd + T * (x + k3 * xd - y - k1s * yd) / k2s
	total_updates += 1
	return y
