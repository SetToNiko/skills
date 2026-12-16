@tool
class_name PsxMaterialLibrary
extends PsxPreset
## The pack material library (surface layers, pipeline unreleased; texture-base "Surface layers").
## One live preset, res://psx/presets/materials.tres. Its settings come from pack.json `materials` (copied into
## psx_manifest.json by psx-godot.sh sync): per type (bare_metal, glass, wood, ...) metallic, roughness, specular,
## bump and emission, each with a pristine value `<type>/<field>` and a decrepit value `<type>/<field>_decrepit`,
## blended by PsxTuning.deterioration like every preset. Edit a value in the Inspector and save: only the edited
## values are stored in the .tres (the rest follows pack.json), and a running game applies it within 0.5 s.
##
## How a material uses the library (PsxMaterialLibrary.setup, called wherever the pack builds materials):
## - Rule (10a): psx_material_types with MORE THAN ONE type = the multi-type model below; psx_material_type is then
##   ignored (the exporters wrote the main type there on mixed materials too: soda-can tops vs label).
## - glTF material extra `psx_material_type` (the whole material is one type): metallic, roughness, specular,
##   normal_scale are the library values of that type, set directly; emission energy = the exported energy x
##   live / pack pristine emission. The baked ORM map is
##   not used (it holds only that type's pristine values anyway), the normal map is.
## - extra `psx_material_types` (a list: the types painted in this texture's material layer) and a baked ORM map
##   (G roughness, B metallic, the PRISTINE pack values at bake time): the map stays and the library scales it.
##     roughness(pixel) = baked G x roughness_scale,  roughness_scale = mean over the listed types of
##                        live roughness / pack pristine roughness, capped so no pixel exceeds 1
##     metallic(pixel)  = baked B x metallic_scale,   same mean over the listed types that are metallic (baked > 0)
##     specular         = mean of the listed types' live specular (one constant per material)
##     normal_scale     = psx_bump x live_scale: psx_bump (material extra) = the highest pristine bump of the
##                        listed types (the per-type ratios are baked into the normal map); live_scale = live bump /
##                        pack pristine bump of that type (blended by deterioration). No psx_bump: that type's bump
##     emission energy  = exported (GLB) energy x mean of live / pack pristine emission of the glowing types
##   So lowering bare_metal roughness makes every bare_metal-only material shinier at once, and every mixed
##   texture that contains bare_metal by its share (the map cannot tell which pixel is which type). A baked
##   value of 0 stays 0 (a multiplier): a type gains metallic per pixel only if its pristine metallic is > 0.
## - neither extra: untouched (roughness 1, specular 0, the GLB normal_scale): exactly as before the library.
## Bump follows deterioration: normal_scale = lerp(bump pristine, bump decrepit).
## Materials with a normal map are shaded per pixel (else the map would not show); every other pack material
## stays per-vertex. "painted" (unshaded) materials ignore the maps.

