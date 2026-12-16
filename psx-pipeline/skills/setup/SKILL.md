---
name: setup
description: Setup and intake interview for a new PS1/PSX-style game asset — classifies the asset (consumable/family, prop, interactive, vehicle, modular kit, environment), collects and vets reference images, and records the size class (xs to xl), moving parts, transparent sections, reuse, and game-engine export target in plan.json. Step 0 of the PSX pipeline; runs in the main session because it asks the user.
---

# PSX setup & reference intake

This runs **before psx-pipeline:plan, in the main session**, because it needs the user. Ask with AskUserQuestion: at most 4 questions per call, using the multiple-choice options below. Skip anything the request already answers, and don't re-ask things recorded for an existing family or kit. Write the answers to `plan["setup"]` (create `<asset dir>/job/plan.json` if needed).

## 0. Asset pack (always first)
The assets root is `$PSX_ASSETS_ROOT` if set, else `~/game-assets`. Each pack is a folder `<root>/<pack>/` with a `pack.json` spec.
1. Find the packs: each folder in the root that has a `pack.json`. Read the `pack` and `description` of each.
2. Ask: "Is this asset for a new asset pack or an existing one?" The options are up to 3 existing packs and "New pack". If there are more than 3 packs, show the 3 with the newest `pack.json`. The user can type another pack name.
3. **Existing pack:** read its `pack.json`. Tell the user the pack style in 2 lines. Use the pack `export` values as defaults, and ask the export questions only if the user wants different values for this asset.
4. **New pack:** ask for the pack name. Give 2 names made from the request as options. The user can type a different name. Use lowercase letters, digits and `-` in the folder name. Then ask the pack style questions in two calls:
   | Question | Options |
   |---|---|
   | Pixel size (texel density) | 128 px/m (chunky, 7.8 mm pixels) / 256 px/m (recommended, 3.9 mm) / 320 px/m (fine, 3.1 mm) |
   | Colour limit per texture | 16 (PS1 4-bit, recommended) / 256 (PS1 8-bit) / no limit |
   | Light direction | top-left (recommended) / top-right / top |
   | Wear and grime | clean / light (recommended) / heavy |
   | Lighting mode | hybrid (recommended) / painted / engine. psx-pipeline:painted-shadows explains the modes |
   | Default export | Godot GLB / Unity FBX / Unreal FBX / none |
   For the pixel size, tell the user what it means for the first asset: its texture size and its smallest paintable detail (`psx_job.texel_plan`).
   Then make the pack with `psx_job.new_pack(name, description, colors=, light_from=, grime=, export={...})`, and set `style.texel_density` in `pack.json`. The function writes `pack.json` in the format below (with `layout`). Assets get their own folders later, `<pack>/<class>/<size class>/<asset>/` (`psx_job.asset_paths`, pipeline 1.13). It does not overwrite a pack that exists.
5. The pack palette starts empty. psx-pipeline:plan adds the main colours of the first asset to `style.palette`. The user can edit `pack.json` at any time. Agents read the current file at each run.
6. Record the pack in the plan: `plan["pack"] = "<abs path>/pack.json"`.

`pack.json` format:
```json
{
  "pack": "retro-convenience-store",
  "description": "Late-90s Japanese convenience store props",
  "created": "2026-11-30",
  "base_style": "psx",
  "style": {
    "palette": {"blue": [0.10, 0.30, 0.78]},
    "palette_lock": false,
    "colors": 16,
    "light_from": "top-left",
    "grime": "light",
    "lighting": "hybrid",
    "tri_scale": 1.0,
    "texel_density": 256,
    "max_texture": 256,
    "texture_step": 8,
    "texel_tolerance": 0.15,
    "texture_pot_classes": ["xs", "s"],
    "family_atlas": 256,
    "size_classes": {},
    "notes": []
  },
  "export": {"engine": "godot", "format": "glb", "collision": "primitive", "naming": null},
  "assets": [],
  "families": [],
  "kits": []
}
```
- `palette_lock: true`: each texture snaps to the pack palette (`quantize(palette=...)`). Use it only after the palette is complete.
- `tri_scale` multiplies the tri budgets in section 2.
- These keys set the pixel size (see section 2):
  - `texel_density`: px per metre at loss ×1
  - `max_texture`: the largest texture side in px
  - `texture_step`: texture sides are multiples of this value
  - `texel_tolerance`: the allowed difference from the target density, and the allowed pixel aspect
  - `texture_pot_classes`: the size classes whose texture sides are powers of two (default xs and s), so the textures fit atlas cells
  - `family_atlas`: the side in px of the shared atlas texture of each family (default 256). `null` gives one texture for each variant
  - `size_classes`: changes to the table in section 2
