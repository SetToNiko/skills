---
name: variants-kits
description: Reuse systems for PS1/PSX game assets in Blender via Blender MCP — asset families (one base mesh, many label variants: soda cans, cigarette packs, snacks) and modular kits (components with sockets: guns with swappable barrels/stocks/sights, modular furniture). Use when plan.setup has a family or kit.
---

# PSX families & modular kits

## Load
```python
import sys, os, importlib
p = os.environ.get("PSX_HOME", os.path.expanduser("~/.claude/skills/psx-pipeline/psx")); sys.path.insert(0, p) if p not in sys.path else None
import psx_mesh, psx_tex, psx_render, psx_game, psx_job
for m in (psx_mesh, psx_tex, psx_render, psx_game, psx_job): importlib.reload(m)
from psx_mesh import *; from psx_game import *
```

## A. Families (shared base shape)
The family record is `<family dir>/family.json` (the family is one asset folder, `<pack>/<class>/<size class>/<family>/`, pipeline 1.13): base object name, .blend path, UV template rects (`label`, `top`, `bottom`), texture size, and variants built so far.

**Defining the base (first member):**
1. Model the shape once. Soda can: `make_cylinder(r=0.033, depth=0.122, segments=8)`, top ring inset and lowered, bottom tapered. Pack: a box with a lid seam painted, not modeled.
2. UV it so every variant paints the **same rects**: a label strip (`cylinder_strip` with halves=1, or one wrap), a top and a bottom. Use the pack pixel size (`plan.texture.density`, square pixels). The cell is the texture size of the class (power of two for xs and s).
3. Paint a neutral template (metal top and bottom, a grey label) and save the rects in family.json.

**Adding a variant:**
1. Paint only the label rect for the new brand: psx-pipeline:texture-base + psx-pipeline:pixel-details on a copy of the template. Pixel text and logos, 2–3 flat colours, a 1-px highlight line for metal.
2. `mat = psx_render.psx_material(f"{family}_{variant}", img)`, then `family_variant(base, f"{Family}_{Variant}", mat, offset)`. The mesh is shared and the material is linked per object.
3. **Atlas** (default when the pack has `style.family_atlas`): all variants of the family share one texture and one material. An engine then draws them with fewer state changes, and with MultiMesh.
   - Atlas file: `<asset dir>/textures/<family>_atlas_<N>.png`, N = `style.family_atlas` (default 256). The cell size is the variant texture size (for example 64, so a 256 atlas has 16 cells). Cell padding is 0, because each cell already has its own 2 px padding.
   - Each variant keeps its own cell source (`<variant>_<px>.aseprite`), its merged cell PNG (`<variant>_<px>.png`) and its own `paint.py`. The template also has its own source. Stamp the merged cells into the atlas: `atlas.stamp(cell_tex.a, x0, y0)`. Never resample. The atlas itself has no `.aseprite` source.
   - Record the cell index of each variant in `family.json` (`atlas.cells`). Cell 0 is the bottom-left cell, as in `atlas_rect`. `psx_game.atlas_cell_origin(i, cell, N)` gives its pixel origin in `psx_tex` (y = 0 at the bottom).
   - UVs: `psx_game.to_atlas_cell(obj, i, cell, N)` on each object of the variant (body and child parts). The base mesh keeps its cell-space UVs (fake user). The object gets its own mesh copy with the UVs scaled and moved into the cell. A second run raises an error. The template is not in the atlas.
   - Material: one material `<family>_atlas` on all variants (`psx_render.psx_material`).
   - Set `family.json` `variant_strategy` to `"atlas"`. Use one texture for each variant only if the pack has `family_atlas: null`.
4. **Atlas with offsets (`variant_strategy: "atlas_offset"`, pipeline 1.11, recommended for Godot):** one mesh and one material for every variant. The engine picks the cell with a UV offset per instance, so a new variant is only a new cell, never a new model.
   - One mesh `<Family>_Mesh` with its UVs in the base cell (cell 0): cell-space UVs × cell/atlas + the cell-0 origin.
   - One export object (for example `SodaCan`) with the plain atlas material (Image Texture with the default UV, no offset nodes, no alpha link) and these custom properties (glTF extras): `psx_family`, `psx_atlas_px`, `psx_cell_px`, `psx_base_cell`, `psx_variants` = {variant: [du, dv]} in **glTF UV space**, `psx_variant_titles`. glTF flips V: the offset of cell i is ((x_i - x_0) / atlas, -(y_i - y_0) / atlas), with the cell origins from `psx_game.atlas_cell_origin`.
   - Review row in Blender: linked duplicates of the mesh with an object-linked preview material (UV Map + Attribute "psx_uv_offset" (Object) -> Vector Math Add -> Image Texture) and the Blender-space offset in each object's `psx_uv_offset`.
   - Export only the export object: one GLB for the whole family. In Godot, `PsxProp.variant` (or `set_variant()` at run time) sets the shader offset; `PsxKit.prop(PsxKit.asset("<family>"), false, "<variant>")` makes a prop of one variant. Register the family in `pack.json` as one asset with `variants: [{name, title}]`.
   - Record `export_object`, `mesh`, `uv_offsets_blender` and `uv_offsets_gltf` in family.json.
4. Record the variant in family.json.

## B. Modular kits (e.g. guns)
The kit record is `<kit core dir>/kit.json` (the kit core is its own asset folder; each component folder references it, pipeline 1.13): slots, socket transforms, per-slot size envelope, texture strategy, and the variants list.

**Conventions (decide on the first build, never change after):**
- The **core** component (receiver, frame) owns the sockets: `add_socket(core, "barrel", loc, rot)`, giving `SOCKET_barrel`, `SOCKET_stock`, `SOCKET_sight`, `SOCKET_mag` and so on. Socket +Y points away from the core along the attachment direction, +Z up.
- Each attachment's **origin is its plug point**, the spot that meets the socket. Set it with `psx_mesh.set_origin`. Then `snap_to_socket(part, socket)` must fit with no gap and no overlap.
- Tag every component: `mark_component(obj, kit, slot, variant)`. Custom props export to the engine.
- **Same texel density across the kit** (`psx_mesh.texel_density`) so mixed parts match. Texture strategy is either one shared kit atlas (parts painted in assigned cells) or one small texture per component. Record which.
- **Size envelope per slot** (max length and diameter), so variants stay swappable without clipping.
- Same light direction, palette and grime level across all components.

**Build order:** core first (sockets and envelope), then one variant per slot, then extra variants. Test-fit every combination you build: snap, screenshot, and `overlap_check(part, core)` should be False except at the plug.

## Done when
The family or kit json is updated, the variants are visible side by side in one screenshot (a family row, or a kit assembled in 2 configurations), and plan status `variants` is set.
