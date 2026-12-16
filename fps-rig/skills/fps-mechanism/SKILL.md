---
name: fps-mechanism
description: Write and test the mechanism definition of a first-person firearm (one JSON file per gun). The generic FpMechanism solver of the fps_anim addon runs it in Godot. Covers parts with one degree of freedom, springs, dampers, friction, resistances, stops, latches, couplings, drives, events with actions, feed devices, chambers, fire modes, per-shot randomness, pristine and decrepit tuning, node binding, signals and the headless test pattern. Use when a gun needs moving parts that work (slide, bolt, hammer, cylinder, pump, magazine). Also use when a mechanism value must change. DRAFT (eval fps_glock G1).
---

# fps-mechanism (draft)

Gun parts are never keyed (decision 17). A mechanism simulation moves them. One JSON definition describes one gun. The generic solver `FpMechanism` (fps_anim addon) runs every definition. Hand clips key only the hands. A hand holds a part through `hold_part()`. The solver takes over when the hand lets go.

Files (addon source `skills/fps-godot-runtime/addon/fps_anim/`):

| File | Content |
|---|---|
| `fp_mechanism.gd` | `FpMechanism` (Node): the solver, the signals and the API |
| `fp_mechanism_def.gd` | `FpMechanismDef`: loads and checks a definition, blends tuning values |
| `mechanisms/*.json` | the definitions: `glock19`, `revolver_da`, `pump_shotgun`, `smg_open_bolt` |
| `tests/mechanism_*_test.gd` | headless tests (one per definition, plus `mechanism_random_test.gd`) |
| `tests/mechanism_plot_glock.gd` | a PNG plot of one shot (slide and barrel tilt against time) |

## 1. Solver rules
- The solver integrates in fixed sub-steps. Set the rate with `substep_hz` (default 4000 Hz, 67 sub-steps per 60 Hz frame). Use semi-implicit Euler.
- Stops and latches clamp the position exactly.
- Each event fires at the interpolated time of its crossing. Events in one sub-step run in crossing order.
- The solver sleeps when no part moves. An input or an API call wakes it. A resting gun costs nothing.
- The definition is the preset. Each tuning value has a pristine value `x` and a decrepit value `x_decrepit` (the PsxPreset pattern). `deterioration` (0..1) blends them.
- With `follow_scene_deterioration` on, the solver reads `PsxTuning.deterioration` of the psx template every physics frame.
- With `live_reload` on, the solver reloads the JSON within 0.5 s after the file changes. The state stays.
- The same `random_seed` and the same inputs give the same result.

## 2. Units and axes
- Slide parts use metres. Rotate parts use degrees. This applies to positions, ranges, event points, latch points, coupling tables and speeds.
- Dynamics use SI units: mass in kg, inertia in kg m^2, force in N, torque in N m, spring rate in N/m or N m/rad, damping in N s/m or N m s/rad, impulse in N s or N m s.
- `"axes": "blender"` (the default) gives axes in Blender item space. The solver converts them to Godot space (x, z, -y). Use `"godot"` for Godot axes.
- Position 0 of each part is the rest pose of the model. The bound node shows position 0 at bind time.

## 3. Definition format
Top-level fields:

| Field | Meaning |
|---|---|
| `name`, `format` (1), `action`, `notes` | identification. Put the source of each estimate in `notes` or `tuning_notes`. |
| `axes` | `blender` or `godot` |
| `cartridge` | text, copied into each round |
| `substep_hz` | sub-step rate (4000 for recoil-operated guns, 2000 is enough for manual actions) |
| `trigger_input` | the input that starts a new trigger pull (default `trigger`) |
| `fire_modes`, `fire_mode` | the mode names and the start mode |
| `cycle_part` | the part whose return to rest ends a cycle (`cycle_completed`) |
| `tuning` | the tuning values: `x` and `x_decrepit` |
| `parts`, `springs`, `dampers`, `resistances`, `drives`, `latches`, `flags`, `feeds`, `chambers`, `events`, `eject`, `shot` | the elements (below) |

A value is a number or `"$name"`. `"$name"` is the tuning value `name`, blended by the deterioration. Coupling tables take numbers only.

