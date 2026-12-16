extends SceneTree
## Generator (step 10b) of res://levels/multi/multi_building.tscn from the Zoo sample shop front plus the full
## shell, closet, interior fixtures and the street. Rebuild: godot --headless --path <project> -s res://levels/multi/multi_building_gen.gd
## (then copy the .tscn back into the template levels/multi/).

const OUT := "res://levels/multi/multi_building.tscn"
var b: PsxBuilding
var n := 0


func _init() -> void:
	_run.call_deferred()


## A piece at an exact place: the grid offset takes what the 0.25 m grid cannot (wall faces at 0.2, skirting 1 cm proud).
func put(piece: String, pos: Vector3, yaw: float = 0.0, nm: String = "") -> PsxBuildingPiece:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	var p := b.add_piece(piece, xf)
	if p == null:
		push_error("no piece " + piece)
		return null
	var off := pos - pos.snapped(Vector3(0.25, 0.25, 0.25))
	if off.length() > 1e-5:
		p.grid_offset = xf.basis.inverse() * off
		p.transform = xf
	if nm != "":
		p.name = nm
	p.owner = b
	n += 1
	return p


func card(nm: String, size: Vector3, pos: Vector3, col: Color, unshaded: bool = false, solid: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	bm.material = m
	mi.mesh = bm
	mi.name = nm
	if solid:
		var sb := StaticBody3D.new()
		sb.name = nm
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs; cs.name = "Box"
		sb.add_child(cs); mi.name = "Mesh"; sb.add_child(mi)
		b.add_child(sb); sb.position = pos
		sb.owner = b; cs.owner = b; mi.owner = b
	else:
		b.add_child(mi); mi.position = pos; mi.owner = b


func fixture(nm: String, asset: String, pos: Vector3, yaw: float, seed_v: int = 0) -> PsxFixture:
	var f := PsxFixture.new()
	f.name = nm
	f.asset = asset
	if seed_v != 0:
		f.seed = seed_v
	f.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	b.add_child(f)
	f.owner = b
	return f


func _run() -> void:
	b = (load("res://zoo/multi_shopfront.tscn") as PackedScene).instantiate() as PsxBuilding
	b.name = "MultiBuilding"
	root.add_child(b)
	await process_frame
	await process_frame
	# the Zoo sample's 1 m returns, front floor row, closet walls / floor, ceiling card and the first interior preview go:
	# the level has the full shell, its own closet walls (interior faces toward the shop) and its own interior places
	for nm in ["Kit_WallG_100", "Kit_WallG_101", "Kit_WallU_100", "Kit_WallU_101", "Kit_Parapet_100", "Kit_Parapet_101",
			"Kit_Floor_100", "Kit_Floor_101", "Kit_Floor_102", "Kit_Floor_103", "Kit_Floor_104", "Kit_Floor_105",
			"Closet_Floor_100", "Closet_Floor_101", "Closet_WallL_100", "Closet_WallL_050", "Closet_WallR_050", "Closet_WallR_025",
			"Closet_WallB_100", "Closet_WallB_050", "Closet_WallB_025", "Shop_Ceiling", "Shop_Fluorescent1", "Shop_Fluorescent2",
			"Shop_Fluorescent3", "Shop_Fluorescent4", "Shop_Counter", "Shop_Fridge"]:
		var c := b.get_node_or_null(nm)
		if c == null:
			push_error("missing " + nm)
			continue
		b.remove_child(c)
		c.free()
	(b.get_node("Closet_Ceiling") as Node3D).position.y = 2.98       # under the shop ceiling tiles (3.0)
	(b.get_node("Svc_HoseHook") as Node3D).position.z = -1.25          # past the downpipe: the buckets stand under the tap
	await process_frame

	# --- side returns (full 6 m), ground 0..4 and upper 4..7, parapets, flat roof
	for z in [-6.0, -4.0, -2.0]:
		put("Kit_WallG_200", Vector3(0, 0, z), -90, "Side_L_G%d" % int(-z))
		put("Kit_WallU_200", Vector3(0, 4, z), -90, "Side_L_U%d" % int(-z))
		put("Kit_Parapet_200", Vector3(0, 7, z), -90, "Side_L_P%d" % int(-z))
	for z in [0.0, -2.0, -4.0]:
		put("Kit_WallG_200", Vector3(6.5, 0, z), 90, "Side_R_G%d" % int(-z))
		put("Kit_WallU_200", Vector3(6.5, 4, z), 90, "Side_R_U%d" % int(-z))
		put("Kit_Parapet_200", Vector3(6.5, 7, z), 90, "Side_R_P%d" % int(-z))
	# back wall (outside face at z -6, runs -x), the 0.9 m doorway (frame 5.0..6.0, its open side to the shop) + noren
	put("Kit_WallG_050", Vector3(6.5, 0, -6), 180, "Back_G_650")
	var frame := put("Kit_DoorwayFrame_100", Vector3(5.0, 0, -5.8), 0, "Back_Doorway")
	put("Kit_WallPart_200_100", Vector3(6.0, 2.0, -6), 180, "Back_OverDoor")
	put("Kit_WallG_050", Vector3(5.0, 0, -6), 180, "Back_G_500")
	put("Kit_WallG_200", Vector3(4.5, 0, -6), 180, "Back_G_450")
	put("Kit_WallG_200", Vector3(2.5, 0, -6), 180, "Back_G_250")
	put("Kit_WallG_050", Vector3(0.5, 0, -6), 180, "Back_G_050")
	for x in [6.5, 4.5, 2.5]:
		put("Kit_WallU_200", Vector3(x, 4, -6), 180, "Back_U_%d" % int(x * 100))
		put("Kit_Parapet_200", Vector3(x, 7, -6), 180, "Back_P_%d" % int(x * 100))
	put("Kit_WallU_050", Vector3(0.5, 4, -6), 180, "Back_U_050")
	put("Kit_Parapet_050", Vector3(0.5, 7, -6), 180, "Back_P_050")
	var noren := b.add_mounted("Kit_Noren_090", frame)
	noren.name = "Back_Noren"; noren.owner = b; n += 1
	# the dark stub behind the doorway (1 m deep, walls with their interior faces in, a near-black lining)
	put("Kit_Floor_100", Vector3(5.0, 0, -6.0), 0, "Stub_Floor")
	put("Kit_WallG_100", Vector3(4.8, 0, -7.0), -90, "Stub_WallL")
	put("Kit_WallG_100", Vector3(6.2, 0, -6.0), 90, "Stub_WallR")
	put("Kit_WallG_100", Vector3(6.2, 0, -7.2), 180, "Stub_WallB")
	put("Kit_WallG_050", Vector3(5.2, 0, -7.2), 180, "Stub_WallB2")
	var dark := Color(0.025, 0.022, 0.02)
	card("Stub_DarkBack", Vector3(1.0, 2.2, 0.02), Vector3(5.5, 1.2, -6.98), dark, true, true)
	card("Stub_DarkL", Vector3(0.02, 2.2, 0.98), Vector3(5.02, 1.2, -6.5), dark, true)
	card("Stub_DarkR", Vector3(0.02, 2.2, 0.98), Vector3(5.98, 1.2, -6.5), dark, true)
	card("Stub_DarkTop", Vector3(1.0, 0.02, 1.0), Vector3(5.5, 2.2, -6.5), dark, true)
	# roof (top 7.1; the last column overlaps 5 mm lower), floor (top 0.1) and ceiling tiles (3.0) over the whole plan
	for x in [0.0, 2.0, 4.0, 4.5]:
		for z in [0.0, -2.0, -4.0]:
			put("Kit_Roof_200", Vector3(x, 7.0 - (0.005 if x == 4.5 else 0.0), z), 0, "Roof_%d_%d" % [int(x * 10), int(-z)])
	for xi in 7:
		var x := 5.5 if xi == 6 else float(xi)
		for zi in 6:
			put("Kit_Floor_100", Vector3(x, -0.005 if xi == 6 else 0.0, -zi), 0, "Floor_%d_%d" % [xi, zi])
			put("Kit_Ceiling_100", Vector3(x, 3.005 if xi == 6 else 3.0, -zi), 0, "Ceiling_%d_%d" % [xi, zi])
	# the closet (behind the store doors): walls with their interior faces toward the shop, 1.35 x 1.35 m clear
	put("Kit_WallG_100", Vector3(4.95, 0, 0), 90, "Closet_WallL_100")
	put("Kit_WallG_050", Vector3(4.95, 0, -1), 90, "Closet_WallL_050")
	put("Kit_WallG_025", Vector3(4.95, 0, -1.5), 90, "Closet_WallL_025")
	put("Kit_WallG_100", Vector3(4.75, 0, -1.55), 0, "Closet_WallB_100")
	put("Kit_WallG_050", Vector3(5.75, 0, -1.55), 0, "Closet_WallB_050")
	put("Kit_WallG_025", Vector3(6.25, 0, -1.55), 0, "Closet_WallB_025")
	# the vending niche: a back wall (outside face at z -0.95), the right side wall and a ceiling at 2.5 m
	put("Kit_WallG_100", Vector3(0.2, 0, -0.95), 0, "Niche_Back_100")
	put("Kit_WallG_050", Vector3(1.2, 0, -0.95), 0, "Niche_Back_050")
	put("Kit_WallG_050", Vector3(1.5, 0, -0.95), -90, "Niche_Side_050")
	put("Kit_WallG_025", Vector3(1.5, 0, -0.45), -90, "Niche_Side_025")
	put("Kit_Ceiling_100", Vector3(0.25, 2.5, 0), 0, "Niche_Ceiling_A")
	put("Kit_Ceiling_100", Vector3(0.5, 2.505, 0), 0, "Niche_Ceiling_B")
	# skirting (1 cm proud of each interior face, on the floor top 0.1)
	var sk := [
		["Kit_Skirting_200", Vector3(0.21, 0.1, -1.15), 90], ["Kit_Skirting_200", Vector3(0.21, 0.1, -3.15), 90],
		["Kit_Skirting_050", Vector3(0.21, 0.1, -5.15), 90], ["Kit_Skirting_025", Vector3(0.21, 0.1, -5.65), 90],
		["Kit_Skirting_200", Vector3(0.2, 0.1, -5.79), 0], ["Kit_Skirting_200", Vector3(2.2, 0.1, -5.79), 0],
		["Kit_Skirting_050", Vector3(4.2, 0.1, -5.79), 0], ["Kit_Skirting_025", Vector3(4.7, 0.1, -5.79), 0],
		["Kit_Skirting_050", Vector3(6.0, 0.1, -5.79), 0],
		["Kit_Skirting_200", Vector3(6.29, 0.1, -5.9), -90], ["Kit_Skirting_200", Vector3(6.29, 0.1, -3.9), -90],
		["Kit_Skirting_025", Vector3(6.29, 0.1, -1.9), -90],
		["Kit_Skirting_100", Vector3(4.74, 0.1, -1.75), -90], ["Kit_Skirting_050", Vector3(4.74, 0.1, -0.75), -90],
		["Kit_Skirting_025", Vector3(4.74, 0.1, -0.25), -90],
		["Kit_Skirting_100", Vector3(6.3, 0.1, -1.76), 180], ["Kit_Skirting_050", Vector3(5.3, 0.1, -1.76), 180],
		["Kit_Skirting_025", Vector3(5.0, 0.1, -1.76), 180],
		["Kit_Skirting_100", Vector3(1.71, 0.1, -0.2), 90],
		["Kit_Skirting_100", Vector3(1.7, 0.1, -1.16), 180], ["Kit_Skirting_050", Vector3(0.7, 0.1, -1.16), 180]]
	for i in sk.size():
		put(sk[i][0], sk[i][1], sk[i][2], "Skirting_%02d" % i)
	# the open sign on the door (face A 営業中 to the street; the frame is unlocked)
	put("Kit_OpenSign", Vector3(2.875, 1.75, 0.01), 0, "Door_OpenSign")

	# --- interior fixtures: 4 fittings 2 x 2, the fridge on the left wall, the L-counter at the back right by the noren
	var fi := 1
	for z in [-1.91, -4.16]:
		for x in [2.125, 4.125]:
			fixture("Shop_Fluorescent%d" % fi, "fluorescent_fitting", Vector3(x, 3.0, z), 0, fi)
			fi += 1
	fixture("Shop_Fridge", "drinks_fridge", Vector3(1.0, 0.1, -1.0), 90, 7)
	var c := PsxCounter.new()
	c.name = "Shop_Counter"
	c.asset = "shop_counter"
	c.modules = PackedStringArray(["Basket_150", "Corner45", "Straight_100"])
	c.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90)), Vector3(4.75, 0.1, -4.75))
	b.add_child(c)
	c.owner = b

	# --- street: ground kit (pavement 0..2 + road 2..8, 10 m past each side; side alleys 2 m deep), drain under the shoe
	for xi in 14:
		var x := -10.0 + xi * 2.0
		for z in [2.0, 4.0, 6.0, 8.0]:
			put("Kit_Asphalt_200", Vector3(x, 0, z), 0, "Street_%d_%d" % [xi, int(z)])
	for x in [-10.0, -8.0, -6.0, -4.0, -2.0, 8.0, 10.0, 12.0, 14.0, 16.0]:
		put("Kit_Asphalt_200", Vector3(x, 0, 0), 0, "Alley_%d" % int(x))
	for x in [6.5, 7.0, 7.5]:
		for z in [0.0, -0.5, -1.0, -1.5]:
			if x == 6.5 and z == -0.5:
				continue
			put("Kit_Asphalt_050", Vector3(x, 0, z), 0, "Alley_S_%d_%d" % [int(x * 10), int(-z * 10)])
	put("Kit_Drain_050", Vector3(6.5, 0, -0.5), 0, "Street_Drain")
	for xi in 14:
		var x := -10.0 + xi * 2.0
		put("Kit_GroundDecal_line_edge", Vector3(x, 0.005, 1.9375), 0, "Line_Edge_%d" % xi)
		put("Kit_GroundDecal_line_dash", Vector3(x, 0.005, 5.0625), 0, "Line_Dash_%d" % xi)
	put("Kit_GroundDecal_manhole", Vector3(9.0, 0.005, 4.0), 0, "Road_Manhole")
	put("Kit_GroundDecal_crack", Vector3(2.5, 0.005, 1.5), 0, "Wear_Crack_0")
	put("Kit_GroundDecal_crack", Vector3(11.0, 0.005, 3.25), 90, "Wear_Crack_1")
	put("Kit_GroundDecal_oil", Vector3(4.5, 0.005, 6.5), 0, "Wear_Oil_0")
	put("Kit_GroundDecal_oil", Vector3(-4.0, 0.005, 3.0), 0, "Wear_Oil_1")
	put("Kit_GroundDecal_patch", Vector3(-3.0, 0.005, 7.0), 0, "Wear_Patch_0")
	put("Kit_GroundDecal_patch", Vector3(7.5, 0.005, 1.25), 0, "Wear_Patch_1")
	await process_frame
	await process_frame
	var ps := b.pack_scene()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://levels/multi"))
	var err := ResourceSaver.save(ps, OUT)
	print("GEN: %d new pieces, %d pieces total, %d decals, saved %s (err %d)" % [n, b.pieces().size(), b.decals().size(), OUT, err])
	quit()
