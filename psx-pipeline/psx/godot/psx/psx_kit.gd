class_name PsxKit
extends RefCounted
## Shared helpers for the hub, zoo, gym and museum (psx-pipeline): the manifest, labels,
## simple geometry, the 1 m grid floor, the HUD, and the PS1 resolution toggle.

const MANIFEST := "res://psx_manifest.json"
const GREEN := Color(0.3, 0.9, 0.35)
const ORANGE := Color(1.0, 0.6, 0.15)
const RED := Color(0.95, 0.25, 0.2)
const SIGN := Color(0.95, 0.93, 0.85)

static var _grid_mat: Material
## Template surface textures (physics QA A8: res://textures/surfaces/, data in surfaces.json).
const SURFACES := "res://textures/surfaces/surfaces.json"
static var _surfaces: Dictionary = {}
static var _surface_mats: Dictionary = {}
## Relief meshes per kind, surface, size, tint and deterioration (relief_mesh).
static var _relief_meshes: Dictionary = {}
## Walls at the edge of an auto floor: physics layer 1 (the player and props), never seen.
const FLOOR_KERB_H := 0.12
const FLOOR_KERB_W := 0.2
const FLOOR_WALL_H := 3.0
static var _vehicles: Dictionary = {}
static var _glb_info: Dictionary = {}


static func manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {"pack": {"name": "(no manifest)"}, "assets": []}
	var d = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return d if d is Dictionary else {"pack": {"name": "(bad manifest)"}, "assets": []}


static func assets() -> Array:
	return manifest().get("assets", [])


## A prop of a manifest asset. For a family atlas (soda cans), variant picks the brand: the same base mesh
## with the texture offset to that cell. Empty: the first variant.
## Multi-form families (bottle: 3 meshes in one GLB; manifest variants {name, title, mesh}): `form` picks the mesh
## (empty: the mesh of the first manifest variant with that name; crates share names across meshes ("black"), so
## pass the form). The mass follows the form (manifest mass {form: [full, empty]}).
static func prop(a: Dictionary, frozen: bool = false, variant: String = "", form: String = "") -> PsxProp:
	var p: PsxProp = PsxVending.new() if a.get("vending", false) else PsxKit.soft_prop(a)
	if p is PsxVending:
		# For a machine, `variant` is its skin (PsxKit.prop(asset, false, "pepzi")).
		var sk = a.get("skins")
		(p as PsxVending).skins = sk if sk is Dictionary else {}
		(p as PsxVending).skin = variant
	else:
		p.variant = variant
		if form == "" and variant != "":
			form = PsxKit.variant_form(a, variant)
		p.form = form
	p.asset_scene = load(String(a["glb"])) as PackedScene
	p.lighting = String(a.get("lighting", "hybrid"))
	p.prop_mass = PsxKit.mass_of(a, form)
	p.freeze = frozen
	p.name = String(a["name"]) if variant == "" else "%s_%s" % [a["name"], variant]
	return p


## A pole kit (manifest kit "pole": utility_pole): modules for PsxPole, not props. The Zoo shows configured poles;
## the Gym and the Museum skip it; the smoke test builds a full PsxPole.
static func is_pole(a: Dictionary) -> bool:
	return str(a.get("kit")) == PsxPole.KIT


## A pole of a manifest pole kit asset (a PsxPole; config keys are PsxPole properties: shaft, crossarms,
## insulators_per_arm, side_anchors, side_anchor_angle, sign_mounts (Array of PsxPoleSign), sleeve, plate,
## plate_angle, step_bolts). Set its position before or after add_child (it snaps to the grid).
static func pole(a: Dictionary, config: Dictionary = {}) -> PsxPole:
	var p := PsxPole.new()
	p.kit_asset = String(a.get("name", ""))
	for k in config:
		if k == "sign_mounts":
			var arr: Array[PsxPoleSign] = []
			arr.assign(config[k])
			p.sign_mounts = arr
		else:
			p.set(k, config[k])
	p.name = String(a.get("name", "Pole"))
	return p


