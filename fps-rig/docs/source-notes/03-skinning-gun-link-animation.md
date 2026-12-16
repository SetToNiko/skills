# V13–20 notes

## V13: Skinning arms
- Object mode: select mesh, shift-select rig (active), Ctrl+P > With Empty Groups (not Automatic Weights — blocky low-poly needs rigid per-part assignment).
- Vertex groups are created only for Deform bones (why CTRL bones have Deform off). Remove groups `camera` and `root` (non-deforming).
- Mesh edit mode, vertex select, L to select linked part, select group, Assign: upper arm part -> upper_arm_L, lower arm -> lower_arm_L, hand -> hand_L. Fingers easier in face select + L: each segment -> finger_0N_L. Thumb too.
- Test in pose mode BEFORE doing other side. Found bug: thumb_02 copy-rotation space must be Local Space (not Local with Parent).
- Repeat for R side.
- Reset pose: Alt+A / A select all, W (pose context) > Clear Transforms (or Alt+G/R/S).
- Hide deform bones: pose mode, select all non-controller bones (deform bones + root), M > move to another bone layer (2.9x: last slot of first block). In 4.x: Bone Collections — put deform bones in `DEF` collection (hidden), controllers in `CTRL` collection (visible).
- Turn off In Front. Verify axes: RX = pitch (curl), etc. Pose-test for artifacts.
- Debug tip: if a mesh part doesn't move, in mesh edit mode select the vertex group and press "Select" — if nothing selects, it's unassigned -> assign. (Found thumb_03_L unassigned in V14.)

