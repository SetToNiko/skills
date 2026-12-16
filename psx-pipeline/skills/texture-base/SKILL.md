---
name: texture-base
description: Paint the base layer of a PS1/PSX-style texture in Blender via Blender MCP with the psx_tex numpy painter — canvas setup, photo or procedural material per UV island, tiling, colour unification, sharpening, grime, transparency, reuse from sibling assets, variants. First texturing step; psx-pipeline:pixel-details and psx-pipeline:painted-shadows follow.
---

# PSX texture base

This replaces the video's Photoshop base layers. Everything runs inside Blender through `execute_blender_code`.

## Layered source (pipeline 1.4)
Each texture has one Aseprite source file: `plan["texture"]["source"]` (default `<asset dir>/textures/<texture name>.aseprite`). Aseprite is required. Its layers, bottom to top:

| Layer | Written by | Blend |
|---|---|---|
| `code:base` | this skill | normal, opaque |
| `code:details` | psx-pipeline:pixel-details | normal, transparent |
| `hand` | the user and psx-pipeline:hand-layer. Code never writes it | normal |
| user layers | the user | any |
| `code:ao` | psx-pipeline:painted-shadows: light-independent shading | multiply, white background |
| `code:light` | psx-pipeline:painted-shadows: painted directional light | overlay, 50 % grey background. Visible only in the `painted` lighting mode |
| `code:grime` | psx-pipeline:painted-shadows (Finish) | multiply, white background |
| `ref:uvguide` | psx-pipeline:uv-layout | hidden, opacity 100 |

### Surface layers: height and material (decided with the user 2026-12-16; pilot: building_kit)
Every texture also has two data layers. They are hidden and are never part of the colour merge.
- `height`: grey, light = raised. `paint.py` generates a start from the colour texture (`code:height` seed), and the user may edit it. paint.py bakes `<texture>_n.png`, a normal map at the same pixel size (nearest; strength comes from the material library, not the file).
- `material`: one flat colour per material type from the pack material library (`pack.json` `materials`: bare_metal, painted_metal, glass, neon, cloth, plastic, wood, paper_label, concrete, asphalt, render, ...; metallic, roughness, specular, bump, emission, pristine + decrepit). It is generated from the material slots and part roles, and the user may edit it. paint.py bakes `<texture>_orm.png` (R occlusion = 1, G roughness, B metallic) and, when any pixel is emissive, `<texture>_e.png`.
- Code writes these layers only while they are empty or still code-made. Once the user has edited a layer, code leaves it alone (same rule as `hand`).
- This replaces the old "roughness 1 / specular 0 everywhere" rule. Materials come from the library.
- New assets get both layers as a normal texturing step. The texture review shows the height and material layers too.
- Helpers: `psx/psx_surface.py` (Blender, numpy): `height_seed` (luminance + local contrast; `strength`, `invert`, `mask` hints), `normal_from_height` (OpenGL Y+, wraps when tiling), `material_fill`, `bake_orm`, `bake_emissive`, `sync_data_layers` (ownership rule, marker `<source>.surface.json`), and `bake_texture` (all in one call). Reference use: building_kit `job/paint.py` (SURFACE LAYERS section; `SURFACE_ONLY = True` leaves the colour PNGs untouched) and `job/scripts/surface_materials.py` (Blender wiring). Pure per-pixel noise as height reads as sandpaper under a low light: mix in 4–8 px bumps and keep pixel grain quiet.
- Per asset (pattern since the 2026-12-16 retrofit): `job/surface.py` with `RECIPES` per texture (default type, material fn, height fn, optional ORM `override`), run by `psx_surface.run_asset` (bakes + contact sheet), then `wire_material` per Blender material (sets `psx_material_types`, `psx_material_type`, `psx_bump`) and `wire_core_kit` for local Kit_* copies; paint.py `exec`s surface.py at its end. `raking_render` makes the `<asset>_surface.png` bump check.
- Mixed atlases: `bump_scale` bakes the per-type bump ratio into `_n`; the material strength is the max library bump of the types present (`psx_bump`). Strips that repeat along u only: `tiling="x"`. Baked lighting (e.g. pipe facets) is not relief: remove it before seeding. Prints/dyes/lettering stay flat (mask them).

