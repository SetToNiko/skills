class_name PsxWind
extends Node
## The shared in-engine wind (S4, psx-pipeline batch 7d; decisions A5 Q1, A17 Q1, C7, C16, "wind + cables brought
## forward with 7d"). ONE wind per game: a direction, a steady speed and gusts, from the live preset
## res://psx/presets/wind.tres (PsxWindPreset, pristine / decrepit). Everything that sways reads it:
## - shaders: the atlas shaders include psx_wind.gdshaderinc (uniform psx_wind = the wind velocity, set here each
##   frame on every material passed to register()); a mesh opts in with the instance uniform wind_span:
##   the awning valance and the noren (PsxClothWind, mode 1), sway-mode cables (PsxCable, mode 2), the sack's knot
##   ears (PsxSoftSack, mode 3). Cheap: no process per mesh, the GPU moves the vertices.
## - code: at(pos) (the open umbrella's drag, PsxUmbrella).
## One driver node (made on first use, like the PsxTuning watcher) advances the wind clock and pushes the uniform;
## that is the whole idle cost (a few materials per frame).
## HOOK (the later dynamic environment: weather, shelter, indoors): `source`, a Callable (pos: Vector3, wind: Vector3)
## -> Vector3 that replaces the wind at a position (code users); `scale` multiplies the shader wind (a calm night = 0).
## displace() is the GDScript twin of the shader formula (tests measure it; change both together).

const PRESET_PATH := "res://psx/presets/wind.tres"
## Air density (kg/m^3) for drag forces (PsxUmbrella).
const AIR_DENSITY := 1.2

## The wind clock (s): advanced by the driver every frame. Tests may set it.
static var time := 0.0
## The wind velocity now (m/s, world; horizontal), before `source` and `scale`.
static var current := Vector3.ZERO
## How far into a gust the wind is now (0 = steady, 1 = the top of a strong gust).
static var gust := 0.0
## HOOK (dynamic environment): Callable(pos: Vector3, wind: Vector3) -> Vector3. Empty = the preset wind everywhere.
static var source: Callable
## HOOK: a factor on the wind for every user (1 = the preset; 0 = still air).
static var scale := 1.0
## The preset in use (null = the shared live wind.tres). Tests may set their own.
static var preset: PsxWindPreset
## Seed of the gust pattern.
static var seed := 7
static var _driver: PsxWind
static var _mats: Array = []          # WeakRef of every registered material
static var _cloth: Dictionary = {}    # cloth_material cache


## The settings in use.
static func settings() -> PsxWindPreset:
	if preset != null:
		return preset
	var p := PsxTuning.live(PRESET_PATH) as PsxWindPreset
	if p == null:
		p = PsxWindPreset.new()
		preset = p
	return p


## The wind at a world position (m/s): the preset wind (with gusts) through the `source` hook, times `scale`.
static func at(pos: Vector3 = Vector3.ZERO) -> Vector3:
	_ensure_driver()
	var w := current
	if source.is_valid():
		w = source.call(pos, w)
	return w * scale


## The preset wind at clock time t (m/s): direction (veering slowly), steady speed + gusts.
static func sample(t: float) -> Vector3:
	var st := settings()
	var g := gust_at(t)
	var a := deg_to_rad(st.f("direction_deg") + st.f("veer_deg") * sin(TAU * t / 37.0 + float(seed)))
	return Vector3(cos(a), 0.0, sin(a)) * (st.f("strength") + st.f("gust_strength") * g)


## The gust at clock time t (0..1): one gust per gust_every_s period at a seeded time in it, a sin^2 rise and fall
## over gust_length_s, a seeded height 0.5..1.
static func gust_at(t: float) -> float:
	var st := settings()
	var every := maxf(st.f("gust_every_s"), 0.1)
	var length := maxf(st.f("gust_length_s"), 0.05)
	var k0 := floorf(t / every)
	var g := 0.0
	for dk in [-1.0, 0.0, 1.0]:
		var k: float = k0 + dk
		var start := k * every + _hash(k) * maxf(every - length, 0.0)
		var x := (t - start) / length
		if x > 0.0 and x < 1.0:
			g = maxf(g, (0.5 + 0.5 * _hash(k + 977.0)) * pow(sin(PI * x), 2.0))
	return g


