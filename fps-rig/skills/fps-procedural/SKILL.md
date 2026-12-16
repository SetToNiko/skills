---
name: fps-procedural
description: Add procedural motion to FPS clips in Blender via Blender MCP using second-order dynamics (f, zeta, r) — step-response previews, procedural in-betweening of blocked poses, secondary lag (rotation following location, camera following recoil), impulse recoil, seamless loops — with the same presets the Godot runtime uses. Use while animating (after blocking) or to tune presets for the runtime layer.
---

# fps-procedural — second-order dynamics in Blender

Source: t3ssel8r, *Giving Personality to Procedural Animations using Math*
(`../../knowledge/sources/`). Keyframe curves give motion inertia,
anticipation and overshoot; procedural motion has no keys, so a second-order system supplies the
same "feel" from three artist parameters:

| param | meaning | values |
|---|---|---|
| **f** | natural frequency, Hz — how fast it responds / wobbles | 2 slow, 5 lively, 10 snappy |
| **ζ zeta** | damping — how it settles | 0 never, 0.3 bouncy, 1 critical (no overshoot), >1 sluggish |
| **r** | initial response | <0 anticipates, 0 eases in, 1 immediate, 2 mechanical overshoot |

`fpslib` (`F.SOD`, same maths as `SecondOrderDynamics.gd`) defaults to pole-zero matching in
Blender (accurate offline); the runtime defaults to the cheap clamp, `pzm` per preset if needed.
Presets: `../fps-godot-runtime/addon/fps_anim/fp_presets.json` — ONE file for Blender and Godot.

## 1. See a parameter set before using it (always)
```python
import fpslib as F
print(F.plot_step_response(9, 0.35, 2, name="recoil_try"))   # curve object in collection 'previews'
# -> {'overshoot_pct': ..., 'min': ..., 'settle_s': ...}
```
Take a viewport screenshot of the `previews` collection and show the user next to the numbers.
Compare candidates side by side (`origin=(0, 0, 3 + 1.5*i)`). Negative `min` = anticipation.

## 2. Procedural in-betweening (block → dynamics)
Block only the key poses (even stepped), then:
```python
F.sod_pass(arms, "weapon_socket", "location", f=5, zeta=0.5, r=2)            # inertia + overshoot
F.sod_pass(arms, "weapon_socket", "rotation_euler", f=4, zeta=0.6, r=1, mode="add", amount=0.6)
```
- `mode="replace"`: the curve becomes the dynamics' output (keys on every frame, Bezier).
- `mode="add", amount`: keeps your timing and adds only the dynamic deviation (safer for polish).
- Loops: `cyclic=True` (runs 3 cycles, keeps the last so it stays seamless); re-run `F.make_cyclic`.
- Back up / duplicate the action first; review with `F.render_fp_preview` (show the user).

## 3. Secondary motion from primary motion
Course V18/V19: "rotation should lag the bob". Generate it instead of offsetting by hand:
```python
# socket pitch follows socket vertical motion (gain in rad per metre)
F.lag_follow(arms, "weapon_socket", "location", 2, "weapon_socket", "rotation_euler", 0, gain=-4.0, f=3, zeta=0.6, r=0)
# camera pitch follows the socket's kick -> camera shake that matches the gun
F.lag_follow(arms, "weapon_socket", "location", 1, "camera", "rotation_euler", 0, gain=0.8, f=12, zeta=0.4, r=2)
```
Keep camera gains tiny (motion sickness, course rule).

## 4. Impulse recoil
```python
F.recoil_pass(arms, "weapon_socket", frame=3, kick_loc=(0, 0.04, 0.01), kick_rot_deg=(6, 0, 0),
              loc_preset=(9, 0.35, 2), rot_preset=(7, 0.3, 2))
```
Adds a physical kick + settle on top of the fire clip. Use the SAME f/ζ/r as the item's runtime
`recoil_pos/recoil_rot` presets so authored and runtime recoil feel like one weapon. If the runtime
will add recoil procedurally (`FpRig.add_recoil`), keep the baked clip's recoil small or skip this
step — they stack.

## 5. Decide what is baked vs runtime (mode C)
| motion | baked in Blender | runtime (FpRig) |
|---|---|---|
| holds (idle, ADS, sprint…) | one pose each | spring-blended between poses (FpPoseModifier3D) |
| idle breathing, walk bob | only if requested (authored loop) | distance-driven bob + sway (default) |
| look sway, landing, ADS blend | no | yes |
| recoil | stylised kick in `fire` | per-shot impulse for full-auto / spread feel |
| footsteps, mag slams, landings, hits | no | impact spring from events (`impacts` presets) |
| reload, use, throw, melee | yes | IK keeps hands on the moved item |
Tell the user which column each clip falls into (write it in the fps plan, `fps/plan.json`).

## 6. Tuning loop for runtime presets
Edit `fp_presets.json` → `F.load_presets(path)` → plot the blocks you changed → user approves →
copy the file into the Godot project (`res://addons/fps_anim/fp_presets.json`). Gameplay states
(`states`) multiply f/ζ/r — preview e.g. exhausted = f×0.6, ζ×0.7.

## Checks
- `t_crit_s` in the pass result is above `dt` (1/30) for clamp; pzm is always stable.
- No jitter at the end of curves (high f + clamp → switch to pzm or lower f).
- `F.validate(...)` afterwards (sod_pass writes Bezier keys every frame; fake users unchanged).

## Sources & alternatives
Rows 11, 12, 19 in `../../knowledge/process-map.md`; originals in
`knowledge/sources/t3ssel8r-second-order-dynamics.md` and `knowledge/sources/rosen-indie-procedural.md`
(spring-damper transitions, "overshoot curve" tooling).
