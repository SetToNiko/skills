---
name: pixel-details
description: Hand-draw the crisp pixel-art details of a PS1/PSX-style texture with psx_tex in Blender via Blender MCP — 1-2px lines, panels, grooves, painted handles, keypads, grilles, dials, labels, logos, lit-from-above highlights, strokes, exact flips. Use after psx-pipeline:texture-base.
---

# PSX pixel details

This is the step that sells the style. At 100–256 px, photos blur, so focal details are **drawn pixel by pixel**. Same loader as psx-pipeline:texture-base (append to `paint.py`). Paint into a transparent layer: `d = st.layer("code:details")`. Use `mix` blends with opacity on this layer. Blend modes on a transparent layer do not see the base. So a `multiply` or `screen` detail that must react to the base colour goes in `code:base`, `code:ao` or `code:light`.

## Principles
- **Light comes from the plan's `light_from`** (default top-left). Raised things get a light top edge and a dark bottom edge, recessed things the opposite. Every detail needs this or it reads as flat. In the `hybrid` and `engine` lighting modes, keep this only for fine relief of 1–2 px (bevels, emboss lines, grooves, rims). The engine cannot light a detail that is smaller than a face. A larger lit area or a highlight streak goes in `code:light`.
- **Black for structure, at reduced opacity:** dividers and frames at 40–60%, so they sit in the material.
- **Highlights beside dark lines:** pair a 1-px dark line with a light one in `linear_dodge` at about 15%, or a light-brown line next to carvings.
- **Never resample pixel art.** Copy with `t.crop(r)` → `t.stamp(arr, x, y, flip_x/flip_y/rot90)`.
- Check at 1:1 scale and zoomed out (render a preview) to see that details read.

## Recipes (video → call)
| Detail | Calls |
|---|---|
| Drawer/door dividers | `line(…, (0,0,0), 0.5, width=2)` + 1-px highlight in `linear_dodge` 0.15 |
| Drawer fronts, raised panels | `inset_rect(r, light, dark)` + `bevel_rect(inner, light, dark)` |
| Classic door panel | `recessed_panel(r, light_from=…)` (dark 20% / white 6%, inner ring 3% / 12%) |
| Handles not modeled | `pill(x, y, w, h)` (metal rim, dark hole, shadow below) |
| Carving, plastic seams | `emboss_line(x0, y0, x1, y1)` (dark + light offset) |
| Speaker grille, vents | `hole_pattern(r, step=2, opacity=0.4, highlight=…)`, or 2-px `line`s split by grey bars |
| Keypad | per key: `fill` 13×10 + `bevel_rect` + `text(x, y, "5", light)` (4×5 font) |
| CRT screen | near-black fill + 2-px frame `outline(r, c, width=2)` + lighter centre on a layer, `blur(…, 15)`, `merge(…, "screen")` |
| LEDs, indicators | single `px` in a saturated colour (green LED). Indicators that may animate go in their own rect |
| Radio dial | light fill + coloured centre `line` + `repeat_marks(x, y, ["101","010"], n, spacing, rows=2)` + recess (`edge_shadow` top and left) + a light line under it |
| Decorative ring on an n-gon top | `polyline(regular_polygon(cx, cy, r, 8), (0,0,0), 0.6)` |
| Octagonal base plate | layer: `poly(regular_polygon(…), dark)`, then `stroke(layer, c, 1.0, size=3)` + a lighter inner `poly` blurred at 60% |
| Labels, logos | `text(…)` with the built-in font, or a logo photo downscaled to about 50 px with `paste` and opacity lowered |
| Remote or other small extras in free UV space | draw on a layer, then `stroke(layer, (0,0,0), 0.2)` + `merge` |
| Lock / keyhole | base rect + `px` keyhole at 45% black + shadow pixels left and below + light pixels above |
| Fringe (alpha) | in a `clear_alpha` band: 2-px dark `line`s every 3 px |
| Gold trim | 1-px `line` in (0.75, 0.6, 0.3) at about 70% |

## Hand layer (logos and lettering)
Code makes poor letters at 4–6 px. A person or the hand-layer stage makes better ones in Aseprite. The `hand` layer is in the texture source `.aseprite` file, above `code:details` and below `code:ao`. Code never writes it.
1. Draw the code version of each logo in `code:details` first. The code version is the fallback, and the `hand` layer covers it.
2. Do not edit `<texture name>.png` directly. The next run of `paint.py` overwrites it. All hand work goes in the `hand` layer.
3. If a logo does not read in the 8x preview (psx-pipeline:painted-shadows, Finish), tell the lead. Give the rect and the pixel area for psx-pipeline:hand-layer.
4. `Tex.apply_hand_layer(png)` is from pipeline 1.1. Do not use it in new `paint.py` files.

## Hand-off
Keep `st` for psx-pipeline:painted-shadows. Then `psx_job.mark(path, "pixel_details", "done")`.