## A fixture (pack grid tier "fixture"): manifest tier "fixture" and static not false. Machines (vending) and kits
## (gondola, building) keep their own handlers, even when their entry says fixture. A counter kit (kit "counter",
## batch 7e) is a fixture: static modules (PsxCounter), not a prop (Gym and Museum skip it).
static func is_fixture(a: Dictionary) -> bool:
	if PsxKit.is_counter(a):
		return true
	if a.get("vending", false) or a.get("kit") != null:
		return false
	return str(a.get("tier")) == "fixture" and a.get("static") != false


## A grab-and-push vehicle (a node of its GLB has the glTF extra psx_vehicle: the hand trolley, the bicycle;
## PsxVehicle, batch 7c). The manifest does not carry the tag: the GLB is looked at once per run (cached).
static func is_vehicle(a: Dictionary) -> bool:
	var key := String(a.get("glb", ""))
	if key == "" or a.get("vending", false) or a.get("kit") != null:
		return false
	if not _vehicles.has(key):
		var ps := load(key) as PackedScene
		var inst := ps.instantiate() if ps != null else null
		_vehicles[key] = inst != null and PsxVehicle.is_vehicle(inst)
		if inst != null:
			inst.free()
	return bool(_vehicles[key])


## A counter kit (manifest kit "counter": shop_counter; batch 7e): modules chained through SOCKET_end (PsxCounter).
static func is_counter(a: Dictionary) -> bool:
	return str(a.get("kit")) == PsxCounter.KIT


## A counter run of a counter kit asset: the modules (variant names) in run order (PsxCounter; built at once).
static func counter(a: Dictionary, modules: PackedStringArray = PackedStringArray()) -> PsxCounter:
	var c := PsxCounter.new()
	c.asset = String(a.get("name", ""))
	if not modules.is_empty():
		c.modules = modules
	c.name = "%s_run" % a.get("name", "counter")
	c.build()
	return c


## A fixture of a manifest asset: a PsxFixture (StaticBody3D, one box per collision part, footprint grid snap).
static func fixture(a: Dictionary) -> PsxFixture:
	var f := PsxFixture.new()
	f.asset = String(a["name"])
	f.name = String(a["name"])
	f.build()
	return f


## A bottle crate (PsxCrate: slots with frozen bottles, interlock stacking): manifest "crate" true, or the asset or
## family name holds "crate" (bottle_crate).
static func is_crate(a: Dictionary) -> bool:
	if a.get("crate", false):
		return true
	return String(a.get("name", "")).contains("crate") or PsxKit.family_name(a).contains("crate")


## The family name of a manifest asset (family is a name or {name, ...}; "" if none).
static func family_name(a: Dictionary) -> String:
	var fam = a.get("family")
	if fam is Dictionary:
		return String((fam as Dictionary).get("name", ""))
	return String(fam) if fam is String else ""


## The manifest mass of an asset (kg): a number, or {form: [full, empty] or kg} per form of a multi-form family
## (`form` empty: the first form; `heaviest`: the largest). Props with psx_mass_full / psx_mass_empty extras follow
## their fill at build time anyway.
static func mass_of(a: Dictionary, form: String = "", heaviest: bool = false) -> float:
	var m = a.get("mass", 0.3)
	if m is Dictionary:
		var best := 0.0
		for k in m:
			var v = m[k]
			var kg := float(v[0]) if v is Array else float(v)
			if String(k) == form and not heaviest:
				return kg
			if heaviest:
				best = maxf(best, kg)
			elif best == 0.0:
				best = kg
		return best if best > 0.0 else 0.3
	return float(m) if m != null else 0.3


## The mesh (form) of a manifest variant: the first variant entry with that name and a "mesh" ("" if none).
static func variant_form(a: Dictionary, vname: String) -> String:
	var raw = a.get("variants")
	if raw is Array:
		for v in raw:
			if v is Dictionary and String(v.get("name", "")) == vname:
				return String(v.get("mesh", ""))
	return ""


