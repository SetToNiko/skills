---
name: fps-arms-controls
description: Add the animator controls to an FPS arms_rig in Blender via Blender MCP — controller bones (Deform off), IK with pole targets, finger-curl constraint chains, bone collections and colours, custom bone shapes, transform locks, and mirroring L to R. Use after fps-arms-armature.
---

# fps-arms-controls — controllers, IK, finger chains, mirror

Course V8–V11 (+ V13 hiding deform bones). Animators only ever touch controllers; deform bones are
hidden and exported; controllers are Blender-only (Deform OFF so they get no vertex groups and aren't
exported). Requires fpslib. Work on the **left** side, then mirror, then add constraints to both.

## 1. Controller bones (EDIT mode, left side) — course V8
```python
import fpslib as F; arms = F.obj("arms_rig"); F.set_mode(arms, "EDIT"); E = arms.data.edit_bones
F.duplicate_bone(arms, "upper_arm_L", "upper_arm_CTRL_L", parent="root", deform=False)
F.duplicate_bone(arms, "hand_L", "hand_CTRL_L", parent="root", deform=False)      # = IK target
for f, c in F.FINGER_CTRL.items():
    F.duplicate_bone(arms, f"{f}_01_L", f"{c}_L", parent="hand_L", deform=False)  # follow the hand
# pole target: behind the elbow, floating under root, Deform OFF (course: extrude Y then Z, delete the stub)
el = E["lower_arm_L"].head
F.add_bone(arms, "pole_target_L", el + V((0, 0.25, 0)), el + V((0, 0.25, 0.08)), parent="root", deform=False)
```
No lower-arm controller: the pole target replaces it.

## 2. Mirror (course V10)
EDIT mode, select every left bone (not `root`, `camera`, `weapon_socket`), pivot = 3D cursor at
world origin (critical — off-centre cursor = misplaced bones), then Symmetrize:
```python
import bpy
F.set_mode(arms, "EDIT"); bpy.context.scene.cursor.location = (0,0,0)
for eb in arms.data.edit_bones: eb.select = eb.select_head = eb.select_tail = eb.name.endswith("_L")
bpy.ops.armature.symmetrize(direction="NEGATIVE_X")   # source side: L bones at +X? pick the side they're on
```
Check `F.bone_report` — every `_L` has an `_R` twin, parents mirrored. (Choose `direction` so the
selected side is the source; if the L arm sits at -X use "NEGATIVE_X", at +X use "POSITIVE_X".)

## 3. Constraints (POSE mode, both sides) — course V11
```python
F.set_mode(arms, "POSE")
for s in "LR":
    F.setup_arm_ik(arms, s)                 # IK chain 2 -> hand_CTRL, pole -> pole_target, pole 180
    print(s, F.best_pole_angle(arms, s))    # course found 180 by trial; solver checks every 5 deg
    for f in F.FINGERS:
        F.setup_finger_chain(arms, f, s)    # _01 copies CTRL (world), _02/_03 add parent X rot (local)
```
What these do (course): hand ignores lower-arm rotation (Inherit Rotation OFF) and copies
`hand_CTRL`; upper arm copies `upper_arm_CTRL` location; each finger joint adds the previous joint's
X rotation, so rotating one finger CTRL on X curls the whole finger. Course fix: joint 02/03 use
**Local Space** both sides (Local-with-Parent over-bends).
Exaggerated finger bending is allowed (stylised poses) — no finger limits unless the user asks.

## 4. Locks (course V11)
| bone | lock |
|---|---|
| finger CTRLs | location + scale |
| hand_CTRL | scale |
| pole_target | rotation + scale |
| upper_arm_CTRL | scale |
| weapon_socket, camera | scale |
`F.lock(arms, bone, loc=True, scale=True)` etc.

## 5. Display — course V9 / V13, Blender 4.x Bone Collections
```python
ctrl_L = [b.name for b in arms.data.bones if b.name.endswith("_L") and ("CTRL" in b.name or "pole" in b.name)]
ctrl_R = [n[:-2] + "_R" for n in ctrl_L]
F.bone_collection(arms, "CTRL_L", ctrl_L, palette=F.RED)
F.bone_collection(arms, "CTRL_R", ctrl_R, palette=F.BLUE)
F.bone_collection(arms, "SOCKETS", ["weapon_socket", "camera", "prop_L", "prop_R"], palette=F.YELLOW)
deform = [b.name for b in arms.data.bones if b.use_deform and b.name not in ("weapon_socket","camera","prop_L","prop_R")]
F.bone_collection(arms, "DEF", deform, visible=False)        # root too: hidden while animating
F.clear_default_collection(arms)   # else everything stays visible through the default 'Bones' collection
```
Custom shapes (one shape object reused per type):
- pole targets → `rings` (easy to grab), scale ~5
- upper_arm_CTRL → cube ~3, hand_CTRL → cube fitted to the hand, slightly larger than the mesh
- finger CTRLs → small cube, **Scale to Bone Length OFF** (`bone_size=False`) so one value (~0.2) fits all;
  thumb a bit larger
- weapon_socket → `rings`, camera → `rings`, prop_L/R → `diamond`
Select overlapping bones from the outliner/by name, not by clicking. Then `F.hide_shapes()`,
`F.finish_display(arms)` (In Front off).

## 6. Test
Move each hand_CTRL (arm bends at the elbow, pole swings the elbow), rotate finger CTRLs on X
(curls), then `F.reset_pose(arms)`. Save + backup. Next: `fps-arms-skin`.

## Sources & alternatives
Row 2 in `../../knowledge/process-map.md`; original: `knowledge/sources/stenfors-fps-course.md` (V8–V11). For DRIVEN items the runtime IK (`knowledge/sources/lucky-godot46-ik.md`) does the hand work.
