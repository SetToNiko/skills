---
name: godot-behaviours
description: Conventions for the Godot side of PSX assets and environments (psx-pipeline) — behaviour scripts on PsxProp, reusable component nodes (PsxFlicker), live presets with pristine/decrepit values (PsxPreset, PsxTuning), the scene deterioration state (PsxSceneState), pack-palette colours, Jolt pitfalls and headless test patterns. Use when writing or changing asset or environment behaviour in the pack's Godot project (psx-pipeline:engine-dev).
---

# Godot behaviours (pipeline 1.19)

## Where code lives
- Template: `$PSX_HOME/godot/` (`psx/` scripts and shaders, `psx/presets/*.tres`, `hub/ zoo/ gym/ museum/ tests/`). `psx-godot.sh sync <pack> --code` copies it into the project; existing preset files are never overwritten (the user tunes them).
- Assets arrive through `psx_manifest.json` (`PsxKit.assets()`, `PsxKit.asset(name)`, `PsxKit.prop(a, frozen, variant)`). The manifest also carries the pack palette (`pack.palette`).
- Coordinates: Blender (x, y, z) -> Godot (x, z, -y) (`PsxVending.b2g`). Blender front -Y = Godot +Z.

## Building blocks
| Class | Use |
|---|---|
| `PsxProp` (RigidBody3D) | every asset prop: collision from extras, family atlas variants, lifts/swivels/casters, multi-body split (`psx_body`) |
| `PsxSoftBag` | soft props, preset "bag" (psx-pipeline:soft-body) |
| `PsxSoftCap` + `PsxSoftCapPreset` | soft props, preset "cap": crown dent, wobble, squash under weight (crown hull flattens), lasting crush; default `soft_cap.tres` |
| `PsxVending`, `PsxGondola`, `PsxButton` | machines, shelving kits, Gym buttons |
| `PsxPreset` (Resource) | base of every preset: setting `x` + `x_decrepit`, `v("x")` / `f("x")` blend by deterioration |
| `PsxTuning` | `live(path)`: one shared, live-reloaded preset instance (polls file times every 0.5 s); `deterioration`; `snap(colour)` to the pack palette |
| `PsxSceneState` (Node) | a level's deterioration 0..1 (no node = 0) |
| `PsxFlicker` (Node) | reusable light flicker; child of any Light3D; `glow_meshes` / `glow_materials` in sync |
| `PsxStock` | shelf stock: `tag(item, price, title)`, waking (`wake`, `bump`, `touching`), `preset_for(pos)`, `money(cents)` |
| `PsxStockPreset` | how easily stock wakes (single values, no `_decrepit`, not blended); default `stock_physics.tres` |
| `PsxStoreArea` (Node3D) | a box (`size`) whose `stock_preset` rules the stock inside it and whose `layout` rules the gondolas inside it |
| `PsxStoreLayout` | facings and fill of the shelves (single values, not blended); default `store_layout.tres` |
| `PsxPixelText` | pixel-font labels (the vending LED) |

