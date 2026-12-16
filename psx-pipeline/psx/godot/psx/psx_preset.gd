@tool
class_name PsxPreset
extends Resource
## Base of the tunable presets (psx-pipeline 1.17). Each setting x has a pristine value `x` and a decrepit
## value `x_decrepit`; v("x") blends them by PsxTuning.deterioration (numbers and colours blend, a bool
## switches at 0.5). Edit the .tres files in res://psx/presets/ in the Inspector; a running game reloads them.


## The value of setting `key` at the current deterioration.
func v(key: String) -> Variant:
	var a = get(key)
	var b = get(key + "_decrepit")
	var d := PsxTuning.deterioration
	if b == null or d <= 0.0:
		return a
	if a is bool:
		return b if d >= 0.5 else a
	if a is Color:
		return (a as Color).lerp(b, d)
	if a is float or a is int:
		return lerpf(float(a), float(b), d)
	return a


func f(key: String) -> float:
	return float(v(key))
