# Item archetypes — parts, helper markers, hand plan, clips

Motion types → bone setup (all parts are children of `item_root` unless noted):
- **slide**: travels along one local axis → bone axis along the travel, `F.limit_slide(rig, bone, "Y", lo, hi)`
- **hinge**: rotates about one axis → head on the hinge line, `F.limit_hinge(rig, bone, "X", lo, hi)`
- **spin**: free rotation about one axis (cylinder, cap) → head on the spin axis, lock the other two
- **detach**: leaves the item (mag, pin, cap, shell, tab) → plain bone, bone axis = removal direction,
  NO limit constraint; hands grab it via `<part>_grip` marker / Child Of
- **hide**: bites, wrapper pieces, consumed contents → own bone, scaled to 0 on the frame it vanishes
  (2-key snap: scale 1 on frame n-1, 0.001 on frame n; survives FBX/glTF; no events needed)

Hand plan notation: R = right hand (dominant), L = left. "→" = Child Of target switches
(`F.switch_parent`). Default: `hand_CTRL_R` follows `weapon_socket`; `hand_CTRL_L` follows a grip.
Markers in the tables (grip_R, grip_L, sight_point, <part>_grip) are built as exported IK bones
named `ik_grip_R`, `ik_grip_L`, `ik_sight`, `ik_<part>_grip` — the Godot runtime aims hands at them
(clip events `ik_L=ik_<part>_grip` switch targets). Suggested runtime IK mode per archetype:
firearms/melee/throwables CORRECT; utility/consumables DRIVEN is often enough.

Clip frame counts are @30 fps starting points — see `../../fps-animate-actions/references/timing.md`.

## Firearms

| Subtype | Moving parts (motion) | Markers | L-hand targets | Extra clips |
|---|---|---|---|---|
| Pistol | slide (slide, -Y ~0.15×len), mag (detach), trigger (hinge), hammer (hinge, opt) | grip_R, grip_L, sight_point, mag_seat | socket → mag → socket | fire_last (slide locks back), reload_empty |
| Rifle / SMG (AR-style) | charging_handle (slide), bolt (slide, visible in port), dust_cover (hinge), mag (detach), selector (hinge), trigger | grip_R, grip_L (handguard), sight_point, mag_seat, charging_handle_grip | handguard → mag → handguard → charging_handle (reload_empty) | reload_empty, firemode_switch |
| Pump shotgun | pump (slide, +Y toward player), shell (detach, one bone reused), trigger, loading_gate (hinge, opt) | grip_R, grip_L (pump), sight_point | pump ↔ shell (prop_L) | fire (incl. pump), reload_start, reload_shell_loop, reload_end |
| Break-action | barrel (hinge at the pivot pin), latch (hinge), shells ×2 (detach/eject) | grip_R, grip_L, sight_point | fore-end → shells (prop_L) → fore-end | reload (open, eject, insert, close) |
| Bolt-action | bolt (hinge THEN slide: two bones — bolt_rot child of item_root, bolt_slide child of bolt_rot), mag or stripper clip, trigger | grip_R, grip_L, sight_point, bolt_grip | handguard; R → bolt_grip for the cycle | fire_cycle (bolt after shot), reload (round-by-round option) |
| Revolver | cylinder_crane (hinge out), cylinder (spin, child of crane), ejector (slide), hammer, trigger, speedloader (detach, opt) | grip_R, grip_L, sight_point | grip → cylinder → prop_L (speedloader) | reload (swing out, eject, load, close) |
| LMG (box/belt) | feed_cover (hinge), box (detach), belt (hide segments), charging_handle, bipod (hinge, opt) | grip_R, grip_L, sight_point | handguard → cover → box → handguard | reload (long, 120–180 f) |

Firearm holds (poses): `pose_idle`, `pose_ads`, `pose_sprint`, `pose_low_ready`, `pose_reload_hub`, `pose_inspect`.
Firearm stages: `draw`, `holster`, `fire`, `fire_ads`, `dry_fire`, `reload_mag_out`, `reload_mag_in`,
`reload_chamber` (+ `_a/_b` variants), `inspect`. Sequences: tactical = [reload_mag_out, reload_mag_in],
empty = [+ reload_chamber]. (v0.1 monolithic names `reload`, `idle_loop`… remain valid for authored loops.)
Events: `fire`, `shell_eject`, `mag_detach`, `mag_attach` (also `mag_spawn` when the hidden mag
is swapped for a full one), `slide_release`, `chamber`, `shell_insert`, `dry_click`.

