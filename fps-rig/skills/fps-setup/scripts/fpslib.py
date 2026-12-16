"""fpslib — shared helpers for the fps-* skills (Blender 4.2+, incl. 4.4+/5.x slotted actions).

Bootstrap once per Blender session (see fps-setup SKILL.md). After that every
execute_blender_code call can simply `import fpslib as F`.

Conventions (see fps-setup/references/conventions.md):
  * metres, scale applied, 30 fps authoring, frame 1 start
  * forward = -Y (Blender front view), up = +Z
  * sides suffixed _L / _R ; controllers *_CTRL_<side> ; non-deform helpers never exported
"""
import bpy, bmesh, math, json, os
from mathutils import Matrix, Vector

ARMS = "arms_rig"
ARMS_MESH = "arms_mesh"
CAMERA_OBJ = "FP_camera"
AUTHOR_FPS = 30
FINGERS = ("thumb", "index_finger", "middle_finger", "ring_finger", "little_finger")
FINGER_CTRL = {"thumb": "thumb_CTRL", "index_finger": "index_CTRL", "middle_finger": "middle_CTRL",
               "ring_finger": "ring_CTRL", "little_finger": "little_CTRL"}
RED, BLUE, YELLOW, GREEN = "THEME01", "THEME04", "THEME09", "THEME03"

# ---------------------------------------------------------------- basics
def obj(name):
    o = bpy.data.objects.get(name)
    if o is None:
        raise KeyError(f"object '{name}' not found")
    return o

def upd():
    bpy.context.view_layer.update()

def set_mode(o, mode="OBJECT"):
    """Make `o` the only selected + active object and enter `mode`."""
    vl = bpy.context.view_layer
    if vl.objects.active and vl.objects.active.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for s in list(bpy.context.selected_objects):
        s.select_set(False)
    o.hide_select = False
    o.hide_set(False)
    o.select_set(True)
    vl.objects.active = o
    if mode != "OBJECT":
        bpy.ops.object.mode_set(mode=mode)

def call_op(op, **kw):
    """Call an operator, silently dropping kwargs this Blender version doesn't know."""
    props = {p.identifier for p in op.get_rna_type().properties}
    dropped = [k for k in kw if k not in props]
    res = op(**{k: v for k, v in kw.items() if k in props})
    return res, dropped

def scene_defaults(fps=AUTHOR_FPS):
    sc = bpy.context.scene
    sc.render.fps, sc.render.fps_base = fps, 1.0
    sc.frame_start = 1
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.cursor.location = (0, 0, 0)
    sc.cursor.rotation_euler = (0, 0, 0)
    return {"fps": sc.render.fps, "frame_start": sc.frame_start}

def apply_transforms(o):
    set_mode(o, "OBJECT")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

def transform_report(names=None):
    out = {}
    for o in bpy.data.objects:
        if names and o.name not in names:
            continue
        if o.type in {"MESH", "ARMATURE"}:
            out[o.name] = {"loc": tuple(round(v, 4) for v in o.location),
                           "rot": tuple(round(math.degrees(v), 2) for v in o.rotation_euler),
                           "scale": tuple(round(v, 4) for v in o.scale),
                           "dims": tuple(round(v, 4) for v in o.dimensions)}
    return out

def collection(name, parent=None):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(c)
    return c

def move_to_collection(o, cname):
    c = collection(cname)
    for uc in list(o.users_collection):
        uc.objects.unlink(o)
    c.objects.link(o)

# ---------------------------------------------------------------- mesh analysis
def loose_parts(me_obj):
    """Connected vertex islands -> [{'verts': [...], 'center': Vector(world), 'size': Vector}]"""
    me = me_obj.data
    n = len(me.vertices)
    par = list(range(n))
    def find(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            par[a] = b
    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(i)
    mw = me_obj.matrix_world
    out = []
    for vs in groups.values():
        pts = [mw @ me.vertices[i].co for i in vs]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        out.append({"verts": vs, "center": (lo + hi) / 2, "size": hi - lo})
    return out

def parts_report(me_obj):
    return [{"i": i, "n": len(p["verts"]), "center": tuple(round(v, 4) for v in p["center"]),
             "size": tuple(round(v, 4) for v in p["size"])} for i, p in enumerate(loose_parts(me_obj))]

def face_center(me_obj, face_index):
    return me_obj.matrix_world @ me_obj.data.polygons[face_index].center

def nearest_face_center(me_obj, point, normal_hint=None):
    """World-space centre of the face closest to `point` (optionally facing `normal_hint`)."""
    mw = me_obj.matrix_world
    nm = mw.to_3x3().inverted().transposed()
    best = None
    for p in me_obj.data.polygons:
        c = mw @ p.center
        d = (c - Vector(point)).length
        if normal_hint is not None:
            n = (nm @ p.normal).normalized()
            d -= 0.25 * d * n.dot(Vector(normal_hint).normalized())
        if best is None or d < best[0]:
            best = (d, c, p.index)
    return best[1], best[2]

# ---------------------------------------------------------------- armature building
def new_armature(name, location=(0, 0, 0)):
    data = bpy.data.armatures.get(name) or bpy.data.armatures.new(name)
    o = bpy.data.objects.get(name) or bpy.data.objects.new(name, data)
    if o.name not in bpy.context.scene.collection.all_objects:
        bpy.context.scene.collection.objects.link(o)
    o.location = location
    data.display_type = "OCTAHEDRAL"
    data.show_names = data.show_axes = True
    o.show_in_front = True
    return o

def add_bone(arm, name, head, tail, parent=None, connect=False, deform=True, roll=0.0, align_z=None):
    """Arm must be in EDIT mode. align_z: world-ish vector the bone's Z axis should face (sets roll)."""
    ebs = arm.data.edit_bones
    eb = ebs.get(name) or ebs.new(name)
    eb.head, eb.tail = Vector(head), Vector(tail)
    eb.roll = roll
    if align_z is not None:
        eb.align_roll(Vector(align_z))
    eb.parent = ebs[parent] if parent else None
    eb.use_connect = connect
    eb.use_deform = deform
    return eb

def duplicate_bone(arm, src, new, parent="__same__", deform=None, scale=1.0):
    """EDIT mode. Copy a bone (head/tail/roll), optionally reparent / rescale length."""
    ebs = arm.data.edit_bones
    s = ebs[src]
    eb = ebs.get(new) or ebs.new(new)
    eb.head = s.head.copy()
    eb.tail = s.head + (s.tail - s.head) * scale
    eb.roll = s.roll
    eb.parent = s.parent if parent == "__same__" else (ebs[parent] if parent else None)
    eb.use_connect = False
    eb.use_deform = s.use_deform if deform is None else deform
    return eb

def bone_report(arm):
    return [{"name": b.name, "parent": b.parent.name if b.parent else None, "deform": b.use_deform,
             "head": tuple(round(v, 4) for v in arm.matrix_world @ b.head_local),
             "tail": tuple(round(v, 4) for v in arm.matrix_world @ b.tail_local)}
            for b in arm.data.bones]

def set_rotation_mode(arm, mode="XYZ"):
    for pb in arm.pose.bones:
        pb.rotation_mode = mode

# ---------------------------------------------------------------- bone display
def bone_collection(arm, name, bones, visible=True, palette=None):
    c = arm.data.collections.get(name) or arm.data.collections.new(name)
    for b in bones:
        c.assign(arm.data.bones[b])
        if palette:
            arm.pose.bones[b].color.palette = palette
    c.is_visible = visible
    return c

def clear_default_collection(arm):
    """New armatures put every bone in 'Bones'; a bone shows if ANY of its collections is visible,
    so remove it once the real collections exist (otherwise hidden DEF bones stay visible)."""
    c = arm.data.collections.get("Bones")
    if c:
        arm.data.collections.remove(c)

def make_shape(kind, name):
    """kind: 'cube' | 'rings' (atom) | 'circle' | 'diamond'. Lives in 'custom_bone_shapes'."""
    o = bpy.data.objects.get(name)
    if o:
        return o
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    if kind == "cube":
        bmesh.ops.create_cube(bm, size=1.0)
    elif kind == "rings":
        for m in (Matrix(), Matrix.Rotation(math.pi / 2, 4, "X"), Matrix.Rotation(math.pi / 2, 4, "Y")):
            bmesh.ops.create_circle(bm, cap_ends=False, radius=0.5, segments=24, matrix=m)
    elif kind == "circle":
        bmesh.ops.create_circle(bm, cap_ends=False, radius=0.5, segments=24,
                                matrix=Matrix.Rotation(math.pi / 2, 4, "X"))
    elif kind == "diamond":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.5, radius2=0.0, depth=1.0)
    else:
        raise ValueError(kind)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    collection("custom_bone_shapes").objects.link(o)
    o.hide_render = True
    return o

