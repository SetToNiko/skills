# psx_game.py — game-asset features layered on the PSX workflow (not from the tutorial; standard game-art practice):
# asset families (shared base mesh, per-variant texture), modular kits (sockets), interactive parts
# (pivots, limits, test poses), and engine export presets. Context-free where possible.
import bpy, math
from mathutils import Vector, Matrix, Euler

# ---------------------------------------------------------------- families / variants
def family_variant(base, name, material, offset=(0, 0, 0), collection=None):
    """Variant of a family base (soda can, cigarette pack): shares the base MESH, but its material is linked
    to the OBJECT, so each variant shows its own label texture on the identical UV layout."""
    v = base.copy(); v.name = name
    for c in ([collection] if collection else base.users_collection): c.objects.link(v)
    v.location = base.location + Vector(offset)
    if not v.material_slots:
        v.data.materials.append(None)
    for slot in v.material_slots:
        slot.link = "OBJECT"; slot.material = material
    return v

def atlas_rect(index, cols, rows, pad_px=1, tex_px=128):
    """UV rect of cell `index` in a cols×rows atlas (several tiny consumables sharing one texture)."""
    c, r = index % cols, index // cols
    p = pad_px / tex_px
    return (c / cols + p, r / rows + p, (c + 1) / cols - p, (r + 1) / rows - p)

def offset_uvs(obj, du, dv):
    """Shift a variant's UVs to another atlas cell (needs its own mesh copy: obj.data = obj.data.copy())."""
    for l in obj.data.uv_layers.active.data:
        l.uv.x += du; l.uv.y += dv

# ---------------------------------------------------------------- modular kits
def add_socket(owner, name, location, rotation_deg=(0, 0, 0), size=0.02):
    """Attachment point (empty) named SOCKET_<name>, parented to its component. Location in owner's LOCAL space.
    Convention: socket +Y points 'forward' along the attachment direction, +Z up."""
    e = bpy.data.objects.new(f"SOCKET_{name}", None)
    e.empty_display_type = "ARROWS"; e.empty_display_size = size
    for c in owner.users_collection: c.objects.link(e)
    e.parent = owner
    e.matrix_parent_inverse = Matrix.Identity(4)
    e.location = Vector(location); e.rotation_euler = Euler([math.radians(a) for a in rotation_deg])
    return e

def mark_component(obj, kit, slot, variant, plug="PLUG"):
    """Tag a modular component (custom properties survive glTF/FBX export as extras/user properties)."""
    obj["psx_kit"] = kit; obj["psx_slot"] = slot; obj["psx_variant"] = variant; obj["psx_plug"] = plug

def snap_to_socket(component, socket):
    """Place a component so its origin (the plug) sits on the socket, aligned to it. Origin = plug point."""
    component.matrix_world = socket.matrix_world.copy()

# ---------------------------------------------------------------- interactive parts
def make_interactive(obj, kind, axis, minimum, maximum, pivot_world=None, rest=0.0):
    """Prepare a moving part. kind: 'hinge' (rotate, degrees) or 'slide' (translate, metres) or 'detach'.
    Moves the origin to the pivot (hinge line / slide start), stores limits as custom props for the engine,
    and adds Blender transform-limit constraints so posing can't exceed them."""
    if pivot_world is not None:
        local = obj.matrix_world.inverted() @ Vector(pivot_world)
        obj.data.transform(Matrix.Translation(-local))
        obj.matrix_world.translation = Vector(pivot_world)
    obj["psx_interact"] = kind; obj["psx_axis"] = axis.upper()
    obj["psx_min"] = minimum; obj["psx_max"] = maximum; obj["psx_rest"] = rest
    i = "XYZ".index(axis.upper())
    if kind == "hinge":
        c = obj.constraints.new("LIMIT_ROTATION"); c.owner_space = "LOCAL"
        setattr(c, f"use_limit_{axis.lower()}", True)
        setattr(c, f"min_{axis.lower()}", math.radians(minimum)); setattr(c, f"max_{axis.lower()}", math.radians(maximum))
    elif kind == "slide":
        c = obj.constraints.new("LIMIT_LOCATION"); c.owner_space = "LOCAL"
        base = obj.location[i]
        setattr(c, f"use_min_{axis.lower()}", True); setattr(c, f"use_max_{axis.lower()}", True)
        setattr(c, f"min_{axis.lower()}", base + minimum); setattr(c, f"max_{axis.lower()}", base + maximum)
    return obj

def pose(obj, value):
    """Set an interactive part to `value` (degrees for hinge, metres for slide and detach) relative to rest.
    A detach part (cap, lid) moves `value` along its axis, as the lift before it comes off. rest() undoes it."""
    kind, i = obj["psx_interact"], "XYZ".index(obj["psx_axis"])
    if "psx_rest_loc" not in obj:
        obj["psx_rest_loc"] = list(obj.location); obj["psx_rest_rot"] = list(obj.rotation_euler)
    if kind == "hinge":
        r = list(obj["psx_rest_rot"]); r[i] += math.radians(value); obj.rotation_euler = r
    elif kind in ("slide", "detach"):
        l = list(obj["psx_rest_loc"]); l[i] += value; obj.location = l
    else:
        raise ValueError("pose: unknown psx_interact kind %r on %s" % (kind, obj.name))