## Variant entry i of an asset, cycling: [name, form] (form "" for one-mesh families; ["", ""] if no variants).
static func variant_entry_at(a: Dictionary, i: int) -> Array:
	var raw = a.get("variants")
	if not raw is Array or (raw as Array).is_empty():
		return ["", ""]
	var v = raw[i % (raw as Array).size()]
	if v is Dictionary:
		return [String(v.get("name", "")), String(v.get("mesh", ""))]
	return [String(v), ""]


## The soft preset of a manifest asset ("bag", "cap", "sack", "drape", or "" if it is not soft). The GLB's own glTF
## extra psx_soft_preset wins (batch 7d); else the manifest soft_preset (plan.setup.soft_body.preset, psx-godot.sh
## sync; its first word: a plan note after it is ignored); older manifests only soft: true (= "bag").
static func soft_preset(a: Dictionary) -> String:
	var g := String(PsxKit.glb_info(a).get("soft_preset", ""))
	if g != "":
		return g
	var sp = a.get("soft_preset")
	if sp is String and sp != "":
		return (sp as String).strip_edges().split(" ")[0]
	return "bag" if a.get("soft", false) else ""


## What the GLB of a manifest asset says about its behaviour class (looked at once per run, cached): soft_preset
## (psx_soft_preset), umbrella (psx_swap + psx_wind_open: PsxUmbrella), hose (psx_hose_length: PsxHose).
static func glb_info(a: Dictionary) -> Dictionary:
	var key := String(a.get("glb", ""))
	if key == "" or a.get("vending", false) or a.get("kit") != null:
		return {}
	if not _glb_info.has(key):
		var info := {}
		var ps := load(key) as PackedScene
		var inst := ps.instantiate() if ps != null else null
		if inst != null:
			var sp = PsxProp.extras_value(inst, "psx_soft_preset", null)
			if sp is String:
				info["soft_preset"] = sp
			info["umbrella"] = PsxProp.extras_value(inst, "psx_wind_open", null) != null and PsxProp.extras_value(inst, "psx_swap", null) != null
			info["hose"] = PsxProp.extras_value(inst, "psx_hose_length", null) != null
			inst.free()
		_glb_info[key] = info
	return _glb_info[key]


## An empty prop of the right class for a non-vending asset: PsxCrate (is_crate), PsxUmbrella (psx_swap +
## psx_wind_open), PsxHose (psx_hose_length), PsxSoftBag (soft preset "bag"), PsxSoftCap ("cap"), PsxSoftSack
## ("sack"), PsxDrape ("drape"), else PsxProp. An unknown soft preset is built as a rigid PsxProp with a warning (psx-pipeline:soft-body).
static func soft_prop(a: Dictionary) -> PsxProp:
	if PsxKit.is_crate(a):
		return PsxCrate.new()
	var gi := PsxKit.glb_info(a)
	if bool(gi.get("umbrella", false)):
		return PsxUmbrella.new()
	if bool(gi.get("hose", false)):
		return PsxHose.new()
	match PsxKit.soft_preset(a):
		"bag":
			return PsxSoftBag.new()
		"cap":
			return PsxSoftCap.new()
		"sack":
			return PsxSoftSack.new()
		"drape":
			return PsxDrape.new()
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
	var base := PsxKit.mass_of(a, "", true)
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
		var fill_kg := PsxKit._fill_mass(v, marked)
		out.append(fill_kg if fill_kg > 0.0 else base)
	for n in marked:
		out.append(PsxProp.node_mass(n, base))
	v.free()
	return out


## The heaviest built mass of the unmarked top-level nodes that carry psx_mass_full / psx_mass_empty (batch 7b:
## cardboard boxes are empty by default, psx_full false: 0.4..1.0 kg though the manifest says 10; the keg is full:
## 14.5). 0 if none has them.
static func _fill_mass(v: Node, marked: Array[Node3D]) -> float:
	var best := 0.0
	for c in v.get_children():
		if not c is Node3D or marked.has(c):
			continue
		var mf = PsxProp.extra(c, "psx_mass_full", null)
		var me = PsxProp.extra(c, "psx_mass_empty", null)
		if mf == null or me == null:
			continue
		best = maxf(best, float(mf) if bool(PsxProp.extra(c, "psx_full", true)) else float(me))
	return best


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


