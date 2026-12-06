---
name: godot-project
description: Make and update the Godot project of an asset pack (psx-pipeline) after an export. The project has a Hub and three levels. The Zoo shows every asset (generated from the manifest). The Gym shows how the player handles the props. The Museum shows the systems of the pack, working. It runs the headless smoke test. Use after psx-pipeline:export when the export engine is godot, or when the user asks to see the pack in Godot.
---

# PSX Godot project (Hub, Zoo, Gym, Museum)

Each asset pack has one Godot project: `pack.json` `godot_project` (default `~/godot-projects/<pack name>`). The project follows the idea of [Gyms, Zoos, and Museums: your documentation should be in-game](https://rystorm.com/blog/gyms-zoos-museums-your-documentation-should-be-in-game) (Robin-Yann Storm). The documentation of the pack is in the game, near the content, so it stays current with the assets.

| Level | Article definition | What the template shows |
|---|---|---|
| Zoo | "This is for 3D art assets, items, and NPCs, for VFX, audio, materials, for vignettes, and art directors." | Every asset, generated from `psx_manifest.json`. One row for each family or class. Scale references: 1 m floor grid, a 1.75 m person, a 10 cm cube. Three lighting setups (L). A label with the data of each asset. |
| Gym | "This is for character controllers, for player movement, and for character animation." | How the player handles the props: reach heights, pickup distance, throw lane, stacking table, opening parts (props up to `PsxPlayer.CARRY_MAX`, 8 kg), and station 6 push and adjust for heavier props; 7 vending, 8 shelving, 9 soft bags, 10 soft caps. Green easy, orange possible, red not possible. Teleport keys 1 to 9 and 0 (station 10). |
| Museum | "This is for technology & systems, for shaders & rendering, and for physics & prefabs." | The systems, working: lighting modes, texture filtering, collision and drop test, containers and backface culling, family atlas and MultiMesh, pixel size. Each room has text and links to the docs. |

The tool is `<helper folder>/psx-godot.sh` (the helper folder is `$PSX_HOME`, else `~/.claude/skills/psx-pipeline/psx/`). It needs `godot` (4.4 or later) and `jq`.

## After each Godot export
1. `bash psx-godot.sh sync <pack folder>`. It does these steps:
   1. It makes the project from the template if the pack has none (`init`), and records it in `pack.json` `godot_project`. It never overwrites a project that exists.
   2. It copies each exported asset (`pack.json` assets with an `export`) to `assets/<name>/<name>.glb`.
   3. It writes `psx_manifest.json` from `pack.json` and the plans. The Zoo, the Gym and the Museum read this file at each start, so no level needs manual changes.
   4. It sets the texture imports (Lossless, mipmaps on, no VRAM compression in 3D), and imports headless.
2. `bash psx-godot.sh check <pack folder>`: the headless smoke test. It tests each asset:
   - it loads, and it has a collision shape from the glTF extras (multi-body assets: every body, named `asset/Node`, and the `psx_mass` of each separate body)
   - its materials have the pack settings
   - it settles after a drop from 1 m Exit code 0 = pass.
3. If the smoke test fails, report each FAIL line to the lead with the owning stage (export, detailing, materials-assembly). Do not change the project scripts to make a test pass.
4. Record the project path and the smoke test result in the plan log, and in the `pack.json` asset entry (`godot`: "smoke pass" or "smoke fail").

## Other commands
- `sync <pack> --code`: also copy the template scripts again (after a plugin update). This overwrites `psx/`, `hub/`, `zoo/`, `gym/`, `museum/` and `tests/`. Do not use it if the user changed those scripts.
- `zoo-shots <pack>`: screenshots of the Zoo for each lighting setup, compared with the last run (percentage of changed pixels). It opens a window, so run it only when the user can see the screen or asks for it.
- `open <pack>` (editor) and `play <pack>` (the hub): only when the user asks.

## Rules
- Do not edit `assets/` or `psx_manifest.json` by hand. `sync` writes them.
- `psx/psx_prop.gd` (class `PsxProp`) is for the game too. It builds the collision from the glTF extras. It also sets the materials for the lighting mode: per-vertex for hybrid and engine, unshaded for painted, Nearest Mipmap, back faces culled.
- `PsxProp.open_part()` opens a moving part from its `psx_interact` data (detach, hinge, slide). A detached part (a cap) becomes its own physics body. Use it with `await`.
- Multi-body assets: a top-level GLB node with the glTF extra `psx_body: "separate"` (plus its own `psx_collision*` and `psx_mass`) becomes its own physics prop (a pair of shoes: two bodies). Unmarked nodes stay one body as before. The Zoo shows one exhibit with the bodies at their GLB positions; the Gym puts the asset on stations 1-5 when each body is <= 8 kg, and each body is picked up, thrown and stacked on its own (psx-pipeline:godot-behaviours).
- `PsxProp.interactive = false` for showcase props: the player cannot aim at them, pick them up or open them.
- Godot 4.3 and later import glTF extras as node metadata. If the smoke test reports "no psx_collision in the glTF extras", examine the export (`export_extras`) first.

## Moving parts in the game (PsxProp)
`PsxProp.part_role()` sorts the moving parts by their `psx_interact` extras:
- **lift**: a slide on the Blender Z axis (a gas-lift post). `adjust_lift(m)`, keys: mouse wheel or X / Z.
- **swivel**: a free hinge (`psx_max - psx_min >= 359`) above 0.15 m (a chair seat). `turn_swivel(deg)`, keys: Shift + wheel or C.
- **caster**: a free hinge below 0.15 m. It turns to trail behind the motion. A prop with casters gets low friction, so it rolls.
- other parts (caps, lids, doors, drawers): Q, `open_part()`.
Props heavier than `PsxPlayer.CARRY_MAX` (8 kg, the manifest `mass`) cannot be picked up. The player pushes them by walking into them. The smoke test moves each lift to its limits, turns each swivel and pushes each prop with casters.

## Family atlas with offsets (pipeline 1.11)
A family with `variant_strategy: "atlas_offset"` is one GLB: one mesh, one atlas texture, and the `psx_variants` UV offsets in its glTF extras. `PsxProp` replaces its materials with `psx/psx_atlas.gdshader` (one shared material) and sets the instance uniform `cell_offset` from `PsxProp.variant`.
- Game code: `var can := PsxKit.prop(PsxKit.asset("soda_can_330"), false, "funta")`, then `add_child(can)`. Change it at run time with `can.set_variant("pepzi")`. `can.variants()` lists the names. The prop stays a normal RigidBody3D: the player picks it up and throws it.
- The manifest has `variants` (from the `pack.json` entry). The Zoo shows one exhibit for each variant in the family row; the Gym cycles the variants; the Museum shelf mixes them in one MultiMesh (`INSTANCE_CUSTOM.xy`, `use_custom = true`).
- The smoke test sets every variant and checks the offset on each mesh.

## Skins (pipeline 1.14)
An asset can ship extra base-colour textures for the same model in `<asset dir>/export/skins/<skin>.png`, listed in its pack.json entry as `skins`. `sync` copies them; game code: `PsxKit.prop(PsxKit.asset("vending_machine"), false, "kooka_kola")` or `machine.skin = "pepzi"` at run time.

## Presets, deterioration and reusable behaviours (pipeline 1.17)
- **Presets** (`PsxPreset` Resources in `res://psx/presets/`): every tunable behaviour keeps its numbers there, each setting with a pristine value `x` and a decrepit value `x_decrepit`; `preset.v("x")` blends them by `PsxTuning.deterioration`. The user edits a preset in the Inspector and saves; a running game reloads it within 0.5 s (`PsxTuning.live(path)` returns one shared, live instance). `psx-godot.sh sync --code` never overwrites an existing preset file.
- **Deterioration:** a `PsxSceneState` node in a level (0 = pristine, 1 = decrepit). No node = pristine. The Gym has one; `[` and `]` step it by 0.1.
- **Palette:** colour shifts snap to the pack palette (`PsxTuning.snap`, from `pack.json` `style.palette` via the manifest). Add a colour to the pack palette when a light or tint needs one (for example `tube_white`, `tube_green`).
- **PsxFlicker** (reusable, `PsxFlickerPreset`, default `vending_light.tres`): a child of any Light3D; waver (speed, intensity, tone) plus fluorescent bursts (how often, length, rate, depth, tone), a tint (per light: `tint_override`), optional `glow_meshes` / `glow_materials` flickering in sync, a seed per light. PsxVending adds one (light + display glow; the LED stays steady; `flicker_on`, `flicker`, `flicker_seed`).
- Tests: `tests/presets_test.gd` (load, blend, live reload, flicker limits, bursts, palette, vending wiring).

## Shelf stock and prices (pipeline 1.18)
- Shelf and hook stock stays frozen until a prop, a woken item or the player hits it faster than its `PsxStockPreset` (default `stock_physics.tres`, 0.5 m/s each; a `PsxStoreArea` box sets its own preset for the stock inside). Woken items stay ordinary rigid bodies. Vending lane cans never wake.
- Prices show when the player aims at an item, under the key hint: "Talkers  $1.20" (shelf stock, vending buttons). The currency is the project setting `psx/store/currency_symbol` (default "$").
- Gym station 8 (SHELVING) stands in a `PsxStoreArea` (blue floor outline, default preset).
- Tests: `tests/stock_test.gd` (wake speeds, cascade, player bump, store area override, vending cans, hover prices, no price labels).
- Fill (1.19): the gondola kit has 0.60 m bays; shelves hold 7 cans per row; `fill_fraction` 0.5 (default) stocks half the rows that fit (rounded up), spread front to back; leaning family bags packed at the back; each peg row has 2 hooks with 2 bags each, spread along the hook. Station 8 and the Zoo exhibit are placed from the kit's sizes.
- Store layout (1.19): facings and fill come from `PsxStoreLayout` (`psx/presets/store_layout.tres`: 5 facings per bay level spread evenly, 1 family bag centred, fill 0.5; edit it while the game runs and the shelves restock). A `PsxStoreArea` can set its own `layout` for the gondolas inside it; station 8's area leaves it empty (= the default). Gym island: 205 items (wall unit 54); Zoo exhibit: 104.

## Soft caps (unreleased)
- Manifest `soft_preset` ("bag" or "cap", from `plan.setup.soft_body.preset`); `PsxKit.prop` builds `PsxSoftCap` for "cap" (`soft` stays false for caps: no shelf leaning).
- Gym station 10 SOFT CAP (key 0): the blue button drops a 2 kg box on a cap (the crown squashes 40 % and the box sinks with it; stand on the cap for full squash); the red button launches a cap at the wall at 9 m/s (lasting crush, only above 6.5 m/s); pick the crushed cap up (E) and it pops out. Preset `res://psx/presets/soft_cap.tres` (live).
- Tests: `tests/soft_cap_test.gd`.