const PATH := "res://psx/presets/materials.tres"
const FIELDS := ["metallic", "roughness", "specular", "bump", "emission"]
## Bullet values per type (eval fps_glock G2, PsxBallistics): `<type>/bullet_stop_mm` = the thickness (mm) of this
## material that stops a 9x19 115 gr FMJ at the reference energy (ballistics.tres, 482.8 J; thinner: through),
## `<type>/ricochet_deg` = a hit flatter than this angle FROM THE SURFACE that does not go through ricochets (0 = never),
## `<type>/decal` = the entry mark diameter (mm). Defaults: pack.json materials when it has these fields, else
## BULLET_DEFAULTS below. glTF extras psx_bullet_stop_mm / psx_ricochet_deg on a material or node override them.
const BULLET_FIELDS := ["bullet_stop_mm", "ricochet_deg", "decal"]
## Starting values (ESTIMATES for a 9 mm FMJ at ~360 m/s; basis in qa/eval_fps_glock/g2_penetration.md):
## type: [stop_mm pristine, decrepit], [ricochet_deg pristine, decrepit], [decal mm pristine, decrepit].
## Decrepit material is weaker (a thicker piece is needed to stop the bullet) and spalls wider.
## User review (decisions 39, 40): concrete 10 / 12 mm; painted_metal ricochets like bare_metal (20 / 18 deg).
const BULLET_DEFAULTS := {
	"bare_metal": [[4.0, 5.0], [20.0, 18.0], [10.0, 12.0]],
	"painted_metal": [[4.0, 5.0], [20.0, 18.0], [12.0, 14.0]],
	"glass": [[30.0, 35.0], [0.0, 0.0], [12.0, 16.0]],
	"neon": [[30.0, 35.0], [0.0, 0.0], [15.0, 18.0]],
	"cloth": [[60.0, 70.0], [0.0, 0.0], [8.0, 9.0]],
	"plastic": [[25.0, 30.0], [0.0, 0.0], [10.0, 12.0]],
	"wood": [[150.0, 180.0], [0.0, 0.0], [12.0, 16.0]],
	"paper_label": [[250.0, 280.0], [0.0, 0.0], [9.0, 10.0]],
	"concrete": [[10.0, 12.0], [15.0, 12.0], [30.0, 45.0]],
	"asphalt": [[30.0, 40.0], [10.0, 8.0], [25.0, 35.0]],
	"render": [[40.0, 50.0], [0.0, 0.0], [35.0, 50.0]],
	"vinyl": [[30.0, 35.0], [0.0, 0.0], [10.0, 12.0]],
	"ceramic": [[15.0, 20.0], [15.0, 15.0], [30.0, 40.0]],
	"rubber": [[80.0, 90.0], [0.0, 0.0], [8.0, 9.0]],
	"foliage": [[400.0, 400.0], [0.0, 0.0], [9.0, 9.0]],
	"cardboard": [[400.0, 450.0], [0.0, 0.0], [10.0, 12.0]],
	"skin": [[650.0, 650.0], [0.0, 0.0], [9.0, 9.0]],
}
const META := "psx_surface"
const EPS := 0.001

## Edited values (key "<type>/<field>" or "<type>/<field>_decrepit"). Missing keys follow pack.json.
var _values: Dictionary = {}

static var _pack: Dictionary = {}
static var _pack_loaded := false
static var _tracked: Array = []           # WeakRef of every material the library drives
static var _fallback: PsxMaterialLibrary
static var _connected: PsxMaterialLibrary


# ------------------------------------------------------------------ the library values
## The pack library from the manifest: {type: {field: {pristine, decrepit}, id_colour, what}}.
static func pack() -> Dictionary:
	if not _pack_loaded:
		_pack_loaded = true
		var m = PsxKit.manifest().get("pack", {}).get("materials", {})
		if m is Dictionary:
			for t in m:
				if m[t] is Dictionary:
					_pack[String(t)] = m[t]
	return _pack


## The shared, live library (res://psx/presets/materials.tres; a plain instance if the file is missing).
static func lib() -> PsxMaterialLibrary:
	var l := PsxTuning.live(PATH) as PsxMaterialLibrary
	if l == null:
		if _fallback == null:
			_fallback = PsxMaterialLibrary.new()
		l = _fallback
	if _connected != l:
		_connected = l
		l.changed.connect(PsxMaterialLibrary.refresh_all)
	return l


static func types() -> PackedStringArray:
	return PackedStringArray(pack().keys())


static func has_type(t: String) -> bool:
	return pack().has(t)


## The pack value of a type's field (pristine or decrepit): what paint.py bakes (pristine) into the maps.
static func baked(t: String, field: String, decrepit: bool = false) -> float:
	var e = pack().get(t, {}).get(field, null)
	if e is Dictionary:
		return float(e.get("decrepit" if decrepit else "pristine", 0.0))
	if e is float or e is int:
		return float(e)
	return 0.0


## The live value of a type's field at the current deterioration.
func value(t: String, field: String) -> float:
	return f(t + "/" + field)


func _key_default(key: String) -> Variant:
	var slash := key.find("/")
	if slash < 0:
		return null
	var t := key.substr(0, slash)
	var field := key.substr(slash + 1)
	var dec := field.ends_with("_decrepit")
	if dec:
		field = field.trim_suffix("_decrepit")
	if not has_type(t) or not (field in FIELDS or field in BULLET_FIELDS):
		return null
	if field in BULLET_FIELDS:
		return bullet_default(t, field, dec)
	return baked(t, field, dec)


