class_name PsxKit
extends RefCounted
## Shared helpers for the hub, zoo, gym and museum (psx-pipeline): the manifest, labels,
## simple geometry, the 1 m grid floor, the HUD, and the PS1 resolution toggle.

const MANIFEST := "res://psx_manifest.json"
const GREEN := Color(0.3, 0.9, 0.35)
const ORANGE := Color(1.0, 0.6, 0.15)
const RED := Color(0.95, 0.25, 0.2)
const SIGN := Color(0.95, 0.93, 0.85)

static var _grid_mat: StandardMaterial3D


static func manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {"pack": {"name": "(no manifest)"}, "assets": []}
	var d = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return d if d is Dictionary else {"pack": {"name": "(bad manifest)"}, "assets": []}


static func assets() -> Array:
	return manifest().get("assets", [])


## A prop of a manifest asset. For a family atlas (soda cans), variant picks the brand: the same base mesh
## with the texture offset to that cell. Empty: the first variant.
static func prop(a: Dictionary, frozen: bool = false, variant: String = "") -> PsxProp:
	var p: PsxProp = PsxVending.new() if a.get("vending", false) else PsxKit.soft_prop(a)
	if p is PsxVending:
		# For a machine, `variant` is its skin (PsxKit.prop(asset, false, "pepzi")).
		var sk = a.get("skins")
		(p as PsxVending).skins = sk if sk is Dictionary else {}
		(p as PsxVending).skin = variant
	else:
		p.variant = variant
	p.asset_scene = load(String(a["glb"])) as PackedScene
	p.lighting = String(a.get("lighting", "hybrid"))
	p.prop_mass = float(a.get("mass", 0.3))
	p.freeze = frozen
	p.name = String(a["name"]) if variant == "" else "%s_%s" % [a["name"], variant]
	return p


## The soft preset of a manifest asset ("bag", "cap", or "" if it is not soft). The manifest has soft_preset
## (plan.setup.soft_body.preset, psx-godot.sh sync); older manifests only soft: true (= "bag").
static func soft_preset(a: Dictionary) -> String:
	var sp = a.get("soft_preset")
	if sp is String and sp != "":
		return sp
	return "bag" if a.get("soft", false) else ""


## An empty prop of the right class for a non-vending asset: PsxSoftBag (soft preset "bag"), PsxSoftCap ("cap"),
## else PsxProp. An unknown soft preset is built as a rigid PsxProp with a warning (psx-pipeline:soft-body).
static func soft_prop(a: Dictionary) -> PsxProp:
	match PsxKit.soft_preset(a):
		"bag":
			return PsxSoftBag.new()
		"cap":
			return PsxSoftCap.new()
		"":
			return PsxProp.new()
		var other:
			push_warning("PsxKit: %s has the unknown soft preset '%s': built as a rigid prop" % [a.get("name", "?"), other])
			return PsxProp.new()


## Shelving from a gondola kit asset: config keys are PsxGondola properties (bays, double_sided, end_caps,
## shelf_heights, peg_bays, stock, stock_depth (0 = the store layout's fill), hook_depth (0 = the layout's fill), stock_seed,
## interactive, prices, price_default).
static func gondola(a: Dictionary, config: Dictionary = {}) -> PsxGondola:
	var g := PsxGondola.new()
	g.kit_scene = load(String(a["glb"])) as PackedScene
	g.lighting = String(a.get("lighting", "hybrid"))
	for k in config:
		g.set(k, config[k])
	g.name = String(a["name"])
	return g


## The mass of each body of an asset (multi-body assets, psx_body = "separate": one entry per body, from psx_mass;
## the unmarked rest weighs the manifest mass). One-body assets: [manifest mass]. The Gym sorts by the heaviest body.
static func body_masses(a: Dictionary) -> Array[float]:
	var base := float(a.get("mass", 0.3))
	var out: Array[float] = []
	var ps := load(String(a.get("glb", ""))) as PackedScene
	if ps == null:
		return [base]
	var v := ps.instantiate()
	var marked := PsxProp.separate_nodes(v)
	var rest := 0
	for c in v.get_children():
		if c is Node3D and not marked.has(c):
			rest += 1
	if rest > 0 or marked.is_empty():
		out.append(base)
	for n in marked:
		out.append(PsxProp.node_mass(n, base))
	v.free()
	return out


## The manifest asset with this name ({} if none). Game code: PsxKit.prop(PsxKit.asset("soda_can_330"), false, "funta").
static func asset(asset_name: String) -> Dictionary:
	for a in assets():
		if String(a["name"]) == asset_name:
			return a
	return {}


