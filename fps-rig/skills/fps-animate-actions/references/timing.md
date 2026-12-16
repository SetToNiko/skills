# Timing starting points (@30 fps, frame 1 = start)

Course-derived numbers are marked (C). Everything else is a starting point to tune with the user.

| Clip | Frames | Beats (frame) |
|---|---|---|
| idle_loop | 60 (C) | bob low @31 |
| walk_loop | 24 (C) | steps @7, @19 |
| sprint_loop | 16–20 | steps @5, @13 (16 f) |
| draw | 15–24 | item rises from below frame, settles with overshoot |
| holster | 12–18 | reverse of draw, faster |
| fire (pistol) (C) | ~10–14 | 1 anticipation fwd @2, recoil back+down @3–4, slide back @3 held 2–3 f, slide home @5–6, finger press @3 held 2 f, back @8, camera kick @4, settle wiggle to ~12 |
| fire (rifle, auto) | 4–6 per shot | short recoil, loopable or retriggered per shot |
| fire (pump shotgun) | 30–40 | recoil 1–8, pump back 10–16, forward 17–22, settle |
| fire_cycle (bolt) | 35–45 | lift 6–10, back 11–16, forward 17–22, down 23–26 |
| dry_fire | 8–10 | trigger press, tiny socket twitch, `evt:dry_click` |
| **stages (hybrid)** | | reload (C) splits ≈ mag_out 1–20 · mag_in 1–20 · chamber 1–12 (+ return to idle 10–15 inside the last stage); each starts/ends on a pose |
| reload (pistol) (C) | ~60–75 (C: 71) | to mag-out pose @6, mag out @~10–14 (gun dips), mag drops below frame @~16, hold off-screen ~8–10 f, mag-in pose ~@26, mag held "stuck" 1–2 f, seated @~33 (gun bumps up next frame), back to idle ~55–71 with settle wiggle |
| reload_empty | reload + 12–20 | + slide release / charging handle at the end |
| reload (rifle) | 70–95 | + left hand travels handguard → mag → handguard |
| reload_start / shell_loop / end (shotgun) | 12 / 15–18 / 15 | loop = one shell, `evt:shell_insert` at seat frame |
| inspect | 90–150 | rotate item toward camera, show sides, return |
| attack_light (melee) | 18–24 | windup 1–6, strike 7–10 (`hit_start` @7, `hit_end` @11), recovery |
| attack_heavy | 30–45 | longer windup, bigger arc |
| pull_pin | 20–30 | L hand to pin @8, pull @12–16 (`pin_pull`), pin → prop_L |
| throw | 25–35 | windup 1–12, release @~16 (`release`), follow-through |
| use (syringe) | 40–60 | cap off, inject @~30 (`inject`) |
| open (soda can) | 25–35 | L index to tab @8, lift @12–16 (`open`) |
| drink_loop / eat_loop | 30–45 | to mouth (below camera) 1–12, gulp/crunch @~18, back |
| bite (bar) | 25–35 | to mouth, hide next bite bone @~15 (`bite`), back |
| finish / consume | 15–25 | lower item, `consume` |

Camera shake rules (C): rotation X only (pitch), a few frames, tiny; fast shakes feel best in game;
time it with the muzzle flash / impact; add a small overshoot key. Two shakes max in a reload
(mag out, mag in; second one inverted with scale -1).