- `notes`: style rules for the whole pack that differ from the PSX base. Example: "no pure black, darkest colour is 0.08". Each agent obeys each note.

## 1. Classify (one question, inferred if obvious)
| Class | Examples | Consequences |
|---|---|---|
| `consumable` | soda can, cigarette pack, snack, ammo box | Size class xs. Usually part of a **family** (shared base mesh, per-variant label). Consider one atlas for many. |
| `prop` | lamp, phone, radio, plant | Standard series workflow |
| `interactive` | chest with opening drawers, wardrobe doors, fridge, safe | Moving parts are separate objects with pivots, limits and interiors |
| `vehicle` | car, van, bike | Interactive (doors, hood, trunk, wheels) + transparent windows + interior |
| `modular` | gun with swappable barrel/stock/sight/mag, modular shelving | Kit of components with sockets and a shared scale and atlas |
| `environment` | room, house façade, street piece | Shell + furniture layout. Windows may be transparent |
| `arms` | first-person arms (with sleeves, gloves) | For fps-rig. Section 4c. One model for first and third person |

One asset can have several flags: `{"class": "vehicle", "interactive": true, "transparent": true}`.
An item that the player holds in first person gets the flag `fps_item` (section 4b), in addition to its class.

## 2. Size class → budgets and pixel size
The whole pack has **one pixel size**: `style.texel_density` px per metre (default 256 px/m, so 1 px is 3.9 mm). The size class comes from the **largest real dimension** (`psx_job.size_class(size_m, pack)`).

| Class | Largest dimension | Examples | Tris | Maximum loss | Pixel size at 256 px/m | Smallest paintable detail | Minimum thickness (px) |
|---|---|---|---|---|---|---|---|
| xs | < 0.15 m | can, pack, key | 12–60 | ×1 | 256 px/m | 3.9 mm | 1 px (3.9 mm) |
| s | 0.15–0.5 m | phone, radio, lamp | 30–150 | ×1 | 256 px/m | 3.9 mm | 1 px (3.9 mm) |
| m | 0.5–1.5 m | nightstand, chair, TV | 50–300 | ×2 | 256 or 128 px/m | 3.9 or 7.8 mm | 1 px (3.9 or 7.8 mm) |
| l | 1.5–3 m | bed, wardrobe, door | 100–500 | ×2 | 256 or 128 px/m | 3.9 or 7.8 mm | 2 px (7.8 or 15.6 mm) |
| xl | ≥ 3 m | vehicle, room, building | 300–1500 | ×4 | 256, 128 or 64 px/m | 3.9, 7.8 or 15.6 mm | 2 px (7.8, 15.6 or 31.3 mm) |

- **Loss** is the pixel-size multiplier. It is always a power of two, so a pixel of a larger asset is exactly 2×2 or 4×4 pixels of a smaller asset. The pixel grid stays consistent across the pack.
- Each asset uses **the smallest loss that fits** its texture in `style.max_texture` (default 256 px, the PS1 texture page). The class maximum is a limit, not a target. `psx_job.texel_plan` makes this choice.
- A detail smaller than 1 px at the chosen loss is **lost**. A detail of 1–2 px is **simplified**. psx-pipeline:plan lists both.
- Sometimes the class maximum loss does not fit one texture. Then split the texture by area (body, interior, wheels). For repeated surfaces (walls, floors), use tiling textures. The density applies to each tile.
- The pack can change each value in `style.size_classes` (for example `{"m": {"max_loss": 1}}`). Use `max_loss: 1` in each class for a strict single pixel size.
- Faces that nobody sees in the rest pose (bottoms, backs against a wall) stay in the mesh (closed shapes). They can use a lower density. List them in `plan["uv"]["exempt"]`. Their tris are `tris_closure`, apart from the class budget.

