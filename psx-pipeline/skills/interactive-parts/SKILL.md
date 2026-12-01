---
name: interactive-parts
description: Build PS1/PSX-style assets with parts that open or move (drawers, cabinet/wardrobe doors, car doors, hood, trunk, fridge, safe, lids) in Blender via Blender MCP — separate parts, pivots at hinge lines, slide/rotation limits, low-poly interiors that show when open, clearances, test poses and demo animation. Use when plan.setup lists moving parts.
---

# PSX interactive parts

The series models closed furniture with painted drawers. Here the moving bits must be **real geometry**, while staying low poly and readable.

## Load
Same as psx-pipeline:variants-kits (`psx_mesh`, `psx_game`, `psx_job`).

## Geometry rules
1. **Separate objects** for every moving part, named `<Asset>_<Part>` (e.g. `Chest_Drawer_1`). Parent each to the main body (psx_mesh `parent`).
2. **Pivot = origin.**
   - hinges: on the hinge line (door edge, hood's rear edge)
   - slides: the closed position, sliding along local +Y (out of the front)
   - Set both with `make_interactive(obj, "hinge"|"slide", axis, min, max, pivot_world=…)`. Limits are stored as custom props (exported to the engine) and Blender limit constraints.
3. **Cut the opening into the body.** The carcass gets a real cavity: inset the front and extrude inward; the cavity walls keep the carcass closed. The drawer is an open-topped box whose walls have the minimum thickness (`psx_job.min_thickness`), with rim faces on top, so it is a closed shape that sits in that cavity.
4. **Clearance gap** of 2–5 mm around moving parts, so they don't z-fight or clip. Check `overlap_check(part, body)` at both rest and max.
5. **Interiors only where visible when open:** a dark low-poly box (6–12 tris) with a darker painted interior rect. Cars: a seat block, a dash slab and a steering-wheel hexagon. Anything never seen open gets nothing.
6. **Thickness:** doors and drawer fronts get real but minimal thickness (an extrude of 0.01–0.04 m, like the series' doors). The thin edge strip shares the side wood texels.
7. **Painted details still apply.** Handles can stay painted unless the user wants them grabbable. A 6-sided modeled pull (the nightstand handle) works when needed.
8. **Vehicles:** doors are hinged on the front edge (Z axis, 0–70°), hood on the rear edge (X), trunk on the front edge (X). Wheels are separate, origin at the hub, `kind="hinge"` on X with a wide limit (they spin), or tagged `detach`.

## UV / texture notes (for the surface artist)
- Each moving part needs its own unstacked rects for any face that differs when open: the drawer front, the inner panel.
- Interiors use a small dark rect. **Paint AO inside cavities** (darker toward the back) so an open drawer reads deep.
- The body's cavity walls can stack onto one dark rect.

## Test (required)
For each part:
1. `pose(part, max)`
2. Screenshot from a 3/4 view. Check that the interior is visible and correct, with no clipping or gaps that look wrong.
3. `pose(part, min)`
4. `rest(part)`

Optional: `keyframe_demo(part)` builds a closed → open → closed action. Record the results in the plan and mark status `interactive`.
