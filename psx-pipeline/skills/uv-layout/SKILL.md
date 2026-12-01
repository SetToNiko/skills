---
name: uv-layout
description: UV-unwrap and lay out PS1/PSX-style assets for tiny textures in Blender via Blender MCP — cube/planar/strip/local projections, stacking identical faces, texel priority, padding, mirrored halves, texture-first fitting, density matching after extrudes. Use after detailing (or after painting, for texture-first assets).
---

# PSX UV layout

The texture is tiny (100–256 px), so every texel counts. The plan's `uv.rects` is the contract with the painting steps.

## Load
Same loader as psx-pipeline:blockout. Work in `with Edit(obj) as bm:`. `apply_scale` must already be done.

## Projection per shape
| Shape | Helper |
|---|---|
| Box bodies | `box_project(bm, faces)`, then `fit` each face group to its rect |
| Parts seen from fixed views (legs, strips, handles, knob faces) | `planar_project(bm, faces, "FRONT"/"RIGHT"/"TOP", scale=S)`, **same S** for all, then `stack` |
| Repeated facets (lamp-base sides, pot sides) | `face_local_project` + `stack(bm, [[f] for f in faces], rect)` |
| Open cylinders (lampshades) | `cylinder_strip(bm, side_faces, rect, halves=2)` (two halves stacked) |
| Hero face from the full tile (texture-first) | `uv_reset(bm, [face])`, then `fit(bm, [face], rect_of_painted_area)` |
| Leaf | Already has UVs from `make_leaf`; `fit` it onto the leaf-photo rect |
| Seamless floors and walls | `planar_project` at a scale that gives the tiling you want (UVs may exceed 0–1) |

## Layout rules
- **Pixel size:** each visible island gets the size of its faces at `plan.texture.density`, with square pixels (pipeline 1.2). The hero face gets no extra density. Rotate islands with `rotate90=True` to pack them. Closure faces (bottoms, backs against a wall, undersides, rims of sheet parts) get small rects at a lower density, or share one, and go in `plan.uv.exempt`. Never leave a face without UVs: a closed shape shows each face when the prop flips.
- **Stack** identical faces into one rect: all legs, mirrored sides, front and back strips, all lamp-base facets. Mirrored halves of a symmetric object: unwrap while the mirror is live, or `fit(..., flip_u=True)` into the twin's rect.
- **Keep patterned centres unique:** stack the armchair arms and back, but give the seat and backrest centre their own space, so a floral pattern isn't mirrored where it's most visible.
- **Padding** at least 2 px between islands and from the edges.
- **Match the light:** if painted shading must face the scene light (a door whose light comes from the left), use `mirror_uv_x(bm, faces)`.
- Separate rects for things that might animate on the texture (the radio's tuning indicator).

## After-UV geometry moves ("Correct Face Attributes")
- Fringe or skirt continuing into a painted band: `extrude_edges_uv(bm, rim_edges, (0,0,-0.06), (0,-0.12))`.
- New faces extruded after UVs (chest legs, recessed dial walls): unwrap them, then `match_density(bm, new_faces, ref_faces, view=…, anchor=(u,v))` so the pixel size matches their neighbours.
- Taper a shade's top ring *after* unwrapping. Slight distortion is acceptable.

## Verify
- `stretch_report(obj)` should give ratios near the median for visible faces.
- **Pixel size:** for the visible faces of each part (not the faces in `plan["uv"]["exempt"]`), `psx_mesh.texel_axes(bm, faces, W, H)` gives (high, low, mean) in px/m. `psx_job.density_ok(high, low, plan["texture"]["density"], pack)` must return ok: the pixels are square, and the density is within `style.texel_tolerance` of the target. `psx_mesh.texel_report(objs, W, H, target, pack)` reports whole objects. If a part fails, scale its UV island. Do not change the texture size without the lead.
- **Tapered strips** (a cone shoulder, a lampshade): a rectangular strip cannot have the same density at both edges. Measure the mean density of the strip. The mean must pass `density_ok`. The narrow edge can be denser than the tolerance. Record the edge values in the plan log.
- Write the measured values in the plan log.
- Write the final rects back into `plan["uv"]["rects"]` (`psx_job.save`), then `psx_job.mark(path, "uv", "done")`.
- Write the UV guide. It becomes the hidden `ref:uvguide` layer of the texture source (psx-pipeline:painted-shadows, Finish). Use object mode. Write it at the texture size and at 8x:
  `psx_tex.uv_guide(objs, W, H, "<asset dir>/textures/<texture name>_uvguide.png")` and `psx_tex.uv_guide(objs, W, H, "<asset dir>/textures/<texture name>_uvguide_8x.png", scale=8)`.
  Record both paths in `plan["texture"]["uv_guide"]`.