def set_shape(arm, bone, shape, scale=1.0, wire=True, bone_size=True, offset=(0, 0, 0), rot=(0, 0, 0)):
    pb = arm.pose.bones[bone]
    pb.custom_shape = shape if not isinstance(shape, str) else obj(shape)
    pb.custom_shape_scale_xyz = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    pb.use_custom_shape_bone_size = bone_size
    pb.custom_shape_translation = offset
    pb.custom_shape_rotation_euler = rot
    arm.data.bones[bone].show_wire = wire

def hide_shapes(hidden=True):
    c = bpy.data.collections.get("custom_bone_shapes")
    if c:
        c.hide_viewport = hidden

def lock(arm, bone, loc=None, rot=None, scale=None):
    pb = arm.pose.bones[bone]
    if loc is not None:
        pb.lock_location = (loc,) * 3
    if rot is not None:
        pb.lock_rotation = (rot,) * 3
        pb.lock_rotation_w = rot
    if scale is not None:
        pb.lock_scale = (scale,) * 3

def finish_display(arm):
    arm.data.show_names = arm.data.show_axes = False
    arm.show_in_front = False

# ---------------------------------------------------------------- constraints
def con(arm, bone, ctype, name, **kw):
    pb = arm.pose.bones[bone]
    c = pb.constraints.get(name)
    if c is None:
        c = pb.constraints.new(ctype)
        c.name = name
    for k, v in kw.items():
        setattr(c, k, v)
    return c

def limit_slide(arm, bone, axis="Y", lo=-0.15, hi=0.0):
    """Lock a part to travel only along one local axis between lo..hi (course: slide Y -0.15..0)."""
    kw = {"owner_space": "LOCAL"}
    for a in "xyz":
        kw[f"use_min_{a}"] = kw[f"use_max_{a}"] = True
        kw[f"min_{a}"] = kw[f"max_{a}"] = 0.0
    kw[f"min_{axis.lower()}"], kw[f"max_{axis.lower()}"] = lo, hi
    kw["use_transform_limit"] = True
    return con(arm, bone, "LIMIT_LOCATION", "limit_travel", **kw)

def limit_hinge(arm, bone, axis="X", lo_deg=0.0, hi_deg=90.0):
    kw = {"owner_space": "LOCAL", "use_transform_limit": True}
    for a in "xyz":
        on = a == axis.lower()
        setattr_key = f"use_limit_{a}"
        kw[setattr_key] = True
        kw[f"min_{a}"] = math.radians(lo_deg) if on else 0.0
        kw[f"max_{a}"] = math.radians(hi_deg) if on else 0.0
    return con(arm, bone, "LIMIT_ROTATION", "limit_hinge", **kw)

def child_of(owner_arm, bone, target, subtarget, name, influence=1.0):
    c = con(owner_arm, bone, "CHILD_OF", name, target=target, subtarget=subtarget or "", influence=influence)
    c.set_inverse_pending = True
    upd()
    return c

def setup_arm_ik(arm, side):
    s = f"_{side}"
    con(arm, f"lower_arm{s}", "IK", "IK", target=arm, subtarget=f"hand_CTRL{s}",
        pole_target=arm, pole_subtarget=f"pole_target{s}", pole_angle=math.radians(180), chain_count=2)
    con(arm, f"upper_arm{s}", "COPY_LOCATION", "follow_ctrl", target=arm, subtarget=f"upper_arm_CTRL{s}")
    arm.data.bones[f"hand{s}"].use_inherit_rotation = False
    con(arm, f"hand{s}", "COPY_ROTATION", "follow_ctrl", target=arm, subtarget=f"hand_CTRL{s}")

def best_pole_angle(arm, side, step=5):
    """Pick the IK pole angle that keeps the rest pose untwisted. Returns (deg, error)."""
    s = f"_{side}"
    pb = arm.pose.bones[f"lower_arm{s}"]
    c = pb.constraints["IK"]
    rest = arm.data.bones[f"lower_arm{s}"].matrix_local.to_3x3()
    best = None
    for deg in range(-180, 181, step):
        c.pole_angle = math.radians(deg)
        upd()
        m = pb.matrix.to_3x3()
        err = sum((m.col[i] - rest.col[i]).length for i in range(3))
        if best is None or err < best[1]:
            best = (deg, err)
    c.pole_angle = math.radians(best[0])
    upd()
    return best

def setup_finger_chain(arm, finger, side, joints=3):
    s = f"_{side}"
    con(arm, f"{finger}_01{s}", "COPY_ROTATION", "curl", target=arm, subtarget=f"{FINGER_CTRL[finger]}{s}")
    for j in range(2, joints + 1):
        con(arm, f"{finger}_{j:02d}{s}", "COPY_ROTATION", "curl", target=arm,
            subtarget=f"{finger}_{j - 1:02d}{s}", use_x=True, use_y=False, use_z=False,
            mix_mode="ADD", target_space="LOCAL", owner_space="LOCAL")