### 3.1 Parts (`parts`: name -> part)
| Field | Meaning |
|---|---|
| `type` | `slide` or `rotate` |
| `mode` | `dynamic` (forces move it), `kinematic` (drives, follow rules and hands move it) or `coupled` (another part moves it) |
| `axis` | the slide direction or the rotation axis. A rotation turns about the node origin (psx: the origin is on the pivot). |
| `range` | `[min, max]`. The ends are stops. Leave it out for a part without ends (a cylinder). |
| `start` | the start position (default `min`) |
| `mass` / `inertia` | needed for `dynamic` parts and for coupled parts that add mass to their driver |
| `friction` | Coulomb friction (N or N m) |
| `stops` | `{"min": {...}, "max": {...}}` with `restitution` (bounce, 0..1) and `emit` (an event name) |
| `stop_event_speed` | the slowest hit that emits a stop event (default 0.05 m/s or 20 deg/s) |
| `rest_speed` | a bounce slower than this stops the part (default 0.01 m/s or 2 deg/s) |
| `hand_speed` | the fastest a hand moves the part (default 2 m/s or 720 deg/s) |
| `node` | the `psx_part` name of the model node that the part moves. Two parts can move one node (barrel slide + tilt). |
| `follow` | kinematic parts only: `{"rules": [{"if": condition, "to": value}], "else": value, "speed": units/s}` (slide stop lever, loaded chamber indicator) |
| `coupled` | `{"to": part, "table": [[a, b], ...], "kind": "cam" or "ratchet", "if": condition}` |

Couplings:
- `cam`: the position is the table value at the driver position (piecewise linear). The coupled mass adds to the driver as mass x slope^2. When the slope falls to 0, the coupled part stops and the driver keeps its speed (the barrel hits the locking block). When the slope rises again, momentum is kept (the slide picks up the barrel).
- `ratchet`: the part moves forward by each rise of the table value and never moves back (the revolver hand turns the cylinder).
- `if`: the coupling acts only while the condition is true. Otherwise the part is dynamic and keeps its last speed (the hammer falls when the sear trips).

### 3.2 Forces
| Element | Fields |
|---|---|
| `springs` | `part`, `dir` (-1 pushes toward lower values), `from` (the position of `preload`), `preload`, `rate`, optional `if`. Force = dir x (preload + rate x distance from `from`). |
| `dampers` | `part`, `c` |
| `resistances` | `part`, `from`, `to`, `moving` (+1 or -1: the direction of motion it resists), `force`, optional `if`. It acts like friction inside the window (striker spring, round stripped from the feed lips). |

### 3.3 Drives (`drives`)
`input`, `part`, `on`, `on_speed`, `off`, `off_speed`, optional `off_if`. While the input is on, the part moves to `on` at `on_speed`. While the input is off, the part moves to `off`, but only if `off_if` is true. A drive makes a dynamic part kinematic while it acts. Use `off_if` for a trigger that stays back after a dry fire.

### 3.4 Latches (`latches`)
| Field | Meaning |
|---|---|
| `name`, `part`, `at` | the latch and its position |
| `blocks` | -1: the part cannot pass `at` toward lower values. +1: toward higher values. |
| `engage_if`, `release_if` | sticky latch (slide stop). The latch becomes active when `engage_if` is true. `release_if` releases it. A latch that does not hold its part drops when `engage_if` is false (slingshot release). |
| `active_if` | level latch (sear, action lock): active exactly while the condition is true |
| `start_active` | the start state |
| `emit`, `emit_release` | event names for "caught" and "let go" |

A latch catches its part only when the part crosses `at` in the blocked direction. A released latch does not catch the part again until the part has left the latch position.

### 3.5 Feeds and chambers
- `feeds`: name -> `{"type": "box" | "tube" | "cylinder", "capacity", "count", "stack", "pitch", "detachable", "emit_attach", "emit_detach"}`. A cylinder needs `chambers`, `index_part` and `step` (degrees per chamber). The chamber in line = round(index part angle / step) mod chambers.
- The top round of a box or a tube is the last loaded round. It comes out first.
- `chambers`: name -> `{"state": "empty" | "live" | "spent"}`. An action can name a cylinder feed as its chamber. The solver then uses the chamber in line.
- The breech holds one round between the feed and the chamber (on the breech face, the extractor or the carrier).

### 3.6 Flags (`flags`)
Name -> start value (cocked, reset, hand_engaged, locked). Actions set flags. Conditions read flags.