## The variant names of a manifest asset (empty if it is not a family atlas).
static func variant_names(a: Dictionary) -> Array:
	var out: Array = []
	var raw = a.get("variants")
	if not raw is Array:
		return out
	for v in raw:
		out.append(String(v["name"]) if v is Dictionary else String(v))
	return out


## The display title of a variant ("nineup" -> "9UP") from the manifest variants; the name if it has none.
static func variant_title(a: Dictionary, vname: String) -> String:
	var raw = a.get("variants")
	if raw is Array:
		for v in raw:
			if v is Dictionary and String(v.get("name", "")) == vname:
				return String(v.get("title", vname))
	return vname


## Variant number i of an asset, cycling through its variants ("" if it has none). The gym uses it for variety.
static func variant_at(a: Dictionary, i: int) -> String:
	var vs := PsxKit.variant_names(a)
	return "" if vs.is_empty() else String(vs[i % vs.size()])


## A text sign. billboard = turn to the camera (labels in the zoo).
static func label(parent: Node, text: String, pos: Vector3, size: int = 48, color: Color = SIGN, billboard: bool = false, yaw_deg: float = 0.0, width_m: float = 2.2) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.003
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.width = width_m / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	l.position = pos
	l.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(l)
	return l


static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, solid: bool = true) -> Node3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new(); m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.material = mat
	mi.mesh = m
	if not solid:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	sb.add_child(cs); sb.add_child(mi)
	sb.position = pos
	parent.add_child(sb)
	return sb


## Floor with a 1 m grid (scale reference) and a collision box. Top at y = 0.
## The 1 m grid floor: a square of `size` metres centred on `center` (only x and z are used).
static func ground(parent: Node, size: float = 40.0, center: Vector3 = Vector3.ZERO) -> void:
	if _grid_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		img.fill(Color(0.33, 0.32, 0.30))
		for i in 32:
			img.set_pixel(i, 0, Color(0.5, 0.48, 0.45)); img.set_pixel(0, i, Color(0.5, 0.48, 0.45))
		_grid_mat = StandardMaterial3D.new()
		_grid_mat.albedo_texture = ImageTexture.create_from_image(img)
		_grid_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_grid_mat.uv1_triplanar = true                 # one grid cell = 1 m, whatever the floor size
		_grid_mat.uv1_world_triplanar = true
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(size, 0.2, size)
	cs.shape = bs; cs.position = Vector3(0, -0.1, 0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(size, size); pm.material = _grid_mat
	mi.mesh = pm
	sb.add_child(cs); sb.add_child(mi)
	sb.position = Vector3(center.x, 0, center.z)
	parent.add_child(sb)


static func environment(parent: Node, ambient: float = 0.45, sun: float = 1.0) -> Array:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.07, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.9)
	env.ambient_light_energy = ambient
	var we := WorldEnvironment.new(); we.environment = env
	parent.add_child(we)
	var dl := DirectionalLight3D.new()
	dl.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-35), 0)
	dl.light_energy = sun
	dl.shadow_enabled = false            # the PS1 had no real-time shadows
	parent.add_child(dl)
	return [env, dl]


## Scale reference: a 1.75 m person (grey capsule) with a label.
static func person(parent: Node, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new(); c.radius = 0.25; c.height = 1.75
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.55, 0.55, 0.6)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	c.material = mat; mi.mesh = c
	mi.position = pos + Vector3(0, 0.875, 0)
	parent.add_child(mi)
	PsxKit.label(parent, "1.75 m", pos + Vector3(-0.2, 1.95, 0), 24, SIGN, true, 0.0, 0.6)


## HUD text at the top left. Returns the Label so the level can update it.
static func hud(parent: Node, text: String) -> Label:
	var cl := CanvasLayer.new()
	var l := Label.new()
	l.text = text
	l.position = Vector2(8, 6)
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	cl.add_child(l)
	parent.add_child(cl)
	return l


## P toggles the render size between 640 x 480 (default, readable) and 320 x 240 (PS1 low resolution).
## P cycles the render resolution: 1920 x 1080 (the project setting) -> 640 x 480 -> 320 x 240 -> 1920 x 1080.
## The project renders a fixed 1920 x 1080 image (stretch mode viewport, aspect keep) and scales it to the
## window. HUD sizes are set for 1080 lines. The low settings are a preview of a PS1 look only; the final post-processing
## belongs to the game.
static func toggle_ps1_resolution(node: Node) -> String:
	var w := node.get_window()
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	match w.content_scale_size.x:
		1920:
			w.content_scale_size = Vector2i(640, 480)
		640:
			w.content_scale_size = Vector2i(320, 240)
		_:
			w.content_scale_size = Vector2i(1920, 1080)
	return "%d x %d" % [w.content_scale_size.x, w.content_scale_size.y]
