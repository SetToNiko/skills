---
name: painted-shadows
description: Paint ambient occlusion, contact shadows, folds and fake geometry into PS1/PSX-style textures (PS1 had no real shadows) with psx_tex in Blender via Blender MCP — either baked into the base texture or on a separate transparent shadow texture multiplied in the material. Use after psx-pipeline:pixel-details.
---

# PSX painted shadows

PS1 games drew their shadows on the texture. This step makes low-poly shapes read as solid and invents geometry that isn't there.

## Lighting mode (from `plan.paint.lighting`, else the pack `style.lighting`, else `hybrid`)
The game engine lights the assets, so the texture must not fight the engine light. Split the shading into two layers:
- **`code:ao`**: light-independent shading. It is correct for each light direction and each orientation of the object. Examples: ambient occlusion, contact shadows, crevices, seams, the shadow under a lip or an overhang, the inside of a recess. `ao = st.layer("code:ao", blend="multiply", bg=(1, 1, 1))`. Use only darkening operations.
- **`code:light`**: shading that shows one light direction: the lit and shadow sides of a cylinder, a gradient from top to bottom, a terminator, a specular streak. `lt = st.layer("code:light", blend="overlay", bg=(0.5, 0.5, 0.5), visible=...)`. 50 % grey does not change the texture. Darker darkens, lighter brightens. Use `paint.light_from` for the direction.

| Mode | `code:ao` | `code:light` | Godot material |
|---|---|---|---|
| `hybrid` (default) | visible | hidden | lit, per-vertex shading |
| `painted` | visible | visible | unshaded |
| `engine` | hidden | hidden | lit, per-vertex shading |

- `hybrid` is for most assets, and always for objects that move or roll (pickups, physics props). Engine vertex lighting gives the direction, as on the PS1.
- `painted` is only for static set pieces (a wall shelf, a counter). Their orientation and their scene light do not change.
- Paint `code:light` in every mode, but set `visible` from the mode. The user can show it in Aseprite to compare.
- An absolute colour, such as a metal rim row, is a detail: paint it in `code:details`, not in a shading layer.
- **Legacy:** a `code:shadows` layer from pipeline 1.4 acts as `code:ao`. Move its directional parts to `code:light` when you change the asset.

## Separate shadow texture (from `plan.paint.shadows`)
- **`base`** (default): the shading is in `code:ao` and `code:light` as above.
- **`layer`** (upholstery, anything whose base material may be swapped): `sh = Tex.layer_new(W, H)`, paint black with alpha using `alpha_gradient`, `poly`, `soft_line` or `blob_shadow`, then save as `<asset>_shadows` with `to_blender(..., alpha=True)`. psx-pipeline:materials-assembly connects it with `shadow_image=` (Mix Multiply, factor = shadow alpha).

## Where shadows go (video catalogue)
| Situation | Call |
|---|---|
| Under an overhang (tabletop, headboard top board) | `edge_shadow(r, "top", width, dark=0.3)` |
| Tops of legs where they meet a body | `edge_shadow(leg_r, "top", 4–5, 0.35)` |
| Under handles and knobs | `blob_shadow(cx, cy, rx, ry, 0.4)` |
| Separating parts painted on one face (headboard posts and board) | `poly([...], dark, "multiply", 0.6, soft=2)` + `soft_line(x0, y0, x1, y1, dark, width=5)` |
| Seat, armrest and back joints (armchair) | gradients black → transparent at about 0.3 strength in each seam region's rect; mirror the paint for the non-mirrored back (draw both sides) |
| Recessed dial or screen | `edge_shadow` on the top and lit-side edges |
| Lampshade top and bottom | `gradient(r, dark, white, "y", "multiply")` at both ends |
| Light spill on a lamp base | warm `gradient(..., mode="screen")` toward the top |
| Hanging fabric | `folds(r, count, depth, hem="bottom")` + a contact `edge_shadow` where it meets the headboard |
| Curtains | multiply gradients as if a window glows behind them (lighter centre, darker edges and top) |
| Soil in a pot | circular `blob_shadow` at the rim |

## Rules
- **Light direction:** `code:light` uses the same `light_from` as the pixel details. `code:ao` has no direction: it darkens where light cannot reach from any side.
- Strength 0.3–0.6. Shadows should deepen the form, not draw outlines.
- Stacked UVs share shadows: painting a stacked rect shadows every face that uses it. Check that's what you want, e.g. all four legs get the same top shadow.

## Finish (after the shadows)
Do these steps at the end of `paint.py`, in this order:
1. **Grime:** `g = st.layer("code:grime", blend="multiply", bg=(1, 1, 1))`. Darken it with noise for the grime level of the plan or the pack (clean: no change, light: about 5 %, heavy: about 12 %).
2. **UV guide:** `st.add_file("ref:uvguide", plan["texture"]["uv_guide"][0], opacity=100, visible=False)`.
3. **Sync:** `names, mode = psx_ase.sync(st, source)`. `source` is `plan["texture"]["source"]`. The file is made if it does not exist. Log `names` and `mode`. If `psx_ase.PsxAseError` says that Aseprite runs without the bridge, stop and report it to the lead.
4. **Merge:** `t = psx_ase.flatten(source)`. This includes the `hand` layer and the user layers. In live mode, it includes their unsaved edits.
5. **Bleed:** copy the island edge pixels outward (at least 1 px, and the wrap of each cylinder strip). Do it after the merge, so the bleed also has the hand pixels and the shadows.
6. **Palette limit:** `pal = t.quantize(n)`. Get `n` from `plan["paint"]["colors"]`, else from the pack spec `style.colors`, else use 16. The PS1 used 4-bit textures with 16 colours. If the pack spec has `style.palette_lock: true`, use `t.quantize(palette=<pack palette colours>)`. Do not quantize a `layer` shadow texture.
7. **Save:** `t.to_blender(name, path)`. The image keeps a path relative to the .blend file.
8. **Preview:** `t.preview("<asset job dir>/<texture name>_preview_8x.png", 8)`. Read the preview image. Examine the letters, the 1 px lines, and the seams. The preview is not a texture. Do not assign it.
9. Record `len(pal)`, the source path, and the preview path in the plan log.

## Verify
Apply the texture or material (or ask the lead to) and take a MATERIAL viewport screenshot. The form should read without any scene lights. Then `psx_job.mark(path, "shadows", "done")`.
