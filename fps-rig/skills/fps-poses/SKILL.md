---
name: fps-poses
description: Create the reference pose and the per-item idle (hold) pose for an FPS arms + item bundle in Blender via Blender MCP, keyed on frame 1 as paired actions with fake users. Also ADS and other base holds. Use after fps-item-link and before any animation clip.
---

# fps-poses — reference + idle (base) poses

Course V17. Every clip is later duplicated from the item's idle pose, so this pose is the most
reused thing in the pipeline. Requires fpslib. Judge **only** through the FP camera.

## 1. Which channels get keyed (course V17)
| rig | bones | channels |
|---|---|---|
| arms | camera | location + rotation |
| arms | weapon_socket | location + rotation |
| arms | upper_arm_CTRL_L/R, pole_target_L/R | location |
| arms | hand_CTRL_L/R | location + rotation |
| arms | all finger CTRLs | rotation |
| arms | clavicle_L/R (if present) | rotation |
| item | every part bone (not markers) | the channels its motion uses (slide: loc; hinge/spin: rot; detach: loc+rot) |
Plus every hand Child Of `influence` (key the current 1/0 values) so clips start from a known state.

## 2. Reference pose (rest)
```python
import fpslib as F; arms, it = F.obj("arms_rig"), F.obj("pistol_rig")
F.reset_pose(arms); F.reset_pose(it)
F.set_pair(arms, it, "pistol", "ref_pose", create=True)
ARMS_KEYS = {...}   # bone -> props, from the table
for b, props in ARMS_KEYS.items(): F.key_bones(arms, [b], 1, props)
for b, props in ITEM_KEYS.items():  F.key_bones(it, [b], 1, props)
```
Frame **1** (the course keyed frame 0 and had to shift everything later). Fake user is set by
`set_action`. This pose is the "restore defaults" source when something gets messed up.

## 3. Idle pose
```python
F.set_pair(arms, it, "pistol", "idle_pose", create=True, from_clip="ref_pose")
bpy.context.scene.tool_settings.use_keyframe_insert_auto = True   # course keeps Auto Key on
```
Pose on frame 1 only (stray keys on other frames = mess):
1. `weapon_socket`: item low-right in frame, angled slightly inward; nothing in the screen centre.
2. `hand_CTRL_R` on the grip (it follows the socket), trigger finger along the frame (index CTRL
   barely curled), others wrapped (`RX` on finger CTRLs).
3. `upper_arm_CTRL` down/back until the arm reads naturally; pole targets down to fix odd elbows.
4. Left hand on its support grip (course: under the magwell/grip) and fingers closed around it.
5. Iterate: `F.render_fp_preview("//previews/idle", [1])` → show the user → adjust. "As long as it
   looks good through the camera, the off-camera arm can look weird" (course).
Use `F.pose_and_key(arms, 1, {"weapon_socket": {"location": (...), "rotation_euler": (...)}})`
for numeric posing; read back with `F.curve_dump(arms)`.

## 4. Other base holds (per archetype, same method, each its own pair)
- `ads_pose` (firearms): duplicate idle_pose, then `F.align_sight(arms, it, distance=…, frame=1)`,
  re-seat hands, key.
- `sprint_pose`: item lowered/canted, arms relaxed — base for sprint_loop.
- Melee: `idle_pose` with the weapon raised/ready; throwables: grenade held near chest.
- Consumables: `idle_pose` = item held low in R hand.
Show each to the user before moving on.

## 5. Checks
`F.validate("pistol", "pistol_rig")` — no issues about start frames / fake users. Save + backup.
Next: `fps-animate-loops`, `fps-animate-actions`.
