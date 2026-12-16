---
name: fps-arms-armature
description: Build the deform skeleton for low-poly first-person arms in Blender via Blender MCP — root, upper/lower arm, hand, 3-joint fingers and thumb, plus the pack's extra bones (camera, weapon_socket, prop_L/R, optional clavicles). Bones snapped to face centres for blocky PSX-style arms. Use once per arms model, after fps-setup.
---

# fps-arms-armature — deform skeleton

Course V7 (+ V12 camera bone) with the pack's architecture bones. Left side first, mirror later
(`fps-arms-controls` does the mirroring). Requires fpslib. Low-poly arms only (segmented or continuous).

## 1. Find the joints
```python
import fpslib as F
m = F.obj("arms_mesh"); print(F.parts_report(m))
```
- **Segmented blocky arms** (course): each island = one segment (upper arm, lower arm, hand, finger
  phalanges). Joint position = centre of the face where two segments meet → `F.nearest_face_center(m, guess)`.
  Course method in UI terms: select joint face → Shift+S Cursor to Selected → select bone end →
  Shift+S Selection to Cursor. Precise placement matters: fingers must rotate around the face, not
  beside it, or they bend unnaturally.
- **Continuous low-poly arms**: joints at the edge loops at elbow/wrist/knuckles — find loop centres by
  averaging the verts of the ring nearest your guess; place by judgment where the joint would bend.
- Arms model may be T-posed (course) or already in a holding pose. Either works; IK and pole angle
  are solved later.

## 2. Build (EDIT mode)
```python
arms = F.new_armature("arms_rig"); F.set_mode(arms, "EDIT")
F.add_bone(arms, "root", (0,0,-0.6), (0,0,-0.45))                  # engines expect a root; deform ON, no weights
F.add_bone(arms, "camera", (0,0,0), (0,-0.1,0), parent="root", align_z=(0,0,1))   # flat, points forward
F.add_bone(arms, "weapon_socket", sock_head, sock_head+(0,-0.08,0), parent="root", align_z=(0,0,1))
# optional (melee/throwables): F.add_bone(arms, "clavicle_L", neck_side, shoulder, parent="root")
F.add_bone(arms, "upper_arm_L", shoulder, elbow, parent="root" or "clavicle_L", align_z=UP)
F.add_bone(arms, "lower_arm_L", elbow, wrist, parent="upper_arm_L", connect=True, align_z=UP)
F.add_bone(arms, "hand_L", wrist, knuckles, parent="lower_arm_L", connect=True, align_z=BACK_OF_HAND)
for f in F.FINGERS:   # thumb, index_finger, middle_finger, ring_finger, little_finger
    F.add_bone(arms, f"{f}_01_L", j0, j1, parent="hand_L", align_z=BACK_OF_HAND)
    F.add_bone(arms, f"{f}_02_L", j1, j2, parent=f"{f}_01_L", connect=True, align_z=BACK_OF_HAND)
    F.add_bone(arms, f"{f}_03_L", j2, tip, parent=f"{f}_02_L", connect=True, align_z=BACK_OF_HAND)
F.add_bone(arms, "prop_L", palm_centre, palm_centre+(0,-0.05,0), parent="hand_L", align_z=BACK_OF_HAND)
```
Course rules:
- **Pre-bend the elbow**: nudge the elbow joint slightly back (away from the bend direction) so IK
  knows which way to fold. A dead-straight arm flips.
- **Finger roll**: Z axis points out of the back of the hand → local **X is the curl hinge**
  (the finger chain copies X rotation only). Thumb: Z out of the thumbnail.
- Finger _01 parents to **hand**, not lower arm (course found them wrongly on the lower arm).
- Everything under `root`. Names exactly as conventions (Symmetrize depends on the `_L` suffix).
- Spell-check names (course warning) — `F.bone_report(arms)`.
- `weapon_socket` starts where the item's `item_root` will sit in the idle hold (roughly in front of
  the right hand; it's refined in `fps-item-link`). `camera` head at eye position = origin.
- `prop_L/prop_R`: palm centre, children of the hands (right side created by mirroring).

## 3. Leave EDIT mode, sanity check
`F.set_mode(arms, "POSE")`, `F.set_rotation_mode(arms, "XYZ")`, rotate a few bones to check pivots, then
`F.reset_pose(arms)`. Report the bone table. Next: `fps-arms-controls`.

## Gotchas
- Don't build the right side by hand — mirroring renames `_L`→`_R` automatically.
- If the arms model isn't symmetric about X=0, mirroring will misplace the right side: centre the
  model first (fps-setup) or build both sides manually with the same names.
- Two-handed melee, throws and sprint poses need shoulder movement: add `clavicle_L/R` up front;
  retrofitting later breaks existing animations.

## Sources & alternatives
Row 1 in `../../knowledge/process-map.md`; original: `knowledge/sources/stenfors-fps-course.md` (V7).