static func _hash(k: float) -> float:
	return fposmod(sin(k * 12.9898 + float(seed) * 78.233) * 43758.5453, 1.0)


## Register a material whose shader includes psx_wind.gdshaderinc: the driver sets its psx_wind uniform each frame.
static func register(m: Material) -> void:
	if m == null or not m is ShaderMaterial:
		return
	for r in _mats:
		if (r as WeakRef).get_ref() == m:
			return
	_mats.append(weakref(m))
	(m as ShaderMaterial).set_shader_parameter("psx_wind", Vector4(current.x, current.y, current.z, gust) * scale)
	_ensure_driver()


## The registered materials still alive.
static func materials() -> Array[Material]:
	var out: Array[Material] = []
	for r in _mats:
		var m = (r as WeakRef).get_ref()
		if m != null:
			out.append(m)
	return out


static func _ensure_driver() -> void:
	if Engine.is_editor_hint():
		return
	if _driver != null and is_instance_valid(_driver):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_driver = PsxWind.new()
	_driver.name = "PsxWind"
	current = sample(time)
	tree.root.add_child.call_deferred(_driver)


## Game event (physics QA job 1): a gust began (its peak strength, m/s over the steady wind). On PsxEvents too.
signal gusted(strength: float)
var _in_gust := false


## Advance the clock, update the wind and push it to the registered materials.
func _process(delta: float) -> void:
	time += delta
	PsxWind.update()
	var g := gust > 0.05
	if g and not _in_gust:
		var st := PsxWind.settings()
		var peak := st.f("gust_strength") if st != null and "gust_strength" in st else gust
		gusted.emit(peak)
		PsxEventBus.send(&"gusted", self, {"strength": peak, "wind": current})
	_in_gust = g


## Recompute the wind at the current clock and push it to the materials (the driver does this every frame).
static func update() -> void:
	current = sample(time)
	gust = gust_at(time)
	var u := Vector4(current.x, current.y, current.z, gust) * scale
	var keep: Array = []
	for r in _mats:
		var m = (r as WeakRef).get_ref()
		if m != null:
			(m as ShaderMaterial).set_shader_parameter("psx_wind", u)
			keep.append(r)
	_mats = keep


## The GDScript twin of psx_wind_vertex (psx_wind.gdshaderinc): where model-space vertex v (second UV w2) of a mesh
## with global transform `model` and instance uniforms span / wave / push goes in wind `wind` (world m/s) at time t.
static func displace(v: Vector3, w2: Vector2, model: Transform3D, span: Vector4, wave: Vector4, push: Vector4,
		wind: Vector3, t: float) -> Vector3:
	var mode := span.x
	if mode < 0.5:
		return v
	var lw := model.basis.inverse() * wind
	var amp := span.w
	var ph := TAU * wave.x * t + wave.y
	if mode < 1.5:
		var wgt := clampf((span.y - v.y) / maxf(span.z, 0.001), 0.0, 1.0)
		var d := lw * amp * wgt * (0.65 + 0.35 * sin(ph + v.x * 2.0))
		v += d
		v.y += d.length() * 0.35 * wgt
		if push.w > 0.0:
			var dx := v.x - push.x
			var f := clampf(1.0 - absf(dx) / maxf(wave.z, 0.01), 0.0, 1.0)
			var side := 1.0 if dx >= 0.0 else -1.0
			v.x += side * push.w * f * wgt
			v.z += wave.w * push.w * 0.6 * f * wgt
			v.y += push.w * 0.25 * f * wgt
		return v
	if mode < 2.5:
		var tt := clampf(w2.x, 0.0, 1.0)
		var wg := 4.0 * tt * (1.0 - tt)
		var dd := lw * amp * wg * (0.6 + 0.4 * sin(ph + tt * 2.5))
		v += dd
		v.y += dd.length() * 0.3
		return v
	var e := clampf((v.y - span.y) / maxf(span.z, 0.001), 0.0, 1.0)
	e *= e
	var o := sin(ph + v.x * 40.0 + v.z * 40.0)
	var side3 := Vector3(-lw.z, 0.0, lw.x)
	return v + (lw * (0.6 + 0.4 * o) + side3 * 0.5 * o) * amp * e


