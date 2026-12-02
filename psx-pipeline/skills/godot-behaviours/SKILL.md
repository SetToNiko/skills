---
name: godot-behaviours
description: Conventions for the Godot side of PSX assets and environments (psx-pipeline) — behaviour scripts on PsxProp, reusable component nodes (PsxFlicker), live presets with pristine/decrepit values (PsxPreset, PsxTuning), the scene deterioration state (PsxSceneState), pack-palette colours, Jolt pitfalls and headless test patterns. Use when writing or changing asset or environment behaviour in the pack's Godot project (psx-pipeline:engine-dev).
---

# Godot behaviours (pipeline 1.17)

## Where code lives
- Template: `$PSX_HOME/godot/` (`psx/` scripts and shaders, `psx/presets/*.tres`, `hub/ zoo/ gym/ museum/ tests/`). `psx-godot.sh sync <pack> --code` copies it into the project; existing preset files are never overwritten (the user tunes them).
- Assets arrive through `psx_manifest.json` (`PsxKit.assets()`, `PsxKit.asset(name)`, `PsxKit.prop(a, frozen, variant)`). The manifest also carries the pack palette (`pack.palette`).
- Coordinates: Blender (x, y, z) -> Godot (x, z, -y) (`PsxVending.b2g`). Blender front -Y = Godot +Z.

## Building blocks
| Class | Use |
|---|---|
| `PsxProp` (RigidBody3D) | every asset prop: collision from extras, family atlas variants, lifts/swivels/casters |
| `PsxSoftBag` | soft props, preset "bag" (psx-pipeline:soft-body) |
| `PsxVending`, `PsxGondola`, `PsxButton` | machines, shelving kits, Gym buttons |
| `PsxPreset` (Resource) | base of every preset: setting `x` + `x_decrepit`, `v("x")` / `f("x")` blend by deterioration |
| `PsxTuning` | `live(path)`: one shared, live-reloaded preset instance (polls file times every 0.5 s); `deterioration`; `snap(colour)` to the pack palette |
| `PsxSceneState` (Node) | a level's deterioration 0..1 (no node = 0) |
| `PsxFlicker` (Node) | reusable light flicker; child of any Light3D; `glow_meshes` / `glow_materials` in sync |
| `PsxPixelText` | pixel-font labels (prices, LED) |

## Rules
1. **Tunable numbers are presets.** A new behaviour gets a `PsxPreset` subclass (`@export_group` per topic, `@export_range` with a `##` doc line, a `_decrepit` twin per setting) and a default `.tres` in `psx/presets/` (only the script reference; defaults live in the script). Nodes take `@export var preset` and fall back to `PsxTuning.live("res://psx/presets/<name>.tres")`. Read values each frame with `preset.f()` so edits and deterioration apply live.
2. **Reusable components are nodes** that drive their parent (like `PsxFlicker`), so they work on any compatible node and on hand-placed scenes. Code-built assets add the same node themselves.
3. **Colours that change at run time snap to the pack palette** (`PsxTuning.snap`). If a needed colour is missing, add it to `pack.json` `style.palette` (lead) and say so.
4. **Idle costs nothing:** resting props turn `set_physics_process(false)` and wake on events (pickup, hit, `sleeping_state_changed`). Frozen stock on shelves stays frozen.
5. **Each instance its own randomness** (a seed export; 0 = random), so neighbours do not move or flicker in sync.
6. Player hooks: `on_pickup()`, `on_drop(impulse)`, `hold_target(hand)` (props held off-centre), `brush(velocity)` (soft props near the player). The player drops a held prop stuck more than 0.5 m away after it reached the hand.
7. Shader effects per instance use `instance uniform`s (atlas `cell_offset`, soft `soft_*`); shared code goes in a `.gdshaderinc` included by both atlas shaders.

## Jolt / Godot 4.7 pitfalls (measured)
- `SoftBody3D`: set its transform BEFORE `add_child` (else its points start at the origin); pinned points ignore `spatial_attachment` (move them with `PhysicsServer3D.soft_body_move_point`); pressure is extremely sensitive. The soft-prop design avoids SoftBody3D entirely (rigid body + shader).
- `penetration_slop` default 0.02 m sinks small props visibly; the template sets 0.004.
- A frozen body's velocity stays at its last value: zero it when you freeze.
- `get_modified_time` has a 1 s resolution: a test that re-saves a file waits more than 1 s.
- Gondola shelf collision boxes enclose the front lip (top 1.5 cm above the nominal shelf height); the end-cap back panel sits about 1.5 cm in front of its nominal back line.

## Tests
- One headless script per feature in `tests/` (`extends SceneTree`, `_run.call_deferred()`, `PASS/FAIL` lines, a final `<NAME> TEST: PASS|FAIL (n)` line), plus `smoke.gd` (`psx-godot.sh check`). Existing: `smoke.gd`, `soft_bag_test.gd`, `presets_test.gd`.
- Measure against the agreed numbers (angles, distances, timings, counts), test away from the world origin, and check that no unwanted cost runs (idle props, no SoftBody3D).
- Load each level headless (`res://<level>/<level>.tscn --quit-after 120`) and grep for script errors.
