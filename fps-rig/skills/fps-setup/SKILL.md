---
name: fps-setup
description: First step of the FPS arms/item rigging pipeline in Blender via Blender MCP. Intake (item type, engines, reference images), import arm + item models, apply scale, set 30 fps / frame 1, and bootstrap the shared fpslib helper module. Use before any other fps-* skill or when fpslib is missing.
---

# fps-setup — intake, scene prep, fpslib bootstrap

Source workflow: David Stenfors, *Blender FPS Rigging & Animation* (V1–5, V12, V18, V23) plus the
pack's own fixes (frame 1 start, Blender 4.x, Godot 4.6 target). Conventions every later skill
relies on are in `references/conventions.md` — read it once per session.

## 1. Intake (ask, don't guess)
Ask the user in ONE message (skip what they already said):
1. **Item(s)** and **archetype** — firearm (subtype), melee, throwable, utility, consumable.
   Open `../fps-item-rig/references/archetypes.md` to name the archetype's moving parts and clip list.
2. **Reference images / clips** of how the item is held and used (reload video, eating, throwing…).
   Ask for them explicitly; describe what you'd look for if none are given (grip, hand placement,
   which hand does what, which parts move).
3. **Godot 4.6 runtime layer**: IK mode per item (CORRECT = baked clips + IK correction, DRIVEN =
   only the item is animated) and which motions are runtime-procedural (sway, bob, recoil, ADS,
   landing). Default export rate 60 samples/s (configurable).
4. **Models**: path to the arms model and item model (.blend/.fbx/.glb/.obj). If an item doesn't
   exist yet, hand off to the PSX asset pipeline first (`psx-asset-artist`) and come back.
5. **Holds and stages**: hold poses to author, actions split into stages + sequences (tactical /
   empty reload…), which motions stay runtime-procedural; default from the archetype table.
   Authored loops only on request (hybrid, see `knowledge/process-map.md`).

Record answers in `fps_brief.md` next to the .blend (the orchestrator keeps it updated), and start
`fps_runlog.jsonl` there (`F.runlog(dir, agent=..., skill="fps-setup", step="intake", ...)`).

## 2. Bootstrap fpslib (every Blender session)
`execute_blender_code` runs each call in a fresh namespace, so install the helpers as a real module:

Blender usually runs on the same machine as Claude Code, so load the file by absolute path
(fall back to pasting its contents into `SRC` if Blender can't see the path):

```python
import sys, types, bpy
SRC = open(r"<ABSOLUTE path to plugin root>/skills/fps-setup/scripts/fpslib.py>").read()
mod = types.ModuleType("fpslib"); exec(SRC, mod.__dict__); sys.modules["fpslib"] = mod
t = bpy.data.texts.get("fpslib.py") or bpy.data.texts.new("fpslib.py"); t.clear(); t.write(SRC)
print("fpslib ready")
```
Later calls: `import fpslib as F`. If that raises `ModuleNotFoundError` (Blender restarted),
re-import from the text block: `exec(bpy.data.texts["fpslib.py"].as_string(), mod.__dict__)` with the
same three lines, or re-run the bootstrap.

## 3. Scene prep
```python
import fpslib as F
print(F.scene_defaults())            # 30 fps, frame_start 1, metres, cursor at origin
```
- Import models (bpy.ops.import_scene.fbx / gltf / wm.append). Name objects:
  `arms_mesh`, `<item>_mesh` (plus extra part meshes `<item>_<part>_mesh` if the item is split).
- **Scale**: arms ~0.6–0.75 m shoulder-to-fingertip, a pistol ~0.2 m, soda can ~0.12 m tall. Fix
  scale *now* (scale object, then `F.apply_transforms(o)`). Never fix scale after animating —
  the course's 0.01 engine-scale hack came from skipping this.
- Orientation: arms point forward along **-Y**, up **+Z**; item's muzzle/front along **-Y**.
- `F.apply_transforms(o)` on every mesh; report `F.transform_report()`.
- Collections: `arms`, `<item>`, later `custom_bone_shapes`, `motion_reference`.
- Save as `<project>_fps.blend`. Keep a numbered backup before each phase (`File > Save Copy`).

## 4. Hand-off
Tell the orchestrator: archetype, parts list, clip list, engines, object names, scale check result.
Next skills: `fps-arms-armature` (if arms aren't rigged yet) and `fps-item-rig`.

## Gotchas
- Course used Blender 2.9: *Bone Groups* and *bone layers* are now **Bone Collections** (+ per-bone
  colour palette). Use fpslib, not 2.9 menus.
- Right-click-select vs left-click is irrelevant to scripting; ignore that part of the course.
- Keep Auto Keying OFF until `fps-poses`.

## Sources & alternatives
Rows 1–19 overview in `../../knowledge/process-map.md`; decision history in `../../knowledge/decisions.md`.
