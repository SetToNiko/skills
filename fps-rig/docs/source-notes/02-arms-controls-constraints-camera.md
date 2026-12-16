# V8–12 notes

## V8: Controller bones (left side)
- Controller bones = what the animator moves; deform bones hidden while animating. Controllers are Blender-only and NOT exported; only deform skeleton is exported.
- Edit mode:
  - Duplicate upper_arm_L -> `upper_arm_CTRL_L`, parent root, Deform OFF.
  - No lower-arm controller; instead IK pole target: from upper_arm, extrude E+Y, then extrude up on Z (side view) -> keep the vertical bone, name `pole_target_L`, parent = root, delete the intermediate bone, Deform OFF. Pole sits behind/above elbow.
  - Duplicate hand_L -> `hand_CTRL_L`, parent root, Deform OFF. (This is the IK target.)
  - Duplicate first joint of each finger -> `thumb_CTRL_L`, `index_CTRL_L`, `middle_CTRL_L`, `ring_CTRL_L`, `little_CTRL_L`; parent stays hand_L (follow hand); Deform OFF.
- Bone colors: Pose mode, Object Data > Bone Groups (Blender 2.9x; in 4.x use Bone Collections + per-bone Color palette), new group `controller_bones_L`, red theme, assign all L controllers.

## V9: Custom bone shapes (arms)
- Cursor to origin (Shift+S > 1). Create UV sphere + 3 cubes; apply scale. Sphere -> trimmed "atom" rings.
- Names: `sphere_shape`, `cube_shape_01..03`. M > new collection `custom_bone_shapes`.
- Assignments (Bone > Viewport Display > Custom Object, Wireframe on):
  - pole_target_L -> sphere_shape, scale ~5 (spheres for pole targets: easy to select).
  - upper_arm_CTRL_L -> cube_shape_01, scale ~3.
  - hand_CTRL_L -> cube_shape_02, scale ~4; edit the cube mesh to wrap the hand, slightly larger than mesh for easy selection.
  - finger CTRLs -> cube_shape_03; turn OFF "Scale to Bone Length" so a single uniform scale works; ~0.2 (thumb ~0.25).
- Select overlapping bones via outliner. Hide shapes collection after.

## V10: Mirroring
- Object mode select rig, edit mode, A select all, deselect root.
- Cursor at world origin (critical). Pivot point = 3D Cursor.
- W (Armature context menu) > Symmetrize. Auto-renames _L -> _R (naming convention must end with _L/.L).
- Check hierarchy. Pivot back to Median Point. Turn off names/axes.
- Pose mode: bone group `controller_bones_R`, blue; assign R controllers. (L red, R blue.)
- NOTE: constraints get added AFTER mirroring in the course (they do right side manually). Alternative: add constraints to L first then Symmetrize also mirrors constraints with renamed targets (Blender does mirror constraint subtargets on symmetrize) — agent can do L constraints then symmetrize, or script both.

## V11: Constraints
- Pose mode. lower_arm_L: Bone Constraint > Inverse Kinematics: Target = arms_rig, Bone = hand_CTRL_L, Pole Target = arms_rig / pole_target_L, Chain Length = 2, Pole Angle = 180° (check thumb orientation; adjust ±90/180 until arm not twisted).
- upper_arm_L: Copy Location -> upper_arm_CTRL_L (not copy transforms).
- hand_L: Bone > Relations: Inherit Rotation OFF; Copy Rotation -> hand_CTRL_L (world space).
- Finger curl chain, per finger:
  - _01: Copy Rotation target finger CTRL (World/World, Replace).
  - _02: Copy Rotation target finger _01, X axis only, Mix = Add, space Local Space (thumb used Local with Parent; index onward Local Space works).
  - _03: Copy Rotation target finger _02, X only, Add, Local Space (Local with Parent over-bends).
  - Result: rotating controller on X curls whole finger.
- Locks: finger CTRLs: lock location + scale. hand_CTRL: lock scale. pole_target: lock rotation + scale. upper_arm_CTRL: lock scale. (Click-drag across lock icons.)
- Repeat for R side. No limit constraints on fingers (exaggerated bend allowed for stylized poses — optional).
- Save + backups.

## V12: First-person camera
- Object mode, cursor at origin, Shift+A Camera. Alt+R clear rotation, then rotation = (90, 0, 180) so it looks forward (+Y).
- Camera data: Lens Unit = Field of View, ~90–95°.
- Rig edit mode: Shift+A new bone; tail Z = head Z (flat, pointing forward), length ~1; parent root; Deform ON (so it exports); name `camera`.
- Camera object: rename `FP_camera`; Object Constraint Child Of -> target arms_rig, bone `camera`. (Set Inverse not mentioned; camera at origin so fine.)
- camera bone custom shape -> sphere_shape. Lock scale.
- Make FP_camera unselectable (outliner selectability filter); parent object to rig for organization.
- Camera not exported; in engine attach game camera to `camera` bone.
- Numpad 0 to look through camera; add reference cubes in scene for environment sense (covered later).