def rest(obj):
    if "psx_rest_loc" in obj:
        obj.location = list(obj["psx_rest_loc"]); obj.rotation_euler = list(obj["psx_rest_rot"])
        del obj["psx_rest_loc"]; del obj["psx_rest_rot"]

def interactive_parts(root):
    return [o for o in [root] + list(root.children_recursive) if "psx_interact" in o]

def keyframe_demo(obj, frames=(1, 20, 40)):
    """Optional: closed → open → closed action for previews/engine import."""
    for f, v in zip(frames, (0, obj["psx_max"], 0)):
        pose(obj, v); obj.keyframe_insert("rotation_euler" if obj["psx_interact"] == "hinge" else "location", frame=f)
    rest(obj)

def overlap_check(a, b, margin=0.002):
    """Cheap AABB intersection test between two parts (e.g. drawer vs carcass when open)."""
    def box(o):
        pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
        return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]
    (a0, a1), (b0, b1) = box(a), box(b)
    return all(a0[i] < b1[i] - margin and b0[i] < a1[i] - margin for i in range(3))

# ---------------------------------------------------------------- export
EXPORT_PRESETS = {
    "godot":  dict(fmt="GLB"),
    "gltf":   dict(fmt="GLB"),
    "unity":  dict(fmt="FBX", axis_forward="-Z", axis_up="Y", apply_scale_options="FBX_SCALE_ALL", bake_space_transform=True),
    "unreal": dict(fmt="FBX", axis_forward="-Y", axis_up="Z", apply_scale_options="FBX_SCALE_NONE", bake_space_transform=False),
}

def export_asset(root, path, engine="godot", include_children=True, single_sided=True):
    """Export one asset (root + children: parts, sockets, lights) with engine presets.
    glTF keeps Closest filtering as NEAREST samplers; for FBX set point filtering on import in the engine.
    single_sided=True: glTF writes a material as double-sided when backface culling is off in Blender.
    For the export only, culling is turned on for the materials of the asset, then restored. The engine
    then culls back faces, as the review tested (inside walls, discs and liners exist for this)."""
    objs = [root] + (list(root.children_recursive) if include_children else [])
    for o in bpy.context.view_layer.objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = root
    mats = {s.material for o in objs for s in getattr(o, "material_slots", []) if s.material}
    old = {m: m.use_backface_culling for m in mats}
    try:
        if single_sided:
            for m in mats: m.use_backface_culling = True
        p = EXPORT_PRESETS[engine]
        if p["fmt"] == "GLB":
            bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                      export_extras=True, export_apply=True, export_animations=True)
        else:
            kw = {k: v for k, v in p.items() if k != "fmt"}
            bpy.ops.export_scene.fbx(filepath=path, use_selection=True, use_custom_props=True,
                                     path_mode="COPY", embed_textures=True, mesh_smooth_type="FACE", **kw)
    finally:
        for m, v in old.items(): m.use_backface_culling = v
    return path


# ---------------------------------------------------------------- primitive collision (pipeline 1.2)
COLLISION_SHAPES = ("box", "cylinder", "capsule", "sphere")

def mark_collision(obj, shape, size, offset=(0.0, 0.0, 0.0)):
    """Record a primitive collision shape as custom props on the asset root. They export as glTF extras
    (export_extras=True), so the engine can build the shape. No collision mesh is exported.
    size: box (x, y, z) | cylinder/capsule (radius, height) | sphere (radius,). offset: shape centre
    relative to the object origin, in Blender axes (Z up). Godot is Y up: (x, y, z) -> (x, z, -y)."""
    if shape not in COLLISION_SHAPES:
        raise ValueError(f"shape must be one of {COLLISION_SHAPES}")
    obj["psx_collision"] = shape
    obj["psx_collision_size"] = [round(float(v), 4) for v in size]
    obj["psx_collision_offset"] = [round(float(v), 4) for v in offset]
    return {"shape": shape, "size": list(obj["psx_collision_size"]), "offset": list(obj["psx_collision_offset"])}

def atlas_cell_origin(index, cell_px, atlas_px):
    """Pixel origin (x0, y0) of cell `index` in a square atlas, in psx_tex space (y = 0 at the bottom).
    Same order as atlas_rect: cell 0 is bottom-left, then left to right, then up."""
    cols = atlas_px // cell_px
    return ((index % cols) * cell_px, (index // cols) * cell_px)

def to_atlas_cell(obj, index, cell_px, atlas_px):
    """Move the UVs of a variant (laid out for a cell_px texture, 0..1) into cell `index` of the atlas.
    The family base mesh keeps its cell-space UVs: it gets a fake user, and the object gets its own copy
    named <base mesh>_<object>. A second run on the same object raises an error."""
    base = obj.data
    if base.get("psx_atlas_cell") is not None:
        raise RuntimeError(f"{obj.name} is already in atlas cell {base['psx_atlas_cell']}")
    base.use_fake_user = True
    me = base.copy(); me.name = f"{base.name}_{obj.name}"; obj.data = me
    s = cell_px / atlas_px
    x0, y0 = atlas_cell_origin(index, cell_px, atlas_px)
    for l in me.uv_layers.active.data:
        l.uv.x = l.uv.x * s + x0 / atlas_px
        l.uv.y = l.uv.y * s + y0 / atlas_px
    me["psx_atlas_cell"] = index
    return (x0, y0)
