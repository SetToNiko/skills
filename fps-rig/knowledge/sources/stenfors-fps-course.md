# Source: David Stenfors — Blender FPS Rigging & Animation (YouTube playlist PLn8ROcXT8fZgjdv4w6FczF8ziXkavUxdu)

Scope: Blender rigging (gun + low-poly arms), controller bones, IK, finger chains, skinning, FP camera, keyframed idle/walk/fire/reload, FBX export. Blender 2.9-era UI. Per-video notes below (V1–V24; Unreal/Unity import dropped — Godot-only project).


## V1–3: intro / course layout / install Blender
- Course: rig weapon -> rig arms -> animate (idle, walk, fire, reload). For game dev + rendering.
- Sections: 2 = rig & skin gun; 3 = rig & skin arms (armature, controller bones, custom bone shapes, skin, import gun into arms scene); 4 = animation (workspace setup, idle/walk/fire/...).

## V4: Rigging & skinning concepts
- Armature = object containing bones. Built-in Rigify-style presets exist but NOT used; build custom rigs from single bones.
- Build chains by extruding bones (E) -> automatic hierarchy.
- Skinning: manual vertex groups (assign selected verts to a bone's group). Automatic weights only for high-poly organic meshes. Low-poly/blocky -> manual rigid assignment "just works".

## V5: Rigging & skinning the gun
1. Model prep: select gun, Object props: location 0, rotation 0, scale 1. Ctrl+A > All Transforms if needed. Shift+S > Cursor to World Origin.
2. Shift+A > Armature (at 3D cursor). Numpad 3 side view, Tab edit mode.
3. Armature Object Data > Viewport Display: enable Names, Axes, In Front.
4. Root bone: rotate R -90 so it points forward (+Y). Scale down, place roughly at the grip/body area (gives nice rotation pivot). Set Roll = 0 so Z up, X left/right, Y forward. Name `gun_root`.
5. Shift+D duplicate root -> `slider` (slide). Duplicate root -> `mag`, rotate/align so bone direction = mag eject direction (bone axis along insertion path).
6. Pivot = bone HEAD (tail end is not pivot). Place head where rotation should happen.
7. Rename armature `gun_rig`.
8. Parent: edit mode, select slider + mag, then root last (active), Ctrl+P > Keep Offset. Verify in Bone > Relations and outliner.
9. Skin: select mesh, shift-select rig (rig active), Ctrl+P > Armature Deform With Empty Groups -> vertex groups per bone created, empty.
10. Mesh edit mode, vertex select; for each group select verts (L = select linked under cursor) and Assign. slider parts -> slider; mag parts -> mag; everything else -> gun_root. Every vertex must be in a group.
11. Test in pose mode.
12. Constraint on slider: Bone Constraints > Limit Location, check all min/max X/Y/Z, Owner Space = Local Space, then Y min = -0.15, Y max = 0 (slide only travels backward along -Y). (Gotcha: set MIN negative, not max.)

## V6: Finishing the gun rig
- Lock scale (padlock on Scale XYZ in Bone props, pose) for every bone.
- Turn off Names/Axes/In Front.
- Custom bone shapes: object mode, create 2 cubes + 1 UV sphere, scale down, Ctrl+A apply Scale. Names: `cube_shape_01`, `cube_shape_02`, `sphere_shape`. M > new collection `bone_shapes`.
- Sphere: edit mode, edge select, keep a few rings (alt+shift loop select to deselect center loops), delete rest (X > Edges) -> "atom" look.
- Shift+Z wireframe. Pose mode, Bone > Viewport Display > Custom Object.
  - gun_root -> sphere shape, scale ~10.
  - slider -> cube_shape_01, enable Wireframe display, scale up; edit the shape mesh (SX, SY) to hug the slide (updates live).
  - mag -> cube_shape_02, same fitting.
- Hide `bone_shapes` collection (keep in scene).

## V7: Arms armature
- Open arms model, verify centered/applied. Cursor at origin. Shift+A Armature -> `root` bone (engines like Unreal require root; good practice). Armature name `arms_rig`. Names/Axes/In Front on.
- Duplicate root, rotate 90, scale -> `upper_arm_L`. Extrude (E) -> `lower_arm_L`, extrude -> `hand_L`.
- Precise placement for blocky low-poly: on mesh select joint face, Shift+S Cursor to Selected; on bone select head/tail, Shift+S Selection to Cursor. Repeat per joint. (Realistic meshes: place by anatomical judgment instead.)
- Roll = 0 so Z up.
- Elbow: pull lower_arm/upper_arm joint slightly back (pre-bend) so IK bends the correct way.
- Fingers: duplicate hand, scale down -> `index_finger_01_L`, extrude `_02_L`, `_03_L`; align each joint to face centers. Duplicate chain -> middle_finger, ring_finger, little_finger, thumb (01–03, _L).
- Parenting: upper_arm_L parent = root (Bone > Relations). Each finger _01 parent = hand_L (were wrongly on lower arm). Everything under root.
- Check spelling of names. Test in pose mode.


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


## V21: Reload animation
- Duplicate gun_idle_pose -> `gun_reload`; FP_idle_pose -> `FP_reload`. Fake user both. Range extended to ~100 while working.
- Block main poses first (pose-to-pose here): idle -> mag-out pose (~f6: gun raised/tilted toward camera, kept to the SIDE, never covering screen center/crosshair) -> mag removed -> mag hidden below camera frustum -> mag-in pose (varied from mag-out pose, slight extra rotation) -> mag inserted -> back to idle.
- Mag: copy rest mag keys up to mag-out pose (stays seated), then pull mag along its bone axis, then drop it just below camera view (off-screen trick: same mag reused = "new mag"). Hold off-screen for a delay (sells grabbing a new mag). Note mag is child of gun_root, so gun motion moves the mag too.
- Mag insert: approach to just below the well, slight rotation, HOLD 1–2 frames ("stuck"), then snap in over 1–2 frames using rest keys. Hide arms (outliner) to check clipping.
- Gun reacts: on mag out, gun dips down (Z) + small rotation, rotation keys offset +1 frame after location; on insert (one frame after seat, ~f33), gun bumps UP, rotation offset 1 frame.
- Gun returns to idle by copying the idle keys to the end.
- Hands (FP_reload): left hand (child of mag) rotated into grabbing grip on mag-out; palm-push pose on mag-in, fingers fairly closed; thumb keys offset later. Return to idle at end, delayed (copy the push pose later before the idle keys).
- Polish in Graph Editor: offset channels so they don't arrive simultaneously; delete redundant keys; Ctrl+LMB to add keys; hold-then-snap rotation for force on mag-out and mag-in; small "settle wiggle" at end on several channels (Y loc forward-then-back, Z, rot); avoid perfectly flat segments (stiff) except right before sharp moves; retime sections by selecting keys and S X (1.2) from playhead; quaternion channels may appear (Y quaternion) on gun_root.
- Trigger finger (index_CTRL_R) lifts off trigger at start, back at end (1-frame clipping ok).
- Avoid thumb clipping through hand by keying it out of the way.
- Camera bone X rotation: 2 small fast shakes — at mag-out (down, 1 frame in, ~3 frames back, small wiggle) and at mag-insert (copy/paste, invert with S Y -1). Fast shakes feel better in game. Alternative: slow camera look toward the weapon.
- Base set for an FPS: idle, walk, fire, reload. Extensions: run, jump, inspect.

## V22: wrap-up (no content). Next steps: render or export to engine.

## V23: Export (FBX) — author's real process
- MISTAKE FIX: animations should start on FRAME 1, not 0. Select all keys on both rigs, G X 1. Set scene end = last key across both rigs (e.g. 71).
- Arms export: select arms mesh + arms_rig; File > Export > FBX:
  - Limit to Selected Objects; Object types Armature + Mesh
  - Geometry > Smoothing = Edge (flat low-poly)
  - Armature: Only Deform Bones ON; Add Leaf Bones OFF
  - Bake Animation: NLA Strips OFF, All Actions OFF (exports only active action); Simplify = 0 (keep shakes)
  - Name `SK_FP_arms` (SK = skeletal mesh).
  - The FBX exporter's Bake Animation SAMPLES the evaluated pose each frame, so constraints (IK, finger chain, Child Of to gun) are baked automatically for the ACTIVE action pair. Camera bone deform -> exported.
- Gun export: put gun mesh + gun_rig in collection `gun`, save. New scene, delete defaults, File > Link > that .blend > Collection > gun. Outliner > ID Data > Make Library Override - Hierarchy (editable; edits in main file propagate).
  - Action Editor on gun_rig; make action editable. Frame 1: MUTE gun_root channels (only mag/slider stay animated), pose mode Alt+G on gun_root, object mode zero Y location -> gun centered at origin.
  - Scene FPS 30, same end frame. Same FBX settings -> `SK_gun`.
  - Rationale: in engine the gun is attached to hand_R, so gun_root's world motion is already carried by the arms' hand animation; the gun file only carries relative slide/mag motion.

## V24: Unity import (2020.3, built-in RP)
- Drag FBXs + texture into folder. Animation tab: rename clip (`A_FP_reload`, `A_FP_gun_reload`), uncheck Resample Curves, Anim Compression Off.
- Material `M_base` with texture in Albedo; assign on model import Materials tab.
- Drag arms into scene; under rig find `camera` bone, add Camera child: rotation X 90 to face forward, Near clip 0.01, FOV 80–85.
- Animator Controller `AC_arms` with reload state, Loop Time on (for preview); Animator component on arms. Duplicate -> `AC_gun`.
- Gun attach: under `hand_R` bone create empty `location_gun`; gun as child; scale 0.01 (Blender->Unity scale mismatch — better fixed at export: FBX Apply Scalings = "FBX Units Scale"/"FBX All" + Apply Transform, or set scene unit scale before animating); position/rotate gun in hand by eye (orthographic).
  - Weakness: manual hand offset; should match Blender exactly. Better: export a socket/attachment transform (deform bone `weapon_socket` or empty) whose rest = gun_root rest relative to hand_R.
- Both animators play synced (same length, start at same time).
- V25 presumably Unreal import (not needed: targets Godot + Unity).

