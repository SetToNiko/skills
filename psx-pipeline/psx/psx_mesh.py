# psx_mesh.py — context-free modeling + UV helpers for PSX assets (Blender 3.6–5.x).
# Every function works in Object Mode via bmesh/data API, so it is safe to call through
# Blender MCP's execute_blender_code (no viewport/context needed).
import bpy, bmesh, math
from mathutils import Vector, Matrix

GRID = 0.025  # snap unit (m). Keep dimensions on multiples of this, like Ctrl-snapping in the video.

def snap(v, g=GRID):
    return round(v / g) * g

def object_mode():
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

# ---------------- creation ----------------
def _link(name, me, location=(0, 0, 0), collection=None):
    ob = bpy.data.objects.new(name, me)
    (collection or bpy.context.scene.collection).objects.link(ob)
    ob.location = location
    return ob

def make_box(name, dims, location=(0, 0, 0), collection=None):
    """Box with real-world dimensions (x, y, z) in metres, origin at centre."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * dims[0], v.co.y * dims[1], v.co.z * dims[2]))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return _link(name, me, location, collection)

def make_cylinder(name, radius, depth, segments=6, location=(0, 0, 0), caps=True, collection=None):
    """Low-segment cylinder (6–8 sides, PSX rule). Axis = Z, origin at centre."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=segments,
                          radius1=radius, radius2=radius, depth=depth)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return _link(name, me, location, collection)

# ---------------- bmesh session ----------------
class Edit:
    """with Edit(obj) as bm: ...  — edits mesh data without entering Edit Mode."""
    def __init__(self, obj): self.obj = obj
    def __enter__(self):
        object_mode()
        self.bm = bmesh.new(); self.bm.from_mesh(self.obj.data)
        self.bm.faces.ensure_lookup_table(); self.bm.verts.ensure_lookup_table()
        return self.bm
    def __exit__(self, *a):
        self.bm.normal_update()
        self.bm.to_mesh(self.obj.data); self.bm.free(); self.obj.data.update()

def faces_where(bm, pred):
    """e.g. faces_where(bm, lambda f: f.normal.z > 0.9)  → top faces."""
    return [f for f in bm.faces if pred(f)]

def top(f):    return f.normal.z > 0.9
def bottom(f): return f.normal.z < -0.9
def front(f):  return f.normal.y < -0.9   # Blender front view (numpad 1) looks along +Y
def back(f):   return f.normal.y > 0.9
def left(f):   return f.normal.x < -0.9
def right(f):  return f.normal.x > 0.9
def side(f):   return abs(f.normal.z) < 0.1

def delete_faces(bm, faces):
    """Remove faces nobody will see (leg tops, lampshade caps, handle backs)."""
    bmesh.ops.delete(bm, geom=list(faces), context="FACES_ONLY")

def extrude(bm, faces, offset=Vector((0, 0, 0)), scale=None, pivot=None):
    """Extrude face region, move by offset, optional scale (x,y,z) around pivot (default: region centre)."""
    r = bmesh.ops.extrude_face_region(bm, geom=list(faces))
    verts = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    new_faces = [e for e in r["geom"] if isinstance(e, bmesh.types.BMFace)]
    bmesh.ops.delete(bm, geom=list(faces), context="FACES")  # old faces become interior
    bmesh.ops.translate(bm, vec=Vector(offset), verts=verts)
    if scale:
        c = pivot or sum((v.co for v in verts), Vector()) / len(verts)
        bmesh.ops.scale(bm, vec=Vector(scale), space=Matrix.Translation(-c), verts=verts)
    return new_faces

def scale_faces(bm, faces, s, pivot=None):
    verts = list({v for f in faces for v in f.verts})
    c = pivot or sum((v.co for v in verts), Vector()) / len(verts)
    bmesh.ops.scale(bm, vec=Vector(s), space=Matrix.Translation(-c), verts=verts)

def move_faces(bm, faces, offset):
    verts = list({v for f in faces for v in f.verts})
    bmesh.ops.translate(bm, vec=Vector(offset), verts=verts)

def inset(bm, faces, thickness, depth=0.0):
    r = bmesh.ops.inset_region(bm, faces=list(faces), thickness=thickness, depth=depth)
    return list(faces)  # inner faces keep identity; r["faces"] are the rim faces