## Melee
| Subtype | Parts | Markers | Hands | Clips |
|---|---|---|---|---|
| Knife | blade (fixed), opt. folding blade (hinge) | grip_R | R only; L free (idle pose) | idle_loop, walk_loop, sprint_loop, draw, holster, attack_light (alt _a/_b), attack_heavy, inspect |
| One-hand blunt (bat one-handed, pipe, wrench) | none | grip_R, grip_L (pommel/second hand for heavy) | R; L → grip_L during heavy | + attack_heavy_charge_loop, attack_heavy_release |
| Two-hand (axe, sledge, bat) | none | grip_R (lower), grip_L (upper) | both on socket grips | attacks are bigger: needs clavicles |
Events: `hit_start`, `hit_end` (damage window), `whoosh`, `impact` (only for scripted hits).

## Throwables
| Subtype | Parts | Markers | Hands | Clips |
|---|---|---|---|---|
| Frag grenade | body, spoon (hinge), pin (detach → prop_L via Child Of) | grip_R, pin_grip | R holds; L → pin_grip, pulls pin | draw, idle_loop, pull_pin, cook_loop (opt), throw, throw_underhand, (re-equip uses draw) |
| Molotov | bottle, rag (fixed) + lighter as prop_L | grip_R | L holds lighter (prop), lights rag | draw, light, idle_lit_loop, throw |
| Flashbang/smoke | as frag | | | as frag |
Events: `pin_pull`, `spoon_release`, `release` (spawn projectile, hide item), `ignite`.
Throw: animate `weapon_socket` all the way to release; item hidden by the engine at `release`;
arm follow-through continues after. Clavicles strongly recommended.

## Utility items
| Item | Parts | Markers | Clips / events |
|---|---|---|---|
| Flashlight | button (slide/hinge), opt. head twist (spin) | grip_R or grip_L (left-hand light) | draw, idle_loop, walk_loop, toggle (`light_toggle`) |
| Medkit | lid (hinge), latch (hinge) | grip_L (carry), lid_grip | use (`heal`), draw/holster |
| Syringe / injector | plunger (slide), cap (detach) | grip_R, plunger_grip | use (`inject`) |
| Phone / map / notebook | screen/pages (hinge, may be several), opt. map unfold (hinge chain) | grip_L, grip_R | raise, idle_loop, lower, swipe (`interact`) |
| Tool (wrench, crowbar) | as melee | | use (`use_hit`), plus melee clips |
| Keycard / key | none | grip_R | use (`use`) |

## Consumables (often PSX-pipeline assets)
| Item | Parts | Markers | Hands | Clips / events |
|---|---|---|---|---|
| Soda can | tab (hinge at its rivet), body | grip_R, tab_grip | R holds; L index → tab_grip | draw, open (`open`, fizz), drink_loop (`gulp`), finish (`consume`) |
| Bottle (water/soda/glass) | cap (spin + detach, 2-stage), body | grip_R, cap_grip | L twists cap (cap → prop_L after it detaches) | open (`cap_off`), drink_loop, finish (`consume`) |
| Chip bag | bag_body, top_flap_L/R (hinge, tear open), contents_hide (hide) | grip_L (bag), grip_R | L holds bag; R reaches in → prop_R (single chip prop) | open (`tear`), eat_loop (`crunch`), finish (`consume`) |
| Canned food | lid (hinge, pull-ring tab first: ring (hinge) → lid (hinge)), contents_hide | grip_L, ring_grip | L holds; R pulls ring | open (`open`), eat_loop (spoon/fork as prop_R), finish |
| Chocolate / granola bar | wrapper_flap_01..n (hinge), bite_01..n (hide), wrapper (hide at end) | grip_R, flap_grip | R holds; L peels flaps | unwrap (`unwrap`), bite (×n, each hides next bite bone: `bite`), finish (`consume`) |
Consumable holds: `pose_idle`, `pose_mouth`. Stages: `draw`, `open`, `drink`/`bite` (repeatable,
start/end on pose_mouth or pose_idle), `finish`, `holster`. Often IK mode DRIVEN for prototypes.
Soft packaging (chip bag) stays rigid low-poly: use 2–4 hinge flaps instead of cloth.
