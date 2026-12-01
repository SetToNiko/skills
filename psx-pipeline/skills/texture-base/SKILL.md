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
