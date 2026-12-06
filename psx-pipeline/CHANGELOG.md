# Changelog
## Unreleased
### Added
- Multi-body assets (opt-in): a top-level GLB node with the glTF extra `psx_body: "separate"` becomes its own `PsxProp` (a sibling RigidBody3D) with that node's own `psx_collision*` and `psx_mass`; its mesh and children go with it. Unmarked nodes keep the one-body behaviour exactly (kubleys: one body, first collider; gondola_kit unchanged). If every top-level node is marked, the main body takes the first. All bodies share the asset origin (GLB positions kept); split bodies are built at once (`PsxProp.split_bodies`, `bodies()`, `body_name`, `main_body`) and join the main body's parent at the end of the frame (its transform at that time). A split body is held at its collision centre (`PsxProp.hold_target`; one-body props unchanged).
- `PsxKit.body_masses(asset)`: the mass of each body. The Gym counts an asset as carryable (stations 1-5) when its heaviest body is <= 8 kg; the throw table is wider (1.0 x 0.7 m, props 0.3 m apart) so a pair fits.
- Zoo: one exhibit per multi-body asset, its bodies side by side, the label lists them ("2 bodies: Shoe_L, Shoe_R").
- Smoke test: every body of an asset is checked (collider, `psx_mass` of a separate body, materials, drop settles), each line named `asset/Node` (`shoe_pair/Shoe_R`).
- Soft preset "cap" (`PsxSoftCap`, psx-pipeline:soft-body, agreed 2026-12-04, first asset cap_dad): a rigid body, only the crown deforms in the shader (`psx_soft.gdshaderinc`, `soft_dims.y = 1`, new instance uniform `soft_crush`). Impact dent 15 % (decrepit 20 %), full at 6 m/s, springs back in 0.25 s, none on pickup; crown wobble <= 1 cm, settles in 0.5 s (decrepit 0.75 s); squash under the weight on the crown (0.1 kg -> 2 kg = 40 % of the crown height, decrepit 30 %; springs back in 0.5 s; the player standing on it = full) with a crown collision hull that flattens with it, so a box on top sinks; lasting crush only above 6.5 m/s (up to 25 %, decrepit 35 %, adds up), pops out over 0.3 s on pickup; held upright, logo to the player. Preset `PsxSoftCapPreset`, `res://psx/presets/soft_cap.tres` (live). `PsxSoftCap.launch(v)` sets a velocity without counting it as a hit.
- `PsxProp`: named extra collision shapes from the glTF extras of the collision node: `psx_collision_<part>` + `_size` + `_offset` become `CollisionShape3D` "Collision_<part>" (the cap's brim box). `collision_info.extra` only when present.
- `PsxPlayer` calls `stood_on(player)` on a floor collider that has it (soft caps squash under the player); brushing past works for any node in the soft group with `brush()` (bags and caps).
- Manifest: `soft_preset` (from `plan.setup.soft_body.preset`, default "bag"); `soft` stays true only for "bag" (shelf leaning, Gym station 9). `PsxKit.soft_preset(a)`, `PsxKit.soft_prop(a)` pick `PsxSoftBag` / `PsxSoftCap`; an unknown preset builds a rigid prop with a warning.
- Gym station 10 SOFT CAP (key 0): a button drops a 2 kg box on a cap (squash), a button launches a cap at a wall at 9 m/s (crush; the player's throw is about 4 m/s and only dents).
- Tests: `tests/soft_cap_test.gd` (manifest dispatch, brim box + crown hull, rest, idle, squash at 0.05/1/2/3 kg and the collision top, a 2 kg box sinks, spring back, player standing, dent and spring back from 1 m / 1.5 m drops without crush, no dent on pickup, wobble <= 1 cm and settles, upright with the logo to the camera, crush only above 6.5 m/s and adding up to the max, pop out on pickup, decrepit values, no SoftBody3D, Gym station 10 buttons).
- Tests: `tests/multi_body_test.gd` (fixtures with the marker injected: two bodies, own collider and mass, GLB positions, each settles, independent, picked up / held at its centre / thrown / stacked on its own; one marked node; unmarked pair and kubleys unchanged; Zoo and Gym when the exported GLB carries the marker).
## 1.19.0 - 2026-12-01
### Changed
- `PsxGondola` takes every size from the kit: `bay_width` (the re-exported gondola kit has 0.60 m bays; shelves, base and back panel 0.56 m), the usable shelf width (`usable_width()`: bay - 2 x upright_half - 1 cm), the end cap places and the peg hooks (`psx_pegbar_hooks_x` of the `Gondola_PegBar` extras, 2 hooks per peg row; kits without it keep the old 4 hooks).
- Shelves fill to the back (facings: see the store layout below), rows from the front gap to the back panel (gap to the panel < one item). `stock_depth` 0 (the new default) = fill; n = at most n rows. Standing bags fill the same way.
- Leaning family bags stand in rows like books: the back row leans against the back panel, each row in front leans on the one behind (same tilt, moved forward by the bag's thickness across its face) until the front gap; nothing overlaps the level above, the panel, the lip or other stock.
- Peg hooks hold as many small bags as fit along the hook (their thickness + 6 mm, up to 1 cm inside the tip): `hook_depth` 0 (new default) = fill; n = at most n.
- Gym station 8 (island, wall unit, store area) and the Zoo kit exhibit are placed from the kit's sizes (`PsxGondola.assembly_of`, `run_span`). A full Gym island would hold 744 frozen items (Zoo exhibit 374), first frame of the Gym headless 0.13 s.
- Half fill, spread (user choice: a full shelf packed front to back set the whole shelf colliding when one item was taken): new `PsxGondola.fill_fraction` (0..1, default 0.5; the hook for inventory-driven fill). Upright rows (cans, standing bags) = ceil(fit x fill_fraction), at least 1, spread evenly from the front place to the back place of a full fill (5 can rows -> 3, 8.6 cm between rows). Leaning family bags: ceil(fit x fill_fraction) rows (2 -> 1), still packed against the back panel. Peg hooks: ceil(fit x fill_fraction) bags (4 -> 2) spread from the bar to the tip. `stock_depth` / `hook_depth` n > 0 now force exactly n (at most the fit), spread the same way. Gym island 470 items, Zoo exhibit 235.
- Store layout (user design): new preset `PsxStoreLayout` (`res://psx/presets/store_layout.tres`; single values, not blended by deterioration; live: saving it restocks the gondolas that use it): `facings` (default 5 = the most items side by side per shelf in one bay, each in the middle of an equal share of the usable width: 5 cans 11 cm apart; fewer if the item is too wide), `facings_by_item` (asset name -> max facings, default `{"chip_bag_family": 1}`: one family bag per bay level, centred) and `fill_fraction` (moved from `PsxGondola`, same meaning, default 0.5). The future inventory-driven fill will read these.
- `PsxStoreArea.layout`: a gondola whose run centre (`PsxGondola.run_centre()`: middle of the bays, 0.8 m up) is inside the area uses its layout, else the default; several areas may share one file. Gondolas look the areas up by group when they build; an area added after a gondola restocks the gondolas inside it at the end of that frame (`PsxGondola.restock()`). Gym station 8's area leaves `layout` empty = the default.
- `PsxGondola`: `fill_fraction` export removed (only `stock_depth` / `hook_depth` stay as exact overrides); brand blocks of 3 are gone, each facing picks its own brand (seeded); the level under a peg bar ends where the hook bags hang (`_hook_drop()`: stock under the bar no longer overlaps the hanging bags). Gym island 205 items (185 cans, 12 family bags, 8 hook bags), wall unit 54, Zoo exhibit 104.
### Added
- Tests (layout): `stock_test.gd`: 5 cans across a bay, equal gaps within 1 mm, centred; one family bag per bay level, centred; `facings_by_item` override (2 cans); a store area with its own layout (facings 3, fill 1.0) rules a gondola inside it (also added after it: restocked), a gondola outside keeps the default; the cascade test uses neighbours 11 cm apart.
- Tests: `stock_test.gd` (fill_fraction 0.5 against a full fill: rows per facing ceil(fit / 2), front and back rows in place, gaps > 2 cm, the `stock_depth` override spread, leaning rows packed, 2 bags per hook spread bar to tip, no overlaps), `soft_bag_test.gd` (leaning rows, no stock overlaps other stock, 2 hooks per peg row, ceil(fit / 2) bags per hook).
- Notes for later in `psx-pipeline:godot-behaviours`: fill levels from a store's per-item inventory; an asset editor / per-asset dimension parameters for kits.

## 1.18.0 - 2026-12-01
### Added
- Waking shelf stock: items that `PsxGondola` stocks frozen (shelves, base deck, end caps, peg hooks) are tagged (`PsxStock.tag`: `PsxProp.stock`, `price`, `price_title`) and wake for good (ordinary rigid bodies) when a thrown, falling or held prop, a woken stock item (cascade) or the player hits them faster than a minimum speed. Slower brushing only wobbles bags. Vending lane cans and loose props are not affected. Idle cost stays zero (kinematic freeze, no physics process).
- `PsxStockPreset` (`stock_physics.tres`): `wake_speed_prop`, `wake_speed_cascade`, `wake_speed_player` (0.5 m/s each; single values, not blended by deterioration; live reload).
- `PsxStoreArea`: a box with its own `stock_preset` for the stock inside it (decided at wake time). A box for now; complex shapes may follow. Gym station 8 stands in one (default preset).
- Prices on hover: the player's price line under the key hint shows "<brand>  <price>" (e.g. "Talkers  $1.20") for shelf stock (also when knocked off) and vending buttons (also with broken glass). No price for loose props, dispensed cans or cans taken through broken glass.
- Project setting `psx/store/currency_symbol` (default "$").
- `tests/stock_test.gd`.
### Changed
- The price labels on the gondola strips and peg hooks and inside the vending machine are gone (the vending LED stays). The vending key hint no longer shows the price (the price line does).
- Frozen soft bags use `FREEZE_MODE_KINEMATIC` (Jolt reports no contacts of static frozen bodies, so the knock-loose never fired); `knock_speed` now applies only to frozen bags that are not stock.
- `PsxProp` turns its physics process off unless it has casters.
- The Gym, Zoo and smoke test place gondolas before `add_child`.

## 1.17.0 - 2026-12-01
### Added
- Lead skill: each request to adjust a model or its behaviour starts with an interview (one question at a time, a recommended answer each) before anything changes.
- Live presets: `PsxPreset` Resources in `res://psx/presets/`, edited in the Godot Inspector and reloaded by a running game on save (`PsxTuning`). Every setting has a pristine and a decrepit value.
- Deterioration: a `PsxSceneState` node (0 to 1) blends every preset. The Gym has one (`[` / `]`, shown on the HUD).
- `PsxSoftPreset` (`soft_bag.tres`): every soft-bag number (seals, corners, dent, held sway with overshoot, resting). Floppier defaults: seals 35°, sway 30°, dents 25 %, corners 2 cm; decrepit (half-deflated) 45°, 40°, 35 %, 3 cm.
- `PsxFlicker` (reusable on any Light3D) + `PsxFlickerPreset` (`vending_light.tres`): waver and fluorescent bursts, a tint, glow materials in sync, per-light seed; tones snap to the pack palette. The vending machine's display light and glow flicker; the LED stays steady.
- `tests/presets_test.gd`.
- Agent `psx-pipeline:engine-dev` (opus) and skill `psx-pipeline:godot-behaviours`: the Godot side (behaviours, reusable components, presets, deterioration, Jolt pitfalls, headless tests) moves out of the lead.
### Changed
- `psx-godot.sh sync`: the manifest carries the pack palette; template subfolders are copied, and existing preset files are never overwritten.
- test-room pack palette: `tube_white`, `tube_green`.

## 1.16.0 - 2026-12-01
### Added
- Soft props, preset "bag" (designed with the user): a solid rigid middle with a convex-hull collision; only the seals and corners move, in the shader (`psx_soft.gdshaderinc`, weights in UV2 from a Blender `soft` UV map and vertex group):
  - seals flap up to 20°, corners pull in up to 1 cm
  - an impact dent of up to 15 % that springs back in about 0.25 s
  - held by the top seal, almost stiff (tilt at most 15°)
  - resting bags wobble when the player brushes past, and a fast prop knocks them loose
  - idle bags turn their physics process off
- The skill `psx-pipeline:soft-body` documents the bag preset. Other soft types (plush toys, pillows) are marked as undecided.
- `PsxGondola` stocking:
  - `shelf_stock`
  - `hook_stock` and `hook_depth` (small bags 3 deep on peg hooks, with prices)
  - each level randomly "fit" (upright with 2 cm of clearance) or "lean" (tall bags tilted back up to 45° against the back panel, measured on the mesh)
  - nothing stocked overlaps the shelving
- `PsxPlayer`: `hold_target()` for props held off-centre; a held prop stuck more than 0.5 m away after reaching the hand is dropped (1.5 s grace while it is still on its way); `brush()` for nearby soft bags.
- Gym station 9 (SOFT BAGS); `tests/soft_bag_test.gd`.
- First assets: the `chip_bag` family (consumable/s), 4 parody brands × 2 sizes (small 13 × 19 × 5.5 cm, family 25 × 35 × 11 cm), atlas_offset.
### Changed
- The project template sets Jolt `penetration_slop` to 0.004 (was 0.02: small props sank 1–2 cm into floors and shelves).
- `psx-godot.sh` manifest: `soft`, and a per-asset `mass` from pack.json.
### Removed (before release)
- The Jolt `SoftBody3D` hybrid. It flopped like a towel, folded through itself and clipped through props; Jolt ignores pin attachments, and a soft body added before its transform is set builds its points at the origin.

## 1.15.0
- **Modular gondola shelving (`PsxGondola`, psx/godot/psx/psx_gondola.gd):** a kit GLB with one node per part (upright, back panel, base deck, shelf, peg bar, end cap) and the extras `psx_gondola` (assembly numbers + stock settings). `PsxKit.gondola(asset, {bays, double_sided, end_caps, shelf_heights, peg_bays, stock, stock_depth, stock_seed, interactive, prices, price_default})` builds islands, wall units, end caps and peg bays as one static body with a box per part, stocks the shelves and decks with can props in brand groups, and draws the prices on the orange price strips (PsxPixelText). Gym station 8 "shelving"; the Zoo shows a small island; the smoke test assembles an island.
- Manifest field `kit`. Fix: kit checks use `str()` (`String(null)` fails in GDScript).
- Vending machine: plain front on every skin (no DRINKS or brand plate, no brand band); the side art stays.

## 1.14.0
- **Skins:** extra base-colour textures for the same model (vending machine brand cabinets: plain, Kooka Kola, Pepzi). pack.json asset entry `skins: {name: png path}` (the PNGs ship in `<asset dir>/export/skins/`); `psx-godot.sh sync` copies them to `assets/<name>/skins/` and the manifest. `PsxVending.skin` swaps the cabinet texture of one machine (its own material copy), also at run time; `PsxKit.prop(asset, frozen, "pepzi")`. The Zoo shows one exhibit for each look; Gym station 7 puts the looks side by side; the smoke test sets each skin.
- Shared side UV areas show side art mirrored on the opposite side: flip that side's island (the vending machine keeps `uv.side_flip`) and keep edge-tied decorations front/back symmetric.

## 1.13.0
- **Asset folders:** every asset of a pack lives in `<pack>/<class>/<size class>/<asset>/` with `<asset>.blend`, `textures/`, `export/<asset>.glb`, `renders/<asset>.png`, `reference/` and `job/` (plan.json, paint.py, uv.py, scripts/, previews). A family or a kit core is an asset folder too (family.json / kit.json at its top). No shared `textures/`, `export/`, `renders/`, `reference/` or `psx_jobs/` at the pack root any more.
- New `psx_job.asset_dir()` and `psx_job.asset_paths()` (every standard path of an asset). `import_references(..., asset_dir=)`. `new_pack` makes only the pack folder and records `layout` in pack.json; pack.json asset entries get `dir`.
- The lead makes the asset folder as soon as the intake gives the class and the size class, and gives it to every specialist. The agents and skills use `<asset dir>/...` paths. Image paths inside a .blend are relative to its folder, so an asset folder can be moved.
- The test-room pack was migrated (scripts in `test-room/.migration/`).

## 1.12.0
- **Vending machines (`PsxVending`, psx/godot/psx/psx_vending.gd):** a PsxProp that reads `psx_vending` (lane grid, can family, dispense point, display light, price cards, LED panel) and `psx_collision_parts` (named boxes: open cavity and tray, removable glass, one box per button) from the glTF extras.
  - Stocks real can props of a family (atlas_offset variants), one brand per lane (`stock_seed`, `lane_brands`, `cans_per_lane`). The cans are children of the machine until they leave a lane.
  - Q on a button: `dispense(row, col)` drops the front can into the catch tray (it rolls out and stops at the lip); lanes run out (`sold_out`). B: `break_glass()` (shards; the cans can then be taken with E). Signals `dispensed(can, row, col, price)`, `sold_out`, `glass_broken`.
  - Display light and glow per machine (`light_color`, `light_energy`, `glow_color`, `glow_energy`). Prices per brand or lane (`prices`, `lane_prices`, `price_default`) in pixel digits on blank price cards; the LED panel shows the price of the aimed button (`led_color`).
  - Only the aimed button is highlighted (no outline on the machine, so the glass stays see-through). An invisible tray lip is added only for machines without a modelled catch tray.
- Physical drop (`psx_vending.drop = "chute"`): the lanes end one can width behind the glass; a chute runs from the shelf fronts down to a wider tray. A pusher lays the front can on its side and slides it over the chute, then it falls with physics (rotation locked, continuous collision) and rolls out into the catch tray. Test: 60 of 60 bought cans landed in the tray, 41 rolled out to the lip. Machines without a chute keep the old drop into the tray.
- Broken glass stays: the shards remain on the floor (group `psx_glass_shards`, meta `psx_surface = "glass"`, physics layer 3: the player does not push them). `restore_glass()` and the `glass_restored` signal; Gym station 7 has a "Restore glass" button. New `PsxButton` (pedestal button, Q, `pressed` signal, `PsxButton.make(label, callable)`).
- New `PsxPixelText` (3 x 5 pixel glyphs drawn into a nearest-filtered Sprite3D, one glyph pixel = one texel) for in-world numbers.
- Zoo: a vending machine stands on the floor, full, look only. Gym: station 7 "vending" (usable). The Gym stations are a grid (3 per row, 10 x 14 m cells) and the floor is sized from their footprint. `PsxKit.ground(parent, size, center)`; the grid floor keeps 1 m squares at any size.
- Smoke test: vending checks (stock, buttons, a lane sells out, the glass breaks).
- `psx-godot.sh sync` closes a game that `play` started before it changes the project (a running game can hang when its files change). Run `sync --code` after any change to the template scripts.

## 1.11.1
- Godot project renders at a fixed 1920 x 1080 (stretch mode viewport, aspect keep) instead of 640 x 480 upscaled. The assets stay low poly and low res; post-processing is left to the game. HUD, hint and centre dot sized for 1080 lines.
- P cycles 1920 x 1080 -> 640 x 480 -> 320 x 240 (a PS1 preview only).
- Existing projects: change [display] in project.godot (viewport 1920 x 1080, stretch viewport/keep, no window overrides) and run `psx-godot.sh sync <pack> --code`.

## 1.11.0
- Family atlas with offsets (`variant_strategy: "atlas_offset"`): one mesh, one material and one GLB for every variant of a family. Each instance picks its atlas cell with a UV offset. New `psx/godot/psx/psx_atlas.gdshader` (and `_unshaded`): per-vertex lighting, Nearest Mipmap, cull back, `instance uniform cell_offset`, MultiMesh `INSTANCE_CUSTOM.xy`.
- `PsxProp.variant`, `set_variant()`, `variants()`, `family_meta()`, `use_atlas_materials()`. `PsxKit.prop(a, frozen, variant)`, `PsxKit.asset(name)`, `variant_names()`, `variant_at()`. Variants stay normal interactive props.
- Zoo: one exhibit for each variant. Gym: variants cycle. Museum: the MultiMesh shelf mixes the variants of a family. Smoke test: checks every variant offset. Manifest: `variants` from the pack entry.
- variants-kits A.4, export and godot-project document the strategy (glTF V flip of the offsets).
- 1.10.2: agents never call `wm.read_factory_settings` in the live Blender session.

## 1.10.2
- Agents never call `wm.read_factory_settings` in the live Blender session: it unloads the MCP add-on and disconnects every agent (it happened on the soda can base). Use `read_homefile(use_empty=True)` after saving the open file.

## 1.10.1
- Exporter: materials that the plan calls opaque export as OPAQUE. The glTF exporter reads the alpha from the shader nodes: a texture Alpha link (or Alpha < 1) on the Principled BSDF gives MASK or BLEND. The blend mode setting (HASHED, DITHERED) does not decide it and cannot be set to OPAQUE in Blender 4.2+. The exporter removes the Alpha link for the export only and restores it (found on the kubleys label and fluid; the fries had no link and exported OPAQUE).

## 1.10.0
- **Closed shapes:** every part is a closed volume (0 boundary and 0 non-manifold edges). The pipeline no longer deletes hidden faces: bottoms, backs, leg tops and undersides stay, so a prop that flips, rolls or opens shows no holes. They are closure faces, with small UV rects at a lower density (`uv.exempt`) and tris counted apart from the class budget (`tris_closure`). Only decal planes and alpha-clip cards in `plan.open_parts` stay open. Glass panes are closed slabs.
- **Minimum thickness** of sheet-like parts: a whole number of texture pixels at the asset's density, 1 px for xs to m and 2 px for l and xl (`psx_job.min_thickness(size_m, pack, density)`, pack override `style.size_classes.<class>.min_px`). Whole pixels keep the edge strips square. The texture sets the floor, not the lighting: Godot has no real-time shadows, and an EEVEE test with the shadowed main preset showed no light leak down to 2 mm. New `psx_job.open_edges(bm)`.
- Plan field `closure` replaces `delete`. Detailing and the review checklist check closed shapes, the thickness, and a view from below.

## 1.9.1
- When an asset is complete (export done, smoke test passed), the lead opens the game in the Zoo without asking: `psx-godot.sh play <pack> zoo`, on the Godot workspace.
- `psx-godot.sh play <pack> [zoo|gym|museum|hub]` starts at the given level. It closes a game that an earlier `play` of the same pack started (pid file in `~/.cache/psx-pipeline/`), so the new assets load and only one game window is open. Editor windows stay open.

## 1.9.0
- Fix: `psx_tex` `Tex.paint` (and `fill`, `gradient`) on a transparent layer darkened the colour by the opacity (amber at 0.35 came out as amber x 0.35). It now uses straight-alpha "over": the opacity lowers the alpha and keeps the colour. Opaque canvases give the same result as before.
- Fix: `psx_game.pose()` did not move `detach` parts. A detach part now moves along its axis (the lift before it comes off). An unknown kind raises an error.
- Godot: push and adjust. Props heavier than `PsxPlayer.CARRY_MAX` (8 kg) are pushed (walk into them), not carried. `PsxProp.part_role()`: lifts (mouse wheel or X / Z), swivels (Shift + wheel or C) and casters (they trail the motion; low friction). Q opens only caps, lids, doors and drawers. Gym station 6 "push and adjust" with the heavy props; stations 1 to 5 use only the props the player can carry. The smoke test checks lifts, swivels and casters.

## 1.8.0
- New agent **psx-pipeline:exporter** (model sonnet). After the lead's review passes, it exports, checks the file (alpha modes, sampler, collision and interact extras), syncs the Godot project, runs the smoke test and registers the asset. The lighter no longer exports.
- Models per agent (frontmatter): surface artist `opus`, lighter `sonnet`, exporter `sonnet`, modeler `inherit`. The lead passes `model: "sonnet"` to the modeler for simple props, and `model: "opus"` for the second fix round of an issue (lead skill, section 3a).
- Token savings without loss of quality (lead skill, section 3b, and each agent): `look` at 384–512 px for checks, the 8x preview read once per pass, fix rounds that resume the same agent, culling and pose checks before the render, and every Python script saved in `psx_jobs/<asset>/scripts/` before it runs.
- Workspaces: new `psx/psx-wm.sh` (i3, sway, Hyprland) moves Blender, Aseprite and Godot to the workspaces in `~/.config/psx-pipeline/workspaces.conf` (`set`, `status`, `place`, `wait-place`). It does not change the focused workspace. `psx-doctor.sh ensure` places Aseprite, `psx-godot.sh play` and `open` place Godot (editor and running game), and the lead places Blender. The onboarding asks for the numbers.

## 1.7.2
- Local Python: plan and pack updates (`psx_job`, standard library only) run on the local machine, not through `execute_blender_code`. The agents use `python3` if it is on PATH, else `uv run --no-project python`. A missing `python3` is no longer reported as a blocker. The rule is in the lead skill (section 0), in each agent file and in the blockout loader. Code with `bpy` or numpy still runs only in Blender.

## 1.7.1
- Fix: the `aseprite-live` registration failed. `claude mcp add` reads `-e` as variadic, so the server name became an env var. The name now comes before `-e` (onboard, doctor, README).
- Fix: `install blender-mcp-addon` found no add-ons folder before the first start of Blender. It now makes `<Blender config>/<version>/scripts/addons`, gives it to the installer as `BLENDERMCP_ADDONS_DIR`, and checks that the add-on is there.
- Fix: the doctor's `aseprite-mcp-start` test ran only the registered command (`uvx`) without its `args`, so a uvx registration always failed. It now runs the command with its args.
- `install <item>` exits non-zero when a step fails, so a failed install no longer reports success.

## 1.7.0
- Onboarding: new `psx/psx-onboard.sh` and skill psx-pipeline:onboarding. The lead runs `first-run` at the start. On the first run it walks the user through each missing dependency:
  - It finds the OS: NixOS, Debian/Ubuntu, Arch, Fedora, openSUSE, Void, macOS. It examines Blender (3.6 to 5.x), the Blender MCP add-on and server, Aseprite (1.3+), the aseprite-live MCP server and Godot (4.4+), with versions.
  - System-level steps (sudo, NixOS config) are commands for the user. User-level steps run with `install <item>` after the user agrees: uv, the MCP registrations, the Blender add-on, the Aseprite setup, Godot (official 4.x release, SHA-512 checked, in `~/.local`), and Aseprite.
  - Aseprite on systems other than NixOS: built from source with the official `build.sh --auto --norun` and the prebuilt Skia. With clang it uses libstdc++, as the Aseprite INSTALL.md says.
  - `record` writes `~/.config/psx-pipeline/onboarded.json`. Later runs make only a quick check.

## 1.6.1
- Reference images live in the pack, at `<pack>/reference/<asset>/`, next to the assets that they describe. New `psx_job.import_references(pack_json, asset, paths)` copies them there. It never overwrites a file and keeps the originals. `new_pack` makes the `reference/` folder.

## 1.6.0
- Godot project for each asset pack (`pack.json` `godot_project`, default `~/godot-projects/<pack name>`), after "Gyms, Zoos, and Museums: your documentation should be in-game" (Robin-Yann Storm):
  - Hub with three doors. Zoo: every asset, generated from `psx_manifest.json`, one row for each family, scale references, labels, three lighting setups, screenshot comparison. Gym: reach heights, pickup distance, throw lane, stacking table, colour-coded. Museum: lighting modes, texture filtering, collision and drop test, containers and culling, family atlas with MultiMesh, pixel size.
  - `psx/psx-godot.sh`: `init`, `sync [--code]`, `check` (headless smoke test), `zoo-shots`, `open`, `play`. Template in `psx/godot/`. `PsxProp` (psx/psx_prop.gd) is for the game too.
  - New skill psx-pipeline:godot-project. The export skill and the lighter run `sync` and `check` after each Godot export. psx-doctor checks for godot and jq.
  - `PsxProp.open_part()` opens moving parts from the `psx_interact` data in the glTF extras: detach (a cap twists off and becomes its own physics body), hinge, slide. Gym station 5 and the museum containers room use it (Q). The smoke test opens each part and checks that a loose part settles.
  - Player: a centre dot, a yellow highlight border on usable objects (outline shader, scaled from the centre, so flat-shaded meshes get no cracks), and a key hint. Zoo exhibits and museum comparison props are not interactive (`PsxProp.interactive`).
  - Player fix: no collision between the player and the held prop (and for 0.3 s after a drop), and a speed limit for the held prop.

## 1.5.0
- Lighting modes (`style.lighting`, `plan.paint.lighting`): `hybrid` (default), `painted`, `engine`. The shading is split into `code:ao` (light-independent, multiply) and `code:light` (painted directional light, overlay on 50 % grey). `code:light` is visible only in the `painted` mode. In Godot, `hybrid` and `engine` use per-vertex shading, and `painted` uses unshaded materials. Objects that move or roll are always `hybrid`.
- Containers: a screw cap or press-on lid gets a neck that continues inside the cap to the inside of the cap top, an inside wall over the full height of the neck, an interior disc at its bottom, and a cap liner. These are the approved exceptions to the tri budget.
- In the hybrid mode, painted relief from `light_from` stays only for fine details of 1-2 px.
- `psx_tex.Stack` and `psx_ase` know the layers `code:ao` and `code:light`. `code:shadows` (1.4) stays in the order as a legacy name of `code:ao`. New `psx_ase.remove_layers(path, names)` deletes old code layers. It refuses `hand` and user layers.
- `psx_job.new_pack` has `lighting="hybrid"` by default.
- Review: a new checklist row tests the model with backface culling on, as game engines draw it.
- `psx_game.export_asset(single_sided=True)`: glTF writes a material as double-sided when backface culling is off in Blender. The export turns culling on for the export only, then restores it.
- Containers: the inside wall shares the mouth vertices with the outer wall (welded), so no gap shows at the mouth.

## 1.4.0
- Containers (setup section 5b): an opaque container with an opening gets a dark interior disc by default (6–8 tris, the one approved exception to the tri budget). A transparent container gets an inner fluid mesh in the fluid colour, drawn before the bottle (psx-pipeline:transparency, Fluid containers).
- Aseprite is required. Each texture has one layered source file, `<tex dir>/<texture name>.aseprite` (`plan.texture.source`), with the layers `code:base`, `code:details`, `hand`, user layers, `code:shadows` (multiply), `code:grime` (multiply) and `ref:uvguide` (hidden).
- New `psx_tex.Stack` (named code layers) and `psx/psx_ase.py`:
  - `sync(stack, source)` puts the code layers into the file. It never changes `hand` or the user layers, and it keeps the layer order.
  - `flatten(source)` returns the merged visible layers. `copy_layer` copies a layer from another file.
  - Work files go in temporary folders that the module deletes after each call. Nothing goes in the pack folder.
  - Live mode through the relay when the file is open in the connected Aseprite window (unsaved user edits stay), else Aseprite batch mode. If Aseprite runs without a connected bridge, it starts the relay with psx-doctor and waits up to 45 s for the bridge panel to reconnect. It stops only if the bridge does not connect.
- The texture PNG comes only from the merge, then bleed, colour limit, save and preview. The painted shadows now also darken the hand-drawn pixels.
- psx-pipeline:hand-layer draws on the `hand` layer of the source. No separate hand file and no PNG export.
- psx-doctor: Aseprite items are required. New `setup` and `setup-aseprite` (turn off the modal save alerts in `aseprite.ini`, with a backup, only while Aseprite is closed) and `install-bridge --update`. The check confirms the alert setting and the bridge version.

## 1.3.0
- New `psx/psx-doctor.sh` (Bash, no Python needed):
  - `check` examines each dependency and gives the fix for each failure. Required items stop the pipeline. Hand-layer items stop only the hand-layer stage.
  - The check starts the registered aseprite-live MCP server with one `initialize` request, so a server that cannot start shows as FAIL.
  - `start-relay`, `stop-relay`, `start-aseprite`, `ensure` and `install-bridge` start the services automatically.
- The lead runs `check` first and walks the user through each fix, or records `plan.setup.hand_layer: "skip"`.
- psx-pipeline:hand-layer runs `ensure` to start the relay and Aseprite with the bridge. The lead stops the relay after the review stop.
- The plugin includes the patched relay (it refuses browser requests) and the bridge script in `psx/aseprite/`, for machines without the dotfiles.
- aseprite-live-mcp 0.2.0 needs the mcp SDK 1.x. The install command pins `mcp==1.30.0`.
- No modal dialogs in agent runs: the bridge script turns off the Aseprite alerts `save_file.show_file_format_doesnt_support_alert` and `show_export_animation_in_sequence_alert` at each start. psx-pipeline:hand-layer saves the `hand` layer with `Image:saveAs` (one flat image) and never saves a copy of a layered sprite as PNG. The test pixel is erased with a transparent pixel, because `undo()` in the live editor can keep it.
- Relay fix: the Aseprite WebSocket client sends `Origin: ws://127.0.0.1:9877`. The relay now accepts no Origin or its own `ws://` origin, and it still refuses each browser `http(s)://` origin.

## 1.2.0
- Size classes xs, s, m, l, xl (by the largest real dimension) replace the tiers tiny to huge.
- One pixel size for each pack: `style.texel_density` (default 256 px/m). Each class has a maximum loss (xs ×1, s ×1, m ×2, l ×2, xl ×4). Losses are powers of two, so the pixel grid stays consistent across the pack. Each asset uses the smallest loss that fits `style.max_texture`.
- The plan selects the texture size from the pixel size (`psx_job.size_class`, `estimate_extent`, `texel_plan`) and lists the lost and simplified details (`plan.paint.lost_details`).
- UV check of square pixels and density: `psx_mesh.texel_axes`, `psx_mesh.texel_report`, `psx_job.density_ok`. Unseen faces go in `plan.uv.exempt`.
- New skill psx-pipeline:hand-layer: the surface artist draws logos and lettering in the live Aseprite editor (aseprite-live MCP server). The artist corrects pixels by hand.
- The lead makes a texture review stop with the user before the lighter starts.
- New pack keys: `texel_density`, `max_texture`, `texture_step`, `texel_tolerance`, `texture_pot_classes`, `family_atlas`, `size_classes`. This version removes `texture_scale`.
- Game engine efficiency (many physics props in one scene):
  - xs and s textures have power-of-two sides, so they fit atlas cells.
  - Families use one shared atlas texture and one material by default (`style.family_atlas`, 256 px). New helpers: `psx_game.atlas_cell_origin`, `psx_game.to_atlas_cell`.
  - Primitive collision (box, cylinder, capsule, sphere) is the default: `psx_game.mark_collision` writes the shape as glTF extras. No collision mesh.
  - Godot: Nearest Mipmap filtering with mipmaps on, so small props at a distance do not shimmer. MultiMesh for static clutter.
- UV rule for tapered strips (cone shoulders, lampshades): the mean density must pass.

## 1.1.0
- Asset packs: each asset is in a pack at `~/game-assets/<pack>/` (`$PSX_ASSETS_ROOT` changes the root). The setup asks for a new or an existing pack first. `pack.json` holds the palette, the colour limit, the light direction, grime, style notes, export defaults, and the asset list. Order of authority: plan > pack > PSX defaults.
- `psx_job`: `assets_root`, `list_packs`, `new_pack`, `pack`, `style`, `register_asset`, `add_palette`.
- Palette limit: `Tex.quantize(n)` (default 16 colours, PS1 4-bit) or `quantize(palette=...)` for a locked pack palette. `Tex.count_colours()`.
- Hand layer: `Tex.apply_hand_layer(path)` merges a hand-drawn PNG (logos, lettering) at the end of the pixel details. `paint.py` runs again with no loss of hand work.
- UV guide: `psx_tex.uv_guide(objs, w, h, path, scale)` writes a guide PNG for pixel editors.
- 8x preview: `Tex.preview(path, scale)` for review of small details.
- `to_blender` keeps a path relative to the .blend file (`relative=True`).
- `save_png` and the new file functions work in Blender and in plain Python.
- Export: Godot 4 import settings (material `texture_filter` Nearest, Lossless compression, no mipmaps).

## 1.0.0
- Plugin layout: lead skill + 14 sub-skills + 3 agents + bundled helpers.
- Covers tutorial parts 1–3, plus setup/reference intake, families & modular kits, interactive parts, transparency, game export.