# ---------------------------------------------------------------- skinning
def _seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-12)))
    return (a + ab * t - p).length

def deform_segments(arm, exclude=(), only=None):
    mw = arm.matrix_world
    return {b.name: (mw @ b.head_local, mw @ b.tail_local) for b in arm.data.bones
            if b.use_deform and b.name not in exclude and (only is None or b.name in only)}

def bind_mesh(me_obj, arm):
    """Ctrl+P 'With Empty Groups' equivalent (parent + Armature modifier, no weights)."""
    mw = me_obj.matrix_world.copy()
    me_obj.parent = arm
    me_obj.parent_type = "OBJECT"
    me_obj.matrix_parent_inverse = arm.matrix_world.inverted()
    me_obj.matrix_world = mw
    mod = next((m for m in me_obj.modifiers if m.type == "ARMATURE"), None) or me_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    mod.use_vertex_groups = True

def rigid_skin(me_obj, arm, mode="parts", exclude=("root", "camera", "weapon_socket", "prop_L", "prop_R"),
               only=None, part_overrides=None):
    """Course method automated: every vertex 100% to exactly one deform bone.
    mode='parts'    -> each loose island goes to the nearest bone (segmented blocky arms / items)
    mode='vertices' -> each vertex to nearest bone (continuous low-poly mesh)
    part_overrides  -> {part_index: bone_name} to fix wrong guesses (see parts_report)."""
    segs = {k: v for k, v in deform_segments(arm, exclude, only).items() if not k.startswith(IK_PREFIX)}
    bind_mesh(me_obj, arm)
    for vg in list(me_obj.vertex_groups):
        if vg.name not in segs:
            me_obj.vertex_groups.remove(vg)
    for name in segs:
        if name not in me_obj.vertex_groups:
            me_obj.vertex_groups.new(name=name)
    allidx = list(range(len(me_obj.data.vertices)))
    for name in segs:
        me_obj.vertex_groups[name].remove(allidx)
    best = lambda p: min(segs, key=lambda k: _seg_dist(p, *segs[k]))
    report = {}
    mw = me_obj.matrix_world
    if mode == "parts":
        for i, part in enumerate(loose_parts(me_obj)):
            b = (part_overrides or {}).get(i) or best(part["center"])
            me_obj.vertex_groups[b].add(part["verts"], 1.0, "REPLACE")
            report.setdefault(b, []).append(i)
    else:
        for v in me_obj.data.vertices:
            b = best(mw @ v.co)
            me_obj.vertex_groups[b].add([v.index], 1.0, "REPLACE")
            report[b] = report.get(b, 0) + 1
    return report

def assign_part(me_obj, part_index, bone):
    part = loose_parts(me_obj)[part_index]
    for vg in me_obj.vertex_groups:
        vg.remove(part["verts"])
    me_obj.vertex_groups[bone].add(part["verts"], 1.0, "REPLACE")

def skin_report(me_obj):
    names = {vg.index: vg.name for vg in me_obj.vertex_groups}
    counts, unweighted, multi = {}, [], 0
    for v in me_obj.data.vertices:
        gs = [g for g in v.groups if g.weight > 0]
        if not gs:
            unweighted.append(v.index)
        if len(gs) > 1:
            multi += 1
        for g in gs:
            counts[names[g.group]] = counts.get(names[g.group], 0) + 1
    empty = [vg.name for vg in me_obj.vertex_groups if vg.name not in counts]
    return {"per_group": counts, "empty_groups": empty, "unweighted": unweighted[:50],
            "n_unweighted": len(unweighted), "n_multi": multi}

def reset_pose(arm):
    for pb in arm.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)
    upd()

# ---------------------------------------------------------------- actions (4.2 .. 5.x)
def ensure_anim(o):
    if o.animation_data is None:
        o.animation_data_create()
    return o.animation_data

def fcurves(o, action=None):
    ad = o.animation_data
    act = action or (ad.action if ad else None)
    if act is None:
        return []
    if getattr(act, "layers", None) is not None and len(act.layers):     # slotted actions 4.4+
        slot = ad.action_slot if (ad and ad.action == act and getattr(ad, "action_slot", None)) else (act.slots[0] if len(act.slots) else None)
        out = []
        for layer in act.layers:
            for strip in layer.strips:
                cb = strip.channelbag(slot) if slot else None
                if cb:
                    out.extend(cb.fcurves)
        return out
    return list(getattr(act, "fcurves", []))

def set_action(o, name, create=True, from_action=None):
    """Assign action `name` to o (duplicating `from_action` if it doesn't exist yet). Fake user on."""
    ad = ensure_anim(o)
    act = bpy.data.actions.get(name)
    if act is None:
        if not create:
            raise KeyError(name)
        src = bpy.data.actions.get(from_action) if from_action else None
        act = src.copy() if src else bpy.data.actions.new(name)
        act.name = name
    act.use_fake_user = True
    ad.action = act
    if hasattr(ad, "action_slot") and ad.action_slot is None and len(getattr(act, "slots", [])):
        ad.action_slot = act.slots[0]
    return act

def find_fc(o, bone, prop, index):
    path = f'pose.bones["{bone}"].{prop}'
    for fc in fcurves(o):
        if fc.data_path == path and fc.array_index == index:
            return fc
    return None

def key_bones(arm, bones, frame, props=("location", "rotation_euler")):
    for b in bones:
        pb = arm.pose.bones[b]
        for p in props:
            if p == "rotation_euler" and pb.rotation_mode == "QUATERNION":
                p = "rotation_quaternion"
            pb.keyframe_insert(p, frame=frame, group=b)

def set_key(arm, bone, prop, index, frame, value, interp=None, handles="AUTO_CLAMPED"):
    pb = arm.pose.bones[bone]
    pb.keyframe_insert(prop, index=index, frame=frame, group=bone)
    fc = find_fc(arm, bone, prop, index)
    kp = min(fc.keyframe_points, key=lambda k: abs(k.co.x - frame))
    kp.co.y = value
    kp.handle_left_type = kp.handle_right_type = handles
    if interp:
        kp.interpolation = interp
    fc.update()
    return kp

def pose_and_key(arm, frame, pose, props_for=None):
    """pose = {bone: {'location': (x,y,z), 'rotation_euler': (deg,deg,deg)}} (rotations in DEGREES).
    Sets the pose at `frame` and keys exactly the given channels."""
    bpy.context.scene.frame_set(frame)
    for b, chans in pose.items():
        pb = arm.pose.bones[b]
        for p, v in chans.items():
            if p == "rotation_euler":
                pb.rotation_euler = [math.radians(a) for a in v]
            else:
                setattr(pb, p, v)
            pb.keyframe_insert(p, frame=frame, group=b)
    upd()