## The default of a bullet field (BULLET_FIELDS) of type `t`: pack.json when it has the field, else BULLET_DEFAULTS
## (a type missing from both: 0).
static func bullet_default(t: String, field: String, decrepit: bool = false) -> float:
	var e = pack().get(t, {}).get(field, null)
	if e is Dictionary or e is float or e is int:
		return baked(t, field, decrepit)
	var row = BULLET_DEFAULTS.get(t, null)
	var k := BULLET_FIELDS.find(field)
	if row == null or k < 0:
		return 0.0
	return float(row[k][1 if decrepit else 0])


func _get(property: StringName) -> Variant:
	var k := String(property)
	if _values.has(k):
		return _values[k]
	return _key_default(k)


func _set(property: StringName, val: Variant) -> bool:
	var k := String(property)
	if k.find("/") < 0 or not (val is float or val is int):
		return false
	var d = _key_default(k)
	if d != null and is_equal_approx(float(d), float(val)):
		_values.erase(k)                  # back at the pack value: follow pack.json again
	else:
		_values[k] = float(val)
	return true


func _get_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	const HINTS := {"bump": "0,4,0.01,or_greater", "emission": "0,4,0.01,or_greater", "bullet_stop_mm": "0,2000,0.5,or_greater",
		"ricochet_deg": "0,90,0.5", "decal": "0,200,0.5,or_greater"}
	for t in pack():
		for field in FIELDS + BULLET_FIELDS:
			for k in [t + "/" + field, t + "/" + field + "_decrepit"]:
				var u := PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_SCRIPT_VARIABLE
				if _values.has(k):
					u |= PROPERTY_USAGE_STORAGE
				out.append({"name": k, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE,
					"hint_string": HINTS.get(field, "0,1,0.01"), "usage": u})
	for k in _values:                     # stored values of types the pack no longer has: keep them
		if _key_default(k) == null:
			out.append({"name": k, "type": TYPE_FLOAT, "usage": PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_SCRIPT_VARIABLE})
	return out


func _property_can_revert(property: StringName) -> bool:
	return _key_default(String(property)) != null


func _property_get_revert(property: StringName) -> Variant:
	return _key_default(String(property))


# ------------------------------------------------------------------ materials
## The surface data of a source (GLB) material: types, single type, maps. {} = no library, no maps.
static func info_of(src: Material) -> Dictionary:
	if src == null:
		return {}
	if src.has_meta(META):                # a pack copy already set up: its original GLB data (no compounding)
		return src.get_meta(META)
	var ex = src.get_meta("extras", {})
	if not ex is Dictionary:
		ex = {}
	var listed: Array = []
	var lst = ex.get("psx_material_types", [])
	if lst is String:
		lst = [lst]
	if lst is Array:
		for t in lst:
			if has_type(String(t)) and not String(t) in listed:
				listed.append(String(t))
	var single := String(ex.get("psx_material_type", ""))
	if not has_type(single) or listed.size() > 1:
		single = ""                        # 10a fix: a MIXED material (2+ listed types) uses the multi-type model even
		                                   # when the exporter also wrote its main type in psx_material_type
	if single == "" and listed.size() == 1:
		single = listed[0]
	var nt: Texture2D = null
	var rt: Texture2D = null
	var et: Texture2D = null
	var gs := 1.0
	var ge := 1.0
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		if b.normal_enabled and b.normal_texture != null:
			nt = b.normal_texture
			gs = b.normal_scale
		rt = b.roughness_texture if b.roughness_texture != null else b.metallic_texture
		if src is ORMMaterial3D and (src as ORMMaterial3D).orm_texture != null:
			rt = (src as ORMMaterial3D).orm_texture
		if b.emission_enabled and b.emission_texture != null:
			et = b.emission_texture
		if b.emission_enabled:
			ge = b.emission_energy_multiplier
	if listed.is_empty() and single == "" and nt == null and rt == null:
		return {}
	if single != "" and listed.is_empty():
		listed = [single]
	var pb := float(ex.get("psx_bump", -1.0)) if (ex.get("psx_bump", null) is float or ex.get("psx_bump", null) is int) else -1.0
	return {"types": listed, "single": single, "normal": nt, "orm": rt, "emission": et, "glb_normal_scale": gs, "glb_emission": ge, "psx_bump": pb}


