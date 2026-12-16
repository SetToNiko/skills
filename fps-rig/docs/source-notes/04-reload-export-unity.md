# V21–24 notes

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

## Limitations pass — decisions
- v1 archetypes: firearms (all kinds), melee, throwables, utility items, CONSUMABLES (chip bags, bottles, soda cans, canned food, chocolate/granola bars).
- Architecture: weapon_socket deform bone in arms rig carries item motion; item attaches to socket in engine; hands follow item via switchable targets (+snap tool); prop_L/prop_R bones; events manifest for show/hide.
- Arms: low-poly only (used with the PSX asset skill/agent — items will often come from that pipeline). Rigid assignment; works for segmented or continuous low-poly (joint rings split by bone).
- Targets: Blender 4.x (Bone Collections), Godot (.glb, single AnimationPlayer driving both rigs, -loop suffix) + Unity (FBX, Generic, scale at export, no compression). Frame start 1, 30 fps.
- Animation feel: agent blocks + renders FP-camera previews; user reviews.
