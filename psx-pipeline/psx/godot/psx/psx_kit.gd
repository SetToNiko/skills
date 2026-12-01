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


static func prop(a: Dictionary, frozen: bool = false) -> PsxProp:
	var p := PsxProp.new()
	p.asset_scene = load(String(a["glb"])) as PackedScene
	p.lighting = String(a.get("lighting", "hybrid"))
	p.prop_mass = float(a.get("mass", 0.3))
	p.freeze = frozen
	p.name = String(a["name"])
	return p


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
static func ground(parent: Node, size: float = 40.0) -> void:
	if _grid_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		img.fill(Color(0.33, 0.32, 0.30))
		for i in 32:
			img.set_pixel(i, 0, Color(0.5, 0.48, 0.45)); img.set_pixel(0, i, Color(0.5, 0.48, 0.45))
		_grid_mat = StandardMaterial3D.new()
		_grid_mat.albedo_texture = ImageTexture.create_from_image(img)
		_grid_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_grid_mat.uv1_scale = Vector3(size, size, 1)   # one grid cell = 1 m
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(size, 0.2, size)
	cs.shape = bs; cs.position = Vector3(0, -0.1, 0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(size, size); pm.material = _grid_mat
	mi.mesh = pm
	sb.add_child(cs); sb.add_child(mi)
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
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	cl.add_child(l)
	parent.add_child(cl)
	return l


## P toggles the render size between 640 x 480 (default, readable) and 320 x 240 (PS1 low resolution).
static func toggle_ps1_resolution(node: Node) -> String:
	var w := node.get_window()
	var low := w.content_scale_size.x != 320
	w.content_scale_size = Vector2i(320, 240) if low else Vector2i(640, 480)
	return "320 x 240" if low else "640 x 480"
