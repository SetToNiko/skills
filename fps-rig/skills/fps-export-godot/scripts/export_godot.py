"""Godot export for one item bundle (arms + item, every clip, one .glb).

Run via execute_blender_code AFTER fpslib is bootstrapped:

    import importlib, fpslib as F; exec(open(PATH_TO_THIS_FILE).read())
    print(export_godot(item_name="pistol", item_rig="pistol_rig", item_meshes=["pistol_mesh"],
                       out_dir="//export/godot", samples_per_second=60))

Works on a COPY of the .blend and reopens the original at the end.
"""
import bpy, json, os
import fpslib as F


def export_godot(item_name, item_rig, item_meshes, out_dir="//export/godot",
                 samples_per_second=60, arms_mesh=F.ARMS_MESH, loops=None):
    src = bpy.data.filepath
    if not src:
        raise RuntimeError("save the .blend first")
    bpy.ops.wm.save_mainfile()
    out = bpy.path.abspath(out_dir)
    os.makedirs(out, exist_ok=True)
    clips = F.list_pairs(item_name)
    if not clips:
        raise RuntimeError(f"no FP_{item_name}_* / {item_name}_* action pairs")
    events = F.collect_events(item_name, clips, loops=loops)        # at authoring fps, before stretch
    with open(os.path.join(out, f"{item_name}_events.json"), "w") as fh:
        json.dump(events, fh, indent=2)

    copy_path = os.path.join(os.path.dirname(src), f"_export_godot_{item_name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=copy_path, copy=False)      # now editing the copy
    log = {"clips": clips, "copy": copy_path}
    try:
        arms, item = F.obj(F.ARMS), F.obj(item_rig)
        factor = samples_per_second / F.AUTHOR_FPS
        if abs(factor - 1) > 1e-6:
            F.stretch_for_sampling([arms, item], factor)
        baked = {}
        for clip in clips:
            baked[clip] = F.bake_pair(arms, item, item_name, clip)
        F.strip_rig_for_export(arms, item)
        # one NLA track per clip, SAME name on both rigs -> one glTF animation driving both skeletons
        loop_set = set(c["clip"] for c in events["clips"] if c["loop"])
        for clip in clips:
            track_name = f"{item_name}_{clip}"
            if track_name in loop_set and not track_name.endswith("_loop"):
                track_name += "_loop"            # Godot sets loop mode from the -loop/_loop suffix
            for o in (arms, item):
                act = bpy.data.actions[baked[clip][o.name]]
                ad = F.ensure_anim(o)
                tr = ad.nla_tracks.new()
                tr.name = track_name
                st = tr.strips.new(track_name, int(act.frame_range[0]), act)
                st.name = track_name
                tr.mute = False
        for o in (arms, item):
            o.animation_data.action = None
            F.reset_pose(o)
        # selection: arms mesh + rig + item rig + item meshes only
        bpy.ops.object.select_all(action="DESELECT")
        for n in [arms_mesh, F.ARMS, item_rig] + list(item_meshes):
            o = F.obj(n); o.hide_set(False); o.hide_select = False; o.select_set(True)
        bpy.context.view_layer.objects.active = arms
        path = os.path.join(out, f"{item_name}_fp.glb")
        _, dropped = F.call_op(
            bpy.ops.export_scene.gltf, filepath=path, export_format="GLB", use_selection=True,
            export_animations=True, export_animation_mode="NLA_TRACKS", export_def_bones=True,
            export_force_sampling=True, export_frame_step=1, export_optimize_animation_size=False,
            export_anim_slide_to_zero=True, export_reset_pose_bones=True, export_bake_animation=False,
            export_yup=True, export_apply=False, export_cameras=False, export_lights=False,
            export_skins=True, export_morph=True, export_materials="EXPORT", export_image_format="AUTO",
            export_anim_single_armature=False, export_rest_position_armature=True)
        log.update({"glb": path, "dropped_options": dropped, "events": os.path.join(out, f"{item_name}_events.json")})
    finally:
        bpy.ops.wm.open_mainfile(filepath=src)                        # back to the editable file
    return log
