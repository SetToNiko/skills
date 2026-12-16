---
name: fps-animate-loops
description: Animate looping first-person clips (idle_loop, walk_loop, sprint_loop, ads_idle_loop, held-item idles) in Blender via Blender MCP with cyclic F-curves and offset channels for weight. Use after fps-poses.
---

# fps-animate-loops — idle / walk / sprint

Course V18 (idle) and V19 (walk), generalised. Loops are animated mostly on **`weapon_socket`**
(the course animated `gun_root`; the socket is its replacement) — the hands follow automatically.
Requires fpslib. Timing defaults: `../fps-animate-actions/references/timing.md`.

## Recipe (all loops)
1. New pair from the idle pose: `F.set_pair(arms, it, item, "idle_loop", create=True, from_clip="idle_pose")`.
   Loop clip names end with `_loop`. Range 1..N+1 where N = loop length (first key = last key).
2. Key the base pose on frame 1 and N+1 (`F.copy_keys(arms, 1, N+1)`), add the in-between keys, move
   them (`F.set_key` / `F.pose_and_key`), then make every channel cyclic: `F.make_cyclic(arms)` (and item
   if it moves). Course: Shift+E > Make Cyclic gives a perfect loop and lets you slide keys freely.
3. **Offset channels** so they don't peak together (course: "synced curves look robotic"):
   `F.shift_channel(F.channel(arms, "weapon_socket", "rotation_euler", 0), 2)` — cyclic curves stay
   seamless after shifting.
4. Tune amplitude with `F.scale_channel(fc, 0.6)` (course: scale down with S Y until subtle).
5. Delete channels you don't animate on that bone to keep curves readable.
6. Preview: render frames across one cycle with `F.render_fp_preview`, or ask the user to play it.

## idle_loop (course V18) — 60 frames
- socket Z location: keys 1, 31, 61; middle slightly **down** (breathing). Cyclic.
- socket X rotation: same three keys, ends slightly up / middle slightly down, then **shift +2..4 frames**
  so rotation lags the bob; scale down until barely visible.
- Optional: tiny X drift or Y rotation on another period (e.g. keys every 40 f) for non-repeating feel.

## walk_loop (course V19) — 24 frames
- socket X location: keys 1, 13, 25 — 1/25 slightly right, 13 slightly left (side sway). Cyclic.
- socket Z location: keys every 6 frames (1, 7, 13, 19, 25): 7 and 19 bob **up** (course preferred up;
  down also valid — ask), whole curve shifted slightly down, offset 1–2 frames.
- socket X rotation: keys every 6: 7/19 down, others up (reacts to steps), offset ~1 frame.
- Polish options: finger shifts, slight arm motion.

## sprint_loop — 16–20 frames
Base: `sprint_pose`. Bigger, faster version of walk: lateral sway + strong Z bob on steps, socket Z
rotation (roll) swings with steps; for melee/items arms pump. Camera bone: small Z bob (≤ 1 cm) only
if the user wants it — many games add sprint bob in code.

## ads_idle_loop — 60–90 frames
From `ads_pose`. Tiny breathing only (≤ 2 mm, ≤ 0.3°) — the sight must stay near the centre. Re-run
`F.align_sight` on frame 1/N+1 if the base drifted.

## Held-item idles (consumables, utility, throwables)
Same as idle_loop; for a lit molotov or flashlight add slight independent hand drift.

## Checks
- First and last keys identical, cyclic modifiers on all animated channels.
- No flat dead segments for the whole loop (course: perfectly flat = stiff).
- `F.validate(item, f"{item}_rig")`. Fake user on. Save.