## A box (a StaticBody3D with a box shape, or only the mesh). `surface`: a template surface texture of
## res://textures/surfaces/ (surface_material: world triplanar, 1 tile = its tile size, normal map + ORM through the
## material library); its tint is `color` only for tint textures (gym_board_tint) or when `tint_surface` is set,
## else white. Without a surface: the flat colour, per vertex (as before).
## Material relief (2026-12-16): a surface with a relief kind in surfaces.json gets relief geometry cut into the box
## (`relief` "auto"; "none" = the plain box; the collision is the plain box either way): "bricks" -> a PsxBrickWall
## (the returned node), "kerb" -> chamfered long top edges, "stand" -> chamfered edges + bolt heads, "ribs" -> the tread
## ribs of the ramp plate (PsxKit.relief_mesh). Off with relief.tres `enabled`.
static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, solid: bool = true, surface: String = "", tint_surface: bool = false, relief: String = "auto") -> Node3D:
	var mi := MeshInstance3D.new()
	var m: Mesh = null
	var has := surface != "" and PsxKit.has_surface(surface)
	var tint := Color.WHITE
	if has and (tint_surface or bool(PsxKit.surfaces().get(surface, {}).get("tint", false))):
		tint = color
	var kind := (PsxKit.relief_kind(surface) if relief == "auto" else relief) if has and PsxRelief.preset().enabled else ""
	if kind == "bricks" and solid:
		var bw := PsxKit.brick_wall(parent, size, pos, surface, absi(hash(pos)) | 1, tint)
		return bw
	if kind in ["kerb", "stand", "ribs"]:
		m = PsxKit.relief_mesh(surface, size, tint, kind)
	if m == null:
		var bm := BoxMesh.new(); bm.size = size
		var mat: Material = null
		if has:
			mat = PsxKit.surface_material(surface, tint)
		else:
			var sm := StandardMaterial3D.new()
			sm.albedo_color = color
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			mat = sm
		bm.material = mat
		m = bm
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


## The relief kind of a template surface (surfaces.json "relief": bricks, slabs, kerb, stand, ribs; "" if none).
static func relief_kind(surface: String) -> String:
	var r = PsxKit.surfaces().get(surface, {}).get("relief")
	return String(r.get("kind", "")) if r is Dictionary else ""


## A relief mesh for a box of `size` (centred like a BoxMesh) in a template surface: kind "kerb" (chamfered long top
## edges), "stand" (chamfered edges, bolt heads at the painted bolts), "ribs" (the ramp plate's tread ribs on the top
## face); "" = the surface's own kind. The material: the surface with the mesh's own UVs (normal map kept). null if
## the kind does not apply. Collision is the caller's plain box.
static func relief_mesh(surface: String, size: Vector3, tint: Color = Color.WHITE, kind: String = "") -> ArrayMesh:
	if kind == "":
		kind = PsxKit.relief_kind(surface)
	if not PsxRelief.preset().enabled or not PsxKit.has_surface(surface):
		return null
	var key := "%s|%s|%s|%s|%.3f" % [kind, surface, size, tint.to_html(), PsxTuning.deterioration]
	if _relief_meshes.has(key):
		return _relief_meshes[key]
	var m: ArrayMesh = null
	match kind:
		"kerb":
			m = PsxKit.kerb_mesh(size, surface, tint)
		"stand":
			m = PsxKit.stand_mesh(size, surface, tint)
		"ribs":
			m = PsxKit.ribbed_plate_mesh(size, surface, tint)
	if m != null:
		_relief_meshes[key] = m              # equal boxes share one mesh (buttons, plinths)
	return m