def copy_keys(o, src_frame, dst_frame, bones=None, props=None):
    """Course 'duplicate the rest keys to frame N' (Shift+D in the Action Editor)."""
    n = 0
    for fc in fcurves(o):
        if bones and not any(f'"{b}"' in fc.data_path for b in bones):
            continue
        if props and not any(fc.data_path.endswith(p) for p in props):
            continue
        v = fc.evaluate(src_frame)
        fc.keyframe_points.insert(dst_frame, v, options={"REPLACE"})
        fc.update()
        n += 1
    return n

def channel(o, bone, prop, index):
    fc = find_fc(o, bone, prop, index)
    if fc is None:
        raise KeyError(f"{bone}.{prop}[{index}] not keyed")
    return fc

def make_cyclic(o, bones=None):
    for fc in fcurves(o):
        if bones and not any(f'"{b}"' in fc.data_path for b in bones):
            continue
        if not any(m.type == "CYCLES" for m in fc.modifiers):
            fc.modifiers.new("CYCLES")

def shift_channel(fc, frames):
    """Offset a whole channel in time (course: GX on the rotation curve so it lags the location)."""
    for k in fc.keyframe_points:
        k.co.x += frames
        k.handle_left.x += frames
        k.handle_right.x += frames
    fc.update()

def scale_channel(fc, factor, pivot=None):
    """Scale amplitude around `pivot` (default: first key value) — course 'S Y' in the graph editor."""
    p = fc.keyframe_points[0].co.y if pivot is None else pivot
    for k in fc.keyframe_points:
        for pt in (k.co, k.handle_left, k.handle_right):
            pt.y = p + (pt.y - p) * factor
    fc.update()

def retime(o, start, end, factor, pivot=None):
    """Stretch keys whose frame is in [start,end] by factor around pivot (course: S 1.2 from playhead)."""
    pv = start if pivot is None else pivot
    for fc in fcurves(o):
        for k in fc.keyframe_points:
            if start - 1e-4 <= k.co.x <= end + 1e-4:
                for pt in (k.co, k.handle_left, k.handle_right):
                    pt.x = pv + (pt.x - pv) * factor
        fc.update()

def shift_all(o, frames):
    for fc in fcurves(o):
        shift_channel(fc, frames)

def key_range(o):
    xs = [k.co.x for fc in fcurves(o) for k in fc.keyframe_points]
    return (min(xs), max(xs)) if xs else None

def delete_channels(o, bone, props):
    """Drop channels you don't animate (course: delete rot/scale keys on the slide)."""
    act = o.animation_data.action
    for fc in list(fcurves(o)):
        if f'pose.bones["{bone}"]' in fc.data_path and any(fc.data_path.endswith(p) for p in props):
            try:
                act.fcurves.remove(fc)
            except Exception:
                for layer in act.layers:
                    for strip in layer.strips:
                        cb = strip.channelbag(o.animation_data.action_slot)
                        if cb and fc in cb.fcurves[:]:
                            cb.fcurves.remove(fc)

def event(o, frame, name):
    """Gameplay event marker on the ACTIVE action, e.g. 'evt:mag_detach'. Exported to fps_events.json."""
    act = o.animation_data.action
    m = act.pose_markers.new(name if name.startswith("evt:") else "evt:" + name)
    m.frame = int(frame)
    return m

def curve_dump(o, bone=None, max_keys=40):
    """Compact text dump of keys so the agent can 'see' the graph editor."""
    rows = []
    for fc in fcurves(o):
        if bone and f'"{bone}"' not in fc.data_path:
            continue
        ks = [(round(k.co.x, 1), round(k.co.y, 4)) for k in fc.keyframe_points][:max_keys]
        rows.append(f"{fc.data_path}[{fc.array_index}] {ks}" + (" CYCLIC" if any(m.type == 'CYCLES' for m in fc.modifiers) else ""))
    return "\n".join(rows)

# ---------------------------------------------------------------- multi-target hands
def switch_parent(arm, bone, to_name, frame, key=True):
    """Switch which Child Of constraint drives `bone` at `frame` without the hand popping.
    All Child Of constraints on the bone get constant-interpolated influence keys
    (0/1) at frame-1 (old state) and frame (new state); the bone's transform is corrected
    so its world matrix is unchanged at the switch frame."""
    sc = bpy.context.scene
    pb = arm.pose.bones[bone]
    cos = [c for c in pb.constraints if c.type == "CHILD_OF"]
    if to_name not in [c.name for c in cos]:
        raise KeyError(f"{bone} has no Child Of named {to_name}; has {[c.name for c in cos]}")
    sc.frame_set(frame)
    upd()
    world = arm.matrix_world @ pb.matrix
    if key:
        for c in cos:
            c.keyframe_insert("influence", frame=frame - 1)
    for c in cos:
        c.influence = 1.0 if c.name == to_name else 0.0
        if key:
            c.keyframe_insert("influence", frame=frame)
    desired = arm.matrix_world.inverted() @ world
    for _ in range(4):
        upd()
        pb.matrix_basis = pb.matrix_basis @ pb.matrix.inverted() @ desired
    upd()
    if key:
        key_bones(arm, [bone], frame)
        key_bones(arm, [bone], frame - 1)  # hold previous-space pose up to the switch
        for fc in fcurves(arm):
            if f'pose.bones["{bone}"].constraints' in fc.data_path and fc.data_path.endswith("influence"):
                for k in fc.keyframe_points:
                    k.interpolation = "CONSTANT"
    return (arm.matrix_world @ pb.matrix).translation - world.translation  # should be ~0

# ---------------------------------------------------------------- ADS
def align_sight(arms, item, sight_bone="ik_sight", distance=0.12, frame=None, key=True,
                socket="weapon_socket", cam=CAMERA_OBJ):
    """Pose weapon_socket so the item's ik_sight (bone HEAD) sits on the camera's centre line,
    `distance` metres ahead, with the item's axes matched to the view
    (item forward -Y -> view forward, item up +Z -> view up, item right -X -> view right)."""
    if frame is not None:
        bpy.context.scene.frame_set(frame)
    upd()
    cam_w = obj(cam).matrix_world.normalized()
    item_w = item.matrix_world.normalized()
    sight_head_w = item.matrix_world @ item.pose.bones[sight_bone].head
    sight_in_item = item_w.inverted() @ sight_head_w
    pb = arms.pose.bones[socket]
    socket_w = arms.matrix_world @ pb.matrix
    item_in_socket = socket_w.inverted() @ item_w
    # item local -> camera local: X->-X, Y->+Z, Z->+Y  (proper rotation, det +1)
    conv = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0))).to_4x4()
    target = cam_w @ Vector((0, 0, -distance))
    rot = (cam_w.to_3x3() @ conv.to_3x3()).to_4x4()
    item_des = Matrix.Translation(target) @ rot @ Matrix.Translation(-sight_in_item)
    want_socket = item_des @ item_in_socket.inverted()
    desired = arms.matrix_world.inverted() @ want_socket
    for _ in range(4):
        upd()
        pb.matrix_basis = pb.matrix_basis @ pb.matrix.inverted() @ desired
    upd()
    if key and frame is not None:
        key_bones(arms, [socket], frame)
    new_sight = item.matrix_world @ item.pose.bones[sight_bone].head
    local = cam_w.inverted() @ new_sight
    return {"sight_in_camera": tuple(round(v, 5) for v in local)}  # expect (~0, ~0, -distance)