def loop_cuts_z(bm, heights):
    """Horizontal loop cuts on a Z-axis cylinder at given absolute z heights (object space)."""
    for z in heights:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, z), plane_no=(0, 0, 1))
        bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()

def ring_at(bm, z, tol=1e-4):
    return [v for v in bm.verts if abs(v.co.z - z) < tol]

def scale_ring(bm, z, s):
    vs = ring_at(bm, z)
    c = sum((v.co for v in vs), Vector()) / len(vs)
    bmesh.ops.scale(bm, vec=Vector((s, s, 1)), space=Matrix.Translation(-c), verts=vs)

def merge_close(bm, dist=1e-4):
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=dist)

# ---------------- object-level ----------------
def apply_scale(obj):
    """Ctrl+A > Scale. Required before UVs (video 16:59)."""
    obj.data.transform(Matrix.Diagonal(obj.scale).to_4x4())
    obj.scale = (1, 1, 1)

def apply_modifiers(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear(); obj.data = me
    if old.users == 0: bpy.data.meshes.remove(old)

def mirror(obj, about=None, axes=(True, False, False)):
    """Mirror modifier (optionally around another object), applied immediately."""
    m = obj.modifiers.new("Mirror", "MIRROR")
    m.use_axis = axes
    if about: m.mirror_object = about
    apply_modifiers(obj)

def boolean_cut(obj, cutter, solver="EXACT"):
    m = obj.modifiers.new("Bool", "BOOLEAN"); m.operation = "DIFFERENCE"
    m.object = cutter; m.solver = solver
    apply_modifiers(obj)

def join(target, others):
    """Ctrl+J without context. Keeps UVs (same layer name) and material slots."""
    object_mode()
    bm = bmesh.new(); bm.from_mesh(target.data)
    inv = target.matrix_world.inverted()
    for o in others:
        m = o.data.copy(); m.transform(inv @ o.matrix_world)
        # remap material indices onto target's slots
        for mat in o.data.materials:
            if mat and mat.name not in [x.name for x in target.data.materials if x]:
                target.data.materials.append(mat)
        idx = {i: next((j for j, t in enumerate(target.data.materials) if t == mm), 0)
               for i, mm in enumerate(m.materials)}
        for p in m.polygons: p.material_index = idx.get(p.material_index, 0)
        bm.from_mesh(m); bpy.data.meshes.remove(m)
        bpy.data.objects.remove(o)
    bm.to_mesh(target.data); bm.free(); target.data.update()
    return target

def parent(child, par):
    mw = child.matrix_world.copy()
    child.parent = par; child.matrix_world = mw

def stats(obj):
    me = obj.data
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    return {"verts": len(me.vertices), "faces": len(me.polygons), "tris": tris}

# ---------------- UVs ----------------
def _uv(bm):
    return bm.loops.layers.uv.verify()

def planar_project(bm, faces, view="FRONT", scale=1.0):
    """'Project From View' in an orthographic numpad view. FRONT/BACK: u=x v=z; RIGHT/LEFT: u=y v=z; TOP/BOTTOM: u=x v=y.
    Same scale for every call ⇒ consistent texel density, islands can be snapped on top of each other."""
    uv = _uv(bm)
    for f in faces:
        for l in f.loops:
            c = l.vert.co
            if view == "FRONT":  u, v = c.x, c.z
            elif view == "BACK": u, v = -c.x, c.z
            elif view == "RIGHT": u, v = c.y, c.z
            elif view == "LEFT": u, v = -c.y, c.z
            elif view == "TOP": u, v = c.x, c.y
            else: u, v = c.x, -c.y
            l[uv].uv = (u * scale, v * scale)

def box_project(bm, faces, scale=1.0):
    """Cube Projection: each face projected along its dominant normal axis."""
    for f in faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        view = {0: "RIGHT" if n.x > 0 else "LEFT", 1: "BACK" if n.y > 0 else "FRONT",
                2: "TOP" if n.z > 0 else "BOTTOM"}[ax]
        planar_project(bm, [f], view, scale)

def face_local_project(bm, faces):
    """Project each face in its own frame (u = horizontal tangent, v = up) — for stacking repeated facets."""
    uv = _uv(bm)
    for f in faces:
        n = f.normal
        t = Vector((0, 0, 1)).cross(n)          # horizontal, points "right" when looking at the face
        if t.length < 1e-6: t = Vector((1, 0, 0))
        t.normalize(); b = n.cross(t)            # "up" on the face
        c = f.calc_center_median()
        for l in f.loops:
            d = l.vert.co - c
            l[uv].uv = (d.dot(t), d.dot(b))

def uv_bounds(bm, faces):
    uv = _uv(bm)
    us = [l[uv].uv.x for f in faces for l in f.loops]
    vs = [l[uv].uv.y for f in faces for l in f.loops]
    return min(us), min(vs), max(us), max(vs)

def fit(bm, faces, rect, keep_aspect=True, rotate90=False, flip_u=False, flip_v=False):
    """Move/scale the UVs of `faces` into rect=(u0,v0,u1,v1). This is the manual island arranging from the video.
    Fitting several face groups into the SAME rect stacks them (shared texels)."""
    uv = _uv(bm)
    if rotate90:
        for f in faces:
            for l in f.loops:
                x, y = l[uv].uv; l[uv].uv = (-y, x)
    a0, b0, a1, b1 = uv_bounds(bm, faces)
    w, h = max(a1 - a0, 1e-9), max(b1 - b0, 1e-9)
    u0, v0, u1, v1 = rect
    sx, sy = (u1 - u0) / w, (v1 - v0) / h
    if keep_aspect:
        s = min(sx, sy); sx = sy = s
    ox = u0 + ((u1 - u0) - w * sx) / 2; oy = v0 + ((v1 - v0) - h * sy) / 2
    for f in faces:
        for l in f.loops:
            x, y = l[uv].uv
            x = (x - a0) * sx; y = (y - b0) * sy
            if flip_u: x = w * sx - x
            if flip_v: y = h * sy - y
            l[uv].uv = (ox + x, oy + y)

def stack(bm, face_groups, rect, **kw):
    """Fit each group into the same rect (e.g. all 4 legs, all lamp-base facets)."""
    for g in face_groups:
        fit(bm, g, rect, **kw)

def cylinder_strip(bm, faces, rect, halves=2, axis_center=(0, 0)):
    """Unwrap the side faces of a Z cylinder (lampshade) as a strip, split into `halves` that are stacked
    in the same rect (video: seams on two hidden side edges, both halves snapped on top of each other)."""
    uv = _uv(bm)
    cx, cy = axis_center
    ang = lambda co: math.atan2(co.y - cy, co.x - cx)
    fs = sorted(faces, key=lambda f: ang(f.calc_center_median()))
    per = max(1, len(fs) // halves)
    zs = [v.co.z for f in fs for v in f.verts]
    z0, z1 = min(zs), max(zs)
    u0, v0, u1, v1 = rect
    for i, f in enumerate(fs):
        k = i % per
        ac = ang(f.calc_center_median())
        for l in f.loops:
            d = (ang(l.vert.co) - ac + math.pi) % (2 * math.pi) - math.pi
            u = (k + (0 if d < 0 else 1)) / per
            v = (l.vert.co.z - z0) / max(z1 - z0, 1e-9)
            l[uv].uv = (u0 + u * (u1 - u0), v0 + v * (v1 - v0))

def stretch_report(obj):
    """Rough Display-Stretch check: ratio of UV-area/3D-area per face vs median. >1.6 or <0.6 ⇒ stretched/unbalanced."""
    with Edit(obj) as bm:
        uv = _uv(bm); out = []
        for f in bm.faces:
            a3 = f.calc_area()
            pts = [l[uv].uv for l in f.loops]
            a2 = abs(sum(pts[i].x * pts[i - 1].y - pts[i - 1].x * pts[i].y for i in range(len(pts)))) / 2
            out.append((f.index, a2 / max(a3, 1e-9)))
    return out


# ======================= Part 2 additions =======================
def bridge(bm, faces_a, faces_b):
    """Bridge Faces: delete two facing faces and connect their edge loops (bed headboard between two posts)."""
    loops = [e for f in list(faces_a) + list(faces_b) for e in f.edges]
    bmesh.ops.delete(bm, geom=list(faces_a) + list(faces_b), context="FACES_ONLY")
    return bmesh.ops.bridge_loops(bm, edges=list(set(loops)))["faces"]

def bevel_edges(bm, edges, offset, segments=1):
    """Ctrl+B. Apply scale first or the bevel is uneven (video part 2, 4:28)."""
    return bmesh.ops.bevel(bm, geom=list(edges), offset=offset, segments=segments,
                           affect="EDGES", profile=0.5)["faces"]

def cut_middle(bm, edges, cuts=1):
    """Knife with Shift (snap to midpoint) ≈ subdivide edges, then connect the new verts."""
    r = bmesh.ops.subdivide_edges(bm, edges=list(edges), cuts=cuts, use_grid_fill=False)
    return [v for v in r["geom_inner"] if isinstance(v, bmesh.types.BMVert)]

def connect(bm, verts):
    """J: connect vertex path with an edge across faces."""
    return bmesh.ops.connect_verts(bm, verts=list(verts))["edges"]

def dissolve_edges(bm, edges):
    bmesh.ops.dissolve_edges(bm, edges=list(edges), use_verts=True)

def dissolve_verts(bm, verts):
    bmesh.ops.dissolve_verts(bm, verts=list(verts))

def merge_to(bm, verts, target_co):
    """Auto-merge / M-at-last: collapse verts onto a position to cut polycount."""
    bmesh.ops.pointmerge(bm, verts=list(verts), merge_co=Vector(target_co))

def edge_slide_z(bm, verts, dz):
    """GG along faces, approximated: move verts in Z only (keeps silhouette edges on their planes for straight walls)."""
    for v in verts: v.co.z += dz

def origin_to_geometry(obj):
    c = sum((v.co for v in obj.data.vertices), Vector()) / max(len(obj.data.vertices), 1)
    set_origin(obj, obj.matrix_world @ c)

def set_origin(obj, world_co):
    """Move origin without moving the mesh (needed when a mirror modifier uses this object as pivot)."""
    local = obj.matrix_world.inverted() @ Vector(world_co)
    obj.data.transform(Matrix.Translation(-local))
    obj.matrix_world.translation = Vector(world_co)

def add_mirror(obj, axes=(True, False, False), clip=True, about=None):
    """Live mirror for half-modeling (armchair). Unwrap while it's live to get shared mirrored UVs, then apply_modifiers."""
    m = obj.modifiers.new("Mirror", "MIRROR"); m.use_axis = axes; m.use_clip = clip
    if about: m.mirror_object = about
    return m

def shade_smooth(obj, smooth=True):
    """Soft objects (bedspread, upholstery) get smooth shading; hard props stay flat."""
    for p in obj.data.polygons: p.use_smooth = smooth

def linked_duplicate(obj, offset=(0, 0, 0), name=None):
    """Alt+D: copy sharing mesh data (edits propagate). Lights duplicated this way share their light data."""
    d = obj.copy()
    if name: d.name = name
    for c in obj.users_collection: c.objects.link(d)
    d.location = obj.location + Vector(offset)
    return d

def detach_faces_copy(obj, face_ids, offset=(0, 0, 0), name="Decal"):
    """Duplicate faces into a new object, nudged out (logo/label plane floating in front of a surface)."""
    with Edit(obj) as bm:
        sub = bmesh.new()
        keep = set(face_ids)
        tmp = bm.copy(); tmp.faces.ensure_lookup_table(); tmp.faces.index_update()
        bmesh.ops.delete(tmp, geom=[f for f in tmp.faces if f.index not in keep], context="FACES")
        me = bpy.data.meshes.new(name); tmp.to_mesh(me); tmp.free(); sub.free()
    ob = bpy.data.objects.new(name, me)
    for c in obj.users_collection: c.objects.link(ob)
    ob.matrix_world = obj.matrix_world.copy()
    me.transform(Matrix.Translation(Vector(offset)))
    return ob

def uv_reset(bm, faces):
    """UV > Reset: each face fills the whole 0–1 tile (texture-first workflow: paint the front, then fit)."""
    uv = _uv(bm)
    for f in faces:
        n = len(f.loops)
        corners = [(0, 0), (1, 0), (1, 1), (0, 1)] if n == 4 else \
                  [(0.5 + 0.5 * math.cos(2 * math.pi * i / n), 0.5 + 0.5 * math.sin(2 * math.pi * i / n)) for i in range(n)]
        for l, c in zip(f.loops, corners): l[uv].uv = c

def texel_density(bm, faces, tex_px):
    """Pixels per metre of the given faces (use to make new/extruded faces match their neighbours)."""
    uv = _uv(bm); a3 = a2 = 0.0
    for f in faces:
        a3 += f.calc_area()
        pts = [l[uv].uv for l in f.loops]
        a2 += abs(sum(pts[i].x * pts[i - 1].y - pts[i - 1].x * pts[i].y for i in range(len(pts)))) / 2
    return math.sqrt(a2 / max(a3, 1e-12)) * tex_px

def match_density(bm, faces, ref_faces, view=None, anchor=None):
    """'Correct Face Attributes' fix-up: re-project `faces` so their texel density equals ref_faces'.
    view=None → per-face local projection. anchor=(u,v) places the island's lower-left corner."""
    d_ref = texel_density(bm, ref_faces, 1.0)
    if view: planar_project(bm, faces, view, 1.0)
    else: face_local_project(bm, faces)
    d_now = texel_density(bm, faces, 1.0)
    s = d_ref / max(d_now, 1e-12)
    uv = _uv(bm)
    for f in faces:
        for l in f.loops: l[uv].uv = l[uv].uv * s
    if anchor:
        a0, b0, _, _ = uv_bounds(bm, faces)
        for f in faces:
            for l in f.loops: l[uv].uv = (l[uv].uv.x - a0 + anchor[0], l[uv].uv.y - b0 + anchor[1])

def select_island(bm, seed_face, seam_edges):
    """Faces reachable from seed without crossing seams (L in edit mode) — use for paint masks."""
    seams = set(seam_edges); seen = {seed_face}; stack = [seed_face]
    while stack:
        f = stack.pop()
        for e in f.edges:
            if e in seams: continue
            for g in e.link_faces:
                if g not in seen: seen.add(g); stack.append(g)
    return list(seen)


# ======================= Part 3 additions =======================
def make_plane(name, size_x, size_y, location=(0, 0, 0), collection=None):
    bm = bmesh.new()
    vs = [bm.verts.new((sx * size_x / 2, sy * size_y / 2, 0)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    bm.faces.new(vs)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return _link(name, me, location, collection)

def apply_rotation(obj):
    obj.data.transform(obj.rotation_euler.to_matrix().to_4x4())
    obj.rotation_euler = (0, 0, 0)

def auto_smooth(obj, angle_deg=60):
    """Shade smooth only below angle (plant leaf & pot: plain smooth looks wrong on low poly). 3.x–5.x."""
    me = obj.data; ang = math.radians(angle_deg)
    for p in me.polygons: p.use_smooth = True
    if hasattr(me, "use_auto_smooth"):                 # Blender ≤ 4.0
        me.use_auto_smooth = True; me.auto_smooth_angle = ang
    elif hasattr(me, "set_sharp_from_angle"):          # Blender 4.1+
        me.set_sharp_from_angle(angle=ang)

def extrude_edges_uv(bm, edges, offset, uv_delta):
    """Extrude boundary edges and carry UVs along ('Correct Face Attributes'): the new strip continues
    into the texture by uv_delta. Lampshade fringe: extrude the bottom rim down onto the painted fringe band.
    UVs are read per edge from the original face, so seam verts (two UVs) stay correct."""
    uv = _uv(bm)
    edges = list(edges)
    per_edge = {}
    for e in edges:
        f0 = e.link_faces[0]
        per_edge[e] = {l.vert: l[uv].uv.copy() for l in f0.loops if l.vert in e.verts}
    r = bmesh.ops.extrude_edge_only(bm, edges=edges)
    new_verts = {g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)}
    bmesh.ops.translate(bm, vec=Vector(offset), verts=list(new_verts))
    new_faces = []
    for e in edges:
        for f in e.link_faces:
            if not any(v in new_verts for v in f.verts): continue      # original face
            new_faces.append(f)
            for l in f.loops:
                if l.vert in e.verts:
                    l[uv].uv = per_edge[e][l.vert]
                else:  # extruded copy: find which old vert it came from
                    o = next(x.other_vert(l.vert) for x in l.vert.link_edges if x.other_vert(l.vert) in e.verts)
                    u0 = per_edge[e][o]; l[uv].uv = (u0.x + uv_delta[0], u0.y + uv_delta[1])
    return new_faces

def mirror_uv_x(bm, faces):
    """Flip island horizontally in place — e.g. so painted shading on a door matches a light to its left."""
    uv = _uv(bm); a0, _, a1, _ = uv_bounds(bm, faces)
    for f in faces:
        for l in f.loops: l[uv].uv.x = a0 + a1 - l[uv].uv.x

def make_leaf(name, length=0.6, width=0.2, rows=6, profile=(0.35, 0.75, 1.0, 0.95, 0.8, 0.55, 0.3),
              bend=0.9, crease=0.012, stem=0.06, collection=None):
    """Low-poly leaf (Part 3 plant): 3-column strip, tip merged to a point, curved along its length (bend in
    radians, like Shift+W bend), centre crease so it isn't flat, short stem. Origin at the stem base.
    UVs: u across the leaf, v along it (0 = stem) → fit onto the leaf photo afterwards."""
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap")
    n = rows + 1
    prof = list(profile) + [0.0]
    def centre(s):  # integrate the bending centreline (in Y-Z plane) up to arc length s
        steps = 24; y = z = 0.0
        for i in range(steps):
            th = bend * ((i + 0.5) / steps * s / length) ** 1.3
            y += math.sin(th) * s / steps; z += math.cos(th) * s / steps
        return y, z
    grid = []
    for i in range(n + 1):
        s = length * i / n
        y, z = centre(s); y += 0; z += stem
        w = width / 2 * prof[min(i, len(prof) - 1)]
        if i == n:
            grid.append([bm.verts.new((0, y, z))] * 3)
        else:
            grid.append([bm.verts.new((-w, y, z)), bm.verts.new((0, y - crease, z)), bm.verts.new((w, y, z))])
    sv = [bm.verts.new((-0.006, 0, 0)), bm.verts.new((0, 0, 0)), bm.verts.new((0.006, 0, 0))]
    rows_v = [sv] + grid
    faces = []
    for i in range(len(rows_v) - 1):
        a, b = rows_v[i], rows_v[i + 1]
        for c in range(2):
            quad = [a[c], a[c + 1], b[c + 1], b[c]]
            uniq = list(dict.fromkeys(quad))
            if len(uniq) >= 3:
                f = bm.faces.new(uniq); faces.append((f, i))
    total = len(rows_v) - 1
    for f, i in faces:
        for l in f.loops:
            x = l.vert.co.x
            ri = next(k for k, rv in enumerate(rows_v) if l.vert in rv)
            l[uvl].uv = (0.5 + x / width, ri / total)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return _link(name, me, (0, 0, 0), collection)

def scatter_leaves(leaf, pot, count=9, height=0.0, tilt=(15, 55), scale=(0.6, 1.0), seed=0, linked=True):
    """Bush from one leaf (Part 3): duplicates spun around Z, tilted on their LOCAL Y (R Y Y), scaled with
    variety, all parented to the pot so the pot moves the whole plant."""
    import random
    rnd = random.Random(seed); out = []
    base = pot.matrix_world.translation + Vector((0, 0, height))
    for i in range(count):
        d = leaf.copy()
        if not linked: d.data = leaf.data.copy()
        for c in leaf.users_collection: c.objects.link(d)
        yaw = 2 * math.pi * i / count + rnd.uniform(-0.25, 0.25)
        t = math.radians(rnd.uniform(*tilt)); s = rnd.uniform(*scale)
        d.matrix_world = (Matrix.Translation(base) @ Matrix.Rotation(yaw, 4, "Z")
                          @ Matrix.Rotation(t, 4, "X") @ Matrix.Diagonal((s, s, s, 1)))
        parent(d, pot); out.append(d)
    bpy.data.objects.remove(leaf)
    return out

def duplicate_hierarchy(root, offset=(0, 0, 0), linked=True):
    """Select Hierarchy + duplicate: copies a parent and all its children (plant, radio, door+handle)."""
    def dup(o, new_parent):
        d = o.copy()
        if not linked and o.data: d.data = o.data.copy()
        for c in o.users_collection: c.objects.link(d)
        if new_parent: d.parent = new_parent
        for ch in o.children: dup(ch, d)
        return d
    r = dup(root, None)
    r.location = root.location + Vector(offset)
    return r

def room_shell(width=4.8, depth=3.6, height=2.5, skirting=0.1, origin=(0, 0, 0), collection=None):
    """Part 3 room: floor and ceiling as separate objects, inward-facing walls with a skirting loop
    (material index 1 on the skirting band). Returns (floor, walls, ceiling)."""
    ox, oy, oz = origin; hx, hy = width / 2, depth / 2
    floor = make_plane("Room Floor", width, depth, (ox, oy, oz), collection)
    ceil = make_plane("Room Ceiling", width, depth, (ox, oy, oz + height), collection)
    with Edit(ceil) as bm:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])          # face down into the room
    bm = bmesh.new()
    corners = [(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)]
    levels = [0.0, skirting, height]
    ring = [[bm.verts.new((x, y, z)) for (x, y) in corners] for z in levels]
    skirt_faces = []
    for li in range(2):
        for i in range(4):
            j = (i + 1) % 4
            f = bm.faces.new([ring[li][j], ring[li][i], ring[li + 1][i], ring[li + 1][j]])  # inward winding
            if li == 0: skirt_faces.append(f)
    for f in skirt_faces: f.material_index = 1
    me = bpy.data.meshes.new("Room Walls"); bm.to_mesh(me); bm.free()
    walls = _link("Room Walls", me, (ox, oy, oz), collection)
    return floor, walls, ceil


# ======================= pipeline 1.2: pixel size =======================
def texel_axes(bm, faces, tex_w, tex_h=None):
    """Texel density of the faces in the two principal directions, in px/m, area-weighted.
    Returns (high, low, mean). high/low near 1 = square pixels. Use psx_job.density_ok to compare with
    the pack target. Works per triangle of a fan, so n-gons are fine."""
    tex_h = tex_h or tex_w
    uv = _uv(bm); tot = hi = lo = 0.0
    for f in faces:
        ls = f.loops
        p0 = ls[0].vert.co; t0 = ls[0][uv].uv
        for i in range(1, len(ls) - 1):
            p1, p2 = ls[i].vert.co, ls[i + 1].vert.co
            e1 = p1 - p0; e2 = p2 - p0
            n = e1.cross(e2); area = n.length / 2
            if area < 1e-12 or e1.length < 1e-12:
                continue
            ax = e1.normalized(); ay = n.normalized().cross(ax)
            q1 = Vector((e1.dot(ax), e1.dot(ay))); q2 = Vector((e2.dot(ax), e2.dot(ay)))
            t1 = ls[i][uv].uv - t0; t2 = ls[i + 1][uv].uv - t0
            Q = Matrix(((q1.x, q2.x), (q1.y, q2.y)))
            if abs(Q.determinant()) < 1e-15:
                continue
            T = Matrix(((t1.x * tex_w, t2.x * tex_w), (t1.y * tex_h, t2.y * tex_h)))
            A = T @ Q.inverted()                            # metres -> pixels
            # singular values of the 2x2 map
            a, b, c, d = A[0][0], A[0][1], A[1][0], A[1][1]
            s = a * a + b * b + c * c + d * d; det = abs(a * d - b * c)
            r = math.sqrt(max(s * s / 4 - det * det, 0.0))
            s1 = math.sqrt(max(s / 2 + r, 0.0)); s2 = math.sqrt(max(s / 2 - r, 0.0))
            tot += area; hi += s1 * area; lo += s2 * area
    if tot == 0:
        return (0.0, 0.0, 0.0)
    return (hi / tot, lo / tot, math.sqrt(hi * lo) / tot)

def texel_report(objs, tex_w, tex_h=None, target=None, pack_spec=None):
    """Per object: (name, high, low, mean, ok, reason). Object mode. Hidden faces count too."""
    import psx_job
    out = []
    for obj in objs:
        bm = bmesh.new(); bm.from_mesh(obj.data)
        bm.transform(obj.matrix_world)
        if not bm.loops.layers.uv:
            out.append((obj.name, 0, 0, 0, False, "no UVs")); bm.free(); continue
        h, l, m = texel_axes(bm, list(bm.faces), tex_w, tex_h); bm.free()
        ok, why = (True, "no target") if target is None else psx_job.density_ok(h, l, target, pack_spec)
        out.append((obj.name, round(h, 1), round(l, 1), round(m, 1), ok, why))
    return out