## Rules
1. **Tunable numbers are presets.** A new behaviour gets a `PsxPreset` subclass (`@export_group` per topic, `@export_range` with a `##` doc line, a `_decrepit` twin per setting) and a default `.tres` in `psx/presets/` (only the script reference; defaults live in the script). Nodes take `@export var preset` and fall back to `PsxTuning.live("res://psx/presets/<name>.tres")`. Read values each frame with `preset.f()` so edits and deterioration apply live.
2. **Reusable components are nodes** that drive their parent (like `PsxFlicker`), so they work on any compatible node and on hand-placed scenes. Code-built assets add the same node themselves.
3. **Colours that change at run time snap to the pack palette** (`PsxTuning.snap`). If a needed colour is missing, add it to `pack.json` `style.palette` (lead) and say so.
4. **Idle costs nothing:** resting props turn `set_physics_process(false)` and wake on events (pickup, hit, `sleeping_state_changed`). Frozen stock on shelves stays frozen.
5. **Each instance its own randomness** (a seed export; 0 = random), so neighbours do not move or flicker in sync.
6. Player hooks: `on_pickup()`, `on_drop(impulse)`, `hold_target(hand)` (props held off-centre), `brush(velocity)` (soft props in the group `PsxSoftBag.GROUP` near the player), `stood_on(player)` (the player's floor collider, each frame it stands on it). The player drops a held prop stuck more than 0.5 m away after it reached the hand.
7. Shader effects per instance use `instance uniform`s (atlas `cell_offset`, soft `soft_*`); shared code goes in a `.gdshaderinc` included by both atlas shaders.

## Multi-body assets (unreleased)
- Opt-in glTF extra on a **top-level** GLB node: `psx_body: "separate"` (exact key and string). That node becomes its own `PsxProp` with its own `psx_collision` / `psx_collision_size` / `psx_collision_offset` (offset relative to the node origin) and `psx_mass`; its mesh and children go with it. Example: shoe_pair (Shoe_L, Shoe_R, 0.35 kg each).
- Unmarked nodes stay in the main body exactly as before (one body, the first `psx_collision` found, manifest mass): kubleys (bottle + cap), gondola_kit. If every top-level node is marked, the main body takes the first marked node.
- API: `split_bodies` (built at once in `build()`), `bodies()` (main + split), `body_name` (the node name, "" for the whole asset), `main_body`. Split bodies are named `<asset>_<Node>` and copy lighting, filter, `interactive`, `freeze`, `freeze_mode`, `variant`.
- Placement: every body keeps the asset origin (the node keeps its GLB transform under the body, the collider sits at node transform x offset). The main body adds its split bodies to its own parent at the end of the frame it entered the tree, with the main body's transform at that time (so `add_child(p); p.position = ...` works). Code that places bodies itself adds them first (they are skipped then).
- Pitfall: two bodies of one asset have the same `global_position`; measure with the collider centre, and move one onto another by the centres. A split body is held at its collider centre (`hold_target`; one-body props return the hand unchanged).
- Gym: `PsxKit.body_masses(a)`; carryable when the heaviest body is <= `CARRY_MAX`. Smoke test lines name each body (`shoe_pair/Shoe_R`) and FAIL a separate body without collider or `psx_mass`.

## Shelf stock (pipeline 1.18)
- `PsxGondola` tags every stocked item (shelves, base deck, end caps, peg hooks) with `PsxStock.tag`: `PsxProp.stock = true`, `price` (cents, `_price_of(brand)` at stock time), `price_title` (the manifest variant title, `PsxKit.variant_title`). Only tagged stock wakes; vending lane cans and loose props never do.
- Frozen stock is `FREEZE_MODE_KINEMATIC` with `contact_monitor`: no contacts with the static shelf or other frozen stock, no physics process, so a full shop costs nothing at rest.
- It wakes for good (`freeze = false`, an ordinary rigid body; Jolt sleeps it) when hit faster than its `PsxStockPreset`: `wake_speed_prop` (a thrown, falling or held prop; `body_entered`, plus `PsxStock.touching()` for the held prop each frame), `wake_speed_cascade` (a woken stock item), `wake_speed_player` (`PsxStock.bump()`: the player's walking speed into the surface that blocked it, i.e. the shelving or the stock; items within 0.1 m of the capsule on that side). Walking along a shelf wakes nothing; gentle brushing only wobbles bags (`PsxSoftBag.brush`). A woken item gets the hitter's velocity times its mass share (player: 0.3 × walking speed).
- Defaults 0.5 m/s each (`res://psx/presets/stock_physics.tres`, live). `PsxStoreArea` overrides it for the stock inside its box; membership is decided at wake time (areas can be added or moved after stocking; first containing area wins). **A box for now:** real store areas may need complex shapes (L-shaped aisles, several boxes, polygons), and this node will change then.
- Non-stock frozen soft bags (zoo exhibits) keep `PsxSoftPreset.knock_speed`.

## Gondola sizes and fill (pipeline 1.19)
- No fixed kit sizes in code: `PsxGondola` reads `bay_width`, `upright_half`, shelf/base/end cap numbers from the `psx_gondola` extras and the peg hook places from `psx_pegbar_hooks_x` (Gondola_PegBar; fallback: the 4 hooks of the old 1.0 m kit). Layouts place a run before `add_child` with `PsxGondola.assembly_of(asset)` and `run_span(asm, bays, end_caps)` (x range incl. end caps).
- Facings (store layout, below): min(`layout.facings_of(item)`, `floor((usable_width + 0.009) / pitch)`), each in the middle of an equal share of the usable width (`cell = width / n`). Fit: the packed rows from the front gap to the back panel (end caps: 1.5 cm in front of the nominal back line). Leaning bags: rows like books, step = (bag thickness + 4 mm) / cos(tilt), until the front row's mesh reaches the front gap. Hooks: places at thickness + 6 mm up to 1 cm inside the tip (the peg bar collision depth - 2 cm).
- Fill (user choice: a shelf packed front to back sets the whole shelf colliding when one item is taken): `layout.fill_fraction` (default 0.5) -> `rows_of(fit, override)` = ceil(fit x fill_fraction), at least 1, at most fit; `stock_depth` / `hook_depth` n > 0 force n. Upright rows and hook bags are spread evenly over the fit places (`spread(i, n, fit)`: first at the front / bar, last at the back / tip); leaning rows stay packed at the back panel (they rest on each other). Measured: 5 can rows -> 3 (8.6 cm gaps), leaning 2 -> 1, hooks 4 -> 2.
- Peg bays: the level under the peg bar ends where the hook bags hang (`_hook_drop()`), so leaning bags there do not reach into them.
- A Gym island with the default layout is 205 frozen items (wall unit 54, Zoo exhibit 104), all idle.

## Store layout (pipeline 1.19)
- `PsxStoreLayout` (`res://psx/presets/store_layout.tres`, `PsxTuning.live`; single values, NOT blended by deterioration): `facings` (5: the most items side by side per shelf in one bay; 5 cans in 0.55 m = 11 cm apart), `facings_by_item` (asset name -> max facings, `{"chip_bag_family": 1}`: one centred), `fill_fraction` (0.5; moved from `PsxGondola`). `PsxGondola` keeps only the exact overrides `stock_depth` / `hook_depth`.
- Each facing picks its own brand (`stock_seed`); no brand blocks.
- Which layout: `PsxGondola.layout_at(run_centre())` when the gondola stocks (the run centre: middle of the bays, 0.8 m up): the first `PsxStoreArea` in the group with a `layout` that contains it, else the default; `PsxGondola.layout` keeps it. Areas are looked up by group at build, so add an area before its gondolas; an area added later restocks the stocked gondolas inside it at the end of that frame (`PsxStoreArea._claim` -> `PsxGondola.restock()`: frozen stock removed, woken items stay). Saving the layout file restocks its gondolas (the `changed` signal).
- Pitfall: `restock()` frees the frozen items; code that holds references to `cans` must re-read them (a test waits a frame after adding a late area).

### Later
- Fill levels will come from a store's per-item inventory quantities; the inventory-driven filling will read `PsxStoreLayout` (`facings_by_item`, `fill_fraction` are the hooks; for now one layout per store area).
- An asset editor / per-asset dimension parameters for kits (width, height, hook count, shelf count, spacing) in place of the numbers fixed at export.

## Prices on hover (pipeline 1.18)
- No price labels on the shelving or inside the vending machine (the vending LED stays: the aimed button's price).
- The player's price line under the hint: `PsxProp.price_text()` (stock, also after it is knocked off) and `PsxVending.price_text_at(shape)` (buttons, also with broken glass): `"Talkers  $1.20"`. No price for loose props, cans dispensed into the tray, or cans taken through broken glass (stolen).
- Format: `PsxStock.money(cents)` = the project setting `psx/store/currency_symbol` (default `"$"`, registered by code if missing; in `project.godot` `[psx] store/currency_symbol`) + cents / 100 with two decimals.

## Jolt / Godot 4.7 pitfalls (measured)
- A frozen body in `FREEZE_MODE_STATIC` (the default) reports no contacts at all (`body_entered` never fires), even when a dynamic prop hits it. Use `FREEZE_MODE_KINEMATIC` for frozen bodies that must notice hits (stock, frozen soft bags); kinematic bodies still make no contacts with static or other kinematic bodies.
- `body_entered` can come before or after the solver changed the hitter's velocity: read the hit speed from the frozen body's direct state, `get_contact_collider_velocity_at_position(i)` (recorded when the contact began; `PsxStock.hit_velocity`).
- Set a gondola's (any node with frozen kinematic stock) transform before `add_child`: moving it after the build sweeps the kinematic bodies across the world for one step.
- `PsxProp` turns its physics process off unless it has casters (subclasses such as `PsxSoftBag` turn theirs on when needed).
- `SoftBody3D`: set its transform BEFORE `add_child` (else its points start at the origin); pinned points ignore `spatial_attachment` (move them with `PhysicsServer3D.soft_body_move_point`); pressure is extremely sensitive. The soft-prop design avoids SoftBody3D entirely (rigid body + shader).
- glTF flips V: a second UV map written in Blender as (u, v) arrives in Godot as (u, 1 - v). A 0/1 mask in v reads `1 - UV2.y` in the shader (cap preset). Measured on chip_bag_small: the bag's corner weight (UV2.y) is 1.0 in the middle of the bag and about 0.24 at the corners, so the bag corner pull probably acts on the wrong vertices (not fixed yet).
- Weight on a body: Jolt contact impulses (`get_contact_impulse`) of a box resting on a domed shape are small and noisy while it settles; `PsxSoftCap` takes the larger of the masses of free bodies lying on it (contact normal down) and the impulses. A body asleep keeps stale contacts: when a weight on it wakes or leaves, wake the body (`sleeping = false`) before measuring again.
- `penetration_slop` default 0.02 m sinks small props visibly; the template sets 0.004.
- A frozen body's velocity stays at its last value: zero it when you freeze.
- `get_modified_time` has a 1 s resolution: a test that re-saves a file waits more than 1 s.
- Gondola shelf collision boxes enclose the front lip (top 1.5 cm above the nominal shelf height); the end-cap back panel sits about 1.5 cm in front of its nominal back line (stock rows keep 1.5 cm, leaning bags 2 cm, from that line).

## Tests
- One headless script per feature in `tests/` (`extends SceneTree`, `_run.call_deferred()`, `PASS/FAIL` lines, a final `<NAME> TEST: PASS|FAIL (n)` line), plus `smoke.gd` (`psx-godot.sh check`). Existing: `smoke.gd`, `soft_bag_test.gd`, `soft_cap_test.gd`, `presets_test.gd`, `stock_test.gd` (incl. the store layout), `multi_body_test.gd` (marker injected into a fixture of the shoe_pair GLB).
- Player tests: a `PsxPlayer` walks headless with `Input.action_press("move_forward")`; aim it by setting its position, then `cam.look_at(target)` and `_update_aim()` in the same frame (it falls during a physics frame).
- Measure against the agreed numbers (angles, distances, timings, counts), test away from the world origin, and check that no unwanted cost runs (idle props, no SoftBody3D).
- Load each level headless (`res://<level>/<level>.tscn --quit-after 120`) and grep for script errors.
