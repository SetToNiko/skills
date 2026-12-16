# Changelog

## Unreleased
### Added
- Generic firearm mechanism (eval fps_glock G1, decisions 16b, 17, 17b, 18, 18b): `FpMechanism` (Node) and `FpMechanismDef` in the fps_anim addon. One JSON definition per gun: parts with one degree of freedom (slide / rotate; dynamic, kinematic, coupled), springs, dampers, Coulomb friction, position-window resistances, stops with bounce, latches (sticky engage / release or level `active_if`), cam and ratchet couplings (conditional), drives from inputs (`off_if`), events at part positions with actions (fire, extract, eject, strip, chamber, set, emit, detach, eject_all, impulse), box / tube / cylinder feeds, chambers, flags, fire modes as sear logic, the eject block and a seeded random sample per shot. Fixed sub-steps (4000 Hz default: 67 per 60 Hz frame), exact stop / latch clamps, events at the interpolated crossing time, sleep at rest. Tuning values with pristine / decrepit twins (PsxPreset pattern), `deterioration`, `follow_scene_deterioration` (PsxTuning), `live_reload`. Signals for every event, re-emitted on the psx bus `PsxEvents` when the project has it; node binding by the glTF extra `psx_part`.
- Definitions `mechanisms/glock19.json` (striker-fired short recoil, tilting barrel, slide lock on empty, 15+1, magazine catch, trigger reset, dead trigger after a dry fire; tuned to anchor A recoil momentum 2.90 N s and anchor B 52 ms cycle, to refine with footage), `revolver_da.json`, `pump_shotgun.json`, `smg_open_bolt.json`.
- Headless tests `tests/mechanism_glock_test.gd`, `_revolver_`, `_pump_`, `_smg_`, `_random_` (determinism, decrepit spreads) on `tests/mech_test_base.gd`, and `tests/mechanism_plot_glock.gd` (PNG of slide and barrel tilt against time, Image only).
- Draft skill `skills/fps-mechanism/SKILL.md` (definition format, every element, how to write a definition, action-type templates, test pattern, pitfalls).
- Frame and hand recoil (G1b): the frame is a body on the recoil axis coupled to the world by the hand (`frame` block: mass, round_mass, hand_mass, hand_k, hand_c; `fixed_frame: true` = a gun in a vice). Slide forces, stops, latches and the barrel parking act between slide and frame; momentum is conserved (`momentum()`, `external_impulse()`, `support_impulse()`); `shot.frame_impulse` for revolvers and pumps; signal `frame_recoiled(shot, displacement, velocity, seconds)` + `last_frame_recoil`, `frame_position()`, `frame_velocity()`, `frame_hand_force()`, `bind_frame(node)` (for FpRig later). Coupled-part pickup keeps momentum. glock19: recoil_preload 10.4 -> 18 N to keep the 52 ms cycle in the hand; all four definitions have frame blocks. Test `tests/mechanism_frame_test.gd`; the plot has a frame panel.
### Changed
- `fps-godot-runtime`: install list with the mechanism files, the import step, and how FpRig and FpMechanism work together.
### Checked
- The existing addon scripts (`second_order_dynamics.gd`, `fp_pose_modifier_3d.gd`, `fp_socket_modifier_3d.gd`, `fp_rig.gd`, `fps_post_import.gd`, `fps_event_relay.gd`) parse on Godot 4.7.2 (eval issue F005). They were not run in a scene yet.


## 0.4.0 — 2026-12-16
### Added
- Lead skill `SKILL.md` (skill `fps-rig`, runs in the main session), with the content of the director agent plus: the psx-pipeline interview style, the psx-pipeline handoff (models come from psx-pipeline assets; the lead loads the psx-pipeline skill for a missing model), the file layout in `<asset dir>/fps/`, the fps plan, efficiency rules (model per agent, resume at gates, handoff notes, small screenshots, saved scripts, pack stage log, two tracks) and the deferred Gym integration.
- Agents: `model` defaults (rigger inherit, animator opus, exporter sonnet, process reviewer inherit), a "Working efficiently" section and a handoff note `fps/handoff.md` after each run.
- `knowledge/decisions.md`: the v0.4 decisions.
### Changed
- `fps-rig-director` is a thin wrapper that loads the `fps-rig` skill.
- `fps-setup`: preconditions (Blender MCP, psx-pipeline, asset pack); intake one question per message; models appended from the psx `.blend` files; orientation fixed in the fps file only; files in `<asset dir>/fps/`.
- The fps plan `<item asset dir>/fps/plan.json` (read and written with psx_job) replaces `fps_brief.md` in every skill and agent. The run log moves to `<item asset dir>/fps/fps_runlog.jsonl`.
- `arms_master.blend` lives in `<arms asset dir>/fps/`.
### Fixed
- `fps-setup` named a `psx-asset-artist` agent that does not exist.

## 0.3.0 and earlier
See `knowledge/decisions.md`.