## Whether a material with this info is shaded per pixel (it has a normal map; not "painted").
static func per_pixel(info: Dictionary, mode: String) -> bool:
	return mode != "painted" and info.get("normal", null) != null


## The material numbers for `info` now (see the class doc): roughness and metallic are scales of the ORM map
## when "uses_orm", else values; specular, normal_scale, emission (-1 = leave the material's own).
static func params(info: Dictionary) -> Dictionary:
	var l := lib()
	var p := {"uses_orm": info.get("orm", null) != null, "roughness": 1.0, "metallic": 1.0, "specular": 0.5,
		"normal_scale": float(info.get("glb_normal_scale", 1.0)), "emission": -1.0}
	var ts: Array = info.get("types", [])
	var single := String(info.get("single", ""))
	if single != "":
		p["uses_orm"] = false
		p["roughness"] = l.value(single, "roughness")
		p["metallic"] = l.value(single, "metallic")
		p["specular"] = l.value(single, "specular")
		p["normal_scale"] = l.value(single, "bump")
		if baked(single, "emission") > 0.0 or baked(single, "emission", true) > 0.0 or l.value(single, "emission") > 0.0:
			p["emission"] = _emission(info, single, l)
		return p
	if ts.is_empty():                     # maps but no library types: the map as baked, no specular (old look)
		p["specular"] = 0.0
		if not p["uses_orm"]:
			p["roughness"] = 1.0
			p["metallic"] = 0.0
		return p
	var rs := 0.0; var ms := 0.0; var mn := 0; var sp := 0.0; var em := 0.0; var en := 0
	var gmax := 0.0
	var top := ""                         # the type with the highest pristine bump (the normal map strength)
	for t in ts:
		if top == "" or baked(t, "bump") > baked(top, "bump"):
			top = t
	for t in ts:
		var b := baked(t, "roughness")
		rs += l.value(t, "roughness") / b if b > EPS else 1.0
		gmax = maxf(gmax, b)
		var bm := baked(t, "metallic")
		if bm > EPS:
			ms += l.value(t, "metallic") / bm
			mn += 1
		sp += l.value(t, "specular")
		if baked(t, "emission") > 0.0 or baked(t, "emission", true) > 0.0:
			em += _emission(info, t, l)
			en += 1
	var n := float(ts.size())
	var r := rs / n
	if gmax > EPS:
		r = minf(r, 1.0 / gmax)           # the roughest baked pixel stays <= 1
	if p["uses_orm"]:
		p["roughness"] = r
		p["metallic"] = ms / mn if mn > 0 else 1.0
	else:                                 # types listed but no map: the mean values
		var rv := 0.0; var mv := 0.0
		for t in ts:
			rv += l.value(t, "roughness"); mv += l.value(t, "metallic")
		p["roughness"] = rv / n
		p["metallic"] = mv / n
	p["specular"] = sp / n
	# mixed: the per-type bump ratios are baked into the normal map; its strength is psx_bump (the highest
	# pristine bump of the types), scaled live by that type's live bump / pack pristine bump
	var pb := float(info.get("psx_bump", -1.0))
	if pb < 0.0:
		pb = baked(top, "bump")
	var tb := baked(top, "bump")
	p["normal_scale"] = pb * (l.value(top, "bump") / tb if tb > EPS else 1.0)
	if en > 0:
		p["emission"] = em / float(en)
	return p


## Emission energy of type `t` on a material: the exported energy (the GLB emissive strength, e.g. the sign
## panel 1.5) x live emission / pack pristine emission. Pristine 0: the live value itself.
static func _emission(info: Dictionary, t: String, l: PsxMaterialLibrary) -> float:
	var pr := baked(t, "emission")
	if pr > EPS:
		return float(info.get("glb_emission", 1.0)) * l.value(t, "emission") / pr
	return l.value(t, "emission")


## The glow energy now of an emissive pack material by its GLOWING type (batch 7e: powered screens and panels):
## `t`, else the first type of the material with a pack emission > 0 (neon): the exported energy x live / pack
## pristine emission of that type. -1: no glowing
## type (keep the GLB energy). Since the 10a rule a mixed material (plastic + neon) uses the multi-type model, so
## params().emission is the same mean over its glowing types; owners of own copies (register, fridge) call this.
static func glow_energy(m: Material, t: String = "") -> float:
	var info := info_of(m)
	if info.is_empty():
		return -1.0
	var l := lib()
	if t == "":
		for k in info.get("types", []):
			if baked(String(k), "emission") > EPS or baked(String(k), "emission", true) > EPS:
				t = String(k)
				break
	if t == "" or l == null:
		return -1.0
	return _emission(info, t, l)