**Closed shapes (pipeline 1.10).** Every part is a closed volume: each edge has exactly 2 faces (0 boundary edges, 0 non-manifold edges). Keep the faces that nobody sees in the rest pose (bottoms on the floor, backs against walls, tops of legs under a body, the underside of a seat, the inside end of a lever). A prop can flip, roll, open or be picked up, and an open shape then shows holes and leaks light. These **closure faces** get small UV rects at a lower density (`plan.uv.exempt`), and their tris are counted apart from the class budget (`tris_closure`), like the container exceptions. The only open meshes allowed are flat decal planes on a surface and alpha-clip cards (leaves, fringe), and the plan lists them by name in `plan.open_parts`. Openings that the object really has (a cup, a drawer box, a bottle mouth, a hand hole) are made with walls that have thickness, so the shape stays closed.

**Minimum thickness (pipeline 1.10).** Each sheet-like part (shell, seat, panel, door, shade, lid, glass pane) is a **whole number of texture pixels** thick at the asset's density: `psx_job.min_thickness(size_m, pack, plan["texture"]["density"])`. Minimum 1 px for xs, s and m, 2 px for l and xl (their edges are larger on the screen). Example: the office chair at 128 px/m gets a 7.8 mm shell. A thickness between whole pixels (1 cm at 128 px/m is 1.28 px) makes a non-square edge strip that fails the pixel-size check and smears. Thicker parts use whole-pixel steps too. The texture sets this floor, not the lighting: the Godot template has no real-time shadows, and with back-face culling the two sides of a closed part cannot z-fight. An EEVEE test with the shadowed "main" preset showed no light leak down to 2 mm. The pack can change the pixel count in `style.size_classes.<class>.min_px`.

## 3. Reuse (ask when relevant)
- **Family:** "Is this one of a set sharing a shape (e.g. several soda brands)?" If yes, record `setup.family` = family name. If the family exists (its folder `<pack>/<class>/<size class>/<family>/family.json`), reuse its base mesh, UV template and label rect, and only the variant's label art is new. If it doesn't exist yet, this asset defines the base.
- **Furniture set:** does it belong with existing assets (wood, handles)? Record the sources.
- **Kit:** for `modular`, record the kit name, the slots (e.g. receiver = core; barrel, stock, sight, magazine, grip), and which variants to build now. The first build defines the socket positions and conventions in `<kit core dir>/kit.json` (the kit core is its own asset folder).

## 4. Moving parts (interactive / vehicle)
For each part, record name, `kind` (hinge / slide / detach), axis, pivot (hinge line or slide start, described or measured), limits (e.g. 0–80°, 0–0.35 m), and whether the **inside becomes visible** (drawer box, door inner panel, car interior, glovebox). Rest pose is **closed**. Ask whether they want a demo animation.

## 4b. Held items for fps-rig (`plan.setup.fps_item`)
Ask this when the player holds the item in first person (a weapon, a tool or a consumable). Also ask it when the fps-rig lead started this asset. The fps-rig plugin rigs and animates the item from this asset's `.blend` file. Record:
```json
"fps_item": {"archetype": "pistol", "parts": [
  {"name": "slide", "kind": "slide", "axis": "-Y", "pivot": "rear of the slide at rest", "limits": [0, 0.03]},
  {"name": "mag", "kind": "detach", "pivot": "seat point: top of the mag at the mag well"}],
 "ik_markers": ["grip_R", "grip_L"], "notes": ""}
```
- Take the parts list from the fps-rig archetype table (`~/.claude/skills/fps-rig/skills/fps-item-rig/references/archetypes.md`). Ask the user only about parts that the table does not give.
- Each part in the list is a **separate object**, parented to the main body. Its origin is on its pivot: the hinge line, the slide start, or the seat point of a detachable part. psx-pipeline:interactive-parts applies. The rest pose is the item ready to use.
- Model the surfaces that a moving part shows when it moves (the barrel under the slide, the inside of the mag well, the chamber). Their tris are part of the budget.
- Real scale is critical: the hands of the arms asset must fit the grip.
- fps-rig turns the item to its own forward axis in its own file. Keep the orientation rules of this pack here.
- Small items that the player sees from 20–40 cm (cartridges, labels) can need a lower loss than the size class gives. Ask the user, and record the texel density in the plan.
- **Tri budget exemption (user, 2026-12-16):** `fps_item` assets and class `arms` are exempt from the size-class tri budgets (section 2) by default. Do not ask the user for approval. The plan sets a first-person budget from the parts (moving parts, visible internals, finger segments) and writes the reason in the plan log. The same asset used as a world prop keeps that mesh.

