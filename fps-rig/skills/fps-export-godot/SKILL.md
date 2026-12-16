---
name: fps-export-godot
description: Export an FPS arms + item bundle from Blender to Godot 4 as one .glb (both skeletons, every clip baked at 60 samples/s, one AnimationPlayer) plus an events manifest and import script that sets loops and Call Method tracks. Use when the user's target engine is Godot.
---

# fps-export-godot

Replaces the course's FBX/Unreal export (V23) with a Godot path that fixes its limits: clips are
baked per arms+item *pair* (constraints, IK, finger chains and hand-on-item Child Ofs are visual-baked
while both actions play together), every clip goes into ONE glTF animation that drives both skeletons,
and sampling happens at 60/s so fast details survive high frame rates. Requires fpslib.

## 0. Pre-flight
```python
import fpslib as F; print(F.validate("pistol", "pistol_rig"))
```
Fix every issue first. Confirm with the user: clip list (`F.list_pairs("pistol")`), which loop
(names end `_loop`), sample rate (default 60), output folder (ideally inside the Godot project, e.g.
`res://assets/fp/pistol/` on disk).

## 1. Export (runs on a copy, reopens the original)
```python
exec(open(r"<plugin root>/skills/fps-export-godot/scripts/export_godot.py").read())
print(export_godot(item_name="pistol", item_rig="pistol_rig", item_meshes=["pistol_mesh"],
                   out_dir=r"<godot project>/assets/fp/pistol", samples_per_second=60))
```
What it does: save → write `pistol_events.json` (events + loop flags + lengths at 30 fps) → save as
`_export_godot_pistol.blend` → stretch all actions ×(rate/30) → `bake_pair` for every clip (visual
keying, arms first) → strip constraints → one NLA track per clip with the SAME name on both rigs →
glTF export (`NLA_TRACKS`, deform bones only, forced sampling, no animation optimisation, slide to
zero, no cameras) → reopen the original. `dropped_options` lists exporter options this Blender
version didn't know (normally empty; mention them if not).

Exported: arms mesh + `arms_rig` (deform bones incl. `root`, `camera`, `weapon_socket`, `prop_L/R`, `ik_pole_L/R`),
item `ik_*` bones (grips, sight, part grips) for the runtime IK,
item rig + meshes (item node is a child of the `weapon_socket` bone → Godot makes a BoneAttachment3D).
Not exported: controllers, markers, FP_camera, shapes, motion reference.

## 2. Godot side (tell the user, once per project)
1. Install the addon once (fps-godot-runtime §1: `addon/fps_anim/` → `res://addons/fps_anim/`).
2. Select `pistol_fp.glb` → Import dock → Scene → **Import Script** = `fps_post_import.gd` → Reimport.
   It sets loop modes and adds a Call Method track per clip that calls `on_fps_event(name)` on the root,
   which re-emits the `fps_event(name)` signal.
3. Add a `Camera3D` as a child of a BoneAttachment3D on bone `camera` (rotate so it looks along the
   bone's forward; near 0.01; FOV = the Blender FOV). Or keep the game camera separate and copy the
   bone transform for shake only.
4. Play clips through the bundle's single AnimationPlayer: `$pistol_fp/AnimationPlayer.play("pistol_reload")`.
5. Spare props: add meshes under BoneAttachment3Ds on `prop_L` / `prop_R`, show/hide them from events.
6. Variant parts (mags): swap the mesh under the part's bone (all variants share the seat origin).
7. Runtime IK + procedural layer: continue with **fps-godot-runtime**. If `fp_presets.json` was tuned
   in Blender, copy it over `res://addons/fps_anim/fp_presets.json`.

## 3. Verify
Ask the user to open the .glb in Godot and play each clip; compare with a Blender preview render of
the same frames. Typical problems: wrong loop flag (rename clip / fix manifest), hands lagging the
item (a constraint wasn't baked — re-run, check arms baked before item), tiny scale (scale fixed after
animating — fix in fps-setup and re-export).

## Sources & alternatives
Row 18 in `../../knowledge/process-map.md`; original: `knowledge/sources/stenfors-fps-course.md` (V23) adapted to glTF. Hold poses export as 1-frame clips; stage clips export like any other pair.
