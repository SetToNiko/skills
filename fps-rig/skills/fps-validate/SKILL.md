---
name: fps-validate
description: Check an FPS arms + item Blender file for pipeline problems via Blender MCP — names, deform flags, skin weights, scale, fps, frame-1 starts, fake users, complete arms/item action pairs, socket parenting, stepped keys — and explain fixes. Use before export, after any rig change, or whenever something looks wrong.
---

# fps-validate

```python
import fpslib as F
r = F.validate(item_name="pistol", item_rig_name="pistol_rig", item_mesh_name="pistol_mesh")
print(r)
```
`issues` must be empty before export; `notes` are informational.

## What each issue means → fix
| Issue | Fix (skill) |
|---|---|
| scene fps ≠ 30 | `F.scene_defaults()`; if clips were authored at another rate, retime first (fps-setup) |
| unapplied scale | apply BEFORE animating (fps-setup). After animating: ask the user — fixing scale now shifts all location keys |
| missing bone / not Deform | fps-arms-armature names; deform bones are exported |
| controller is Deform | uncheck Deform, delete its vertex group (fps-arms-controls) |
| unweighted verts | fps-arms-skin / fps-item-rig `F.assign_part` |
| weights on non-deform bones | remove those vertex groups |
| no fake user | `act.use_fake_user = True` (course: the shield) |
| starts before frame 1 | select all keys of both actions, shift +1 (course V23 fix): `F.shift_all(rig, 1)` with each action assigned |
| arms/item start differ | shift the late one; pairs must start together |
| arms action without item partner | create the partner from `<item>_pose_idle` even if the item doesn't move |
| item not bone-parented to socket | `F.parent_item_to_socket` (fps-item-link) |
| stepped keys (note) | convert to Bezier unless still blocking |
| ik_* bone not Deform | set Deform ON (it must reach the .glb), keep it out of vertex groups |

## Hybrid checks
- Every hold in the brief has a 1-frame pair `pose_<name>` (and `pose_idle` exists).
- Stage joins: for each sequence, `F.stage_pose_error(item, a, b)["max_diff"]` < 0.001 between
  consecutive stages, and the first/last stage meets its pose (fix with `F.apply_pose`).

## Extra manual checks (look, don't script)
- Render the beat frames of each clip through FP_camera; nothing blocks screen centre (except phone/map
  style items the user approved).
- Hands never visibly detach from the item at a target switch (compare frame f-1 and f).
- No mesh interiors visible to the camera (consumables near the mouth, mags near the lens).
- Finger clipping on contact frames.
- Dependency cycle symptoms: hands lag the item by a frame during fast moves.
Report as a short checklist with pass/fail and the fix you applied or propose.

## Sources & alternatives
Checks implement decisions in `../../knowledge/decisions.md`; recurring failures are evidence for fps-process-review.