### 3.7 Events (`events`)
`name`, `part`, `at`, `moving` (+1 rising, -1 falling, 0 both), optional `if`, `do` (a list of actions).

| Action | Effect |
|---|---|
| `{"do": "fire", "chamber": c}` | A live round becomes spent: `fired`, the shot sample, the shot impulses. Otherwise: `dry_fired`. |
| `{"do": "extract", "chamber": c}` | The chamber round goes to the breech (`extracted`). |
| `{"do": "eject"}` | The breech round leaves the gun (`ejected` with a velocity). |
| `{"do": "strip", "feed": f}` | The top round of the feed goes to the breech, if the breech is empty (`stripped`). |
| `{"do": "chamber", "chamber": c}` | The breech round goes into the empty chamber (`chambered`). |
| `{"do": "set", "flag": f, "value": v}` | Sets a flag (`flag_changed`). |
| `{"do": "emit", "event": name}` | Emits a named event (`mechanism_event`). |
| `{"do": "detach", "feed": f}` | Releases the feed (magazine catch). |
| `{"do": "eject_all", "feed": f}` | Empties a cylinder. |
| `{"do": "impulse", "part": p, "value": v}` | Adds an impulse to a part. |

### 3.8 Conditions
A condition is a dictionary. All of its keys must be true. A list is "all of".

| Key | True when |
|---|---|
| `all`, `any`, `not` | logic |
| `input` (+ `is`, default true) | the input is on |
| `flag` (+ `is`) | the flag has that value |
| `part` + `above` / `below` | the part position |
| `feed` + `present` / `empty` / `count_at_least` | the feed state. An absent feed counts as empty. |
| `chamber` + `is` | `empty`, `live` or `spent` |
| `breech` | `full` or `empty` |
| `latch` + `active` / `holding` | the latch state |
| `mode` | the fire mode |
| `shots_since_trigger` | at least this many shots since the trigger input went on |

### 3.9 Frame and hand (G1b)
- `"fixed_frame": true` fixes the frame to the world (a gun in a vice). A definition without a `frame` block also has a fixed frame.
- `"frame": {"axis", "mass", "round_mass", "hand_mass", "hand_k", "hand_c"}` with `fixed_frame` false (the default for held guns) makes the frame a body on the recoil `axis` (toward the rear).
- The recoiling mass is `mass` + `hand_mass` + `round_mass` x the rounds in the gun + the coupled parts parked on the frame (the barrel after unlock).
- The hand couples the frame to the world: force = -hand_k x - hand_c v. Put the hand values in `tuning` (pristine and decrepit).
- Dynamic slide parts move relative to the frame with the reduced mass m M / (M + m p^2) (p = the projection of the part axis on the recoil axis).
- Springs, friction, resistances, stops, latches and the parking of a coupled part act between the part and the frame, equal and opposite.
- An impulse into the frame changes the relative speed of every other moving slide part (they keep their absolute speed).
- `shot.frame_impulse` puts the recoil straight into the frame. Use it for guns without a recoiling slide group (revolver, pump).
- The gun momentum equals the external impulses (gas) plus the support impulse (hand or vice) at every sub-step: `momentum()`, `external_impulse()`, `support_impulse()`.

### 3.10 Eject and shot
- `eject`: `dir` (the SOCKET_ejection direction), `speed`, `speed_spread`, `spread_deg`, `ref_part`, `ref_speed`, `min_scale`, `max_scale`. The speed scales with the speed of `ref_part` (a slow hand rack throws the round gently).
- `shot`: `impulses` (`[{"part", "value", "dir"}]`: the gas or blowback impulse on the parts), `recoil` (the total recoil impulse for the arms, FpRig), `spreads` (`gas`, `friction`, `spring`, `recoil`, `hand_m`), `flash_variants`.
- Each shot k gets a sample from `random_seed` and k only. The sample has factors around 1 for gas, friction, spring and recoil, a hand offset (m) and a flash variant. The gas factor scales the impulses of that shot. The friction and spring factors apply until the next shot. Put larger decrepit spreads in the tuning (decision 18b).

