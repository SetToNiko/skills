---
name: fps-animate-actions
description: Animate one-shot first-person STAGE clips (fire, reload stages, draw, holster, inspect, melee, pin/throw, use, open/eat/drink) for an arms + item bundle in Blender via Blender MCP — short interruptible stages that start/end on hold poses, item part motion, hand-target switches, curve polish, camera shake, gameplay/IK events, random variants. Use after fps-poses.
---

# fps-animate-actions — one-shot clips

> **REQUIRED for pistols and handguns:** before you plan, block or change any pistol clip (reload,
> check ammo, press check), read `references/REQUIRED-pistol-reload-poses.md` and open every image in
> `references/img/REQUIRED-pistol-reload/`. Clips blocked before 2026-12-16 22:00 (F5) did not use
> them: re-block those clips against the reference.

Course V15 (principles), V20 (fire), V21 (reload), generalised to every archetype.
Requires fpslib. Frame counts/beats: `references/timing.md`. Parts/hands/events per item:
`../fps-item-rig/references/archetypes.md`.

## Principles (course V15, apply to every clip)
- **Action = animation.** Each clip is a pair: `FP_<item>_<clip>` + `<item>_<clip>`, duplicated from
  `pose_idle` (or the stage's start pose), fake user on. Both rigs need their own action even if one barely moves.
- **Pose-to-pose for complex clips** (reload, throw): block the key poses first, check timing, then
  in-betweens and polish. Straight-ahead is fine for short clips (fire). Spline (Bezier) throughout;
  never Linear; Constant only while blocking.
- **Graph Editor is where quality comes from.** Steep = fast, wide = hold/ease; pinch = bounce.
  Use `F.curve_dump(rig, bone)` to read curves, then edit keys numerically.
- **Offset channels**: don't let location, rotation and secondary parts all arrive on the same frame
  (rotation 1–2 frames after location reads as weight). The single biggest anti-stiffness trick.
- **Avoid perfectly flat segments** (dead stops) except right before a sharp move.
- **Settle wiggle**: end returns overshoot slightly (forward-then-back, small down/up) before resting.
- **Hold readable moments** 2–3 frames (slide back, finger on trigger, mag "stuck" before seating) or
  they vanish at game speed.
- **Off-screen tricks**: what the camera doesn't see doesn't matter; drop a detached part just below
  the frustum and bring the same part back as the "new" one.
- **Never block the screen centre** (crosshair).
- Take breaks between iterations; ask the user for fresh-eyes review on renders.

## Stages, not monoliths (hybrid, Rosen's Receiver)
Hand-on-item choreography stays keyframed, but each action is split into **stages** of one intent
each (`reload_mag_out`, `reload_mag_in`, `reload_chamber`; `pull_pin`, `throw`; `open`, `drink`,
`finish`). Each stage:
- starts and ends ON a hold or hub pose: `F.apply_pose(arms, it, item, "reload_hub", 1)` and at the
  last frame (or `"idle"` for the final stage). Check joins: `F.stage_pose_error(item, "reload_mag_out",
  "reload_mag_in")` → `max_diff` ≈ 0.
- is interruptible: the runtime can cut to a hold at any frame and springs carry the hand-off.
- may have variants `_a/_b` (stuck round, fumble, spin) that FpRig picks at random.
- Tactical vs empty reload = different stage lists, not different clips
  (`[mag_out, mag_in]` vs `[mag_out, mag_in, chamber]`).
Simple stages (2–3 key poses, no hand-off) can be left to the runtime spring instead (process-map
row 10) — ask the user.
Record the stage lists per action in the fps plan (`fps/plan.json` `actions`) (the game code calls `FpRig.play_sequence`).

## Workflow
```python
import fpslib as F, bpy; arms, it = F.obj("arms_rig"), F.obj("pistol_rig")
F.set_pair(arms, it, "pistol", "reload_mag_out", create=True, from_clip="pose_idle")
bpy.context.scene.frame_end = 100           # working range; set_pair re-fits it later
```
1. **Plan beats** from timing.md, the REQUIRED reference for the item type (pistol:
   `references/REQUIRED-pistol-reload-poses.md`) + the user's reference video: write a beat table
   (`frame | socket pose | L hand target | part motion | event`) and show it before keying.
2. **Block** with `F.pose_and_key` at each beat (socket for the item, hand_CTRLs, finger CTRLs,
   parts). Copy the idle pose to the end (`F.copy_keys(rig, 1, end)`) and to any "hold" frames.
3. **Parts**: keep a part seated by copying its rest keys up to the frame it starts moving
   (course: mag keys duplicated up to the mag-out pose). Move detach parts along their bone axis.
   Hide parts (bites, wrappers): `F.set_key(it, part, "scale", i, f-1, 1.0)` / `(…, f, 0.001)` for i in 0..2.
4. **Hand target switches** at contact frames: `F.switch_parent(arms, "hand_CTRL_L", "follow_mag", f)`,
   and back to `"follow_grip"` after re-seating. Grenades/throws: R hand stays on the socket; the socket
   itself flies to the release point; after `evt:release` switch R to `"free"` if it continues.
5. **Impact events**: `evt:mag_detach`, `evt:mag_attach`, `evt:chamber`, `evt:open`, `evt:bite`… also kick
   the runtime impact spring (fp_presets `impacts`), so keep baked camera shake/recoil on those frames
   modest — they stack.
   **Runtime IK events** (Godot): when a hand leaves its `ik_grip_*` (reaching off-screen, grabbing
   a part), add `F.event(arms, f, "ik_L=off")` / `"ik_L=ik_mag_grip"` and `"ik_L=on"` when it returns,
   or the runtime IK will pull the hand back to the grip.
   **Gameplay events**: `F.event(arms, f, "mag_detach")` etc. at the exact gameplay frames (fire on the recoil
   frame, release on the last contact frame, hit_start/hit_end around the strike).
6. **Polish** in the curves (or let fps-procedural's `F.sod_pass` / `F.lag_follow` / `F.recoil_pass`
   generate inertia, secondary lag and recoil from f/ζ/r): offsets, overshoot/settle, retime sections
   (`F.retime(rig, start, end, 1.2)` — course slowed the mag-out section by 1.2), remove redundant keys.
7. **Fingers**: trigger finger off the trigger during reloads/inspect (course), grip changes on contact,
   thumb reacting a frame later. Fix finger clipping by keying them out of the way.
8. **Camera shake** (course V20/V21) on the `camera` bone, X rotation only: 1 frame in, ~3 frames out,
   tiny overshoot; at the muzzle flash / impact / mag-out / mag-in. Reuse a shake by copying keys and
   inverting with `F.scale_channel(fc, -1, pivot=rest)`. Keep it subtle (motion sickness). Mention to
   the user that engine-side recoil/shake will stack on top.
9. **Fit the range**: `F.set_pair(...)` without `create` re-fits frame_end to the last key of either rig.

## Clip notes by archetype
- **fire (C)**: f1 slight forward (anticipation, 1 frame) → f3 back past rest + down (recoil) → slide back
  f2–3, hold 2–3 frames, home ~f5–6 → muzzle climbs (X rot) when the slide is back, dips when it
  snaps home → small Y-roll and Z-yaw at the recoil peak → settle wiggle. Trigger finger: rest f2,
  pressed f3, hold 2 frames, release by f8. Camera pitch kick ~f4. `evt:fire` on f2 or f3.
- **fire_last / reload_empty**: same, slide stays back (keep the limit max held); reload_empty ends with
  slide release / charging handle (`evt:chamber`).
- **reload (C)** — split into `reload_mag_out` (idle → hub, mag out, drop below frame) /
  `reload_mag_in` (hub → mag in, seat) / `reload_chamber` (empty only) — beats unchanged: idle → mag-out pose (raised, canted, still off-centre) → mag out along its axis (gun dips,
  rotation lags 1 frame) → mag dropped below frame, hold → mag-in pose (different from mag-out) → mag
  approaches, held 1–2 frames, snaps in over 1–2 frames (gun bumps up the next frame) → back to idle
  with forward-then-back settle. Left hand: switch to `follow_mag` before mag-out, grab pose; palm-push
  pose on insert, back to `follow_grip`. Camera: shake at mag-out and mag-in.
- **Shotgun shell loop**: three clips (`reload_start`, `reload_shell_loop`, `reload_end`); the loop
  starts and ends on the same pose so the game can repeat it per shell.
- **Melee**: big socket arcs; key `clavicle_*` for reach; strike 3–4 frames fast, long recovery;
  `hit_start`/`hit_end` around contact; light attacks in alternating `_a/_b` pairs.
- **Throwables**: pull_pin (L to `pin_grip`, pin follows L via prop_L after `pin_pull`), cook optional loop,
  throw: windup behind, whip forward, `release` at the last contact frame, follow-through below frame.
- **Consumables**: the mouth is just below/behind the camera — bring the item up until it nearly fills
  the lower frame and tilt; never show the inside of the low-poly mesh. Bites hide `bite_0n` bones in
  order; separate short `drink_loop`/`bite` clips so the game repeats them.
- **Utility**: phones/maps raise into the lower-centre (allowed here: the crosshair is usually hidden —
  confirm with the user).

## Review loop with the user
After blocking and after polish: `F.render_fp_preview("//previews/<clip>", frames)` on the beat
frames (and every 2nd frame around fast moves), send them, apply notes. The agent can't judge "feel"
from numbers alone — always get a human pass before export.

## Checks
`F.validate(item, f"{item}_rig")`: pairs complete, start frame 1, fake users, no stray stepped keys.
Save + backup. Next: export skills.

## Sources & alternatives
Rows 10–13, 17 in `../../knowledge/process-map.md`. Originals: `knowledge/sources/stenfors-fps-course.md`
(V20–V21 fire/reload craft), `knowledge/sources/rosen-indie-procedural.md` (stages, springs, variants),
`knowledge/sources/t3ssel8r-second-order-dynamics.md` (procedural passes). Log every stage with its
iterations and the user's verdict to `fps_runlog.jsonl` (`F.runlog`).
