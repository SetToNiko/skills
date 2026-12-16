# Process map — which source each step uses, and the alternatives

For the process reviewer. Each row: the step, the technique the skill uses now, where it comes from,
the alternatives from the other sources, and the evidence that should trigger a switch.
Sources: **S** = Stenfors course (`sources/stenfors-fps-course.md`), **L** = Lucky Godot 4.6 IK
(`sources/lucky-godot46-ik.md`), **T** = t3ssel8r second-order dynamics
(`sources/t3ssel8r-second-order-dynamics.md`), **R** = Rosen indie procedural
(`sources/rosen-indie-procedural.md`), **P** = pack decision (`decisions.md`).

| # | Step (skill) | Current technique | From | Alternatives | Switch when (evidence) |
|---|---|---|---|---|---|
| 1 | Arm bone placement (fps-arms-armature) | snap joints to face centres | S | judgment placement on edge loops (continuous meshes) | arms mesh is one island; joints bend off-centre |
| 2 | Arm controls (fps-arms-controls) | CTRL bones + Blender IK + finger copy-rotation chains | S | fewer controls when arms are DRIVEN at runtime (L) | DRIVEN items never touch Blender arm controls |
| 3 | Skinning (fps-arms-skin) | rigid 1-bone weights | S | soft joint rings (2 bones 50/50) | visible gaps/cracks at elbows in renders |
| 4 | Item rig (fps-item-rig) | part bones + limit constraints | S | — | — |
| 5 | Item ↔ arms link (fps-item-link) | weapon_socket + Child Of switching hands | P (from S) | runtime IK only (L, DRIVEN) | many hand switches per clip, switching pops |
| 6 | Hand on item in engine | TwoBoneIK3D + CopyTransformModifier3D, mode CORRECT | L | authored grip extremes blended (R: small/big ball) | IK pose looks stiff / wrists twist; mag variants |
| 7 | Holds: idle, ADS, sprint, crouch, low-ready (fps-poses) | single POSE, spring-blended at runtime | R + T | baked loop per hold (S) | pose feels dead after bob/sway → add a short loop |
| 8 | Idle / walk motion (fps-animate-loops) | runtime bob by distance + sway (FpRig) | R + T | baked cyclic loops (S) | engine bob reads generic; art direction wants authored character |
| 9 | Hold ↔ hold transitions | spring between poses (FpPoseModifier3D) | R + T | authored transition clips (S) | a transition needs intentional in-betweens (R Q&A) |
| 10 | Hand-on-item actions: reload, use, throw, eat (fps-animate-actions) | baked STAGE clips that start/end on poses | R (stages) + S (keying) | monolithic clip (S); spring between 2–3 key poses (R) | stages pop at joins → monolithic; stage is simple → poses |
| 11 | Inertia / overshoot / settle | f/ζ/r passes in Blender (`sod_pass`) | T | hand-keyed offsets in the graph editor (S) | pass output needs heavy manual cleanup |
| 12 | Recoil, footsteps, mag slam, landing | impact spring fed by events (FpRig) | R + T | baked recoil in fire clip (S) | full-auto / per-shot variety needed → runtime; single cinematic shot → baked |
| 13 | Camera shake | small baked pitch on `camera` bone; runtime impacts optional | S | runtime only | engine shake doubles baked shake |
| 14 | Secondary motion (fingers, forearms) | SpringBoneSimulator3D softness | R (softness) + L | baked finger offsets (S) | jitter or cost too high on target hardware |
| 15 | Feet / world contact | not used (FP arms) | L (SpringArm3D raycasts) | — | items that touch the world (wall lean, door push) |
| 16 | Chains (straps, cables) | FABRIK3D / CCDIK3D | L | SpringBoneSimulator3D (physics) | strap must react to motion rather than reach a target |
| 17 | Variation | random stage variants (`_a/_b`) via FpRig sequencer | R | none (S) | players notice repetition |
| 18 | Export (fps-export-godot) | per-pair visual bake, NLA tracks, .glb, 60 samples/s | P (from S) | — | file size / import time too high → lower sample rate |
| 19 | Stability of runtime springs | k2 clamp default; `pzm` per preset | T | sub-stepping (T) | jitter at high f; perf budget allows more cost |

## How to use this map
1. A run log or the user flags a step as slow, ugly or fragile → find its row.
2. Read the alternatives in the named source files (the original evidence, not this summary).
3. Propose the smallest skill change; get user approval; edit the skill; log it in
   `decisions.md` and `review-log.md`; update this row.