## The largest displacement of a mesh's vertices now (m): displace() over every vertex of every surface, with the
## mesh instance's own instance uniforms and the wind at(). Tests and debugging.
static func max_offset(mi: MeshInstance3D, t: float = -1.0) -> float:
	if mi == null or mi.mesh == null:
		return 0.0
	var span: Vector4 = mi.get_instance_shader_parameter("wind_span") if mi.get_instance_shader_parameter("wind_span") != null else Vector4.ZERO
	var wave: Vector4 = mi.get_instance_shader_parameter("wind_wave") if mi.get_instance_shader_parameter("wind_wave") != null else Vector4(1, 0, 0.5, 1)
	var push: Vector4 = mi.get_instance_shader_parameter("wind_push") if mi.get_instance_shader_parameter("wind_push") != null else Vector4.ZERO
	var w := at(mi.global_position)
	var tt := time if t < 0.0 else t
	var best := 0.0
	for s in mi.mesh.get_surface_count():
		if not PsxWind.sways(mi.get_active_material(s)):
			continue
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv2 = arr[Mesh.ARRAY_TEX_UV2]
		for i in vs.size():
			var w2: Vector2 = (uv2 as PackedVector2Array)[i] if uv2 != null else Vector2.ZERO
			best = maxf(best, PsxWind.displace(vs[i], w2, mi.global_transform, span, wave, push, w, tt).distance_to(vs[i]))
	return best


## A material that takes the wind (its shader includes psx_wind.gdshaderinc).
static func sways(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("psx_wind")


## The wind version of a pack material (a StandardMaterial3D copy made for the pack: albedo texture, alpha scissor,
## maps): the atlas shader (with its surface layers, live library numbers) made double-sided when `src` is, and
## registered. The colour (albedo_color: a building tint) goes to the mesh's instance uniform tint_color (linear):
## see cloth_tint(). One material per source material and mode.
static func cloth_material(src: Material, mode: String) -> Material:
	if not src is BaseMaterial3D or (src as BaseMaterial3D).albedo_texture == null:
		return src
	var b := src as BaseMaterial3D
	var key := "%d|%s" % [src.get_instance_id(), mode]
	if _cloth.has(key) and is_instance_valid(_cloth[key]):
		return _cloth[key]
	var base := PsxProp.atlas_material(b.albedo_texture, mode, false, src)
	var sm := base.duplicate() as ShaderMaterial
	if b.cull_mode == BaseMaterial3D.CULL_DISABLED:
		sm.shader = PsxWind.two_sided_shader(sm.shader)
	sm.set_meta("psx_two_sided", b.cull_mode == BaseMaterial3D.CULL_DISABLED)
	sm.set_meta("psx_wind_src", src.resource_name)
	sm.resource_name = "%s_wind" % src.resource_name
	PsxMaterialLibrary.track(sm)
	register(sm)
	_cloth[key] = sm
	return sm


## The linear tint for tint_color of a cloth made from `src` (its albedo colour: a building tint), white if none.
static func cloth_tint(src: Material) -> Color:
	if src is BaseMaterial3D:
		var c := (src as BaseMaterial3D).albedo_color
		return Color(c.r, c.g, c.b, 1.0).srgb_to_linear()
	return Color.WHITE


static var _two: Dictionary = {}


## The double-sided variant of a pack atlas shader (cull_back -> cull_disabled; made once in code).
static func two_sided_shader(base: Shader) -> Shader:
	if base == null or not base.code.contains("cull_back"):
		return base
	if not _two.has(base):
		var sh := Shader.new()
		sh.code = base.code.replace("cull_back", "cull_disabled")
		_two[base] = sh
	return _two[base]