# ---------------------------------------------------------------- scene helpers
def setup_fp_camera(arms, fov_deg=90.0, clip_start=0.01):
    data = bpy.data.cameras.get(CAMERA_OBJ) or bpy.data.cameras.new(CAMERA_OBJ)
    data.lens_unit = "FOV"
    data.angle = math.radians(fov_deg)
    data.clip_start = clip_start
    cam = bpy.data.objects.get(CAMERA_OBJ) or bpy.data.objects.new(CAMERA_OBJ, data)
    if not cam.users_collection:
        bpy.context.scene.collection.objects.link(cam)
    cam.rotation_euler = (math.radians(90), 0, math.radians(180))   # looks down -Y (forward)
    cam.location = (0, 0, 0)
    b = arms.data.bones["camera"]
    c = cam.constraints.get("follow_camera_bone") or cam.constraints.new("CHILD_OF")
    c.name = "follow_camera_bone"
    c.target, c.subtarget = arms, "camera"
    c.set_inverse_pending = True
    cam.lock_scale = (True,) * 3
    bpy.context.scene.camera = cam
    upd()
    return cam

def motion_reference(distance=6.0, spacing=3.0, size=0.25):
    """3x3 grid of small cubes in front of the camera (course V16). Unselectable."""
    c = collection("motion_reference")
    made = 0
    for ix in (-1, 0, 1):
        for iz in (-1, 0, 1):
            n = f"motion_ref_{ix+1}{iz+1}"
            if n in bpy.data.objects:
                continue
            me = bpy.data.meshes.new(n)
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=size)
            bm.to_mesh(me); bm.free()
            o = bpy.data.objects.new(n, me)
            o.location = (ix * spacing, -distance, iz * spacing)
            c.objects.link(o)
            made += 1
    c.hide_select = True
    return made

def lock_for_animation(mesh_names, rig_names):
    for n in mesh_names:
        obj(n).hide_select = True
    for n in rig_names:
        o = obj(n)
        o.lock_location = o.lock_rotation = o.lock_scale = (True,) * 3

def parent_item_to_socket(item_rig, arms, socket="weapon_socket"):
    """Item armature object rides the arms rig's weapon_socket bone (keeps current placement)."""
    upd()
    mw = item_rig.matrix_world.copy()
    item_rig.parent = arms
    item_rig.parent_type = "BONE"
    item_rig.parent_bone = socket
    item_rig.matrix_parent_inverse = Matrix()
    upd()
    item_rig.matrix_world = mw
    upd()
    return item_rig.matrix_basis.copy()

def render_fp_preview(path, frames, res=(640, 360)):
    """Viewport-render selected frames from FP_camera (OpenGL) for user review. Returns file list."""
    sc = bpy.context.scene
    sc.camera = obj(CAMERA_OBJ)
    old = (sc.render.resolution_x, sc.render.resolution_y, sc.render.filepath, sc.frame_current)
    sc.render.resolution_x, sc.render.resolution_y = res
    out = []
    for f in frames:
        sc.frame_set(f)
        fp = os.path.join(path, f"fp_{f:04d}.png")
        sc.render.filepath = fp
        try:
            bpy.ops.render.opengl(write_still=True, view_context=False)
        except Exception:
            bpy.ops.render.render(write_still=True)
        out.append(fp)
    sc.render.resolution_x, sc.render.resolution_y, sc.render.filepath = old[:3]
    sc.frame_set(old[3])
    return out

# ---------------------------------------------------------------- pairing / export prep
def pair_names(item_name, clip):
    return f"FP_{item_name}_{clip}", f"{item_name}_{clip}"

def set_pair(arms, item_rig, item_name, clip, create=False, from_clip=None):
    a, i = pair_names(item_name, clip)
    fa, fi = pair_names(item_name, from_clip) if from_clip else (None, None)
    set_action(arms, a, create, fa)
    set_action(item_rig, i, create, fi)
    rng = [r for r in (key_range(arms), key_range(item_rig)) if r]
    if rng:
        sc = bpy.context.scene
        sc.frame_start = 1
        sc.frame_end = int(math.ceil(max(r[1] for r in rng)))
    return a, i

def list_pairs(item_name):
    pre = f"FP_{item_name}_"
    out = []
    for act in bpy.data.actions:
        if act.name.startswith(pre):
            clip = act.name[len(pre):]
            if bpy.data.actions.get(f"{item_name}_{clip}"):
                out.append(clip)
    return sorted(out)

def collect_events(item_name, clips, fps=AUTHOR_FPS, loops=None):
    """fps_events.json content from evt:* pose markers on both actions of each pair."""
    res = {"fps": fps, "clips": []}
    for clip in clips:
        a, i = pair_names(item_name, clip)
        evs = []
        for an in (a, i):
            act = bpy.data.actions.get(an)
            for m in (act.pose_markers if act else []):
                if m.name.startswith("evt:"):
                    evs.append({"name": m.name[4:], "frame": m.frame, "time": round((m.frame - 1) / fps, 4)})
        r = [x for x in (bpy.data.actions[a].frame_range, bpy.data.actions[i].frame_range)]
        end = max(x[1] for x in r)
        is_loop = clip.endswith("_loop") if loops is None else clip in loops
        res["clips"].append({"clip": f"{item_name}_{clip}", "loop": is_loop,
                             "length": round((end - 1) / fps, 4),
                             "events": sorted(evs, key=lambda e: e["frame"])})
    return res

def stretch_for_sampling(objs, factor):
    """On the EXPORT COPY only: stretch every action used by `objs` (and the scene) by factor
    so baking every frame gives `factor` x the sample rate (30 fps authoring -> 60 samples/s)."""
    sc = bpy.context.scene
    done = set()
    for act in bpy.data.actions:
        if act.name in done:
            continue
        for fc in fcurves_of_action(act):
            for k in fc.keyframe_points:
                for pt in (k.co, k.handle_left, k.handle_right):
                    pt.x = 1 + (pt.x - 1) * factor
            fc.update()
        for m in act.pose_markers:
            m.frame = int(round(1 + (m.frame - 1) * factor))
        done.add(act.name)
    sc.render.fps = int(round(sc.render.fps * factor))
    sc.frame_end = int(round(1 + (sc.frame_end - 1) * factor))

def fcurves_of_action(act):
    if getattr(act, "layers", None) is not None and len(act.layers):
        out = []
        for layer in act.layers:
            for strip in layer.strips:
                for cb in getattr(strip, "channelbags", []):
                    out.extend(cb.fcurves)
        return out
    return list(getattr(act, "fcurves", []))

