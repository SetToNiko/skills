# psx_render.py — PSX materials, lighting and pixelating render setup (Blender 3.6–5.x).
import bpy

def _principled_set(bsdf, name_options, value):
    for n in name_options:
        if n in bsdf.inputs:
            bsdf.inputs[n].default_value = value
            return

def _mix_multiply(nt):
    """Colour Mix node set to Multiply, across Blender versions. Returns (node, fac_in, a_in, b_in, out)."""
    try:
        m = nt.nodes.new("ShaderNodeMix"); m.data_type = "RGBA"; m.blend_type = "MULTIPLY"
        ins = [s for s in m.inputs if s.type == "RGBA"]
        out = [s for s in m.outputs if s.type == "RGBA"][0]
        return m, m.inputs[0], ins[0], ins[1], out
    except Exception:
        m = nt.nodes.new("ShaderNodeMixRGB"); m.blend_type = "MULTIPLY"
        return m, m.inputs[0], m.inputs[1], m.inputs[2], m.outputs[0]

def psx_material(name, image, emission=False, inner_glow=None, shadow_image=None, roughness=1.0,
                 alpha_clip=False, strength=1.0):
    """alpha_clip=True: texture alpha cuts holes (lampshade fringe, Part 3). strength = front emission (0.7 floor lamp).
    Video rules: Image Texture interpolation CLOSEST, Roughness 1, Specular 0.
    emission=True → Emission shader (lampshade). inner_glow=7 adds Backfacing-driven brighter interior."""
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (600, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-400, 0)
    tex.image = image; tex.interpolation = "Closest"
    if not emission:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (100, 0)
        if shadow_image is not None:
            # Part 2: shadows painted on a separate transparent texture, multiplied over the base
            # (Mix Multiply, factor = shadow alpha) so the base fabric/wood can be swapped freely.
            sh = nt.nodes.new("ShaderNodeTexImage"); sh.location = (-400, -300)
            sh.image = shadow_image; sh.interpolation = "Closest"
            mix, fac, a, b, mout = _mix_multiply(nt); mix.location = (-120, 0)
            nt.links.new(tex.outputs["Color"], a); nt.links.new(sh.outputs["Color"], b)
            nt.links.new(sh.outputs["Alpha"], fac)
            nt.links.new(mout, bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        _principled_set(bsdf, ["Roughness"], roughness)
        _principled_set(bsdf, ["Specular IOR Level", "Specular"], 0.0)   # 4.x name, then 3.x name
        if alpha_clip: nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    else:
        em = nt.nodes.new("ShaderNodeEmission"); em.location = (100, 100)
        nt.links.new(tex.outputs["Color"], em.inputs["Color"]); em.inputs["Strength"].default_value = strength
        if inner_glow:
            em2 = nt.nodes.new("ShaderNodeEmission"); em2.location = (100, -100)
            nt.links.new(tex.outputs["Color"], em2.inputs["Color"]); em2.inputs["Strength"].default_value = inner_glow
            geo = nt.nodes.new("ShaderNodeNewGeometry"); geo.location = (100, 300)
            mix = nt.nodes.new("ShaderNodeMixShader"); mix.location = (350, 0)
            nt.links.new(geo.outputs["Backfacing"], mix.inputs[0])
            nt.links.new(em.outputs[0], mix.inputs[1])     # front faces
            nt.links.new(em2.outputs[0], mix.inputs[2])    # inside (backfaces) glows brighter
            nt.links.new(mix.outputs[0], out.inputs["Surface"])
        else:
            nt.links.new(em.outputs[0], out.inputs["Surface"])
        if alpha_clip:   # emission has no alpha input: mix with Transparent BSDF by texture alpha
            link = out.inputs["Surface"].links[0]; src = link.from_socket; nt.links.remove(link)
            tr = nt.nodes.new("ShaderNodeBsdfTransparent"); tr.location = (350, 250)
            am = nt.nodes.new("ShaderNodeMixShader"); am.location = (480, 0)
            nt.links.new(tex.outputs["Alpha"], am.inputs[0])
            nt.links.new(tr.outputs[0], am.inputs[1]); nt.links.new(src, am.inputs[2])
            nt.links.new(am.outputs[0], out.inputs["Surface"])
    if alpha_clip:
        if hasattr(mat, "blend_method"):
            try: mat.blend_method = "CLIP"                 # EEVEE legacy (≤4.1)
            except Exception: pass
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "DITHERED"         # EEVEE Next (4.2+)
        image.alpha_mode = "STRAIGHT"
    return mat

def assign(obj, mat, face_indices=None):
    if mat.name not in [m.name for m in obj.data.materials if m]:
        obj.data.materials.append(mat)
    idx = [m.name if m else None for m in obj.data.materials].index(mat.name)
    for p in obj.data.polygons:
        if face_indices is None or p.index in face_indices:
            p.material_index = idx

def point_light(name, location, energy=50, color=(1, 0.85, 0.6), shadow=False, parent_to=None, collection=None, radius=None):
    ld = bpy.data.lights.new(name, "POINT"); ld.energy = energy; ld.color = color
    ld.use_shadow = shadow
    if radius is not None: ld.shadow_soft_size = radius
    ob = bpy.data.objects.new(name, ld)
    (collection or bpy.context.scene.collection).objects.link(ob)
    ob.location = location
    if parent_to:
        mw = ob.matrix_world.copy(); ob.parent = parent_to; ob.matrix_world = mw
    return ob

def dark_world(value=0.02):
    w = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = w; w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg: bg.inputs["Color"].default_value = (value, value, value, 1)

def set_eevee(scene=None):
    scene = scene or bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng; return eng
        except TypeError:
            continue

def pixel_render(scene=None, down=0.5, res=1080):
    """Video Ch.7: EEVEE, square output, Film filter size 0, compositor Scale(down)→Pixelate→Scale(1/down).
    down=0.5 is the default look; 0.25 gives chunkier pixels."""
    scene = scene or bpy.context.scene
    set_eevee(scene)
    scene.render.resolution_x = scene.render.resolution_y = res
    scene.render.filter_size = 0.0
    if hasattr(scene, "cycles"):
        try: scene.cycles.filter_width = 0.01
        except Exception: pass

    if hasattr(scene, "compositing_node_group"):          # Blender 5.0+
        ng = scene.compositing_node_group or bpy.data.node_groups.new("PSX Pixelate", "CompositorNodeTree")
        scene.compositing_node_group = ng
        ng.nodes.clear()
        if not any(getattr(i, "in_out", "") == "OUTPUT" for i in ng.interface.items_tree):
            ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        out = ng.nodes.new("NodeGroupOutput")
    else:                                                  # Blender ≤ 4.x
        scene.use_nodes = True
        ng = scene.node_tree; ng.nodes.clear()
        out = ng.nodes.new("CompositorNodeComposite")

    rl = ng.nodes.new("CompositorNodeRLayers")
    s1 = ng.nodes.new("CompositorNodeScale")
    px = ng.nodes.new("CompositorNodePixelate")
    s2 = ng.nodes.new("CompositorNodeScale")
    for i, n in enumerate((rl, s1, px, s2, out)):
        n.location = (i * 220, 0)
    for s, val in ((s1, down), (s2, 1.0 / down)):
        if hasattr(s, "space"):
            s.space = "RELATIVE"
        elif "Type" in s.inputs:
            try: s.inputs["Type"].default_value = "Relative"
            except Exception: pass
        s.inputs["X"].default_value = val
        s.inputs["Y"].default_value = val
        # Blender 5.2: Scale defaults to Bilinear, which blurs the pixelation (found 2026-12-15, building_openings).
        if "Interpolation" in s.inputs:
            try: s.inputs["Interpolation"].default_value = "Nearest"
            except Exception: pass
        elif hasattr(s, "interpolation"):
            try: s.interpolation = "NEAREST"
            except Exception: pass
    if hasattr(px, "pixel_size"): px.pixel_size = 1
    elif "Size" in px.inputs: px.inputs["Size"].default_value = 1
    ng.links.new(rl.outputs["Image"], s1.inputs["Image"])
    ng.links.new(s1.outputs[0], px.inputs[0])
    ng.links.new(px.outputs[0], s2.inputs[0])
    ng.links.new(s2.outputs[0], out.inputs[0])
    return ng

def viewport_shading(kind="MATERIAL"):
    """SOLID / MATERIAL / RENDERED for every 3D view (so get_viewport_screenshot shows textures)."""
    for win in bpy.context.window_manager.windows:
        for area in win.screen.areas:
            if area.type == "VIEW_3D":
                for sp in area.spaces:
                    if sp.type == "VIEW_3D": sp.shading.type = kind

def frame_camera(target, distance=1.2, height=0.6, lens=50, name="PSX_Cam"):
    """Simple 3/4 view camera aimed at target (object), for review renders."""
    from mathutils import Vector
    cam = bpy.data.objects.get(name)
    if cam is None:
        cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        bpy.context.scene.collection.objects.link(cam)
    c = target.matrix_world.translation
    cam.location = c + Vector((distance * 0.7, -distance, height))
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    bpy.context.scene.camera = cam
    return cam

def render_to(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


# ---- Part 3: room lighting presets (cozy evening). Purists bake all light into textures/vertex colours;
# the author deliberately allows a few dynamic lights here. Keep lamp-interior lights shadowless.
LIGHT_PRESETS = {
    "main":   dict(energy=80, color=(1.0, 0.78, 0.55), shadow=True),          # near ceiling, room centre
    "lamp":   dict(energy=30, color=(1.0, 0.72, 0.45), shadow=False),         # inside lampshades
    "window": dict(energy=40, color=(0.6, 0.72, 1.0), shadow=False),          # cold fill from curtains/window
    "accent": dict(energy=1.5, color=(1.0, 0.85, 0.7), shadow=False, radius=0.1),  # pick out a small prop (radio)
    "tv":     dict(energy=10, color=(0.65, 0.75, 1.0), shadow=False),         # glow in front of a CRT
}

def preset_light(kind, location, name=None, parent_to=None):
    return point_light(name or f"Light_{kind}", location, parent_to=parent_to, **LIGHT_PRESETS[kind])

def world_ambient(value=0.1, color=(1, 1, 1)):
    """World colour V≈0.1: a little global light so dark corners still read."""
    dark_world(1.0)
    bg = bpy.context.scene.world.node_tree.nodes.get("Background")
    if bg: bg.inputs["Color"].default_value = (color[0] * value, color[1] * value, color[2] * value, 1)


# ---- Glass / see-through sections (vehicle & house windows, vending-machine glass)
def glass_material(name, tint=(0.55, 0.7, 0.75), opacity=0.35, image=None, use_texture_alpha=False):
    """PSX-style glass: flat tinted, semi-transparent, no reflections (or a small painted texture whose alpha holds
    streaks/dirt/reflections). Blended transparency; keep glass a separate material slot and a separate mesh island."""
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (150, 0)
    _principled_set(bsdf, ["Roughness"], 1.0); _principled_set(bsdf, ["Specular IOR Level", "Specular"], 0.0)
    bsdf.inputs["Base Color"].default_value = (*tint, 1)
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-250, 0); tex.image = image; tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if use_texture_alpha: nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        else: bsdf.inputs["Alpha"].default_value = opacity
    else:
        bsdf.inputs["Alpha"].default_value = opacity
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    if hasattr(mat, "blend_method"):
        try: mat.blend_method = "BLEND"
        except Exception: pass
    if hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    if hasattr(mat, "use_backface_culling"): mat.use_backface_culling = False
    if hasattr(mat, "show_transparent_back"): mat.show_transparent_back = False   # avoid sorting artefacts
    return mat
