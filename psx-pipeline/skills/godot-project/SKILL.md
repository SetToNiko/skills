---
name: godot-project
description: Make and update the Godot project of an asset pack (psx-pipeline) after an export. The project has a Hub and three levels. The Zoo shows every asset (generated from the manifest). The Gym shows how the player handles the props. The Museum shows the systems of the pack, working. It runs the headless smoke test. Use after psx-pipeline:export when the export engine is godot, or when the user asks to see the pack in Godot.
---

# PSX Godot project (Hub, Zoo, Gym, Museum)

Each asset pack has one Godot project: `pack.json` `godot_project` (default `~/godot-projects/<pack name>`). The project follows the idea of [Gyms, Zoos, and Museums: your documentation should be in-game](https://rystorm.com/blog/gyms-zoos-museums-your-documentation-should-be-in-game) (Robin-Yann Storm). The documentation of the pack is in the game, near the content, so it stays current with the assets.

| Level | Article definition | What the template shows |
|---|---|---|
| Zoo | "This is for 3D art assets, items, and NPCs, for VFX, audio, materials, for vignettes, and art directors." | Every asset, generated from `psx_manifest.json`. One row for each family or class. Scale references: 1 m floor grid, a 1.75 m person, a 10 cm cube. Three lighting setups (L). A label with the data of each asset. |
| Gym | "This is for character controllers, for player movement, and for character animation." | How the player handles the props: reach heights, pickup distance, throw lane, stacking table, opening parts (props up to `PsxPlayer.CARRY_MAX`, 8 kg), and station 6 push and adjust for heavier props; 7 vending, 8 shelving, 9 soft bags, 10 soft caps, 11 containers, water and boxes, 12 vehicles. 13 physics QA (Backspace: physics doors, crumple zones, the bail carry, the game-event board). Green easy, orange possible, red not possible. Teleport keys 1 to 9, 0 (station 10), - (station 11) and = (station 12). |
| Museum | "This is for technology & systems, for shaders & rendering, and for physics & prefabs." | The systems, working: lighting modes, texture filtering, collision and drop test, containers and backface culling, family atlas and MultiMesh, pixel size, multi systems (room 7), NORMAL MAPS off / on (room 8: every asset twice under circling lights, N toggles), DETERIORATION (room 9: every affected prop on an arc in view from the lever, a readout; keys 1-9). Each room has text and links to the docs. |
| Levels | (step 10b) | The assembled scenes, e.g. `multi`: the Hub's 4th door (key 4). |
| Bench | (physics QA B0) | `res://bench/stock_bench.tscn`: the multi level's stock in 3 variants (frozen real props, look-only MultiMesh, sleeping real props), measured on screen; `play <pack> bench`. |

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

## Running the tests: `psx-godot.sh test <pack> [-j N] [name ...]` (physics QA run B)
- Use it for EVERY full test run (engine-dev, exporter): one `--import`, then every `tests/*.gd` that extends SceneTree
  (or only the named ones) IN PARALLEL, one log per test in `<project>/.psx_test/logs/`, one PASS / FAIL table
  (seconds and peak RSS per test), the full log of each failing test, exit code 0 = all passed.
- Default `-j`: as many as the machine allows: MemAvailable x 0.85 / the largest peak RSS measured per headless test
  (the last run's numbers, `<project>/.psx_test/rss.tsv`; 600 MB before the first run), at most the number of cores.
  Measured (24 cores, ~6 GB free, 220-340 MB per test): -j 16-18; 22 tests: sequential 662 s, parallel 132-160 s (the
  batch takes as long as its longest test, player_qa_test ~129 s).
- Tests that must run alone (timing benchmarks) carry `## psx:serial` in their first 30 lines and run after the batch
  (`bench_physics_stock.gd`). Do not make a test serial because it writes a file: give it its own output folder
  (`PsxTuning.test_out()`, the runner's PSX_TEST_OUT) and edit presets on a copy (`PsxTuning.sandbox(path)`:
  surface_test edits its own materials.tres, never the shared one a running game reads).
- `.psx_test/` has a `.gdignore` (Godot never imports the logs).

## Other commands
- `play <pack> multi`: the multi level (`levels/multi/multi.tscn`); `sync --code` also copies `levels/` (recursively).
- `play <pack> bench`: the B0 physics step benchmark (`bench/stock_bench.tscn`; `sync --code` copies `bench/`). Keys 0-3 build a variant (0 none, 1 frozen, 2 look-only, 3 sleeping), M measures it, T runs all four and shows the table; E on a look-only item promotes it to a real prop and takes it. `godot --path <project> res://bench/stock_bench.tscn -- --bench-auto` prints the windowed table and quits; `tests/bench_physics_stock.gd` the headless one. The stock layout is harvested from the multi level once and cached in `res://bench/stock_layout.json` (delete it after the level changes).
- Note: `sync --code` also runs the data sync (copies the exported assets, rewrites the manifest, closes a running game). While another specialist is exporting, copy only the code folders.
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

## Building kits (unreleased)
- Manifest `kit: "building"` (building_kit): a `PsxBuilding`, not a prop (psx-pipeline:godot-behaviours, "Building kit"). In the editor: add a `PsxBuilding` node, pick "Piece to add" and press "Add piece", move and turn pieces with the gizmo (the pivot snaps to 0.25 m, the rotation to 5 degree steps about every axis: pieces may be tipped over; the step is the pack's `grid.rotation_step_deg`); decals stick to the nearest wall, floor decals (`psx_decal_floor`, ground kit) lie flat on the nearest floor tile; decals with threshold 0 always show; add a `PsxSceneState` and drag its slider to see the decals fade in. Save the building as a normal .tscn.
- Several building assets (building_kit + building_openings): one `PsxBuilding` offers the pieces of all of them (one picker list, shared materials). Door leaves, the noren and the window card click onto their door frame / doorway / window when dragged within 0.5 m (a leaf into the outer or inner track). Glass panes and handles come with their piece. In the game: door frames and doorways have collision only on jambs, head and threshold (walk through); glass blocks (thin box); a leaf slides open and shut with E (or Q), and slides when the player walks against it along the door or a prop pushes it (step 10a); a sliding frame's `locked` (Inspector, default off) keeps its leaves shut (E: "locked") and turns a Kit_OpenSign near it to 準備中 (unlocked: 営業中); the noren has no collision (walk through, it parts); a window card's `cell` picks dark / pink curtain / beige blind.
- Facade (building_facade; step 10a systems): sign caps + middles (a middle's `row` picks its sign row: 0 洋酒・日本酒, 1 まるや, 2 丸屋酒店; its panel glows and it carries a warm light, `lit` on/off, the building's power; preset `res://psx/presets/sign_light.tres`: pristine steady, decrepit flicker and one panel may go dark), awning brackets + canvases (`tint`, default multi red; `extended` 0..1 in the Inspector for the whole awning; in the game hold E on the crank rod of the left bracket to roll it up / out, the mouse wheel steps it, Q cranks to the end; the valance sways in the wind and rolls up with the canvas; preset `building.tres` "Awning"), the wall plate. Off-grid facade pieces use `grid_offset` in the Inspector (awning (0, 0.1, 0.12): roller at 2.85 m; plate (0, 0, 0.05): pillar face). Pillars are their own 0.25 m bays.
- Zoo: a building yard per building asset after the rows: every piece of that asset in a row (decals on the widest walls); behind the first, the sample shop front `res://zoo/multi_shopfront.tscn` (the "multi" front, 6.5 m, like the facade review render: pillars as own bays, vending niche and store bay open, 1.5 sliding door with 2 leaves + 1.5 shop window with transoms, WallPart fill, lit sign box with 3 rows and 3 lights, red awning, licence plate, 3 upper windows with the 3 cards, the padlocked store-room door with the closet and the wall shelf behind it; on the right return the services: downpipe from the hopper under the parapet to the shoe with clamps every 1 m, conduit with junction box, the tap at 0.6 m over the hose hook (E: water), the insulator bracket at 2.8 m), and one deterioration lever (Q: 0, 0.25 .. 1; `[` / `]` step 0.1; the Zoo has a `PsxSceneState`).
- Store-room doors (building_storeroom, interim): hinged leaves mount on their frame's hinges (left / right) and swing 100 deg outward with E; the frame's `locked` (default on) hangs a padlock on the left leaf: the door stays shut until B on the padlock pops it off as a loose 0.3 kg prop; then E on the hasp bar flips it, then E opens each leaf. `PsxBuilding.restore_padlocks()` resets it.
- Services (building_services, step 3c interim until step 9): pipes, conduit, hopper and shoe snap with their `grid_offset` (pipe axis 0.07 m, conduit 0.035 m in front of the wall face; static, thin boxes); clamps, junction box, hook, bracket on the wall face. The tap: E (or Q) turns its handle 0 -> 90 deg and back (preset `building.tres` "Water": `tap_speed`); while it is open a simple water stream falls from the spout to the floor with a small splash (drops, speed, stream length, colour "water"; it fills a bucket or bowl under it, batch 7b). Every SOCKET_anchor* is a `PsxCableAnchor` (group `psx_cable_anchors`) for the cables of step 9. Horizontal runs: roll a straight 90 deg (it keeps its wall offset) after an elbow; the Zoo conduit turns at 2.65 m toward the insulator bracket and runs 0.25 m along the wall with a clamp.
- Gym and Museum skip building kits (not a prop to carry, push or drop).

## Pole kits (unreleased, step 5)
- Manifest `kit: "pole"` (utility_pole): modules for `PsxPole`, not props (psx-pipeline:godot-behaviours, "Pole kit"). In the editor: add a `PsxPole` node and set `shaft` (concrete / wood / steel), `crossarms` 0-3, `insulators_per_arm` 2-6, `side_anchors` (heights) + `side_anchor_angle`, `sign_mounts` (PsxPoleSign: height of the bottom edge, side angle, cell), `sleeve` / `plate` / `step_bolts`; it rebuilds at once; the pivot snaps to 0.25 m and 5 deg. Preset `res://psx/presets/pole.tres`.
- Zoo: a pole yard after the building yards (the multi pole, a wood pole with 2 arms x 4, a steel post with 2 signs); the multi pole also stands at the left corner of `res://zoo/multi_shopfront.tscn` (`MultiPole` at (0, 0, 1.75): concrete, 1 arm x 3 on the street side, side anchor at 7.5 m toward the insulator bracket on the upper front (adjustment 2; its conduit runs along under the parapet and down the right return to the breaker box), signs 居酒屋 花子 2.0-3.25 m and 小料理 さくら 3.4-4.65 m). Static: the player walks into the shaft. Cable anchors `anchor_<arm>_<n>` / `anchor_side_<n>`; batch 7d hangs the service drop (`MultiPole/anchor_side_0` -> `Svc_InsulatorBracket/0`) and 2 street wires on them (PsxCable).
- Gym and Museum skip pole kits. Smoke test: a full PsxPole (3 x 6, 4 side brackets, 4 signs): every contract module and extra, anchor sockets, crossarm / sign boxes, body, materials.
- Tests: `tests/pole_test.gd` (synthetic modules until the GLB is exported, then the GLB automatically).

## Surface layers (unreleased)
- `sync` copies pack.json `materials` into the manifest (`pack.materials`). The live preset `res://psx/presets/materials.tres` (`PsxMaterialLibrary`) holds one setting per type and field (`bare_metal/roughness`, `..._decrepit`, metallic, specular, bump, emission); unedited values follow pack.json. Edit it in the Inspector while the game runs: every material of that type changes within 0.5 s; deterioration blends to the decrepit values (more bump).
- Materials with normal / ORM / emission maps (glTF) keep them and are shaded per pixel; materials without maps look as before. `sync --code` turns `force_vertex_shading` off in the project (it hid the normal maps).
- Zoo: the "Material library" panels left of the asset rows, under a sweeping light. Tests: `tests/surface_test.gd`.

## Fixtures (unreleased)
- A pack entry with `tier: "fixture"` (+ `grid_footprint`, `static`) is a static `PsxFixture` (`PsxKit.fixture(a)`), not a prop: no RigidBody3D, one box per collision part, its footprint box snaps to the 0.25 m grid. The manifest carries `tier`, `grid_footprint`, `static`, `component_of`. The Zoo shows it on the floor with its footprint outline; Gym and Museum skip it; the smoke test checks it as a static body. vending_machine and gondola_kit keep their own handlers (their entries have no tier).
- Smoke test: a building kit is built as a `PsxBuilding` with every piece: one static body, boxes per piece (collision parts counted), glass panes thin boxes, sliding and hinged leaves their own body (hinged: plus their hasp bar / padlock bodies), a tap its own body, every anchor socket a cable anchor, cloth no collision, any other `psx_body` "separate" piece FAILS; decals with thresholds and no collision, pack materials (child meshes too; cloth and tinted awning pieces may be double-sided), shared meshes. No drop test for it.
- Tests: `tests/building_test.gd` (snap, body and boxes, inside, decals, fade, player vs wall, a mixed building with the openings: mounts, parts, glass, leaves slide to their limits, the player walks through the open door and the doorway but not the glass, noren, cards; the facade: psx_tracks mounts, window collision parts, sign rows, steady sign lights, awning tint, grid_offset; the store room: locked door, B drops the padlock, the bar flips, leaves swing to 100 deg, the player walks into the closet, restore; the wall shelf fixture; the services: pipes and conduit at their wall offset, cable anchors, the tap turns to 90 deg on E and the water runs only while it is open, a box under the tap catches the stream, psx_mount_side; rotation: 5 degree snapping, horizontal pipe runs, a tipped wall's box; floor decals (synthetic); the sample scene (services on the right return, the conduit's horizontal run); step 10a: the player steps up from the pavement over a Kit_Step (0.1 m) through the open half of the sliding door into the shop (steps up to 0.15 m; 0.2 m blocks; slopes as before), the sign flicker and dark panel, the awning crank, sliding-door push and lock with the open sign).
- Player (step 10a): walks up steps up to 0.15 m (`PsxPlayer.STEP_MAX`; the camera eases up), holds E on building parts that use it (the awning crank), the mouse wheel goes to the aimed crank.
- Player (physics QA pass, preset `res://psx/presets/player.tres`, live): reach 2.2 m from the eye; a small loose prop within 0.25 m of the aim point on the floor is offered (yellow border, E takes it); Shift (hold) sprints x1.8 (not carrying more than 8 kg, not pushing the trolley / bike); a carried prop slows the walk by its mass (full bucket 2.0 m/s); Ctrl toggles crouch (eye 0.95 m, 1.1 m tall, half speed; stands up only where there is room). Anything held, carried or pushed never collides with or moves the player (also the bike: it used to shove him). Test `tests/player_qa_test.gd`.

## Light fittings and building power (unreleased, step 6)
- fluorescent_fitting and breaker_box are fixtures with behaviour (PsxFixture, psx-pipeline:godot-behaviours "Light fittings and building power"): a fitting lights an omni at SOCKET_light with glowing tubes (preset `fluorescent.tres`: pristine steady cool white; decrepit buzz, bursts, sometimes one dead tube); a wall switch (`root_node` "WallSwitch" of the breaker_box GLB) switches the fittings of its group in the same building and room; the breaker box's lid opens on E (110 deg), its dial spins while powered, its lever switches the building power (sign lights, fittings, switches).
- Zoo sample `multi_shopfront.tscn`: Shop_Ceiling card (3.01 m) with 4 fittings (Shop_Fluorescent1..4, x 1.125 / 2.875, z -0.44 / -1.69, 3.0 m), Shop_WallSwitch on the inside face of the pillar left of the door (1.71, 1.3, -0.19, facing the shop), Svc_BreakerBox on the right return (6.5, 1.65, -0.25, yaw 90) over the junction box: the lower riser (junction box, Conduit_025 1.4..1.65, clamp at 1.5 m) moved to z -0.6 by grid_offset x 0.1 so it feeds the box's stub at Blender x 0.35; Conduit_025 2.15..2.65 above the box to the elbow at z -0.5. All are children of the building, so they use its power. Prop rows: a ceiling fixture hangs at 2.2 m; an asset's wall switch roots stand next to it on a small panel.
- Tests: `tests/light_power_test.gd`.

## Impact system, bottles and crates (unreleased, batch 7a)
- Every break goes through `PsxImpact` (psx-pipeline:godot-behaviours "Impact system"): a thrown prop's hit is measured as 1/2 m v_n^2 along the contact normal and compared with its class in `res://psx/presets/impact.tres` (float_pane 20 -> 12 J, tempered 60 -> 36, vending_acrylic 40 -> 24, padlock 150, breaker_box 80, bottle_glass 8 -> 5, terracotta 15 -> 10, ceramic 6 -> 4). B sends a synthetic 1000 J hit at the aimed point (glass panes, door leaves, transoms, the vending glass, the padlock, the breaker box, bottles; a crate spills). Shards fall on the hit side (layer 3). Restore: `PsxBuilding.restore_glass()`, `PsxVending.restore_glass()`, `restore_padlocks()`, `PsxFixture.restore_power()`.
- Bottles (bottle family, 3 forms in one GLB or one GLB per size) and crates (`PsxCrate`: frozen bottles in `SOCKET_slot_<i>`, spill past 45 deg or on a hard hit, E takes one out, mass = empty + bottles, 8 kg or more: push only). The hover line shows the English `psx_hover_name`.
- Gym station 3: impact targets right of the throw lane (shop window float_pane, door leaf tempered; blue button restores the glass), real bottles (every variant), one full crate per form and an empty crate to throw. Throw: click 4 m/s, hold the button 0.6 s for 6.5 m/s (an empty crate then breaks a shop window). Tests: `tests/impact_test.gd`, `tests/bottle_crate_test.gd`.

## Soft caps (unreleased)
- Manifest `soft_preset` ("bag" or "cap", from `plan.setup.soft_body.preset`); `PsxKit.prop` builds `PsxSoftCap` for "cap" (`soft` stays false for caps: no shelf leaning).
- Gym station 10 SOFT CAP (key 0): the blue button drops a 2 kg box on a cap (the crown squashes 40 % and the box sinks with it; stand on the cap for full squash); the red button launches a cap at the wall at 9 m/s (lasting crush, only above 6.5 m/s); pick the crushed cap up (E) and it pops out. Preset `res://psx/presets/soft_cap.tres` (live).
- Tests: `tests/soft_cap_test.gd`.

## Containers, water, boxes, keg, pot and bowl (unreleased, batch 7b)
- Behaviours from the glTF extras (psx-pipeline:godot-behaviours "Containers, boxes, keg, pot and bowl"): the bucket and the bowl are containers (`PsxContainer`, preset `res://psx/presets/container.tres`): the tap's water stream fills them (building preset `water_flow` 0.25 L/s), the water disc rises, the mass follows (full bucket 10.5 kg, still carried by its bail up to `carry_max` 12 kg), tipped past 60 deg (bowl 25) they pour; props inside ride along when the container is carried or moved and fall out on a hard tip; buckets nest (0.14 m). Cardboard boxes crush for good under a heavy load (a crushed box stacks lower) and dent on hard hits (`PsxCrush`, `res://psx/presets/crush.tres`); empties (0.4-1.0 kg) are carried, `fill_state` 1 makes them heavy. The keg: full 14.5 kg (pushed; rolls on its side), empty 4.5 kg (carried); `struck` is the clang hook. The pot (terracotta 15 J) breaks into curved shards and a soil clump with its plant lying in it; the bowl (ceramic 6 J) into white shards, splashing its water. The plant follows the deterioration (green, wilted, dead).
- Gym station 11 (key -) CONTAINERS, WATER, BOXES: a wall with the services tap (E: water) and a bucket under its spout, the pot and bowl beside it, a second bucket to nest, 3 cans to drop into a bucket, a stack of 3 empty large boxes and a blue button that sets a full crate on it (the stack crushes and stays lower), loose small and medium boxes to throw (a charged throw dents), a full keg rolling down a ramp to a kerb (red button: again) and an empty keg to carry and throw.
- Zoo: a multi-form family whose manifest variants name no mesh (cardboard boxes) shows every form with every variant (9 exhibits); exhibit labels list the container, crush, bail, plant, surface and impact data. Pull the deterioration lever of the building yard to see the plant change.
- Tests: `tests/props_7b_test.gd`.

## Wind, cables, sack, doormat, umbrella, grate, hose (unreleased, batch 7d)
- One shared wind for the game (`PsxWind`, preset `res://psx/presets/wind.tres`: direction, speed, gusts, pristine calm / decrepit windy; edit it while the game runs): the awning valance and the noren sway, cables swing, the sack's knot ears flutter, an open umbrella blows away. The noren parts when the player or a prop walks through it.
- Cables (`PsxCable`, preset `res://psx/presets/cable.tres`): add a PsxCable node, set its start and end (a cable anchor id like `MultiPole/anchor_side_0`, a node, or a position), `slack` (sag in m), `gauge` (thin / cable / thick); mode sway (wind) or physical (short cables: they hang, swing when hit, the player can pick a segment up). The sample shop front has the service drop (pole side anchor -> insulator bracket, 0.3 m sag) and 2 thin street wires from the crossarm toward the street.
- Props: the sack (soft preset "sack": dents and springs back, carried by the knot, swinging), the doormat (soft preset "drape": bends over steps and kerbs, slides when pushed), the umbrella (hangs on a hook and swings; E takes it, E opens / closes, Q puts it down; dropped open it tumbles in the wind), the drain grate (6 kg, liftable, clangs; small props fall through its slots), the hose coil (on the hook under the tap; E takes the hose: 8 m of physical hose from the tap; with the tap on the water leaves the nozzle and fills a bucket at a distance; E aiming at the hook coils it back).
- Zoo: the 7d props on counters (hanging assets lifted so they stand on the counter); on the sample shop front the hose coil hangs on the services hook under the tap and two umbrellas hang on the store-room leaves (these are interactive).
- Smoke test: the 7d classes are checked (sack knot and hang point, drape flat on a flat floor, umbrella swap, hose uncoils into 32 segments and coils back, the grate's 12 boxes) and the building kits' cloth / valances in the wind.
- Tests: `tests/wind_cable_7d_test.gd`.
- Manifest: pack.json masses of the 7d assets are placeholders (the GLB `psx_mass` is used); the doormat's soft_preset in the plan is a note ("drape (new, ...)"): PsxKit reads the GLB's `psx_soft_preset`.

## Vehicles: hand trolley and bicycle (unreleased, batch 7c)
- A GLB with the glTF extra `psx_vehicle` is a grab-and-push vehicle (`PsxVehicle`, psx-pipeline:godot-behaviours "Vehicles"; `PsxKit.is_vehicle(a)`; preset `res://psx/presets/vehicle.tres`). E grabs the grip and the vehicle follows the player on the ground by its own wheels (fixed castors steer the trolley, swivel castors trail; the bike's front steers with the turn, assisted balance keeps it up); E again lets go and it rolls on. The trolley carries loads by friction (they slide off on hard turns; over 150 kg it does not move); Q (or E on the lower handle) folds the handle of the empty trolley, E then stands it on its end and lays it down. The bike parks on its kickstand (E on the stand), rings its bell (E while holding), falls over when let go without the stand, carries props in its basket. Not rideable yet.
- Gym station 12 (key =) VEHICLES: the trolley with a full crate on its deck, two more full crates, a full and an empty keg and a box to load, a wall with a second trolley standing on its end; the bike parked with a can in its basket and a slalom of 5 cones to a green turn line.
- Zoo: vehicles stand on the floor over two places, frozen: the trolley on its wheels and a second one folded on its end; the bike parked at its lean. Station 6 no longer shows vehicles.
- Smoke test: a vehicle is dropped in its own lane, then checked on its wheels (bike on its kickstand at psx_parked_lean_deg), no loose parts, wheels spin when it is pushed and pulled back by stand-in hands, swivel castors swivel and fixed ones do not (pivots kept), the fork steers about its own axis to +-psx_max, the handle folds and comes back, the kickstand goes down and up, bell and basket present. The floor is 160 m (one metre per asset each way).
- Tests: `tests/vehicles_7c_test.gd`.
- Manifest masses of the two (10 / 30 kg from the plan parts) are wrong; the vehicle uses `psx_mass` (12 / 18 kg). Lead: pack.json `mass` 12 / 18.


## Levels: multi (unreleased, step 10b)
- `res://levels/multi/multi.tscn`: the liquor shop 丸屋酒店 at dusk (deterioration 0.4), its street and the walk-in shop. Hub door 4 (MULTI). Building `multi_building.tscn` (PsxBuilding, 398 pieces, 39 decals; rebuild with `godot --headless --path <project> -s res://levels/multi/multi_building_gen.gd`, then copy the .tscn back into the template): shop front from the Zoo sample, full returns, back wall with the 0.9 m doorway + noren + dark stub, upper storey with 3 windows + cards, parapet, flat roof, floor + ceiling tiles (3.0), skirting, the vending niche (ceiling 2.5), the closet (interior faces toward the shop, the wall shelf, dark ceiling at 2.98), services on the right return (the hose hook 1 m back past the downpipe), pole + service drop + 2 wires, the ground kit (pavement 2 m + road 6 m, 10 m past each side, side alleys, lines, manhole, wear decals, the drain under the downpipe shoe), 4 fittings 2 x 2, wall switch, fridge (left wall, z -1.15..-1.75), L-counter (back right by the noren, staff gap 1.05 m).
- `multi.gd` at run time: 2 islands (3 bays, double-sided) across the shop at z -2.25 / -4.25 and a 4-bay wall run on the left wall, stocked liquor-shop style (`PsxGondola.level_stock`), one PsxStoreArea; vending (kooka_kola_jp) in the niche; props like the reference photo: crate stacks (Hoppun low, low, black tall in front of the vending machine with the sack on top; green tall x 4; yellow low + red クーカコーラ low; Hoshino cream x 4 + red top), boxes Large + Medium + Small, full + empty keg on the step, trolley by the store doors, doormat over the right step, buckets nested under the tap, pot + bowl, bike by the pole, the grate; the closet: 2 spare crates, a full keg, 3 boxes; the register on the counter, the hose coil, umbrellas on the store-room leaves. Door opening and step kept clear. Dusk light, invisible bounds, [ / ] deterioration.
- Museum room 7 MULTI SYSTEMS: a small building with the breaker box (lid, lever) cutting a lit sign and a fitting, a tap over a bucket, a shop window and a bottle to break, the noren, an awning (crank, valance) and a wire in the wind; blue button restores glass and power.
- Test: `tests/multi_level_test.gd`.

## Interior: counter, register, fridge (unreleased, batch 7e)
- shop_counter (kit "counter") is a fixture kit: a `PsxCounter` run of modules chained through their SOCKET_end; static; baskets hold props (holders), shelves on the staff side, flat worktop. Zoo: an L-run exhibit over three places. In the editor: add a `PsxCounter`, edit `modules`; the run origin snaps to 0.25 m / 5 deg.
- cash_register: a 12 kg prop, liftable (register.tres carry_max). E on the drawer opens / shuts it (0.3 m, beep hook), E on the body lifts it, Q toggles the drawer; screens glow ¥0 only while its building is powered. Shop hooks `show_price`, `sale`.
- drinks_fridge: a fixture; E opens the glass door to 100 deg, it closes itself after 4 s (fixture.tres "Self-closing doors"); 72 frozen cans and bottles behind it, takeable while it is open or after the glass breaks (B, or a hit >= 60 J tempered); strip light flickers decrepit (fluorescent preset); header and light dark without power.
- `multi_shopfront.tscn` first interior preview (step 10 refines): Shop_Counter (4.5, 0.1, -5.25) yaw -90 (long arm along the right side, customers toward -x, staff gap 0.55 m at the back end, the short arm closes toward the right wall at z -2.15..-2.75, clear of the closet), Shop_Fridge (1.0, 0.1, -1.25) yaw 90 (back to the left wall, z -1.25..-2.0, behind the vending niche), and the Zoo puts Shop_Register on the Basket_150 worktop (4.8, 1.0, -3.5), drawer toward the staff. No floor / walls there yet (the room is step 10).
- Smoke: counter run, fridge lanes / door / strip / glows, register drawer / compartments / glow. Test: `tests/interior_7e_test.gd`.

## Physics QA run A (2026-12-16): events, physics doors, crumple zones, bail
- Game events: the autoload `PsxEvents` (template `project.godot`; `sync --code` adds it to older projects). Every behaviour's signals and APIs: `res://psx/EVENTS.md` (copied with `psx/`).
- Doors are physics bodies (PsxJointDoor, preset `res://psx/presets/door.tres`): store-room leaves, the shop's sliding leaves, the fridge door (spring close after `self_close_delay`), the breaker lid. Closed doors latch and stop the player; a prop or the player in the swing stalls the door.
- Boxes, the keg and cans crumple (PsxCrumple, preset `crumple.tres`, `zones` live): a crate on the Gym 11 / 13 box stack pancakes the boxes; standing on a can flattens it; the keg only dents.
- The full bucket hangs on joints from the hand by its bail (container.tres bail carry settings).
- Gym station 13 PHYSICS QA (Backspace): the store-room pair (unlocked) with a closet, a sliding door, the fridge, the breaker box, a full crate to push into a door's swing, a box stack + crate button, 5 cans, the empty keg, a reset button, the full bucket and a board with the last 10 game events.
- Tests: `tests/physics_qa_test.gd` (part A). Feel checklist for the user: `<pack>/qa/playtest_checklist.md`.


## Physics QA run B (2026-12-16): stock model, wake rule, bottles, noren, floors, rooms
- Stock model: `PsxSceneState.look_only_stock` (multi, Gym, Zoo on): shelf stock, fridge lanes and crate bottles are
  look-only (PsxLookStock: MultiMesh, no bodies) until picked up (E promotes that item; a crate bottle lifts up out of
  its slot first, a fridge item slides forward first), a body moves into them, or a hit on the holder passes
  `disturb_energy` (stock_physics.tres "Impact on the shelf": the items near the hit and the ones that would fall).
  The same rule for real contents (vending lanes, counter baskets, bucket, bike basket, trolley deck: PsxContentsWake).
  psx-pipeline:godot-behaviours "Container wake rule". Multi: physics tick 5.7 ms headless (was 7-12 ms).
- Bottles break into 3-6 chunks cut from the bottle (pre-cut pieces, a seeded grouping per bottle) + 8-12 bits in its
  own colour + the splash (Gym station 3). Held props never break by a bump; thrown, they do.
- The noren panels are cloth chains pushed away from the player (Museum room 7, multi back doorway).
- Crumple is gated (3 stages, thresholds in crumple.tres, a snap per stage) with jagged seeded folds (Gym 11 / 13).
- Every level has the sun, a reflection sky and reflection probes (metal reads); the Zoo, Gym and Museum floors fit
  what is placed (+2 m, kerbs, invisible walls; `PsxKit.auto_floor`); the template surfaces (`res://textures/surfaces/`,
  copied by `sync --code`) on floors, kerbs, stands, Gym walls and boards, Hub doors.
- Tests: `tests/physics_qa_b_test.gd` (part B); the playtest lines in `<pack>/qa/playtest_checklist.md`.

## Material relief (2026-12-16)
- The template floors (every `ground_rect`: Hub, Zoo, Gym, Museum, bench) are 1 m concrete slabs with 10 mm joints
  cut in; the floor kerbs and Gym kerbs are chamfered; stands, plinths, Zoo counters, Gym tables and button posts are
  chamfered metal with bolt heads; the two Gym block walls (station 10 crush wall, station 12 trolley wall) are
  `PsxBrickWall`s with the mortar cut in; the Gym keg ramp has real tread ribs. Collision is the same plain boxes.
  Preset `res://psx/presets/relief.tres` (live; `enabled` off = plain boxes). psx-pipeline:godot-behaviours
  "Material relief in code".
- Museum room 8 (key 8), the last row: the MATERIAL RELIEF pair, flat boxes (left) vs relief (right) with the same
  textures and normal maps (block wall, stand, kerb), under its own circling light.
- Test: `tests/relief_test.gd`.
