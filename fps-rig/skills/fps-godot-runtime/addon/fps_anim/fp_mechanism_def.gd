class_name FpMechanismDef
extends RefCounted
## One firearm mechanism definition (JSON, decision 18): parts with one degree of freedom, springs, dampers,
## resistances, stops, latches, couplings, drives (inputs, the trigger), events at part positions with actions,
## feed devices (box / tube magazine, cylinder), chambers, flags, fire modes, the shot block (gas impulse,
## per-shot random spreads) and the eject block. The solver is FpMechanism. Format: skill fps-mechanism.
##
## Values: a number, or "$name" = a tuning value. Tuning follows the PsxPreset pattern: `name` (pristine) and
## `name_decrepit`; `value(x, det)` blends them linearly by the deterioration (0 = pristine, 1 = decrepit).
## Units: slide parts in metres, rotate parts in degrees (positions, ranges, events, latches, couplings, speeds);
## dynamics in SI (mass kg / inertia kg m^2, N / N m, N/m / N m/rad, N s/m / N m s/rad, impulse N s / N m s).
## Axes: "blender" (default, like the psx extras: Godot = (x, z, -y)) or "godot".

var data: Dictionary = {}
var path: String = ""
var errors: PackedStringArray = []
var name: String = ""
var parts: Dictionary = {}        # name -> part dict (normalised: type, mode, range, scale, axis_g, ...)
var part_order: Array[String] = []


## Load a definition from a JSON file (res:// or absolute) or a Dictionary. Check `errors` afterwards.
static func load_from(src) -> FpMechanismDef:
	var d := FpMechanismDef.new()
	if src is Dictionary:
		d.data = (src as Dictionary).duplicate(true)
	else:
		d.path = String(src)
		var txt := FileAccess.get_file_as_string(d.path)
		if txt == "":
			d.errors.append("cannot read %s" % d.path)
			return d
		var j := JSON.new()
		if j.parse(txt) != OK:
			d.errors.append("%s: JSON line %d: %s" % [d.path, j.get_error_line(), j.get_error_message()])
			return d
		if not j.data is Dictionary:
			d.errors.append("%s: the root is not an object" % d.path)
			return d
		d.data = j.data
	d._normalise()
	return d


## A tuning-aware value: numbers pass, "$name" blends name / name_decrepit by `det`.
func value(x, det: float = 0.0) -> float:
	if x is String and (x as String).begins_with("$"):
		var key := (x as String).substr(1)
		var t: Dictionary = data.get("tuning", {})
		if not t.has(key):
			push_warning("FpMechanismDef %s: no tuning value %s" % [name, key])
			return 0.0
		var p := float(t[key])
		var dkey := key + "_decrepit"
		var q := float(t.get(dkey, p))
		return lerpf(p, q, clampf(det, 0.0, 1.0))
	if x == null:
		return 0.0
	return float(x)


## Blender (x, y, z) -> Godot (x, z, -y) when the definition uses Blender axes.
func axis_vec(a) -> Vector3:
	if not a is Array or (a as Array).size() < 3:
		return Vector3.ZERO
	var v := Vector3(float(a[0]), float(a[1]), float(a[2]))
	if String(data.get("axes", "blender")) == "blender":
		v = Vector3(v.x, v.z, -v.y)
	return v


