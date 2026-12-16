---
name: fps-export-unity
description: Export an FPS arms + item bundle from Blender to Unity as SK_FP_<item>.fbx plus SK_FP_<item>@<clip>.fbx clip files (both skeletons per clip, baked at 60 samples/s, correct scale) and an events manifest consumed by an AssetPostprocessor. Use when the user's target engine is Unity.
---

# fps-export-unity

Course V23 (FBX settings) + V24 (Unity import), with the pack's fixes: scale handled at export
(no 0.01 hack), both rigs in every clip so ONE Animator drives arms + item in sync (no
by-eye gun placement under `hand_R`), 60 samples/s, loops/events applied automatically. Requires fpslib.

## 0. Pre-flight
`F.validate(item, f"{item}_rig")` clean; confirm clips, loops (`_loop` suffix), sample rate,
output folder (ideally `Assets/FPS/<item>/` in the Unity project).

## 1. Export (runs on a copy, reopens the original)
```python
exec(open(r"<plugin root>/skills/fps-export-unity/scripts/export_unity.py").read())
print(export_unity(item_name="pistol", item_rig="pistol_rig", item_meshes=["pistol_mesh"],
                   out_dir=r"<unity project>/Assets/FPS/pistol", samples_per_second=60))
```
FBX settings (course V23 + fixes): selected objects only, Armature + Mesh, smoothing **Edge**
(flat low-poly), **Only Deform Bones**, **no Leaf Bones**, NLA strips OFF, All Actions OFF (each file
carries the active pair), **Simplify 0** (keeps shakes), **Apply Scalings = FBX All**, forward -Z, up Y.
Files: `SK_FP_pistol.fbx` (rest pose, no animation) and `SK_FP_pistol@<clip>.fbx` per clip, plus
`fps_events.json` (one per folder, merged across items).

## 2. Unity side (tell the user, once per project)
1. Put `engine/FpsAnimPostprocessor.cs` in an `Editor/` folder and `engine/FpsAnimEvents.cs` anywhere.
2. Reimport the folder. The postprocessor (only for FBXs next to `fps_events.json`): Generic rig,
   **Anim Compression Off**, **Resample Curves off** (course V24), loop flags, clip names, AnimationEvents
   that call `FpsEvent(string)`.
3. Drag `SK_FP_pistol.fbx` into the scene, add an **Animator** + an Animator Controller (e.g.
   `AC_FP_pistol`) with the `@` clips, and `FpsAnimEvents` (hook its `onEvent` for muzzle flash,
   mag spawn, projectile release, hit windows…).
4. Camera: child of the `camera` bone transform, rotation X 90 so it looks forward (course V24),
   near clip 0.01, FOV to match Blender (Unity's FOV is vertical; Blender FOV with sensor fit Auto
   is horizontal on landscape — convert: vFOV = 2·atan(tan(hFOV/2)/aspect)).
5. The item is already under `weapon_socket` with the correct offset — no manual placement.
6. Spare props: child objects of `prop_L` / `prop_R`, toggled from events. Mag variants: swap the
   mesh under the mag bone.

## 3. Verify
Play each clip in the Animator preview and in Play mode; compare with Blender preview frames. If the
model is 100× off, Apply Scalings wasn't FBX All or scale was fixed after animating; if hands drift
from the item, the pair wasn't baked together (re-run the export, don't hand-edit).