static func _tile_of(surface: String) -> Vector2:
	var t: Array = PsxKit.surfaces().get(surface, {}).get("tile_m", [1.0, 1.0])
	return Vector2(float(t[0]), float(t[1]))


static func _tex_size(surface: String) -> Vector2:
	var img := PsxRelief.image_of(String(PsxKit.surfaces().get(surface, {}).get("res", {}).get("colour", "")))
	return Vector2(img.get_width(), img.get_height()) if img != null else Vector2(64, 64)


## Relief: a kerb with its two long top edges chamfered (relief.tres kerb_chamfer, 10-20 mm).
static func kerb_mesh(size: Vector3, surface: String = "tpl_kerb_concrete_64x16", tint: Color = Color.WHITE) -> ArrayMesh:
	return PsxRelief.kerb(size, PsxKit._tile_of(surface)).commit(PsxKit.surface_material(surface, tint, "hybrid", false))


## Relief: a metal stand / plinth / table with every edge chamfered (stand_chamfer) and the bolts painted in the
## texture (surfaces.json relief.bolts_px) as square heads flush with the face in a recess (bolt_height).
static func stand_mesh(size: Vector3, surface: String = "tpl_stand_metal_64", tint: Color = Color.WHITE) -> ArrayMesh:
	var r = PsxKit.surfaces().get(surface, {}).get("relief", {})
	var bolts: Array = r.get("bolts_px", []) if r is Dictionary else []
	return PsxRelief.stand(size, PsxKit._tile_of(surface), PsxKit._tex_size(surface), bolts).commit(PsxKit.surface_material(surface, tint, "hybrid", false))


## Relief: the Gym ramp plate (gym_ramp_plate): the tread ribs painted in the texture (surfaces.json relief.ribs_px)
## as rib_height prisms whose tops are the box top, the plate face that far below it.
static func ribbed_plate_mesh(size: Vector3, surface: String = "gym_ramp_plate", tint: Color = Color.WHITE) -> ArrayMesh:
	var r = PsxKit.surfaces().get(surface, {}).get("relief", {})
	var ribs: Array = r.get("ribs_px", []) if r is Dictionary else []
	var rw := float(r.get("rib_width_px", 1.0)) if r is Dictionary else 1.0
	return PsxRelief.ribbed_plate(size, PsxKit._tile_of(surface), PsxKit._tex_size(surface), ribs, rw).commit(PsxKit.surface_material(surface, tint, "hybrid", false))


## Relief: a floor of 1 m slabs over rect (x, z in the parent's space) with the texture's joints cut in
## (floor_joint_width / _depth), slabs slightly uneven (slab_variation, seeded), `thickness` deep, top at y = 0,
## centred on the rect centre (place the node there). UVs = parent-space (x, z) / tile.
static func slab_floor_mesh(rect: Rect2, surface: String = "tpl_floor_concrete_64", seed_v: int = 1, thickness: float = 0.2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var tex := String(PsxKit.surfaces().get(surface, {}).get("res", {}).get("colour", ""))
	return PsxRelief.slab_floor(rect, tex, PsxKit._tile_of(surface), rng, thickness).commit(PsxKit.surface_material(surface, Color.WHITE, "hybrid", false))


## Relief: a brick / block wall (PsxBrickWall: per-brick geometry from the texture's layout, mortar cut in, the
## collision a plain box), centred at pos like box().
static func brick_wall(parent: Node, size: Vector3, pos: Vector3, surface: String = "gym_block_wall", seed_v: int = 1, tint: Color = Color.WHITE, bond: PsxBrickWall.Bond = PsxBrickWall.Bond.TEXTURE) -> PsxBrickWall:
	var w := PsxBrickWall.new()
	w.name = "BrickWall"
	w.size = size
	w.surface = surface
	w.seed = seed_v
	w.tint = tint
	w.bond = bond
	w.position = pos
	parent.add_child(w)
	return w


## The template surface textures (surfaces.json: name -> type, types, bump, specular, tint, tile_m, res).
static func surfaces() -> Dictionary:
	if _surfaces.is_empty() and FileAccess.file_exists(SURFACES):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SURFACES))
		if d is Dictionary:
			_surfaces = d.get("textures", {})
	return _surfaces


