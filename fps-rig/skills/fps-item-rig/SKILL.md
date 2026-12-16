---
name: fps-item-rig
description: Rig a first-person item (any firearm, melee weapon, throwable, utility item or consumable) in Blender via Blender MCP — item_root + one bone per moving part from the archetype catalog, limit constraints, grip/sight helper markers, rigid skinning, custom bone shapes and locks. Use after fps-setup, once per item.
---

# fps-item-rig — the item's own armature

Generalises course V5–V6 (pistol: root / slide / mag) to every archetype in
`references/archetypes.md`. Read the row for this item before building. Requires fpslib.

## 0. Plan the parts (show the user before building)
From the archetype row + the reference images, list for each moving part:
`name | motion (slide/hinge/spin/detach/hide) | pivot location | axis | travel/angle range`,
plus the IK target bones (`ik_grip_R`, `ik_grip_L`, `ik_sight`, `ik_<part>_grip`) — exported, so
the Godot runtime IK can aim the hands at them. Ask the user to confirm
anything ambiguous (e.g. "does the bolt rotate before sliding?").
If parts are one mesh, check `F.parts_report(mesh)` — separate islands make rigid skinning trivial.
If a moving part is fused to the body (not a loose island), ask the user (or the PSX agent) to split it;
don't try to cut geometry blind.

## 1. Prep (course V5)
- Item mesh centred at its natural pivot for holding (grip area) — origin at world origin while rigging,
  location/rotation 0, scale 1 applied, muzzle/front along -Y. `F.apply_transforms(mesh)`.
- Cursor at origin.

## 2. Bones
```python
import fpslib as F, bpy
rig = F.new_armature("pistol_rig"); F.set_mode(rig, "EDIT")
# item_root: course places it around the grip/body -> good rotation pivot. Points forward (-Y), Z up.
F.add_bone(rig, "item_root", head=(0,0,0), tail=(0,-0.08,0), deform=True, align_z=(0,0,1))
F.add_bone(rig, "slide", head=(0,-0.02,0.03), tail=(0,-0.10,0.03), parent="item_root", align_z=(0,0,1))
F.add_bone(rig, "mag", head=(0,0.01,-0.02), tail=(0,0.02,-0.09), parent="item_root", align_z=(0,1,0))
# IK target bones: Deform ON (exported to Godot), never weighted. Rough placement now;
# fps-item-link snaps ik_grip_* to the posed hands so orientation matches exactly.
F.add_bone(rig, "ik_grip_R", head=(0,0.02,-0.03), tail=(0,-0.02,-0.03), parent="item_root")
F.add_bone(rig, "ik_grip_L", ..., parent="item_root")                # support grip (handguard/under the gun)
F.add_bone(rig, "ik_mag_grip", ..., parent="mag")                     # where L grabs the mag (reloads)
F.add_bone(rig, "ik_sight", head=(0,0.06,0.045), tail=(0,-0.02,0.045), parent="item_root", align_z=(0,0,1))
#   ik_sight: head at the rear sight / optic centre, pointing forward, Z up (runtime ADS uses its axes)
F.set_mode(rig, "POSE"); F.set_rotation_mode(rig, "XYZ"); print(F.bone_report(rig))
```
Rules from the course that generalise:
- **Pivot = bone head.** Put the head exactly where the part rotates (hinge pin, cap centre, tab rivet).
- **Bone axis = motion direction** for slide/detach parts (course: mag bone aligned so moving it
  along its axis pulls the mag straight out). Use face centres / part bounds from `F.parts_report`
  and `F.nearest_face_center` to place heads precisely.
- **Roll** so Z is up (course: roll 0 → Z up, Y along bone). Use `align_z`.
- Every part bone parents to `item_root` (or to the part it rides on — cylinder on crane, bolt_slide on
  bolt_rot). Course: select children, then root, Ctrl+P > Keep Offset — `parent=` does the same.
- Names: lowercase part names, no side suffix unless the part really is paired (`flap_L/R`).
- Detachable parts that leave the screen are REUSED (course trick: the same mag drops below the
  camera and comes back as the "new" one). Only add `<part>_spare` bones if both must be visible at once.

## 3. Constraints (course V5: slide Limit Location, local space, Y −0.15..0)
```python
F.limit_slide(rig, "slide", "Y", lo=0.0, hi=0.035)     # sign depends on bone direction: TEST it
F.limit_hinge(rig, "dust_cover", "X", 0, 100)
```
Test each limit by posing past the range and reading back the evaluated location/rotation.
Course gotcha: the travel sign is easy to get backwards — set min negative / max 0 (or vice-versa)
according to where the bone points, then verify. Detach parts get no limits.

## 4. Skin (course V5 + V13 method: manual rigid groups)
```python
mesh = F.obj("pistol_mesh")
print(F.parts_report(mesh))                        # islands with centres
r = F.rigid_skin(mesh, rig, mode="parts",
                 part_overrides={3: "item_root"})       # ik_* bones are skipped automatically
print(r, F.skin_report(mesh))                      # every vertex in exactly one deform group
```
Everything that doesn't move goes to `item_root`. Re-check `skin_report`: `n_unweighted` must be 0,
`n_multi` 0. Course debug tip: if a part doesn't follow, select its vertex group — empty means unassigned.

## 5. Display (course V6)
- Lock scale on every bone except **hide** parts (they animate scale to 0): `F.lock(rig, b, scale=True)`; lock rotation on slide parts, lock location on
  hinge/spin parts (only the useful channel stays free).
- Custom shapes: `item_root` → `F.make_shape("rings","shape_item_root")` scale ~10×bone,
  parts → cube shapes fitted to the part (edit the shape mesh to hug it; wireframe on),
  ik_* bones → `diamond`, small. One shape object per distinct fit: `shape_<item>_<part>`.
- `F.bone_collection(rig, "PARTS", parts, palette=F.YELLOW)`, `F.bone_collection(rig, "IK", ik_bones, visible=False)`, then `F.clear_default_collection(rig)`.
- `F.finish_display(rig)`; `F.hide_shapes()`.

## 6. Verify & report
Pose every part through its range, render a quick check (`F.render_fp_preview` needs the camera —
before arms exist use the viewport screenshot tool), reset (`F.reset_pose(rig)`), save.
Report: bones table (`F.bone_report`), limits, skin report. Next: `fps-item-link` (after arms exist).

## Mag/part variants (user decision)
One animation drives every variant of a detachable part: the engine swaps the mesh attached to the
part. So: **variant meshes share the part's origin at the seat point** (top of the mag where it
locks in), and export each variant mesh separately. Long/odd variants (drum, extended) carry their own
`ik_<part>_grip` placement; the Godot runtime IK re-aims the hand at it (fps-godot-runtime); very different handling = own clip.

## Sources & alternatives
Row 4 in `../../knowledge/process-map.md`; original: `knowledge/sources/stenfors-fps-course.md` (V5–V6).
