---
name: detailing
description: Add the few deliberate modeling details a PS1/PSX-style asset needs in Blender via Blender MCP — extrude/inset/bevel/bridge/loop cuts/knife/boolean, leaves and bends, polycount reduction, flat vs smooth vs auto-smooth shading, join vs parent, linked duplicates, decal planes. Use after psx-pipeline:blockout.
---

# PSX detailing

Few operations and a small poly count. **Anything smaller than about 2 texels is painted, not modeled.** That covers drawer handles on a chest, TV buttons and door panels.

## Load
Same loader as psx-pipeline:blockout (`psx_mesh`, `psx_job`). Edit meshes with `with Edit(obj) as bm:` and choose faces with `faces_where(bm, top|bottom|front|back|left|right|side)` or a lambda.

## Toolbox (video technique → helper)
| Need | Helper |
|---|---|
| Overhang, lip, stand, pole, CRT back | `extrude(bm, faces, offset, scale=…)` |
| Screen, inner panel, pot rim, raised buttons | `inset(bm, faces, t)`, then `extrude` |
| Profile a cylinder (lamp neck) | `loop_cuts_z(bm, [z…])` + `scale_ring(bm, z, s)` |
| Headboard between two posts | `bridge(bm, faces_a, faces_b)` |
| Even 45° bevels | `apply_scale` **first**, then `bevel_edges(bm, edges, offset)` |
| Knife at midpoint (legs from a bevelled cut, seat line) | `cut_middle(bm, edges)` → `connect(bm, verts)` |
| Recess (phone cradle) | `boolean_cut(obj, cutter)`, then clean up with `dissolve_edges` / `merge_close` |
| Reduce polys (auto-merge, J, dissolve) | `merge_to`, `connect`, `dissolve_edges`, `dissolve_verts`. Report `stats` |
| Organic leaf | `make_leaf(name, length, width, bend, crease)`, then `scatter_leaves(leaf, pot, count, tilt, scale)` |
| Logo / label / dial cover plane | `detach_faces_copy(obj, face_ids, offset)` → `origin_to_geometry`, scale, then join or parent |
| Same prop twice (2nd nightstand, lamp) | `linked_duplicate(obj, offset)`: shares mesh, so edits propagate |
| Copy a whole parented asset | `duplicate_hierarchy(root, offset)` |

## Shading
- Hard props: flat (default).
- Fabric, upholstery, bedspread: `shade_smooth(obj)`. Dissolve unneeded centre edges afterwards.
- Plants, pots, organic low poly: `auto_smooth(obj, 60)`. Plain smooth looks wrong at hard angles.

## Join vs parent
- `join(main, [parts])` gives one object and one material. This is the default for static props.
- `parent(child, main)` for anything that might move or animate: knobs, antenna, handle, phone handset, doors and their handles, leaves on a pot, lights inside lamps.

## Containers, caps and lids
Follow `plan.setup.container` (psx-pipeline:setup section 5b):
- **Screw cap or press-on lid:** the neck continues up inside the cap to the inside of the cap top. Leave a gap of 1–2 mm between the neck and the cap wall. Do not end the body where the cap meets the bottle. Paint the threads. Do not model them.
- **Interior disc:** one dark n-gon that faces up, with its corners on the inside of the wall. It closes the bottom of the inside wall, at the base of the neck (the fluid level of a full bottle). Engines cull back faces, so without it the player sees through the object when the cap is off.
- **Inside wall:** faces that point inward, over the **full height of the neck** (from the mouth down to the base of the neck, where the disc is), about 0.5 mm inside the outer wall. Weld its top vertices onto the outer mouth vertices, so no see-through gap shows at the mouth. Without them, the engine does not draw the far inside of the neck, and the mouth rim looks broken. Give them a small UV strip with a gradient from a lighter rim to dark near the disc. This matters most for drinking or opening animations, where the open neck is big on the screen.
- **Cap liner:** one n-gon at the inside of the cap top that faces down, for the same reason.
- **Transparent container:** a fluid mesh inside (psx-pipeline:transparency, Fluid containers).

## Order matters
- Do detailing that changes UV-relevant geometry **before** UVs. The exceptions are the deliberate "after-UV" moves, which psx-pipeline:uv-layout covers with `extrude_edges_uv` / `match_density`: tapering a lampshade top, the fringe extrude, extruding chest legs.
- Keep the mirror live until UVs are done if the halves should share texture space.

## Verify
`stats` is within the plan's tri budget (closure tris apart). **Each part is closed:** `psx_job.open_edges(bm)` returns (0, 0) for each object, except the parts in `plan.open_parts`. Each sheet-like part is at least `psx_job.min_thickness` thick. Report the boundary-edge count and the thinnest part. Take a screenshot (solid) of the silhouette from 2 angles, and one from below. Then `psx_job.mark(path, "detailing", "done", "<tris>")`.

## Material relief (user rule, 2026-12-16): environment geometry follows its material
Environment and modular kit assets (walls, facades, openings, storerooms, services, ground, poles, and the template
level surfaces) get real geometry that matches what they are made of. The texture and the normal map then REINFORCE
that shape (mortar lines exactly on the cuts); they never replace it. Props and fixtures are not included unless the
plan says so.
- **Relief is cut INTO the surface, never added outward.** The outer face stays on the 0.25 m grid, so snapping,
  sockets and decals still line up.
- **Depth per material** (plan.relief, from the pack `materials` library where set):
  | Material | Relief |
  |---|---|
  | brick / block mortar | 8–10 mm joints, per-brick faces (bond pattern from the texture) |
  | tile grout | 3 mm |
  | paving gaps | 10 mm, slabs slightly uneven (±2 mm) |
  | corrugated sheet | 15–20 mm ribs |
  | plaster / render | 2–4 mm waviness, chipped edges and corners |
  | concrete cast | form-tie holes, chamfered edges 10–20 mm |
  | metal sheet / panels | seams, raised ribs, bolt heads as 1–2 small prisms |
- **Collision stays simple** (flat boxes / the existing psx_collision), so physics and walking do not change.
- **Tri budget:** kit pieces may use up to 4× their size-class budget for relief (a 0.6 m brick bay about 150 tris).
- **Order:** modeler cuts the relief → surface artist lays the UVs and repaints the base, height and material layers to
  the real geometry (the height layer adds only what is smaller than the geometry) → exporter. Template surfaces made
  in code use the Godot generator `PsxBrickWall` / relief helpers (psx-pipeline:godot-behaviours), fed by the same
  texture layout.