## 4c. FPS arms (class `arms`)
The arms of the player for fps-rig. The user decided (2026-12-16): the first-person arms and the third-person character are **one model**. Keep them consistent:
- Same proportions, same joint cuts (segments at the shoulder, elbow, wrist and each finger joint), same texture and palette.
- If the third-person character exists, take its arms and hands (copy the parts). If it does not exist, record the measurements, joint positions and texture cells in the plan, so the character uses them later.
- Joints: segmented low-poly (a separate ring or segment at each joint), so fps-rig can skin each vertex to one bone. Fingers: 3 segments each, the thumb 3.
- Rest pose: arms forward, palms down, fingers slightly bent. fps-rig rigs from this pose.
- Size class from the largest dimension (shoulder to fingertip, about 0.6–0.75 m: class m). The tri budget exemption of section 4b applies.
- Ask the user one question about the first-person texel density: the camera sees the hands from 20–60 cm. Record the answer in the plan.
- **Provision for a future glove and clothing system (user, 2026-12-16).** Gloves and garments will change later. Build the arms in layers now, so that a later garment does not clip:
  - Separate objects for each layer: `skin` (hands and forearms), then garment layers (`under`, `outer`), then `gloves`, then `accessories` (a watch, rings). All layers use the same rig and the same joint cuts.
  - Each garment layer is a shell at a fixed clearance outside the layer below it. Record the clearance for each layer in the plan (for example 3 mm).
  - Skin that a garment covers stays in the mesh, in its own vertex group or face set for each zone (upper arm, forearm, wrist, hand). A garment hides the zones under it. Do not delete them.
  - Gloves replace the hand zone. They do not go on top of it. A glove uses the same finger segments as the hand.
  - Record the layers, the zones and the clearances in the plan under `setup.arms_layers`.

## 5. Transparent sections
For each section, record which faces (windows, windscreen, vending glass, lamp glass), type `blend` (tinted glass) or `clip` (hard cut-out: fences, fringe, leaves), tint and opacity, painted dirt or reflection streaks, and **what must be visible behind it** (a low-poly interior? shelves of cans? curtains?). Anything visible through glass becomes extra parts in the plan.

## 5b. Containers (bottles, cans, jars, jugs, cups)
Ask for each object that can hold a fluid: is it opaque or transparent, and can the player see into it (a removable cap or lid, an open top)? Record `plan.setup.container = {"wall": "opaque|transparent", "opening": "none|cap|lid|open", "fluid": {"colour": [r, g, b], "opacity": 0–1, "fill": 0–1}}`.
- **Opaque wall, with an opening:** add an **interior disc** by default. It is one dark n-gon that faces up, a few mm below the rim, with its vertices on the inside of the wall. Engines cull back faces, so without the disc the player sees through the object when the cap is off. Its UVs go to one dark pixel of the texture. It adds 6–8 tris. This disc, a threaded neck inside a cap and a cap liner are the approved exceptions to the tri budget of the size class. Add the disc and the liner to `plan.uv.exempt`.
- **Transparent wall:** model the fluid inside, as psx-pipeline:transparency (Fluid containers) says. Its colour and translucency must show through the wall.
- **No opening:** no disc and no fluid mesh.
- **Screw cap or press-on lid:** the neck continues up **inside** the cap to the inside of the cap top. The cap top is about 1–2 mm thick. Keep a gap of about 1–2 mm between the neck and the cap wall. The mouth at the top of the neck is open. An inside wall (faces that point inward, about 0.5 mm inside the outer wall) covers the full height of the neck, and the interior disc closes its bottom at the base of the neck. The cap gets a **liner**: one n-gon at the inside of the cap top that faces down, on the same dark pixel as the disc. A removable cap is a separate part with its pivot at the bottom of the cap (psx-pipeline:interactive-parts). The neck strip (threads painted, not modeled) and the liner count in the budget. They are part of the approved container exception.

