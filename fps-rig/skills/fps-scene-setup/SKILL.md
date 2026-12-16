---
name: fps-scene-setup
description: Set up the first-person animation scene in Blender via Blender MCP — FP camera driven by the arms_rig camera bone (FOV 90), motion-reference cubes, animation workspace layout, viewport shading, and selection/transform locks so only bones get posed. Use after the arms are rigged and skinned.
---

# fps-scene-setup — camera, references, workspace

Course V12 (camera) + V16 (workspace). Requires fpslib.

## 1. FP camera (course V12)
```python
import fpslib as F
arms = F.obj("arms_rig")
cam = F.setup_fp_camera(arms, fov_deg=90)   # Lens unit = FOV, 90 (games 90-95; ask user), clip 0.01
```
- Camera object `FP_camera` looks down -Y, rotation (90°, 0°, 180°), follows the deform bone
  `camera` with a Child Of constraint. The **bone** is exported; the camera object is Blender-only.
  In-engine, the game camera goes under the `camera` bone (Godot BoneAttachment3D) so it sees exactly what Blender shows.
- Make the camera unselectable (`cam.hide_select = True`) so only the bone is animated; lock its scale.
- Ask the user's in-game FOV and use the same value here — poses tuned at 90 look different at 70.

## 2. Motion reference (course V16)
`F.motion_reference()` — 3×3 grid of small cubes ~6 m ahead (collection `motion_reference`,
unselectable). Without them camera motion and sway are impossible to judge.

## 3. Lock the scene for animation (course V16)
```python
F.lock_for_animation(mesh_names=["arms_mesh", "<item>_mesh"], rig_names=["arms_rig", "<item>_rig"])
```
Meshes unselectable; rig objects' location/rotation/scale locked (only bones move).
NB: rig objects stay *selectable* — you select them to enter pose mode.

## 4. Workspace (manual, tell the user — UI layout isn't reliably scriptable)
Animation workspace, then split into:
- top-left **Graph Editor** (the most important polish tool),
- bottom-left **Dope Sheet → Action Editor** (actions list, timing, fake-user shield),
- timeline along the bottom,
- bottom-right 3D viewport for posing,
- top-right 3D viewport locked to the camera (Numpad 0, header hidden) = what the player sees.
On 1080p, put the Graph Editor on a second monitor. Viewport: Solid with Cavity (Both), or
Material Preview (Z menu) to see textures.

## 5. Check & save
Render one still through the camera: `F.render_fp_preview("//previews", [1])` and show it to the user.
Save + backup. Next: `fps-item-link`.

## Sources & alternatives
Original: `knowledge/sources/stenfors-fps-course.md` (V12, V16).
