"""Unity export for one item bundle (Unity 'model@clip' convention).

    exec(open(PATH_TO_THIS_FILE).read())
    print(export_unity(item_name="pistol", item_rig="pistol_rig", item_meshes=["pistol_mesh"],
                       out_dir="//export/unity", samples_per_second=60))

Produces in out_dir:
    SK_FP_<item>.fbx            arms + item meshes & skeletons, rest pose, no animation
    SK_FP_<item>@<clip>.fbx     one per clip, both skeletons animated together (one take)
    fps_events.json             clips / loop flags / events, read by FpsAnimPostprocessor.cs
Works on a COPY of the .blend and reopens the original at the end.
"""
import bpy, json, os
import fpslib as F

FBX_COMMON = dict(
    use_selection=True, object_types={"ARMATURE", "MESH"}, use_armature_deform_only=True,
    add_leaf_bones=False, primary_bone_axis="Y", secondary_bone_axis="X",
    apply_scale_options="FBX_SCALE_ALL", apply_unit_scale=True, global_scale=1.0,
    axis_forward="-Z", axis_up="Y", bake_space_transform=False,
    mesh_smooth_type="EDGE", use_mesh_modifiers=False, path_mode="COPY", embed_textures=False,
)


def _select(names):
    bpy.ops.object.select_all(action="DESELECT")
    for n in names:
        o = F.obj(n); o.hide_set(False); o.hide_select = False; o.select_set(True)
    bpy.context.view_layer.objects.active = F.obj(F.ARMS)


def export_unity(item_name, item_rig, item_meshes, out_dir="//export/unity",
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
    ev = F.collect_events(item_name, clips, loops=loops)
    # Unity clip names = text after '@'
    for c in ev["clips"]:
        c["clip"] = c["clip"][len(item_name) + 1:]
    manifest_path = os.path.join(out, "fps_events.json")
    # list-shaped so Unity's JsonUtility can read it: {"fps":30,"bundles":[{"model":..,"clips":[..]}]}
    merged = {"fps": ev["fps"], "bundles": []}
    if os.path.exists(manifest_path):
        merged = json.load(open(manifest_path))
    model = f"SK_FP_{item_name}"
    merged["bundles"] = [b for b in merged.get("bundles", []) if b.get("model") != model]
    merged["bundles"].append({"model": model, "clips": ev["clips"]})
    with open(manifest_path, "w") as fh:
        json.dump(merged, fh, indent=2)

    copy_path = os.path.join(os.path.dirname(src), f"_export_unity_{item_name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=copy_path, copy=False)
    files, dropped_all = [], set()
    try:
        arms, item = F.obj(F.ARMS), F.obj(item_rig)
        names = [arms_mesh, F.ARMS, item_rig] + list(item_meshes)
        # 1) model file in rest pose
        for o in (arms, item):
            F.ensure_anim(o).action = None
            F.reset_pose(o)
        _select(names)
        p = os.path.join(out, f"SK_FP_{item_name}.fbx")
        _, d = F.call_op(bpy.ops.export_scene.fbx, filepath=p, bake_anim=False, **FBX_COMMON)
        files.append(p); dropped_all.update(d)
        # 2) clips: stretch -> bake every pair -> strip constraints -> export each pair
        factor = samples_per_second / F.AUTHOR_FPS
        if abs(factor - 1) > 1e-6:
            F.stretch_for_sampling([arms, item], factor)
        baked = {clip: F.bake_pair(arms, item, item_name, clip) for clip in clips}
        F.strip_rig_for_export(arms, item)
        sc = bpy.context.scene
        for clip in clips:
            for o in (arms, item):
                o.animation_data.action = bpy.data.actions[baked[clip][o.name]]
            rngs = [bpy.data.actions[baked[clip][o.name]].frame_range for o in (arms, item)]
            sc.frame_start = int(min(r[0] for r in rngs))
            sc.frame_end = int(max(r[1] for r in rngs))
            _select(names)
            p = os.path.join(out, f"SK_FP_{item_name}@{clip}.fbx")
            _, d = F.call_op(bpy.ops.export_scene.fbx, filepath=p, bake_anim=True,
                             bake_anim_use_all_bones=True, bake_anim_use_nla_strips=False,
                             bake_anim_use_all_actions=False, bake_anim_force_startend_keying=True,
                             bake_anim_step=1.0, bake_anim_simplify_factor=0.0, **FBX_COMMON)
            files.append(p); dropped_all.update(d)
    finally:
        bpy.ops.wm.open_mainfile(filepath=src)
    return {"files": files, "manifest": manifest_path, "dropped_options": sorted(dropped_all)}