func _normalise() -> void:
	name = String(data.get("name", path.get_file().get_basename()))
	var src: Dictionary = data.get("parts", {})
	if src.is_empty():
		errors.append("no parts")
	for pn in src:
		var p: Dictionary = (src[pn] as Dictionary).duplicate(true)
		var t := String(p.get("type", "slide"))
		if t != "slide" and t != "rotate":
			errors.append("part %s: type %s (slide or rotate)" % [pn, t])
		p["type"] = t
		p["name"] = String(pn)
		p["scale"] = 1.0 if t == "slide" else deg_to_rad(1.0)      # unit -> SI (m or rad)
		var mode := String(p.get("mode", "dynamic"))
		if p.has("coupled") and not p.has("mode"):
			mode = "coupled"
		if not mode in ["dynamic", "kinematic", "coupled"]:
			errors.append("part %s: mode %s" % [pn, mode])
		p["mode"] = mode
		var ax := axis_vec(p.get("axis", [0, 1, 0] if t == "slide" else [1, 0, 0]))
		p["axis_g"] = ax.normalized() if ax.length() > 0.0 else Vector3.FORWARD
		if p.has("range"):
			var r: Array = p["range"]
			if r.size() != 2 or float(r[0]) > float(r[1]):
				errors.append("part %s: range must be [min, max]" % pn)
		if mode == "dynamic" and not (p.has("mass") or p.has("inertia")):
			errors.append("part %s: a dynamic part needs mass (slide) or inertia (rotate)" % pn)
		if p.has("coupled"):
			var c: Dictionary = p["coupled"]
			if not src.has(String(c.get("to", ""))):
				errors.append("part %s: coupled to unknown part %s" % [pn, c.get("to", "")])
			var tab: Array = c.get("table", [])
			if tab.size() < 2:
				errors.append("part %s: a coupling table needs 2+ points [[a, b], ...]" % pn)
			for i in range(1, tab.size()):
				if float(tab[i][0]) <= float(tab[i - 1][0]):
					errors.append("part %s: coupling table a values must rise" % pn)
		parts[String(pn)] = p
		part_order.append(String(pn))
	for key in ["springs", "dampers", "resistances", "drives", "latches", "events"]:
		for e in data.get(key, []):
			var pn2 := String((e as Dictionary).get("part", ""))
			if not parts.has(pn2):
				errors.append("%s: unknown part %s" % [key, pn2])
	var feeds: Dictionary = data.get("feeds", {})
	for fn in feeds:
		var f: Dictionary = feeds[fn]
		var ft := String(f.get("type", "box"))
		if not ft in ["box", "tube", "cylinder"]:
			errors.append("feed %s: type %s (box, tube or cylinder)" % [fn, ft])
		if ft == "cylinder" and not parts.has(String(f.get("index_part", ""))):
			errors.append("feed %s: a cylinder needs index_part" % fn)
	var t: Dictionary = data.get("tuning", {})
	_check_refs(data, t)


func _check_refs(v, t: Dictionary) -> void:
	if v is String and (v as String).begins_with("$"):
		if not t.has((v as String).substr(1)):
			errors.append("unknown tuning value %s" % v)
	elif v is Dictionary:
		for k in v:
			if String(k) != "tuning":
				_check_refs(v[k], t)
	elif v is Array:
		for x in v:
			_check_refs(x, t)


## Piecewise-linear table [[a, b], ...]: b at a (clamped at the ends) and db/da (0 outside, the segment in the
## direction `dir` at a knot).
static func table_eval(tab: Array, a: float, dir: float = 1.0) -> Vector2:
	var n := tab.size()
	if n == 0:
		return Vector2.ZERO
	if a <= float(tab[0][0]):
		var d0 := 0.0
		if dir >= 0.0 and n > 1 and absf(a - float(tab[0][0])) < 1e-12:
			d0 = (float(tab[1][1]) - float(tab[0][1])) / (float(tab[1][0]) - float(tab[0][0]))
		return Vector2(float(tab[0][1]), d0)
	if a >= float(tab[n - 1][0]):
		var dn := 0.0
		if dir <= 0.0 and n > 1 and absf(a - float(tab[n - 1][0])) < 1e-12:
			dn = (float(tab[n - 1][1]) - float(tab[n - 2][1])) / (float(tab[n - 1][0]) - float(tab[n - 2][0]))
		return Vector2(float(tab[n - 1][1]), dn)
	for i in range(1, n):
		var a0 := float(tab[i - 1][0]); var a1 := float(tab[i][0])
		if a <= a1:
			var b0 := float(tab[i - 1][1]); var b1 := float(tab[i][1])
			var slope := (b1 - b0) / (a1 - a0)
			if absf(a - a1) < 1e-12 and dir > 0.0 and i + 1 < n:
				slope = (float(tab[i + 1][1]) - b1) / (float(tab[i + 1][0]) - a1)
			return Vector2(b0 + (a - a0) * slope, slope)
	return Vector2(float(tab[n - 1][1]), 0.0)