`paint.py` paints each code layer into a `psx_tex.Stack`. `psx_ase.sync(stack, source)` puts the code layers into the `.aseprite` file. It never changes `hand` or the user layers. `psx_ase.flatten(source)` returns the merged visible layers. The texture PNG comes only from this merge (psx-pipeline:painted-shadows, Finish).

## Load
```python
import sys, os, importlib
p = os.environ.get("PSX_HOME", os.path.expanduser("~/.claude/skills/psx-pipeline/psx")); sys.path.insert(0, p) if p not in sys.path else None
import psx_tex, psx_job, psx_ase
for m in (psx_tex, psx_job, psx_ase): importlib.reload(m)
from psx_tex import Tex, Stack, load_blender_image, regular_polygon
plan = psx_job.load("<ABS PATH>/plan.json"); R = psx_job.rects(plan)
```
Pixel space: x ↔ u, y ↔ v, **y=0 is the bottom row**. `t.uv_rect(*R["front"], bleed=1)` converts a UV rect to pixels. **Paint bases with bleed ≥ 1** (2 is safer), or white seams appear at island edges.

## Steps
1. **Canvas:** `st = Stack(W, H)`, then `t = st.layer("code:base", bg=palette_bg)` at the plan's size. If the texture needs cut-outs (fringe, leaves on a card), use `st.layer("code:base")` (transparent), or `clear_alpha(r)` on the cut-out regions.
2. **Base per rect:**
   - photo: `t.paste(r, load_blender_image(path), crop=…, rotate90=…, tile=(nx, ny))`. Use Poly Haven through Blender MCP or the user's references, crop to the material, and downscale.
   - procedural: `t.grain(r, colour, axis=…, stretch=…)` for wood and fabric, or `t.fill` for flat plastic or paint.
   - direction: grain follows the part, so rotate per island.
3. **Reuse from the set:** `src = load_blender_image(sibling_png)`, then `t.stamp(src[y0:y1, x0:x1], x, y, flip_x=…, rot90=…)`. That covers handles from the chest onto the wardrobe, and nightstand wood onto armchair legs. Stamps are exact, with no resampling.
4. **Unify:** `t.adjust(r, saturation=0.75, brightness=0.75)`. Calm the wood (about −25 sat and lightness), darken sides, back and legs relative to the front, and hue-shift photos to the palette (`hue_to=(0.1,0.3,0.15), hue_amount=0.7` for red curtains → dark green). Use `contrast=1.7` for washed-out patterns.
5. **Sharpen:** `t.sharpen(None, 0.4)` for wood and hard surfaces, `0.15` for soft fabric or lampshades. The aim is crisp pixels, not mush.
6. **Fabric looks:** for upholstery, fill the base colour, then `paste(fabric, mode="soft_light")` and `noise(r, 0.2, "multiply")`. For patterned fabric, add contrast and sharpen, and remember patterns break at seams and mirror at centre lines.
7. **Grime** goes in the `code:grime` layer (psx-pipeline:painted-shadows, Finish), not in `code:base`. Material grain that is part of the surface (wood grain, fabric weave) stays in `code:base`.
8. **No save in this step.** The texture PNG comes from the merge in psx-pipeline:painted-shadows (Finish). Keep `st` for the next steps in the same `paint.py`.

## Variants
For assets that come in versions (door 1 and door 2), put the painting in a function `paint(variant)` and export each variant under its own name. Never hand-copy textures.

## Hand-off
The texture now has bases only. Pass the same script state, or re-run it, to psx-pipeline:pixel-details. Keep the paint script in `<asset dir>/job/paint.py`. It's the editable "layered PSD" source.

## Material relief (user rule, 2026-12-16)
On environment and kit assets the geometry carries the material's shape (psx-pipeline:detailing, Material relief). Paint the colour, height and material layers to match the real cuts exactly (mortar, grout, gaps, ribs on the modelled lines); the height layer only adds detail smaller than the geometry. Never paint a joint where there is no cut, or skip one where there is.