def bake_pair(arms, item_rig, item_name, clip, step=1):
    """Visual-bake one pair (arms first: it reads the item). New actions '<name>__baked'."""
    a, i = set_pair(arms, item_rig, item_name, clip)
    sc = bpy.context.scene
    s, e = sc.frame_start, sc.frame_end
    baked = {}
    for o, name in ((arms, a), (item_rig, i)):
        set_mode(o, "POSE")
        bpy.ops.pose.select_all(action="SELECT")
        call_op(bpy.ops.nla.bake, frame_start=s, frame_end=e, step=step, only_selected=False,
                visual_keying=True, clear_constraints=False, clear_parents=False,
                use_current_action=False, clean_curves=False, bake_types={"POSE"})
        act = o.animation_data.action
        act.name = name + "__baked"
        act.use_fake_user = True
        for m in bpy.data.actions[name].pose_markers:
            act.pose_markers.new(m.name).frame = m.frame
        baked[o.name] = act.name
        bpy.ops.object.mode_set(mode="OBJECT")
    return baked

def strip_rig_for_export(*rigs):
    """After ALL pairs are baked: remove every bone constraint so the baked keys are the truth.
    (Inherit-rotation flags are left as-is: visual keying already accounted for them.)"""
    for r in rigs:
        for pb in r.pose.bones:
            for c in list(pb.constraints):
                pb.constraints.remove(c)

# ---------------------------------------------------------------- validation
def validate(item_name=None, item_rig_name=None, item_mesh_name=None):
    issues, notes = [], []
    sc = bpy.context.scene
    if sc.render.fps != AUTHOR_FPS:
        issues.append(f"scene fps {sc.render.fps} != {AUTHOR_FPS}")
    arms = bpy.data.objects.get(ARMS)
    if not arms:
        return {"issues": ["no arms_rig"], "notes": notes}
    for o in [o for o in bpy.data.objects if o.type in {"MESH", "ARMATURE"} and o.users_collection
              and "custom_bone_shapes" not in [c.name for c in o.users_collection]
              and "motion_reference" not in [c.name for c in o.users_collection]]:
        if o.parent is None and any(abs(s - 1) > 1e-4 for s in o.scale):
            issues.append(f"{o.name}: unapplied scale {tuple(o.scale)}")
    req = ["root", "camera", "weapon_socket", "prop_L", "prop_R"]
    for side in "LR":
        req += [f"upper_arm_{side}", f"lower_arm_{side}", f"hand_{side}"]
        req += [f"{f}_{j:02d}_{side}" for f in FINGERS for j in (1, 2, 3)]
    for n in req:
        b = arms.data.bones.get(n)
        if b is None:
            issues.append(f"arms_rig missing bone {n}")
        elif not b.use_deform:
            issues.append(f"{n} must be Deform (it is exported)")
    for b in arms.data.bones:
        if b.name.startswith(IK_PREFIX) and not b.use_deform:
            issues.append(f"{b.name}: ik_* bones must be Deform so the .glb carries them")
        if ("_CTRL" in b.name or b.name.startswith("pole_target")) and b.use_deform:
            issues.append(f"{b.name} is a controller but Deform is ON")
    for me in [o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() is not None]:
        r = skin_report(me)
        if r["n_unweighted"]:
            issues.append(f"{me.name}: {r['n_unweighted']} unweighted verts e.g. {r['unweighted'][:10]}")
        if r["empty_groups"]:
            notes.append(f"{me.name}: empty vertex groups {r['empty_groups']}")
        bad = [g for g in r["per_group"] if g in arms.data.bones and not arms.data.bones[g].use_deform]
        if bad:
            issues.append(f"{me.name}: weights on non-deform bones {bad}")
    for act in bpy.data.actions:
        if act.name.endswith("__baked"):
            continue
        if not act.use_fake_user:
            issues.append(f"action {act.name} has no fake user (will be lost on reload)")
        fr = act.frame_range
        if fr[0] < 1 - 1e-3:
            issues.append(f"action {act.name} starts at {fr[0]} (must start at frame 1)")
        for fc in fcurves_of_action(act):
            if "influence" in fc.data_path:
                continue
            if any(k.interpolation == "CONSTANT" for k in fc.keyframe_points):
                notes.append(f"{act.name}: stepped keys on {fc.data_path}[{fc.array_index}] (fine while blocking, not for final)")
                break
    if item_name:
        clips = list_pairs(item_name)
        notes.append(f"pairs for {item_name}: {clips}")
        for clip in clips:
            a, i = pair_names(item_name, clip)
            ra, ri = bpy.data.actions[a].frame_range, bpy.data.actions[i].frame_range
            if abs(ra[0] - ri[0]) > 0.5:
                issues.append(f"{clip}: arms/item start frames differ {ra[0]} vs {ri[0]}")
        lone = [a.name for a in bpy.data.actions if a.name.startswith(f"FP_{item_name}_")
                and not bpy.data.actions.get(a.name[3:])]
        if lone:
            issues.append(f"arms actions without item partner: {lone}")
    if item_rig_name:
        ir = bpy.data.objects.get(item_rig_name)
        if ir and not (ir.parent == arms and ir.parent_type == "BONE" and ir.parent_bone == "weapon_socket"):
            issues.append(f"{item_rig_name} is not bone-parented to arms_rig/weapon_socket")
        if ir and "item_root" not in ir.data.bones:
            issues.append(f"{item_rig_name} has no item_root bone")
        if ir:
            for n in ("ik_grip_R", "ik_grip_L"):
                b = ir.data.bones.get(n)
                if b is None:
                    notes.append(f"{item_rig_name}: no {n} (Godot runtime IK can't aim that hand)")
                elif not b.use_deform:
                    issues.append(f"{item_rig_name}/{n} must be Deform (exported)")
    for n in ("ik_pole_L", "ik_pole_R"):
        if n not in arms.data.bones:
            notes.append(f"arms_rig: no {n} (run F.add_pole_bones for the Godot runtime IK)")
    return {"issues": issues, "notes": notes, "ok": not issues}

# ================================================================ second-order dynamics (t3ssel8r)
# y + k1*y' + k2*y'' = x + k3*x'     f = natural frequency (Hz), zeta = damping, r = initial response
# Same maths as the Godot runtime (SecondOrderDynamics.gd) so Blender previews match the game.