## Own copies of every emissive material under `root` (one copy per material, set as surface override on each
## mesh using it), NOT tracked by the library: the owner sets their energy (power on / off, flicker) and refreshes
## them on library and deterioration changes. Returns the copies. Skips meshes in `skip`.
static func own_emissive(root: Node, skip: Array = []) -> Array[BaseMaterial3D]:
	var out: Array[BaseMaterial3D] = []
	var copies := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if skip.has(mi):
			continue
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for s in m3.mesh.get_surface_count():
			var m := m3.get_active_material(s) as BaseMaterial3D
			if m == null or not m.emission_enabled:
				continue
			if out.has(m):
				continue                                  # already an own copy
			if not copies.has(m):
				var own := m.duplicate() as BaseMaterial3D   # keeps the library info meta
				copies[m] = own
				out.append(own)
			m3.set_surface_override_material(s, copies[m])
	return out


## Set up a pack copy `d` of source material `src` for lighting `mode`: keeps the maps, sets the library numbers
## and tracks it for live updates. No library data and no maps: nothing changes (roughness 1, specular 0 stay).
## Returns the info ({} = untouched).
static func setup(d: Material, src: Material, mode: String) -> Dictionary:
	var info := info_of(src)
	if info.is_empty():
		return {}
	d.set_meta(META, info)
	if d is BaseMaterial3D:
		var b := d as BaseMaterial3D
		if per_pixel(info, mode):
			b.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		if String(info.get("single", "")) != "":   # one type: the values directly, not the baked map
			b.roughness_texture = null
			b.metallic_texture = null
			if b is ORMMaterial3D:
				(b as ORMMaterial3D).orm_texture = null
	elif d is ShaderMaterial:
		var sm := d as ShaderMaterial
		sm.set_shader_parameter("normal_tex", info.get("normal", null))
		sm.set_shader_parameter("use_normal", info.get("normal", null) != null)
		sm.set_shader_parameter("orm_tex", info.get("orm", null))
		sm.set_shader_parameter("emission_tex", info.get("emission", null))
	track(d)
	return info


## Follow `m` live (preset edits, deterioration). Its META info must be set (setup does it; a duplicate keeps it).
static func track(m: Material) -> void:
	if m == null or not m.has_meta(META):
		return
	lib()
	for w in _tracked:
		if (w as WeakRef).get_ref() == m:
			apply(m)
			return
	_tracked.append(weakref(m))
	apply(m)


## Write the current library numbers into one tracked material.
static func apply(m: Material) -> void:
	var info: Dictionary = m.get_meta(META, {})
	if info.is_empty():
		return
	var p := params(info)
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		b.roughness = p["roughness"]
		b.metallic = p["metallic"]
		b.metallic_specular = p["specular"]
		if b.normal_enabled:
			b.normal_scale = p["normal_scale"]
		if float(p["emission"]) >= 0.0 and b.emission_enabled:
			b.emission_energy_multiplier = p["emission"]
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("use_orm", p["uses_orm"])
		sm.set_shader_parameter("roughness", p["roughness"])
		sm.set_shader_parameter("metallic", p["metallic"])
		sm.set_shader_parameter("specular", p["specular"])
		sm.set_shader_parameter("normal_scale", p["normal_scale"])
		sm.set_shader_parameter("emission_energy", maxf(float(p["emission"]), 0.0) if info.get("emission", null) != null else 0.0)


## Apply the library to every tracked material (preset saved, deterioration changed).
static func refresh_all() -> void:
	var keep: Array = []
	for w in _tracked:
		var m = (w as WeakRef).get_ref()
		if m != null:
			apply(m)
			keep.append(w)
	_tracked = keep


## The number of live materials the library drives (tests).
static func tracked_count() -> int:
	var n := 0
	for w in _tracked:
		if (w as WeakRef).get_ref() != null:
			n += 1
	return n