static func has_surface(surface: String) -> bool:
	var info: Dictionary = PsxKit.surfaces().get(surface, {})
	return not info.is_empty() and ResourceLoader.exists(String(info.get("res", {}).get("colour", "")))


## A template surface material (cached per surface and tint): albedo (tinted), normal map (normal_scale = psx_bump,
## live through PsxMaterialLibrary: bump, roughness, metallic and specular of its types, deterioration), the ORM map
## (G roughness, B metallic) for mixed types, world triplanar with one tile per tile_m (kerb: 1 x 0.25 m), Nearest
## mipmaps, per-pixel shading (the normal map). Unknown surface: a flat per-vertex colour. `triplanar` false: the
## mesh's own UVs in texture tiles (the relief meshes: PsxRelief, PsxBrickWall).
static func surface_material(surface: String, tint: Color = Color.WHITE, mode: String = "hybrid", triplanar: bool = true) -> Material:
	var key := "%s|%s|%s|%s" % [surface, tint.to_html(), mode, triplanar]
	if _surface_mats.has(key):
		return _surface_mats[key]
	var info: Dictionary = PsxKit.surfaces().get(surface, {})
	var res: Dictionary = info.get("res", {})
	if info.is_empty() or not ResourceLoader.exists(String(res.get("colour", ""))):
		var flat := StandardMaterial3D.new()
		flat.albedo_color = tint
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_surface_mats[key] = flat
		return flat
	var src := StandardMaterial3D.new()
	src.resource_name = surface
	src.albedo_texture = load(String(res["colour"])) as Texture2D
	src.albedo_color = tint
	if ResourceLoader.exists(String(res.get("normal", ""))):
		src.normal_enabled = true
		src.normal_texture = load(String(res["normal"])) as Texture2D
		src.normal_scale = float(info.get("bump", 1.0))
	if ResourceLoader.exists(String(res.get("orm", ""))):
		var orm := load(String(res["orm"])) as Texture2D
		src.roughness_texture = orm
		src.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		src.metallic_texture = orm
		src.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		src.roughness = 1.0
		src.metallic = 1.0
	var types: Array = info.get("types", [info.get("type", "")])
	var ex := {"psx_material_types": types, "psx_bump": float(info.get("bump", 1.0))}
	if types.size() == 1:
		ex["psx_material_type"] = String(types[0])
	src.set_meta("extras", ex)
	var d := src.duplicate() as StandardMaterial3D
	d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	d.texture_repeat = true
	var tile: Array = info.get("tile_m", [1.0, 1.0])
	if triplanar:
		d.uv1_triplanar = true
		d.uv1_world_triplanar = true
		d.uv1_scale = Vector3(1.0 / float(tile[0]), 1.0 / float(tile[1]), 1.0 / float(tile[0]))
	d.metallic_specular = float(info.get("specular", 0.2))
	d.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if src.normal_enabled else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	if mode == "painted":
		d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if PsxMaterialLibrary.setup(d, src, mode).is_empty():
		d.roughness = 1.0
	_surface_mats[key] = d
	return d


## Floor with a 1 m grid (scale reference) and a collision box. Top at y = 0.
## The 1 m grid floor: a square of `size` metres centred on `center` (only x and z are used). Since physics QA run B
## it wears the template concrete (tpl_floor_concrete_64: its saw-cut joints are the 1 m grid); the old code-made
## grid without the texture file.
static func ground(parent: Node, size: float = 40.0, center: Vector3 = Vector3.ZERO) -> void:
	PsxKit.ground_rect(parent, Rect2(center.x - size / 2.0, center.z - size / 2.0, size, size))


