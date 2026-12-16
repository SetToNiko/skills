---
name: materials-assembly
description: Build PS1/PSX-style materials and assemble the asset in Blender via Blender MCP — Closest filtering, roughness 1 / specular 0, emission with brighter backfaces, alpha-clip cut-outs, separate shadow-texture multiply, multi-slot materials (skirting), joining vs parenting, collections, naming, placing in a room. Use after the texture steps.
---

# PSX materials & assembly

## Load
```python
import sys, os, importlib
p = os.environ.get("PSX_HOME", os.path.expanduser("~/.claude/skills/psx-pipeline/psx")); sys.path.insert(0, p) if p not in sys.path else None
import psx_mesh, psx_render, psx_job
for m in (psx_mesh, psx_render, psx_job): importlib.reload(m)
from psx_mesh import *; from psx_render import *
```

## Materials (`psx_material`)
| Case | Call |
|---|---|
| Standard | `psx_material(name, img)`: Closest, roughness 1, specular 0. Roughness may be left at default for polished wood (`roughness=0.5`) | **Since 2026-12-16, roughness, metallic, specular, emission and bump come from the pack material library (pack.json `materials`) through the baked `<texture>_orm.png` / `_n.png` / `_e.png` maps (psx-pipeline:texture-base, Surface layers). The values above are only the fallback for a texture without those maps.**
| Separate shadow layer | `psx_material(name, img, shadow_image=bpy.data.images[name + "_shadows"])` |
| Glowing shade or screen | `psx_material(name, img, emission=True, strength=1.0, inner_glow=7)`. Floor lamp: `strength=0.7, inner_glow=5` |
| Cut-outs (fringe, leaves on cards) | add `alpha_clip=True` (alpha → clip / dithered) |
| Second material on part of a mesh (skirting band, mat index 1) | `assign(obj, mat_skirt, face_indices=[...])` |

- One material per asset. Share it across parts (assign before joining, or after). Small props that live in a parent's texture (TV remote) use the parent's material.
- Emission doesn't light other objects. Every glowing lamp gets an internal `preset_light("lamp", loc, parent_to=lamp)`, shadow off.

## Assembly
- Follow each part's `link` in the plan: `join(main, parts)`, or `parent(child, main)` for movable bits.
- Final names as in the plan. The texture image name matches the PNG. Each asset in its own collection.
- `origin_to_geometry` for movable parts. The pot is the origin and handle for a whole plant.
- Linked duplicates (`linked_duplicate`) for repeated furniture. `duplicate_hierarchy` for parented assets.
- **Placing in a room:** stand assets on the floor (z=0) or their support, back against walls. Rotate a few off-axis (an armchair at −70°) for a lived-in layout. Keep doors and curtains just inside the wall plane (≈0.01–0.04 m).

## Verify
MATERIAL screenshot close up. Check:
- pixels are crisp (Closest)
- no white seams
- glow faces glow, and the inside is brighter
- cut-outs are transparent
- parented parts move with the main object (move it by 1 m via code, check, move it back)

Then `psx_job.mark(path, "materials", "done")`.