## 5c. Physics type (always ask; decided with the user 2026-12-16)
Every new prop or model gets this question in the grilling, one per message: **what kind of physics prop is it?** Record
the answer and its properties in `plan.setup.physics` so modeling (extra loops, separate pieces, fracture chunks),
texturing (inside faces, break colours) and the engine take it into account. Types (one or more):
- `rigid` (default), `heavy` (push only), `vehicle` (grab-and-push)
- `soft` (squash + spring back: bags, caps, sacks), `cloth` (panels that move away when pushed: noren, curtains, drape)
- `crumple` (cardboard, thin metal: crumple ZONES staged by the load's weight or the impact strength combined with the size
  of the pressing/hitting object; deforms the mesh; ends pancaked)
- `breakable` (impact class: glass, ceramic, terracotta, plastic...; shard colour = the object's material; shards = small
  bits + chunks cut from the model)
- `crumble` (falls apart into pieces: plaster, rotten wood, stacks), `container` (holds props / liquid), `hinged` / `sliding`
  (doors, lids, drawers: physics joints, never clip walls)
For each type, write the values the engine needs (masses, thresholds, zone counts, joint limits) or "engine default".
Never let a held or pushed object move the player.

Also record `plan.setup.physics.events`: the game events this prop raises (e.g. broke, crumpled, spilled, opened) and the API a game uses to drive it; engine-dev implements them as signals + methods (godot-behaviours, Game events and APIs).

Containers (anything that holds other props: shelves, fridges, vending lanes, crates, baskets, trolleys, counters) all use the one shared container wake rule (godot-behaviours): look-only contents that are promoted by pickup, by a hit on the contents, or by an impact on the container over its threshold. Ask only for the threshold feel and whether a glass front protects the contents.

## 6. Game export
Ask for the target engine (Godot / Unity / Unreal / none) and the format (default GLB for Godot and generic, FBX for Unity and Unreal). Also ask for the collision, and for a naming convention if the project has one. Collision options: none / primitive (box, cylinder, capsule or sphere, recommended for physics props) / simple convex. Record it in `setup.export`. For `primitive`, the plan chooses the shape.

## 7. Reference images
Ask the user for images (attach or give paths). **Minimum 1; recommended 3–6.**

**Location:** the references of an asset live in its folder, `<asset dir>/reference/` (pipeline 1.13: `psx_job.import_references(pack_json, asset, paths, asset_dir=paths["dir"])`). Copy each image there with `psx_job.import_references(pack_json, asset, paths)`. The function never overwrites a file and keeps the originals of the user where they are. A pasted image goes there as a file too. Record the paths in the pack folder, never the original paths.

| Purpose | Shots |
|---|---|
| Shape and proportions | **3/4 view** (minimum). **Front + side** for anything bigger than tiny |
| Hero details | 1 straight-on close-up per detail (label, dial, keypad, logo, dashboard) |
| Materials | 1 flat, evenly lit, straight-on swatch per material |
| Interactive | the part **open** as well as closed (inside of the drawer or door) |
| Transparent | what's behind or through the glass |
| Modular | each component isolated, side-on |
| Families | one label or front per variant (the shape comes from the base) |
| Size | one known dimension (or the agent assumes typical real sizes and says so) |

**Vet each image** by reading it and noting: angle (front / side / 3/4 / top / close-up), sharpness, glare or perspective (bad for swatches, OK for shape), and what it's good for. Record it in `setup.references` as `{"path", "angle", "use": ["shape"|"detail:<name>"|"material:<name>"], "quality": "good|usable|poor", "notes"}`. Tell the user briefly which gaps remain (e.g. "no side view — I'll infer depth"). **If they have none**, continue: shape from typical real-world proportions, materials procedural or from Poly Haven, and note that in the plan.

## Output
`plan["setup"]` is filled in, and the lead continues with **psx-pipeline:plan**, which turns these choices into parts, rects and budgets. Summarize the setup to the user in 3–5 lines before building.
