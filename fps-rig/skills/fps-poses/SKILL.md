---
name: fps-poses
description: Create the reference pose and the per-item HOLD POSE LIBRARY (idle, ads, sprint, crouch, low_ready, item-specific holds) for an FPS arms + item bundle in Blender via Blender MCP, as 1-frame paired actions the Godot runtime blends with springs (hybrid, Rosen). Use after fps-item-link and before any clip.
---

# fps-poses — reference pose + hold pose library

Course V17 (reference/idle poses) + Rosen (holds are poses, springs do the motion between them).
In the hybrid pipeline a hold is NOT a loop: it is one pose `pose_<name>`, exported as a 1-frame clip;
FpPoseModifier3D blends between holds with `hold_blend` springs and FpRig adds bob/sway/impacts.
Stage clips (fps-animate-actions) start and end on these poses, so the library is the hub of
everything. Process-map rows 7, 9. Requires fpslib. Judge **only** through the FP camera.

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

## 3. Idle hold (`pose_idle`)
```python
F.set_pair(arms, it, "pistol", "pose_idle", create=True, from_clip="ref_pose")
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

## 4. Other holds (per archetype, same method, each its own 1-frame pair `pose_<name>`)
Minimum set: `pose_idle`, `pose_sprint`, `pose_low_ready` (+ `pose_ads` for sighted items,
`pose_crouch` if crouching changes the hold). Item-specific hub poses for stage joins:
`pose_reload_hub` (item raised for mag work), `pose_inspect`, `pose_mouth` (consumables), `pose_windup`
(throwables). Keep the library small — Rosen ran all of Overgrowth's locomotion on 13 poses.
- `pose_ads` (firearms): duplicate pose_idle, then `F.align_sight(arms, it, distance=…, frame=1)`,
  re-seat hands, key. (Runtime ADS can also do this live; an authored pose wins on character.)
- `pose_sprint`: item lowered/canted, arms relaxed.
- Melee: `pose_idle` with the weapon raised/ready; throwables: grenade held near chest.
- Consumables: `pose_idle` = item held low in R hand.
Show each to the user before moving on. Variants of a hold for a different item shape (Rosen:
small ball / big ball) are separate poses blended by the runtime, not IK tricks.

## 5. Checks
`F.validate("pistol", "pistol_rig")` — no issues about start frames / fake users. Save + backup.
Next: `fps-animate-actions` (stage clips); `fps-animate-loops` only if a hold needs authored motion.

## Sources & alternatives
Rows 7 and 9 in `../../knowledge/process-map.md`. Originals: `knowledge/sources/stenfors-fps-course.md`
(V17), `knowledge/sources/rosen-indie-procedural.md`. Log each pose's iterations to `fps_runlog.jsonl`.