## 4. API and signals
Inputs and hands: `set_input(name, on)`, `pull_trigger()`, `release_trigger()`, `hold_part(part, position)`, `release_part(part)`, `apply_impulse(part, impulse)`.
Feeds and state: `insert_feed(feed, rounds)`, `detach_feed(feed)`, `load_round(feed)`, `eject_all(feed)`, `feed_count(feed)`, `feed_present(feed)`, `feed_rounds(feed)`, `feed_index(feed)`, `stack_height(feed)`, `chamber_state(chamber)`, `breech_round()`, `round_count()`, `set_fire_mode(mode)`, `fire_mode()`, `flag(name)`, `set_flag(name, value)`, `is_latched(latch)`, `latch_active(latch)`, `part_position(part)`, `part_velocity(part)`, `tuning(name)`, `shot_sample(k)`.
Frame: `frame_free()`, `frame_position()`, `frame_velocity()`, `frame_axis()`, `frame_hand_force()`, `last_frame_recoil`, `momentum()`, `external_impulse()`, `support_impulse()`, `bind_frame(node)`.
Stepping and visuals: `step(dt)`, `advance(seconds)`, `reset_state()`, `load_definition(src)`, `bind(node, parts)`, `bind_from_extras(root)`, `trace_enabled` + `trace`, `event_log`, `find_events(name)`, `last_cycle_time`, `shots`.

