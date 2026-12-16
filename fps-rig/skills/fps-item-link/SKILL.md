---
name: fps-item-link
description: Connect an item rig to the FPS arms in Blender via Blender MCP — append the item, parent it to the weapon_socket bone, set up multi-target hand constraints (Child Of with no-pop switching), and ADS sight alignment for firearms. Use after fps-item-rig and fps-scene-setup, once per item.
---

# fps-item-link — socket, hand targets, ADS

Course V14 put the gun on its own rig, Child-Of'd the right hand to `gun_root` and the left hand to
`mag`, and later attached the gun to `hand_R` in the engine by eye. The pack keeps the separate item rig
(weapon switching!) but changes the anchor: **the item rides `arms_rig/weapon_socket`**, and hands
follow the item. That makes throws, hand-offs, left-hand items and exact engine placement work.
Requires fpslib.

**One .blend per item bundle** (arms + one item): the hand constraints target that item's bones.
Keep a master `<arms asset dir>/fps/arms_master.blend` and append (or link + library override) `arms_rig`/`arms_mesh` into
each item file; rig changes to the master must then be re-appended — so finish the arms first.

## 1. Bring the item in (course V14)
Cursor at origin. If the item lives in another .blend: File > Append > Object > `<item>_rig` +
`<item>_mesh` (its custom shapes come along: rename `shape_<item>_*`, move into `custom_bone_shapes`).

## 2. Place it for the idle hold, then parent to the socket
1. Move the **item rig object** so it sits where the right hand will hold it in the idle pose, judged
   through the FP camera (bottom-right of view, never covering the crosshair at screen centre).
2. Snap the socket to it (EDIT mode on arms_rig): `weapon_socket` head = item_root head (world),
   pointing forward (-Y), roll 0.
3. `F.parent_item_to_socket(item_rig, arms)` — keeps the placement, item now follows the socket.
4. `F.lock_for_animation(..., rig_names=["arms_rig", "<item>_rig"])` again (item object locked).

## 3. Hands follow the item
Create every target a hand will ever need now (see the archetype's L-hand targets):
```python
import fpslib as F; arms, it = F.obj("arms_rig"), F.obj("pistol_rig")
F.set_mode(arms, "POSE")
# right hand: on the item grip; 'free' lets it leave (throws, hand-offs)
F.child_of(arms, "hand_CTRL_R", arms, "weapon_socket", "follow_item", 1.0)
F.child_of(arms, "hand_CTRL_R", arms, "root", "free", 0.0)
# left hand: support grip, the part it handles, free
F.child_of(arms, "hand_CTRL_L", it, "ik_grip_L", "follow_grip", 1.0)
F.child_of(arms, "hand_CTRL_L", it, "mag", "follow_mag", 0.0)
F.child_of(arms, "hand_CTRL_L", arms, "root", "free", 0.0)
```
Then pose the hands onto the item (course V14: rough holding pose), and **snap the exported IK
grips to the posed hands** so Godot's IK + CopyTransform reproduce this exact grip:
```python
F.snap_marker_to_bone(it, "ik_grip_R", arms, "hand_R", parent="item_root")
F.snap_marker_to_bone(it, "ik_grip_L", arms, "hand_L", parent="item_root")
F.add_pole_bones(arms)          # exported ik_pole_L/R following the Blender pole targets
```
Redo the snap whenever the hold changes (it defines where the runtime puts the hands). For
`ik_<part>_grip` bones, pose the hand on that part once and snap with `parent=<part>`. Test: move `weapon_socket` →
both hands follow; move `mag` → left hand follows when `follow_mag` is active.
- Exactly one Child Of per hand at influence 1 at any time.
- Switch during an animation with `F.switch_parent(arms, "hand_CTRL_L", "follow_mag", frame)` — it keys
  constant influences and compensates so the hand doesn't pop (check the returned offset ≈ 0).
- Dependency note: arms → item (object parent) → arms hand (Child Of) is fine in Blender because the
  socket doesn't depend on the hands. If you see one-frame lag/jitter, a hand target is (indirectly)
  driving the socket — remove that loop.
- Held props (spare mag, shell, pin, chip): the engine attaches them to `prop_L/prop_R`; in Blender
  pose them with a placeholder mesh parented to the prop bone (hidden from export) if needed.

## 4. ADS (firearms with sights)
After `fps-poses` exists you'll create the ADS pose; the alignment is numeric, not by eye:
```python
print(F.align_sight(arms, it, "ik_sight", distance=0.12, frame=1))
# -> sight_in_camera ≈ (0, 0, -0.12): sight dead-centre on the view axis
```
`distance` = how far in front of the camera the rear sight/optic sits (0.08–0.18 m; ask the user).
Optics: put `ik_sight` at the optic's lens centre. The Godot runtime does ADS live with the same
bone (`FpRig.ads_distance`), so a baked ADS pose is optional when the runtime layer is used. Attachments that change sight height need their
own `ik_sight` placement (note it in the brief).

## 5. Report
Constraint list per hand, socket placement, a preview still through the camera. Save + backup.
Next: `fps-poses`.

## Sources & alternatives
Rows 5–6 in `../../knowledge/process-map.md`; originals: `knowledge/sources/stenfors-fps-course.md` (V14), `knowledge/sources/lucky-godot46-ik.md` (runtime IK targets), `knowledge/sources/rosen-indie-procedural.md` (prefer authored grip extremes over IK where visible).
