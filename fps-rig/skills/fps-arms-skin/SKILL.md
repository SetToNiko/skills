---
name: fps-arms-skin
description: Skin low-poly FPS arms to arms_rig in Blender via Blender MCP using rigid vertex groups (every vertex 100% on one deform bone), then test and debug. Use after fps-arms-controls.
---

# fps-arms-skin — rigid skinning for low-poly arms

Course V13: Ctrl+P **With Empty Groups**, then assign each piece by hand — automatic weights are for
high-poly organic meshes and smear blocky arms. fpslib automates the assignment; you verify it.

## 1. Bind + assign
```python
import fpslib as F
m, arms = F.obj("arms_mesh"), F.obj("arms_rig")
print(F.parts_report(m))       # segmented arms: one island per segment
r = F.rigid_skin(m, arms, mode="parts")      # continuous low-poly mesh: mode="vertices"
print(r); print(F.skin_report(m))
```
- Vertex groups exist only for **deform** bones (why controllers have Deform OFF). `rigid_skin`
  excludes `root`, `camera`, `weapon_socket`, `prop_L/R` (course removed root/camera groups by hand).
- `mode="parts"`: each island goes to the nearest deform bone segment. Wrong guesses (a thumb tip
  island landing on the index finger, etc.) → `F.assign_part(m, part_index, "thumb_03_L")` or rerun with
  `part_overrides={i: bone}`.
- `mode="vertices"` (continuous mesh): nearest bone per vertex; joint rings split cleanly between the
  two bones, which reads correctly at PSX resolution. If a knuckle/elbow ring lands on the wrong side,
  fix that ring's vertex indices into the right group manually.

## 2. Verify (must all pass)
- `skin_report`: `n_unweighted == 0`, `n_multi == 0`, no weights on non-deform bones.
- Every finger joint group non-empty (course V14 found `thumb_03_L` unassigned: thumb tip didn't move).
- Pose test: move hand_CTRLs, rotate all finger CTRLs `RX`, swing pole targets; render or screenshot.
  Look for pieces left behind or following the wrong bone.
- Course V13 bug check: if a thumb joint jumps when curling, its copy-rotation spaces must be
  Local/Local (fpslib default).
- Reset: `F.reset_pose(arms)` (UI: select all, W > Clear Transforms).

## 3. Clean up
Deform bones live in the hidden `DEF` collection; controllers visible; In Front off. Save + backup.
Next: `fps-scene-setup`.

## Sources & alternatives
Row 3 in `../../knowledge/process-map.md`; original: `knowledge/sources/stenfors-fps-course.md` (V4, V13).