Signals: `fired`, `dry_fired`, `extracted`, `ejected`, `stripped`, `chambered`, `latched`, `unlatched`, `part_stopped`, `feed_detached`, `feed_attached`, `round_loaded`, `count_changed`, `flag_changed`, `fire_mode_changed`, `frame_recoiled` (shot, displacement, velocity, seconds: the frame's rearward peak after a shot), `cycle_completed`, `mechanism_event` (the names in `emit` fields). Each one also goes to the psx bus `PsxEvents` under its own name, when the project has the bus. The psx list is `res://psx/EVENTS.md`, section "First-person firearm mechanism".

## 5. Write a definition for a new gun
1. Find the action type in the table below. Copy the nearest template from `mechanisms/`.
2. List the moving parts from the psx plan (`plan.setup.fps_item.parts`). Give each part one degree of freedom. Split a part with two motions into two parts that move one node (barrel slide + barrel tilt).
3. Set `axis`, `range` and `node` for each part from the plan pivots and limits.
4. Make the part dynamic if a force moves it (slide, bolt, hammer). Make it kinematic if a hand or a trigger moves it. Make it coupled if a cam or a linkage moves it.
5. Write the forces: the return spring, the friction, the resistances (stripping, cocking).
6. Write the latches: slide stop, sear, action lock, magazine catch.
7. Write the events in the order of one cycle. Use one position for each action (extract, cock, eject, strip, chamber, fire).
8. Put every number that can change into `tuning`, with a decrepit value. Write the source of each estimate in `tuning_notes`.
9. Write the test (section 7). Run it.
10. Make the plot. Compare the slide or bolt curve with slow-motion footage. Change the tuning values until they agree.

## 6. Action-type templates
| Action type | Template | Key elements |
|---|---|---|
| Short recoil, tilting barrel (Glock, most pistols) | `glock19.json` | gas impulse on the slide, barrel `cam` couplings (locked travel, then tilt), slide stop latch on an empty magazine, striker flags cocked + reset, trigger `off_if` |
| Simple blowback, closed bolt (.22 pistols, MP5-type roller delay as a first step) | from `smg_open_bolt.json` | fire on the trigger (as the Glock), impulse on the bolt, no barrel coupling |
| Open-bolt blowback (Uzi, Sten, MAC) | `smg_open_bolt.json` | bolt starts on the sear, fire at bolt closing, sear `active_if` gives semi / burst / auto |
| Gas operated (AR, AK) | from `glock19.json` | the impulse on the bolt carrier after a delay: an event at the bullet passing the port (a part `bullet` on a timer) is open. Use a delayed impulse event (not yet built). |
| Pump | `pump_shotgun.json` | kinematic bolt driven by input `pump`, action lock latch, tube feed stripped at the rear |
| Lever, bolt action | from `pump_shotgun.json` | the hand drives the lever or the bolt (rotate part for the bolt handle, coupled slide for the bolt) |
| Break action | from `pump_shotgun.json` | a rotate part for the barrels with a latch, `eject_all` on opening |
| Revolver DA | `revolver_da.json` | hammer `cam` coupled to the trigger while `hand_engaged`, cylinder `ratchet`, a cylinder feed, `eject_all` |
| Revolver SA | from `revolver_da.json` | a drive on the hammer (thumb) and a sear latch at full cock (not yet in the template) |

## 7. Test pattern
- Write one headless test for each definition: `tests/mechanism_<gun>_test.gd`. Extend `tests/mech_test_base.gd`.
- `tests/mechanism_frame_test.gd` checks the frame: momentum within 1 % (hand, free gun, fixed frame), frame_recoiled, bind_frame, the revolver frame impulse, and prints the fixed vs hand comparison.
- `make(def_file)` makes a box node for each `node` name under a rig root at (37, 1.5, -23), away from the world origin. It binds the boxes with `bind_from_extras`.
- Step the solver with `advance()` (60 Hz frames) or `step(0.0005)` (to sample the nodes inside a cycle).
- Check the measured values against the agreed limits: travel, tilt, cycle time, rate of fire, counts, event order and times.
- Check each behaviour through its events and through the API state.
- **Conservation checks are required in every gun test** (eval issue F029: three solver bugs passed tests that checked only events and their order). For each definition, test these laws with the frame in the hand, as a free gun and with a fixed frame:
  - Momentum: `momentum()` equals `external_impulse() + support_impulse()` within 1 % at every sub-step of one full cycle.
  - Energy: the kinetic plus spring energy never rises above the energy that the gas impulse and the hand put in. Report the largest gain. A gain is a bug.
  - Couplings and contacts: momentum stays within 1 % across each pick-up (for example the slide picking up the barrel) and each stop.
- Write the conservation checks before the event checks. A definition is not done until they pass.
- Run one section in the tree with `auto_step` at 60 Hz physics.
- Print the cycle time or the rate of fire.
- End with `<NAME> TEST: PASS|FAIL (n)`.
- Run: `godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_<gun>_test.gd`.
- Plot: `godot --headless --path <project> -s res://addons/fps_anim/tests/mechanism_plot_glock.gd -- --out=<abs path>.png [--det=1]`.

## 8. Pitfalls (measured in G1)
- A coupling slope read at a table knot needs the direction of motion. At rest on the first knot the solver uses the first segment. Otherwise the impulse misses the barrel mass (the slide went 7.4 m/s instead of 5.3 m/s).
- A stiff spring that holds a part on its stop adds more speed per sub-step than the bounce takes away. The solver treats a hit no faster than one sub-step of force as resting contact. Without that rule a hammer sent 79 deg/s stop events every sub-step.
- Give a hammer restitution 0 on its stop. A bounce gives a second "hammer fell" event.
- An impulse applies at the end of its sub-step. The part starts to move one sub-step (0.25 ms) after the event time.
- The event log keeps 512 entries. A spamming event pushes the important ones out.
- A frame in the hand changes the cycle. After the rear-stop hit the hand pushes the frame forward under the slide, so the slide stays back for a while (Glock: ~20 ms). The Glock needed 18 N instead of 10.4 N for the same 52 ms.
- Book every impulse between a part and the frame through `_to_frame` / `_frame_react`. Use the same mass in a contact as in the dynamic sub-step (a mass taken from the new direction of motion leaked 0.077 kg x v per sub-step). Check with `momentum()` against `external_impulse() + support_impulse()`.
- Move the frame position after the contacts in a sub-step. Otherwise a resting contact shakes the frame and the solver never sleeps.
- Use `random_seed`, not `seed`: `seed()` is a global GDScript function.
- The definition uses Blender axes. A rotation about Blender -X is a rotation about Godot -X. Check the sign with a point on the part (the barrel rear goes down), not with an Euler angle.
- Tune a recoil-operated gun to two anchors. Anchor A is the recoil momentum (bullet + powder gas). The model gives all of it to the locked slide group. Anchor B is the cycle time, from footage or the published rate of fire. A slow cycle (Glock 52 ms) means a small net return force. Then large decrepit spring or friction spreads stall the return in the feed window. Keep the decrepit spring as strong as the pristine one. Keep the spring and friction spreads small (0.04 and 0.12). Test 60 or more decrepit shots for stalls.
- Open (eval issue F028): for the Glock, anchors A and B need a spring about 4 times weaker than the real Gen4 spring. Slow-motion footage must decide which anchor or which model assumption (for example a fixed frame) is wrong.