class SOD:
    """Second-order dynamics on a scalar or a tuple. Semi-implicit Euler, k2 clamped for stability
    (method='clamp'), or pole-zero matching per step (method='pzm', more accurate for fast motion)."""

    def __init__(self, f, zeta, r, x0, method="clamp"):
        self.f, self.z, self.r = float(f), float(zeta), float(r)
        self.k1 = self.z / (math.pi * self.f)
        self.k2 = 1.0 / ((2 * math.pi * self.f) ** 2)
        self.k3 = self.r * self.z / (2 * math.pi * self.f)
        self.w = 2 * math.pi * self.f
        self.d = self.w * math.sqrt(abs(self.z * self.z - 1))
        self.method = method
        self.scalar = not isinstance(x0, (tuple, list, Vector))
        v = [x0] if self.scalar else list(x0)
        self.xp, self.y, self.yd = v[:], v[:], [0.0] * len(v)

    def t_crit(self):
        return math.sqrt(4 * self.k2 + self.k1 * self.k1) - self.k1

    def _ks(self, T):
        if self.method == "pzm" and self.w * T >= self.z:
            t1 = math.exp(-self.z * self.w * T)
            a = 2 * t1 * (math.cos(T * self.d) if self.z <= 1 else math.cosh(T * self.d))
            b = t1 * t1
            t2 = T / (1 + b - a)
            return (1 - b) * t2, T * t2
        return self.k1, max(self.k2, T * T / 2 + T * self.k1 / 2, T * self.k1)

    def update(self, T, x, xd=None):
        xv = [x] if self.scalar else list(x)
        if xd is None:
            xdv = [(a - b) / T for a, b in zip(xv, self.xp)]
        else:
            xdv = [xd] if self.scalar else list(xd)
        self.xp = xv[:]
        k1, k2 = self._ks(T)
        for i in range(len(xv)):
            self.y[i] += T * self.yd[i]
            self.yd[i] += T * (xv[i] + self.k3 * xdv[i] - self.y[i] - k1 * self.yd[i]) / k2
        return self.y[0] if self.scalar else tuple(self.y)


def step_response(f, zeta, r, seconds=1.0, rate=60, method="pzm"):
    """Samples of the output for an input jumping 0 -> 1 at t=0 (the video's standard plot)."""
    s = SOD(f, zeta, r, 0.0, method)
    T = 1.0 / rate
    out = [0.0]
    for _ in range(int(seconds * rate)):
        out.append(s.update(T, 1.0))
    return out