## V14: Import gun into arms scene + hand constraints
- Cursor to origin. File > Append > gun .blend > Object > gun mesh + gun_rig (custom shapes come along — keep them, rename `gun_cube_shape_01/02`, `gun_sphere_shape`, move to custom_bone_shapes collection).
- Keep gun_rig a SEPARATE armature from arms_rig (better for games: weapon switching/swapping). Limitations exist but generally fine.
- Move gun_rig object forward on Y ~1.5 (in front of player). No need to apply transform.
- Hands follow the gun (author's preference: more control, gun drives motion):
  - arms_rig pose: hand_CTRL_R: Child Of constraint, target gun_rig, bone gun_root, then Set Inverse (after setting subtarget; press Set Inverse again after choosing bone).
  - hand_CTRL_L: Child Of -> gun_rig bone `mag`, Set Inverse. (Left hand follows the magazine for mag-out/mag-in reloads.)
- Test: pose gun_root -> both hands follow; move mag -> left hand follows.
- NOTE for games: Child Of to a separate armature is Blender-only; must bake to export (see export skill).

## V15: Animation concepts
- Keyframes: I key; Actions = animations. Action Editor (Dope Sheet mode) for timing/spacing; Graph Editor for curves (essential polish).
- Auto Keying ON recommended (remember it's on).
- Interpolation: Bezier (default/spline), Linear (robotic, avoid), Constant/stepped (blocking).
- Workflows: blocking in stepped vs spline-first (author: spline-first); pose-to-pose vs straight ahead (mix).
- Curves: steep = fast, wide flat = hold/ease; bouncing-ball = pinch at contact (instant direction change).

## V16: Animation workspace
- Animation workspace tab. Layout: top-left Graph Editor, bottom-left Dope Sheet > Action Editor, timeline at bottom/top, bottom-right 3D viewport (posing), top-right 3D viewport looking through camera (Numpad 0), header hidden.
- Viewport shading: Cavity both; Z > Material Preview to see textures.
- Motion reference: 3x3 grid of small cubes in front of camera (duplicate with Ctrl-snap moves 10 units on X then Z), apply scale, collection `motion_reference`, made unselectable.
- Make meshes (arms, gun) unselectable; lock rig objects' transforms (Object props lock icons) so only bones get posed.

## V17: Reference & idle poses
- Frame 0. arms_rig pose mode, keyframe:
  - camera: Location+Rotation
  - upper_arm_CTRL_L/R: Location
  - pole_target_L/R: Location
  - hand_CTRL_L/R: Location+Rotation
  - finger CTRLs: Rotation
- Action named `FP_reference_pose` (T-pose rest). Enable Fake User (shield) or actions are lost on reopen. Save.
- gun_rig: gun_root Loc+Rot, slider Loc, mag Loc+Rot -> action `gun_ref_pose`, fake user.
- Idle pose: duplicate action (New/duplicate button) -> `FP_idle_pose`, fake user, Auto Key ON. gun: duplicate gun_ref_pose -> `gun_idle_pose`.
- Pose at frame 0 only (avoid stray keys). Judge ONLY through the FP camera view.
  - Gun in bottom-right of camera view; hand_CTRL_R on grip, fingers wrapped (RX on finger CTRLs), trigger finger along frame; upper_arm_CTRL lowered; pole targets moved down to fix elbow; left hand under/supporting.
- Two rigs = two actions per animation (FP_* for arms, gun_* for gun) with matching names.

## V18: Idle animation (gun_rig)
- Duplicate gun_idle_pose -> `gun_idle`. Range 1–60 (Output props). FPS = 30 (games; was 25).
- gun_root Z location: keys at 0, 30, 60 (duplicate key Shift+D in Action Editor); middle key lowered slightly (G Y in graph). Select all keys Shift+E > Make Cyclic (Cycles modifier) -> perfect loop.
- gun_root X rotation: same 3 keys, cyclic, middle down, ends up slightly; then offset the whole X-rot curve in time (G X) so rotation lags the bob (avoid synced curves = stiff). Scale amplitude down (S Y). Fake user.
- Graph nav: Ctrl+MMB drag zoom, Numpad . / Home frame.

## V19: Walk animation (gun_rig)
- Duplicate gun_idle_pose -> `gun_walk`, fake user. Range 1–24.
- gun_root X location: keys 0, 12, 24: frame 0/24 slightly right, 12 slightly left (side sway). Make Cyclic on all.
- Z location: keys every 6 frames (0, 6, 12, 18, 24): 6 and 18 bob UP (author preferred up-bounce; down also valid), overall shifted down slightly; offset Z curve in time a bit.
- X rotation: keys 0,6,12,18,24: 6/18 down, others up -> rotates with steps; offset ~1 frame.
- Keep only needed channels (delete unused keys). Optional extra polish: arms/fingers.

## V20: Fire animation
- gun_rig: duplicate gun_idle_pose -> `gun_fire`, fake user.
- gun_root Y loc: frame 1 slightly forward (anticipation, 1 frame), frame ~3 pushed back past rest + slightly down (recoil), idle keys copied to ~frame 10 (settle). Polish in Graph Editor: overshoot forward before settle, bounciness at end.
- Z loc: up then down, small bounce at end; Z keys extend a bit past the others (delay).
- slider Y loc: back at frame ~2–3, hold open 2–3 frames (visible in game), closed again ~frame 5–6. Delete unneeded rot/scale keys on slider.
- X rotation: slight dip down first, then muzzle climbs (rotate back/up) at slide full-back, extra key (Ctrl+LMB on curve) where slide snaps forward -> rotates down; add small rotation shake.
- Y rotation: small roll at the recoil peak. Z rotation: small yaw, try both directions; little extra wiggle at end.
- Principle: OFFSET keys across channels (don't end all on same frame) -> fluid, not stiff.
- Arms: FP rig duplicate FP_idle_pose -> `FP_fire`. index_CTRL_R (trigger finger): rest key at f2, pressed (RX) f3, hold 2 frames, back to rest ~f8.
- Camera bone X rotation on FP_fire: 3 keys, small dip around muzzle flash (~f4), quick, scaled small (avoid motion sickness), extra overshoot key at end; time with muzzle flash. Camera shake can alternatively be code-side in engine.
- Take breaks; avoid over-viewing.

## User decisions (chat)
- Output targets: Godot + Unity. Export skill bakes constraints (IK, finger chain, Child Of to gun_rig) with visual keying on a COPY, exports deform bones only.
- Mag variants: one reload drives all variants. Animate the `mag` bone; export mag mesh separately; every variant's origin at the seat point; engine attaches variant mesh to mag bone (Godot BoneAttachment3D / Unity child of bone). Optional per-variant `mag_grip` empty for engine-side hand IK correction. Separate reloads only for very different grips (drum/extended) or handling.
- After all videos: do a LIMITATIONS PASS (what breaks when using the skills for a variety of animations/weapons) before finalizing.
