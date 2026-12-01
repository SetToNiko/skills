---
name: lighting-render
description: Light, render and review PS1/PSX-style assets and rooms in Blender via Blender MCP — shadowless lamp lights, cozy-evening room presets, world ambient, EEVEE pixelating render (filter 0, Scale→Pixelate→Scale), review camera and the style QA checklist. Final step of the PSX pipeline.
---

# PSX lighting, render & review

## Load
Same as psx-pipeline:materials-assembly (`psx_render`).

## Lighting
- **Single asset preview:** `world_ambient(0.1)` + 1–2 `preset_light("main", …)` in front of and beside the asset. In the `hybrid` mode, these lights give the direction, as the game engine does, and `code:ao` gives the form. In the `painted` mode, put the main light at `light_from`.
- **Room (cozy evening, video part 3):**
  - `preset_light("main", (cx, cy, ceiling - 0.3))`: warm, 80 W, with shadows
  - lamps: `preset_light("lamp", …, parent_to=lamp)`, shadowless
  - window or curtains: `preset_light("window", …)`, cold and shadowless
  - accents: `preset_light("accent", …)`, 1–2 W, radius 0.1, to pick out a small prop (radio)
  - `preset_light("tv", …)` in front of a CRT
  - `world_ambient(0.1)`
- **Purist option:** no dynamic lights, `world_ambient(1.0)` with everything painted. Use it if the user asks for "authentic PS1".

## Render (pixelated look)
```python
pixel_render(down=0.5, res=1080)   # 0.25 = chunkier pixels
frame_camera(target_obj)           # or place the camera for a room shot
render_to("<asset dir>/renders/<asset>.png")
```
EEVEE, Film filter size 0, compositor Scale(0.5) → Pixelate → Scale(2). On Blender 5.x check the compositor group got built (it's a node group there). If the render isn't pixelated, inspect and fix the links or the Scale "Relative" mode.

## Review checklist (fail any → send back to the owning step)
| Check | Owner |
|---|---|
| Real-world scale, sits on its support | blockout |
| Tris within budget (closure tris apart); ≤ 8-sided cylinders; nothing modeled that should be painted | detailing |
| Closed shapes: 0 boundary and 0 non-manifold edges on each object, except `plan.open_parts`; sheet-like parts at least `psx_job.min_thickness` thick. Look from below: no holes | detailing |
| Hard props flat, soft or organic ones smooth / auto-smooth | detailing |
| No stretching, no white seams. Pixel size: `texel_report` passes for each visible part (square pixels, density within tolerance of `plan.texture.density`) | uv-layout |
| Loss not above the class maximum. Each item in `plan.paint.lost_details` is accepted in the plan | plan |
| Texture ≤ plan size, crisp (Closest), palette calm and cohesive with the set | texture-base |
| Details lit consistently from `light_from`, readable when zoomed out | pixel-details |
| Form reads with lights off (painted AO present) | painted-shadows |
| Lighting mode: in `hybrid` and `engine`, the merged texture has no directional shading (`code:light` hidden). The form reads in a turned or rolled pose too | painted-shadows |
| Emission and alpha correct, inner lights shadowless and parented, names and collections tidy | materials-assembly |
| Moving parts open to limits without clipping, interiors visible and painted | interactive-parts |
| Backface culling on (as game engines draw): no holes, no missing inside walls, nothing see-through in the rest pose or the open poses. Turn the culling off again after the test | detailing |
| Glass tinted, contents visible, no sorting artefacts | transparency |
| Family or kit variants consistent (palette, texel density, sockets fit) | variants-kits |

Look at the rendered image yourself (Read the PNG). Report pass/fail per row with one line each, then `psx_job.mark(path, "review", "pass"|"fail", notes)`. Remove temporary cameras and lights unless asked to keep them.