def plot_step_response(f, zeta, r, name=None, seconds=1.0, origin=(0, 0, 3), scale=(2.0, 1.0), rate=60):
    """Draw the step response as a polyline object (collection 'previews') so the user SEES the
    parameter set in the viewport. Also draws the input step for reference. Returns stats."""
    ys = step_response(f, zeta, r, seconds, rate)
    name = name or f"step_f{f}_z{zeta}_r{r}"
    pts = [Vector((origin[0] + scale[0] * i / (len(ys) - 1), origin[1], origin[2] + scale[1] * y))
           for i, y in enumerate(ys)]
    step = [Vector((origin[0], origin[1], origin[2])), Vector((origin[0], origin[1], origin[2] + scale[1])),
            Vector((origin[0] + scale[0], origin[1], origin[2] + scale[1]))]
    for nm, p in ((name, pts), (name + "_input", step)):
        old = bpy.data.objects.get(nm)
        if old:
            bpy.data.objects.remove(old)
        cu = bpy.data.curves.new(nm, "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = 0.01 if nm == name else 0.004
        sp = cu.splines.new("POLY")
        sp.points.add(len(p) - 1)
        for i, v in enumerate(p):
            sp.points[i].co = (v.x, v.y, v.z, 1)
        o = bpy.data.objects.new(nm, cu)
        collection("previews").objects.link(o)
    peak = max(ys)
    settle = next((i for i in range(len(ys)) if all(abs(y - 1) < 0.02 for y in ys[i:])), None)
    return {"overshoot_pct": round((peak - 1) * 100, 1), "min": round(min(ys), 3),
            "settle_s": None if settle is None else round(settle / rate, 3)}


def _sample_channels(o, bone, prop, frames):
    n = 4 if prop == "rotation_quaternion" else 3
    fcs = [find_fc(o, bone, prop, i) for i in range(n)]
    pb = o.pose.bones[bone]
    rest = list(getattr(pb, prop))
    return [[fc.evaluate(f) if fc else rest[i] for i, fc in enumerate(fcs)] for f in frames], n


def sod_pass(o, bone, prop, f, zeta, r, start=None, end=None, fps=AUTHOR_FPS, mode="replace",
             amount=1.0, cyclic=False, method="pzm"):
    """Procedural in-betweening: run the channel's current curve through second-order dynamics and
    write the result back as one key per frame (Bezier/auto-clamped).
    Block rough poses (even stepped), then let f/zeta/r add inertia, overshoot or anticipation.
      mode='replace' -> output replaces the curve;  mode='add' -> (output - input)*amount added on top
      cyclic=True    -> runs 3 loops and keeps the last one so idle/walk loops stay seamless."""
    kr = key_range(o)
    s = int(start if start is not None else kr[0])
    e = int(end if end is not None else kr[1])
    frames = list(range(s, e + 1))
    loops = 3 if cyclic else 1
    seq = frames * loops
    samples, n = _sample_channels(o, bone, prop, seq)
    sod = SOD(f, zeta, r, tuple(samples[0]), method)
    T = 1.0 / fps
    outs = [sod.update(T, tuple(x)) for x in samples]
    outs = outs[-len(frames):]
    ins = samples[-len(frames):]
    for i in range(n):
        fc = find_fc(o, bone, prop, i)
        if fc is None:
            o.pose.bones[bone].keyframe_insert(prop, index=i, frame=s, group=bone)
            fc = find_fc(o, bone, prop, i)
        for k in list(fc.keyframe_points):
            if s - 1e-4 <= k.co.x <= e + 1e-4:
                fc.keyframe_points.remove(k)
        for fr, xin, yout in zip(frames, ins, outs):
            v = yout[i] if mode == "replace" else xin[i] + (yout[i] - xin[i]) * amount
            kp = fc.keyframe_points.insert(fr, v, options={"FAST"})
            kp.interpolation = "BEZIER"
            kp.handle_left_type = kp.handle_right_type = "AUTO_CLAMPED"
        fc.update()
    return {"frames": (s, e), "t_crit_s": round(sod.t_crit(), 4), "dt": round(T, 4)}


def lag_follow(o, src_bone, src_prop, src_index, dst_bone, dst_prop, dst_index, gain, f, zeta, r,
               start=None, end=None, fps=AUTHOR_FPS):
    """Secondary motion from primary motion: dst += gain * SOD(src velocity-ish) — e.g. socket X
    rotation lagging socket Z location (course: 'offset the rotation curve so it follows the bob'),
    camera pitch following recoil. Writes keys on dst (adds to existing curve)."""
    kr = key_range(o)
    s = int(start if start is not None else kr[0]); e = int(end if end is not None else kr[1])
    frames = list(range(s, e + 1))
    sfc = find_fc(o, src_bone, src_prop, src_index)
    base = sfc.evaluate(s)
    sod = SOD(f, zeta, r, 0.0, "pzm")
    T = 1.0 / fps
    vals = [sod.update(T, sfc.evaluate(fr) - base) for fr in frames]
    pb = o.pose.bones[dst_bone]
    dfc = find_fc(o, dst_bone, dst_prop, dst_index)
    rest = getattr(pb, dst_prop)[dst_index]
    cur = [dfc.evaluate(fr) if dfc else rest for fr in frames]
    for fr, c, v in zip(frames, cur, vals):
        set_key(o, dst_bone, dst_prop, dst_index, fr, c + gain * v)
    return {"frames": (s, e), "peak": round(max(abs(v) for v in vals) * abs(gain), 5)}


def recoil_pass(o, bone, frame, kick_loc=(0, 0.04, 0.01), kick_rot_deg=(6, 0, 0),
                loc_preset=(9.0, 0.35, 2.0), rot_preset=(7.0, 0.3, 2.0), seconds=0.6, fps=AUTHOR_FPS):
    """Procedural recoil on top of the current clip: an impulse (input jumps by the kick for one
    frame, then returns) through second-order dynamics -> kick + damped settle. Presets (f, zeta, r)."""
    frames = list(range(int(frame) - 1, int(frame + seconds * fps) + 1))
    res = {}
    for prop, kick, (f, z, r) in (("location", kick_loc, loc_preset),
                                  ("rotation_euler", [math.radians(a) for a in kick_rot_deg], rot_preset)):
        sod = SOD(f, z, r, (0.0, 0.0, 0.0), "pzm")
        T = 1.0 / fps
        offs = []
        for fr in frames:
            x = tuple(kick) if fr in (frame, frame + 1) else (0.0, 0.0, 0.0)
            offs.append(sod.update(T, x))
        for i in range(3):
            fc = find_fc(o, bone, prop, i)
            rest = getattr(o.pose.bones[bone], prop)[i]
            cur = [fc.evaluate(fr) if fc else rest for fr in frames]
            for fr, c, off in zip(frames, cur, offs):
                set_key(o, bone, prop, i, fr, c + off[i])
        res[prop] = [round(max(abs(v[i]) for v in offs), 4) for i in range(3)]
    return res


def load_presets(path):
    with open(bpy.path.abspath(path)) as fh:
        return json.load(fh)


# ================================================================ runtime IK targets (Godot)
IK_PREFIX = "ik_"

def snap_marker_to_bone(marker_rig, marker, target_rig, target_bone, parent=None, length=None):
    """EDIT-mode bone `marker` on marker_rig gets exactly the evaluated world matrix of
    target_rig/target_bone (head, direction, roll). Used for ik_grip_* = hand pose when gripping,
    so Godot's CopyTransformModifier3D gives the hand the right orientation."""
    upd()
    tw = target_rig.matrix_world @ target_rig.pose.bones[target_bone].matrix
    ln = length or target_rig.data.bones[target_bone].length
    local = marker_rig.matrix_world.inverted() @ tw
    set_mode(marker_rig, "EDIT")
    eb = marker_rig.data.edit_bones.get(marker) or marker_rig.data.edit_bones.new(marker)
    eb.matrix = local          # sets head, tail direction and roll in one go
    eb.length = ln
    if parent:
        eb.parent = marker_rig.data.edit_bones[parent]
    eb.use_deform = True       # exported; never weighted (rigid_skin skips ik_* bones)
    bpy.ops.object.mode_set(mode="POSE")
    return marker

def add_pole_bones(arms):
    """ik_pole_L/R: exported copies of the Blender pole targets (children of root, follow
    pole_target_* so their baked motion matches what the animator did)."""
    set_mode(arms, "EDIT")
    E = arms.data.edit_bones
    for s in "LR":
        src = E[f"pole_target_{s}"]
        eb = E.get(f"ik_pole_{s}") or E.new(f"ik_pole_{s}")
        eb.head, eb.tail, eb.roll = src.head.copy(), src.tail.copy(), src.roll
        eb.parent = E["root"]
        eb.use_deform = True
    bpy.ops.object.mode_set(mode="POSE")
    for s in "LR":
        con(arms, f"ik_pole_{s}", "COPY_TRANSFORMS", "follow_pole", target=arms, subtarget=f"pole_target_{s}")
    return ["ik_pole_L", "ik_pole_R"]


# ================================================================ hybrid: poses + stage clips (Rosen)
def apply_pose(arms, item_rig, item_name, pose, frame, key=True):
    """Copy the pose pair FP_<item>_pose_<pose> / <item>_pose_<pose> (frame 1) onto the ACTIVE actions
    at `frame` — so every stage clip starts/ends exactly on a hold pose (no pop at the joins)."""
    n = 0
    for o, act_name in ((arms, f"FP_{item_name}_pose_{pose}"), (item_rig, f"{item_name}_pose_{pose}")):
        src = bpy.data.actions.get(act_name)
        if src is None:
            raise KeyError(act_name)
        for sfc in fcurves_of_action(src):
            v = sfc.evaluate(1)
            if not sfc.data_path.startswith("pose.bones"):
                continue
            bone = sfc.data_path.split('"')[1]
            prop = sfc.data_path.rsplit(".", 1)[1]
            if key:
                set_key(o, bone, prop, sfc.array_index, frame, v)
                n += 1
    return n


def stage_pose_error(item_name, stage_a, stage_b, arms=None, item_rig=None):
    """Max channel difference between the last frame of stage A and the first frame of stage B
    (both rigs). ~0 = seamless join; large = pop (fix with apply_pose on both ends)."""
    worst = (0.0, None)
    for pre in (f"FP_{item_name}_", f"{item_name}_"):
        A, B = bpy.data.actions.get(pre + stage_a), bpy.data.actions.get(pre + stage_b)
        if not (A and B):
            continue
        ea, sb = A.frame_range[1], B.frame_range[0]
        fb = {(fc.data_path, fc.array_index): fc for fc in fcurves_of_action(B)}
        for fc in fcurves_of_action(A):
            other = fb.get((fc.data_path, fc.array_index))
            if other is None or "influence" in fc.data_path:
                continue
            d = abs(fc.evaluate(ea) - other.evaluate(sb))
            if d > worst[0]:
                worst = (d, f"{pre}{stage_a}->{stage_b} {fc.data_path}[{fc.array_index}]")
    return {"max_diff": round(worst[0], 5), "where": worst[1]}


def runlog(project_dir, **entry):
    """Append one evidence line to <project_dir>/fps_runlog.jsonl. project_dir = <item asset dir>/fps (knowledge/runlog-schema.md)."""
    import datetime
    entry.setdefault("ts", datetime.datetime.now().astimezone().isoformat(timespec="seconds"))
    path = os.path.join(bpy.path.abspath(project_dir), "fps_runlog.jsonl")
    with open(path, "a") as fh:
        fh.write(json.dumps(entry) + "\n")
    return path
