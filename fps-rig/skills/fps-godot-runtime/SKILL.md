---
name: fps-godot-runtime
description: Set up the Godot 4.6 runtime layer for an exported FPS bundle — fps_anim addon, spring-blended hold poses (FpPoseModifier3D), interruptible stage sequences with random variants, FpSocketModifier3D + FpRig procedural sway/bob/impacts/recoil/landing/ADS (second-order dynamics), TwoBoneIK3D + CopyTransformModifier3D hands (CORRECT or DRIVEN), SpringBoneSimulator3D softness, and Performance monitors. Use after fps-export-godot.
---

# fps-godot-runtime — IK + procedural layer in Godot 4.6

Sources (one file each in `../../knowledge/sources/`): Lucky's Godot 4.6 IK walkthrough,
t3ssel8r's second-order dynamics, Rosen's indie procedural animation (hybrid: poses + springs +
stages). Godot only. Process-map rows 6–9, 12, 14, 17, 19.

**Hybrid layers, bottom to top:** AnimationPlayer (stage clips) → FpPoseModifier3D (hold poses,
faded out while a stage plays) → FpSocketModifier3D (sway / bob / impacts / recoil / landing / ADS on
`weapon_socket`, IK markers) → TwoBoneIK3D + CopyTransformModifier3D (hands onto `ik_grip_*`) →
SpringBoneSimulator3D (per-bone softness).

**Mode C (per item, `FpRig.ik_mode`)**
- `CORRECT` (default): baked clips drive the arms; IK (influence ≈1) re-solves the hands onto the
  item's `ik_grip_*` bones so procedural motion, mag variants and blend differences never detach them.
  Clips release/switch hands with events.
