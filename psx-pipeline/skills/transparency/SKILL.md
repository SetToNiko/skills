---
name: transparency
description: Make see-through sections of PS1/PSX-style assets in Blender via Blender MCP — tinted blended glass (car/house windows, vending-machine glass, display cases), hard alpha cut-outs (fences, fringe, leaves, grates), painted glass dirt/reflection streaks, and the low-poly contents visible behind glass. Use when plan.setup lists transparent sections.
---

# PSX transparency

PS1-era glass was a flat, semi-transparent tint, sometimes with a few painted streaks. Never physically based glass.

## Load
Same as psx-pipeline:variants-kits (`psx_tex`, `psx_render`).

## Two kinds
| Kind | Use for | How |
|---|---|---|
| `clip` (hard cut-out) | fringe, chain-link fence, foliage cards, grates, lettering | Paint alpha into the main texture (`clear_alpha`, transparent canvas). `psx_material(..., alpha_clip=True)`. Same material as the rest of the asset |
| `blend` (glass) | windows, windscreens, vending glass, lamp glass, bottles | **Separate material slot**: `psx_render.glass_material(name, tint, opacity)`, or with a small glass texture (`image=…, use_texture_alpha=True`) |

## Geometry
- Glass is a **closed slab** with the minimum thickness (`psx_job.min_thickness`): outer face, inner face and edge faces, so it shows from inside and outside and after the object flips. Put it on its own mesh island or object: `Car_Glass`, or faces assigned to the glass slot with `psx_render.assign(obj, glass_mat, face_indices)`.
- Inset the glass 2–10 mm from the frame so the frame edge reads.
- **Model what's behind it**, at the lowest level that reads:
  - vending machine: 3–4 shelf slabs with **cans from the family** (linked duplicates)
  - car: seat blocks + dash slab
  - house: a dark interior box or a curtain plane (series technique) just behind the window
- Avoid stacking several blended layers in a line of sight (glass behind glass) because it causes sorting errors. Merge panes facing the same way into one object.

## Fluid containers (bottles, jars, jugs)
A transparent bottle shows its fluid. Record the fluid in `plan.setup.container` (psx-pipeline:setup section 5b).
- **Fluid mesh:** a separate inner part `<Asset>_Fluid`, 1–2 mm inside the bottle wall, from the bottom to the fill level. Use the same number of sides as the bottle. Close its top with one n-gon (the fluid surface). Do not model the fluid in the neck if the fill level is below it.
- **Fluid material:**
  - opaque fluid (milk, juice, cola): an opaque material in the fluid colour, painted on a small rect of the atlas or a flat colour
  - translucent fluid (water, tea, sports drink): `glass_material` with the fluid tint and an opacity of about 0.5–0.7
- **Bottle material:** `blend` glass or plastic as in this skill, with a light tint and an opacity of about 0.2–0.35, so the fluid colour shows through. Paint the label as an opaque `clip` area or as a separate opaque label part, not on the glass.
- **Draw order:** in the engine, draw the fluid before the bottle. In Godot, give the bottle material a higher `render_priority` than the fluid material.
- **Tri budget:** the fluid mesh counts in the budget of the size class.

## Texture (glass)
A small texture (32–64 px) or a rect in the asset atlas:
- tint fill, alpha about 0.3–0.45
- 2–3 diagonal **reflection streaks** (`line` / `soft_line`, white, alpha up to about 0.6)
- **dirt at the edges and bottom** (`edge_shadow` in multiply + `noise` "darken")
- optional painted sticker or price card (vending machine) at full alpha

Save with alpha (`to_blender(..., alpha=True)`).

## Engine notes (record in plan.export)
Blended glass = a transparent or alpha-blend material in the engine. Clip = alpha cutout / scissor. glTF export carries alpha mode (BLEND vs MASK) from the material, and FBX usually needs it set again on import. Say which in the report.

## Verify
MATERIAL and render screenshots through the glass: contents visible, tint and streaks readable, no black or sorting artefacts. Clip edges should be crisp, not fuzzy (Closest filtering). Mark status `transparency`.