## The ground over a rectangle (x, z) of the floor plane, top at y = 0 (a StaticBody3D "Ground" with a box shape).
## Material relief: its mesh is a slab floor (slab_floor_mesh: 1 m slabs, 10 mm joints, 0.2 m deep like the box).
static func ground_rect(parent: Node, rect: Rect2) -> StaticBody3D:
	if _grid_mat == null and PsxKit.has_surface("tpl_floor_concrete_64"):
		_grid_mat = PsxKit.surface_material("tpl_floor_concrete_64")
	if _grid_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		img.fill(Color(0.33, 0.32, 0.30))
		for i in 32:
			img.set_pixel(i, 0, Color(0.5, 0.48, 0.45)); img.set_pixel(0, i, Color(0.5, 0.48, 0.45))
		var gm := StandardMaterial3D.new()
		gm.albedo_texture = ImageTexture.create_from_image(img)
		gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		gm.uv1_triplanar = true                 # one grid cell = 1 m, whatever the floor size
		gm.uv1_world_triplanar = true
		_grid_mat = gm
	var sb := StaticBody3D.new()
	sb.name = "Ground"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(rect.size.x, 0.2, rect.size.y)
	cs.shape = bs; cs.position = Vector3(0, -0.1, 0)
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	if PsxKit.relief_kind("tpl_floor_concrete_64") == "slabs" and PsxKit.has_surface("tpl_floor_concrete_64") and PsxRelief.preset().enabled:
		# material relief: the 1 m slabs with their joints cut in (the collision box is the same)
		mi.mesh = PsxKit.slab_floor_mesh(rect, "tpl_floor_concrete_64", absi(hash(rect)) | 1)
	else:
		var pm := PlaneMesh.new(); pm.size = rect.size; pm.material = _grid_mat
		mi.mesh = pm
	sb.add_child(cs); sb.add_child(mi)
	sb.position = Vector3(rect.get_center().x, 0, rect.get_center().y)
	parent.add_child(sb)
	return sb


## The bounds (x, z) of everything under `parent` that is drawn (VisualInstance3D: meshes, labels, MultiMeshes;
## lights and the nodes in `skip` and below them left out), in parent space. Rect2() if nothing.
static func content_rect(parent: Node3D, skip: Array = []) -> Rect2:
	var out := Rect2()
	var first := true
	var inv := parent.global_transform.affine_inverse()
	for n in parent.find_children("*", "VisualInstance3D", true, false):
		if n is Light3D or n is ReflectionProbe or n is GPUParticles3D or n is CPUParticles3D:
			continue
		var skipped := false
		for s in skip:
			if s != null and is_instance_valid(s) and (s == n or (s as Node).is_ancestor_of(n)):
				skipped = true
				break
		if skipped or not (n as Node3D).is_visible_in_tree():
			continue
		var b := (inv * (n as VisualInstance3D).global_transform) * (n as VisualInstance3D).get_aabb()
		if b.size.length() > 500.0:
			continue
		var r := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		out = r if first else out.merge(r)
		first = false
	return out


