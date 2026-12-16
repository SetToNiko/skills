# FPS pack conventions (shared by every fps-* skill)

## Units, axes, time
- Metres, scale 1, all transforms applied before rigging.
- Forward **-Y**, up **+Z**. FP camera at origin region looking down -Y (rotation 90°, 0°, 180°).
- Author at **30 fps**, every action starts at **frame 1** (course V23 fix). Export samples at
  60/s by default (stretch + bake on the export copy).
- No stepped/constant keys in finished clips (blocking only). Constraint-influence switches are the
  exception (they get baked away).

## Objects
| Object | Name |
|---|---|
| Arms mesh / armature | `arms_mesh` / `arms_rig` |
| Item mesh(es) / armature | `<item>_mesh` (`<item>_<part>_mesh`) / `<item>_rig` |
| FP camera (Blender only, never exported) | `FP_camera` |
| Custom bone shapes | collection `custom_bone_shapes` |
| Motion reference cubes | collection `motion_reference` |

`<item>` is lowercase snake_case: `pistol`, `pump_shotgun`, `soda_can`, `frag_grenade`.

## arms_rig bones
Deform (exported): `root`, `camera`, `weapon_socket`, `prop_L`, `prop_R`, optional `clavicle_L/R`,
`upper_arm_L/R`, `lower_arm_L/R`, `hand_L/R`, `<finger>_01..03_L/R` for
thumb, index_finger, middle_finger, ring_finger, little_finger.

Controllers (Deform OFF, Blender only): `upper_arm_CTRL_L/R`, `pole_target_L/R`, `hand_CTRL_L/R`,
`thumb_CTRL_L/R`, `index_CTRL_L/R`, `middle_CTRL_L/R`, `ring_CTRL_L/R`, `little_CTRL_L/R`.

Hierarchy: `root` > everything. `weapon_socket`, `camera`, all `*_CTRL` arm/hand controllers and
pole targets are children of `root`; finger CTRLs are children of `hand_<side>`; `prop_<side>` is a
child of `hand_<side>`.

Bone Collections: `DEF` (hidden while animating), `CTRL_L` (red THEME01), `CTRL_R` (blue THEME04),
`SOCKETS` (yellow THEME09: weapon_socket, camera, prop_L/R).

## item rig bones
`item_root` (deform, at the item origin, no world animation — the socket carries the item) plus one
bone per moving part named after the part (`slide`, `mag`, `bolt`, `pump`, `tab`, `cap`, `pin`…).
Helper markers (Deform OFF): `grip_R`, `grip_L` (support hand), `sight_point` (firearms with ADS),
`mag_seat` / `<part>_grip` (where a hand grabs a part). Bone pivot = **head**.

## Actions / clips
- Pair per clip: arms action `FP_<item>_<clip>` + item action `<item>_<clip>`. Same start frame.
- Clip names: lowercase; looping clips END WITH `_loop` (`idle_loop`, `walk_loop`, `sprint_loop`).
- Reference + base poses: `FP_<item>_ref_pose` / `<item>_ref_pose`, `FP_<item>_idle_pose` / `<item>_idle_pose`.
- Fake user ON for every action (course: the "shield").
- Gameplay events: pose markers named `evt:<name>` on either action of the pair
  (`evt:fire`, `evt:mag_detach`, `evt:mag_attach`, `evt:release`, `evt:hit_start`, `evt:consume`…).

## Engine attach model
The item armature is bone-parented to `arms_rig/weapon_socket`, and exporters keep that relationship:
- Godot: one `<item>_fp.glb` per item (arms + item + every clip, one AnimationPlayer drives both
  skeletons; the item node lands under a BoneAttachment3D automatically).
- Unity: `SK_FP_<item>.fbx` + `SK_FP_<item>@<clip>.fbx` (one Animator drives both skeletons).
Extra hand-held props (spare mag, shell, pin, wrapper) are attached in engine to `prop_L` / `prop_R`
and shown/hidden from events.
