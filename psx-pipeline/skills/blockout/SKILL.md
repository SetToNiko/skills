---
name: blockout
description: Block out a PS1/PSX-style asset in Blender via Blender MCP from its plan.json — real-scale primitives (6–8 sided cylinders), grid-snapped placement, closed shapes with minimum thickness, mirror setup, applied scale. Use after psx-pipeline:plan, before psx-pipeline:detailing.
---

# PSX blockout

Turns the plan's parts list into correctly sized, correctly placed rough shapes. No detailing here.

## Load (start of every `execute_blender_code` call)
```python
import sys, os, importlib
p = os.environ.get("PSX_HOME", os.path.expanduser("~/.claude/skills/psx-pipeline/psx")); sys.path.insert(0, p) if p not in sys.path else None
import psx_mesh, psx_job; importlib.reload(psx_mesh); importlib.reload(psx_job)
from psx_mesh import *
plan = psx_job.load("<ABS PATH>/plan.json")
```

Run plan updates (`psx_job.mark`, `psx_job.save`) on the local machine, not in Blender. See "Local Python" in your agent file.

## Rules
1. **Real scale, metres, grid-snapped** (`snap()`, 0.025 m). Set dimensions explicitly, never by eye.
2. Primitives: `make_box(name, dims, loc)`, `make_cylinder(name, r, depth, segments=6|8)`, `make_plane(name, x, y, loc)`. **Cylinders 6 sides for knobs and handles, 8 for everything else. Never more.**
3. Rest objects on their support: the floor is z=0. Read the support's top from `get_object_info`, the same as Ctrl-snapping onto a tabletop in the video.
4. **Close every shape.** Do not delete hidden faces: keep bottoms, backs, leg tops and caps (they are closure faces, `plan.parts[].closure`). Sheet-like parts get the minimum thickness (`psx_job.min_thickness`), with rim faces that close them. A lampshade or a cup is a wall with thickness: inner wall, outer wall and a rim. Only the decal planes and alpha-clip cards in `plan.open_parts` stay open. See psx-pipeline:setup section 2 (Closed shapes, Minimum thickness).
5. **Repeated parts:** build one. Use `add_mirror(obj, axes, clip=True, about=pivot)` and keep it live if detailing or UVs should stay mirrored. Use `mirror(...)` to apply immediately. The pivot object's **origin** decides where the copies land: adjust it with `set_origin`. Rotating the pivot (e.g. a table top by 45°) rotates the mirror planes.
6. **Half-model symmetric organic shapes** (armchair): delete one half, mirror X with clipping.
7. Room shells: `room_shell(width, depth, height, skirting)` gives a separate floor, walls (skirting band = material index 1) and ceiling.
8. **Apply scale** (`apply_scale`) on everything at the end. Apply rotation (`apply_rotation`) on parts whose rotation was only for shaping (a leaf). Keep rotation on parts meant to turn (knobs).
9. Name objects as in the plan. Put each asset in its own collection.

## Verify
- `stats(obj)` per part, and a solid-mode `get_viewport_screenshot` from front and 3/4 views. Proportions should match the brief, and parts should touch their supports without floating.
- Update the plan: `psx_job.mark(path, "blockout", "done", "<tris>")`.