## A walkable floor sized to fit its content (physics QA A6 / Q8): the ground over `content` (x, z, parent space)
## grown by `margin` (2 m), low kerbs along its edge (tpl_kerb_concrete_64x16, FLOOR_KERB_H high, inside the edge) and
## invisible walls just outside it (FLOOR_WALL_H high). The rect is kept as the parent's meta "psx_floor_rect"
## (on_floor() and the QA check read it). Returns the floor rect.
static func auto_floor(parent: Node3D, content: Rect2, margin: float = 2.0, kerbs: bool = true) -> Rect2:
	var r := content.grow(margin)
	r.position = r.position.floor()
	r.end = r.end.ceil()
	PsxKit.ground_rect(parent, r)
	var c := r.get_center()
	if kerbs:
		var k := Node3D.new()
		k.name = "FloorKerbs"
		parent.add_child(k)
		var h := FLOOR_KERB_H; var w := FLOOR_KERB_W
		for e in [[Vector3(r.size.x, h, w), Vector3(c.x, h / 2.0, r.position.y + w / 2.0)],
				[Vector3(r.size.x, h, w), Vector3(c.x, h / 2.0, r.end.y - w / 2.0)],
				[Vector3(w, h, r.size.y - 2.0 * w), Vector3(r.position.x + w / 2.0, h / 2.0, c.y)],
				[Vector3(w, h, r.size.y - 2.0 * w), Vector3(r.end.x - w / 2.0, h / 2.0, c.y)]]:
			PsxKit.box(k, e[0], e[1], Color(0.62, 0.6, 0.56), true, "tpl_kerb_concrete_64x16")
	var walls := StaticBody3D.new()
	walls.name = "FloorWalls"
	parent.add_child(walls)
	var t := 0.4
	var wh := FLOOR_WALL_H
	for e in [[Vector3(r.size.x + 2.0 * t, wh, t), Vector3(c.x, wh / 2.0, r.position.y - t / 2.0)],
			[Vector3(r.size.x + 2.0 * t, wh, t), Vector3(c.x, wh / 2.0, r.end.y + t / 2.0)],
			[Vector3(t, wh, r.size.y), Vector3(r.position.x - t / 2.0, wh / 2.0, c.y)],
			[Vector3(t, wh, r.size.y), Vector3(r.end.x + t / 2.0, wh / 2.0, c.y)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = e[0]
		cs.shape = bs; cs.position = e[1]
		walls.add_child(cs)
	parent.set_meta("psx_floor_rect", r)
	return r


## The things of a level that must stand on its floor (props, fixtures, shelving, buildings, poles, counters,
## vending machines) whose origin (x, z, level space) lies outside its floor rect (meta psx_floor_rect), or below the
## floor plane by more than 5 cm. [] when every one stands on it (QA, smoke).
static func off_floor(level: Node3D) -> Array:
	var out: Array = []
	if not level.has_meta("psx_floor_rect"):
		return [level]
	var r: Rect2 = level.get_meta("psx_floor_rect")
	var inv := level.global_transform.affine_inverse()
	for n in level.find_children("*", "Node3D", true, false):
		if not (n is PsxProp or n is PsxFixture or n is PsxGondola or n is PsxBuilding or n is PsxPole or n is PsxCounter):
			continue
		if n is PsxProp and ((n as PsxProp).main_body != null or (n as PsxProp).get_parent() is PsxProp):
			continue
		var p := inv * (n as Node3D).global_position
		if not r.has_point(Vector2(p.x, p.z)) or p.y < -0.05:
			out.append(n)
	return out


## A reflection probe over a box (parent space): the metal of the props (bare_metal metallic 1) reflects the level
## instead of black (physics QA A4 / Q5). Updated once.
static func reflection_probe(parent: Node, centre: Vector3, size: Vector3, interior: bool = false) -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.name = "Reflection"
	probe.size = size
	probe.position = centre
	probe.interior = interior
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = maxf(size.length(), 10.0)
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	parent.add_child(probe)
	return probe


## The level light: a flat dark background with a colour ambient, the SUN (a DirectionalLight3D, no shadows), and
## since physics QA run B a sky that only the reflections see (reflected_light_source sky: metal reflects a sky and
## its sun instead of black; reflection probes per room add the level around it: reflection_probe()).
static func environment(parent: Node, ambient: float = 0.45, sun: float = 1.0) -> Array:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.07, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.9)
	env.ambient_light_energy = ambient
	env.sky = PsxKit.reflection_sky()
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env
	parent.add_child(we)
	var dl := DirectionalLight3D.new()
	dl.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-35), 0)
	dl.light_energy = sun
	dl.shadow_enabled = false            # the PS1 had no real-time shadows
	parent.add_child(dl)
	return [env, dl]


## A muted procedural sky for reflections only (the background stays a flat colour).
static func reflection_sky(top: Color = Color(0.42, 0.5, 0.62), horizon: Color = Color(0.62, 0.62, 0.6), ground_c: Color = Color(0.25, 0.24, 0.22)) -> Sky:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = top
	sm.sky_horizon_color = horizon
	sm.ground_bottom_color = ground_c
	sm.ground_horizon_color = horizon
	sm.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	return sky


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