- `DRIVEN` (video 1's FP demo): only the item is animated; arms are always IK-solved to item bones.
  Fast to author; best for consumables/utility items and prototyping.

## 1. Install (once per project)
Copy `addon/fps_anim/` → `res://addons/fps_anim/` (second_order_dynamics.gd, fp_pose_modifier_3d.gd,
fp_socket_modifier_3d.gd, fp_rig.gd, fp_presets.json, fps_post_import.gd, fps_event_relay.gd, fp_mechanism.gd,
fp_mechanism_def.gd, mechanisms/, tests/). No editor plugin needed: the classes register via `class_name`. Run
`godot --headless --import` once after the copy so the new class names register. Checked on Godot 4.7.2 (eval
fps_glock G1): every addon script parses.

Firearm parts (slide, barrel, hammer, cylinder, bolt, triggers) are moved by `FpMechanism` from a JSON definition,
never keyed: skill **fps-rig:fps-mechanism**. Add an `FpMechanism` node next to FpRig, set `definition_path`, call
`bind_from_extras(item_root)` (nodes with the glTF extra `psx_part`), and drive it from the player
(`pull_trigger()`, `set_input("slide_release", true)`, `hold_part("slide", x)` while a clip's hand holds the slide).
Feed its `fired` sample (`recoil_impulse`, `hand`) into `rig.add_recoil(...)`.

## 2. Build the bundle scene (once per item) — what Lucky shows in the inspector
First add **FpRig** (Node) under the bundle root with its four Marker3D children (below), so the IK
settings have something to point at.
Instance `<item>_fp.glb` → right-click → **Editable Children** (or Make Local) to reach the skeletons.
Under the arms **Skeleton3D**, add children IN THIS ORDER (modifiers run in child order):
0. **FpPoseModifier3D** (animation_player = the bundle's AnimationPlayer, item_name).
1. **FpSocketModifier3D** (socket_bone `weapon_socket`, camera_bone `camera`).
2. **TwoBoneIK3D** `IK_L` → Settings → add element: target = `FpRig/IK_Target_L`,
   pole = `FpRig/IK_Pole_L`, root `upper_arm_L`, middle `lower_arm_L`, end `hand_L`.
3. **TwoBoneIK3D** `IK_R` (same with `_R`).
4. **CopyTransformModifier3D** `HandRot_L` (Bone Constraints) → setting: bone `hand_L`, reference type
   **Node**, reference `FpRig/IK_Target_L`, copy rotation only. IK leaves the end bone in its old
   rotation (video 1); this makes the hand match the grip.
5. **CopyTransformModifier3D** `HandRot_R`.
6. (optional, Rosen's per-bone softness) **SpringBoneSimulator3D** on the finger chains and/or a
   forearm twist: low stiffness on fingers so they lag slightly on fast moves; keep it subtle and
   check `fps_anim/.../rig_us` + frame time — disable on low-end targets.
Then assign FpRig's exports: pose_modifier, animation_player, item_name, default_hold (`idle`), arms_skeleton,
item_skeleton, socket_attachment (the BoneAttachment3D Godot created on `weapon_socket`),
socket_modifier, ik_L/ik_R, hand_rot_L/R, ik_mode, archetype (key in fp_presets.json).
Add four **Marker3D** children under FpRig named `IK_Target_L`, `IK_Target_R`, `IK_Pole_L`, `IK_Pole_R`
(FpRig moves them every frame; if missing it creates them, but the IK settings need them to exist).
Camera: Camera3D under a BoneAttachment3D on `camera` (identity transform looks forward; near 0.01;
FOV = Blender FOV, Godot uses vertical FOV by default — set `keep_aspect` to Keep Width to match).

## 3. Drive it from the player
```gdscript
@onready var rig: FpRig = $pistol_fp/FpRig
func _process(delta):
    rig.set_look_delta(mouse_delta_radians)          # reset to 0 when the mouse is still
    rig.set_move_velocity(global_basis.inverse() * velocity)
    rig.set_grounded(is_on_floor())
    rig.set_ads(Input.is_action_pressed("aim"))
    rig.set_hold("sprint" if sprinting else ("ads" if aiming else "idle"))
func shoot():
    rig.play_sequence(["fire"])                       # stage clip; hold springs back after it
    rig.add_recoil(Vector3(0, 0.005, 0.03), Vector3(4, randf_range(-1, 1), 0))   # view space
func reload(empty: bool):
    rig.play_sequence(["reload_mag_out", "reload_mag_in"] + (["reload_chamber"] if empty else []))
func on_sprint_pressed():
    if rig.is_playing_sequence(): rig.interrupt()     # Rosen: any transition is interruptible
```
`rig.footstep` fires on every distance-driven step (connect audio). Clip events listed in
`fp_presets.json → impacts` (mag_attach, mag_detach, chamber, open, bite…) kick the impact spring
automatically; call `rig.impact("land_hard")` / `rig.impact("melee_hit")` from gameplay.
States: `rig.set_state("exhausted")` / `rig.set_state("exhausted", false)` (multipliers from presets).

## 4. Hand targets from clip events (author them in Blender)
`evt:ik_L=off` (hand leaves IK — e.g. reaching off-screen for a mag), `evt:ik_L=on`,
`evt:ik_L=ik_mag_grip` (retarget to another item ik_* bone). Influence changes are smoothed by the
`ik_blend` preset. DRIVEN items need a target for every phase; CORRECT items need events only where
the baked hand leaves its grip.

## 5. Other video-1 patterns (when an item needs them)
- **LookAtModifier3D** for single-bone aim (e.g. a flashlight head or a turret on a gadget).
- **FABRIK3D / CCDIK3D** for chains (straps, belts, cables): FABRIK = precise, no limits, keeps twist;
  CCDIK = rotation-based, handles limits, smoother. **Deterministic ON** when the pose matters for
  gameplay; OFF for organic motion. Mid-chain control: two settings (half chain → marker B, full chain
  → marker A) with deterministic ON and angle limit 180.
- **SpringArm3D** pointing down as a raycast that places IK targets on surfaces (feet, or a hand
  touching a wall/door).
- **BoneAttachment3D** for props (`prop_L/prop_R`), nested IK systems allowed.
- Every modifier has **influence** (0..1) = blend between animation and procedural result.

## 6. Performance (for the later perf-tracking skill)
FpRig registers Debugger ▸ Monitors: `fps_anim/<bundle>/rig_us`, `.../socket_modifier_us`,
`.../pose_modifier_us`, `fps_anim/sod_updates_total`. Each rig = 10 + (number of holds) SOD
updates/frame + 2 custom modifiers + 2 TwoBoneIK3D + 2 copy modifiers (+ springs if used). Copy the
readings into `fps_runlog.jsonl` (`runtime` field) when the user reports them. Disable FpRig/IK on hidden bundles (`process_mode = DISABLED`, influence 0).

## 7. Verify with the user
Run the scene, move/look/jump/aim/shoot; watch: hands stay on the item during sway and recoil, elbows
bend toward the poles, ADS sight lands dead-centre (adjust `ads_distance`), no jitter after lag
spikes (if a preset jitters, set its `"method": "pzm"`). Tune presets with fps-procedural's plots.

## Sources & alternatives
Rows 6–9, 12, 14, 17, 19 in `../../knowledge/process-map.md`. Originals:
`knowledge/sources/lucky-godot46-ik.md`, `knowledge/sources/t3ssel8r-second-order-dynamics.md`,
`knowledge/sources/rosen-indie-procedural.md`.
