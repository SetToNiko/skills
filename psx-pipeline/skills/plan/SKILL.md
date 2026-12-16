---
name: plan
description: Plan a PS1/PSX-style 3D asset before building it — real-world size, parts list, tri budget, texture size, UV rect map, texture-first decision, set reuse, palette and light direction — written to <asset dir>/job/plan.json. First step of the PSX pipeline.
---

# PSX asset planning

The output is a **plan file** that every later step reads and updates: `<asset dir>/job/plan.json` in the asset folder `<pack>/<class>/<size class>/<asset>/` (`psx_job.asset_paths`). Briefs give its absolute path. Inside the JSON files, paths are stored relative to the pack folder (`~/...` outside the pack, `$PSX_HOME/...` for the helper folder): `psx_job.load` returns absolute paths and `psx_job.save` writes them back relative, so always read and write plans with psx_job. No Blender work happens in this step, except `get_scene_info` to see what already exists. Full reference: `~/.claude/skills/psx-pipeline/psx/psx-methodology.md`.

## Inputs
`plan["setup"]` from **psx-pipeline:setup**: class flags, size tier, family/kit, moving parts, transparent sections, export, and vetted references. Use the references: shape from the 3/4, front and side views, details from close-ups, materials from swatches. Map each reference to the parts and rects it feeds (`parts[].refs`, `paint.bases`). With no references, state the assumed proportions.

**Pack spec** (`plan["pack"]`, from psx-pipeline:setup section 0). Use these values from `pack.json` as the start values:
- `style.palette`: start the asset palette from the pack palette. Add only the colours that the asset needs.
- `style.light_from` → `paint.light_from`.
- `style.colors` → `paint.colors`.
- `style.grime` → `paint.grime` (clean = none, light = subtle, heavy = visible).
- `style.lighting` → `paint.lighting` (`hybrid`, `painted` or `engine`, as psx-pipeline:painted-shadows explains). Use `painted` only for a static set piece with a fixed orientation. An object that moves or rolls is always `hybrid`.
- `style.tri_scale`: multiply the tri budgets.
- `style.texel_density` and the other pixel-size keys: see steps 4 and 5.
- `style.notes`: obey each note.
- `export` → `setup.export`.
A plan value that differs from the pack spec needs a reason in `log`. After the plan is done, add new main colours to the pack palette, unless `style.palette_lock` is true.

## Decide, in order
1. **Identity:** what the object is, its era (late '90s / early 2000s), mood, and where it sits in the scene.
2. **Real-world size** in metres, rounded to the 0.025 m grid. Reference sizes from the series: nightstand 0.5×0.4×0.35 body, bed 1.5×2×0.4, wardrobe 1.2×0.5×2.0, door 1×2, room 4.8×3.6×2.5.
3. **Parts list:** for each part:
   - primitive (box / cylinder with 6–8 sides / plane / leaf)
   - dimensions and location
   - modeling operations
   - `closure`: the faces nobody sees in the rest pose (bottom, back, leg tops, underside). They stay in the mesh: every part is closed (psx-pipeline:setup section 2). Never plan a deleted face.
   - `thickness` of each sheet-like part (shell, seat, panel, door, shade, lid, glass pane): at least `psx_job.min_thickness(size_m, pack, plan["texture"]["density"])` (whole texture pixels; set it after step 5, when the density is known)
   - mirror (axis and pivot object)
   - shading: `flat` (hard props) or `smooth` / `auto60` (fabric, upholstery, plants, pots)
   - link: `join` into the main object, or `parent` if it may animate (radio knobs and antenna, phone handset, doors, leaves)
4. **Size class and tri budget:** `cls = psx_job.size_class(size_m, pack)`. Use the tri range of the class in psx-pipeline:setup section 2 (xs 12–60, s 30–150, m 50–300, l 100–500, xl 300–1500), times `style.tri_scale`. TV about 70. Anything under about 2 texels becomes paint, not geometry. Exception: `fps_item` assets and class `arms` are exempt from the class range (psx-pipeline:setup section 4b). Set their budget from the parts and log the reason.
5. **Texture size from the pixel size.** Do not choose a texture size by eye.
   1. List the UV islands at real size in metres: `[(w_m, h_m), ...]`. Use the unrolled width for a cylinder strip (the perimeter). Do not list faces that you stack.
   2. `ext = psx_job.estimate_extent(islands)`, then `tp = psx_job.texel_plan(size_m, ext, pack, islands=len(islands))`.
   3. `tp` gives the class, the loss, the density (px/m), the texture size, and `min_detail_m`. The estimate is generous. Lay out the real rects at `tp["density"]`, then use the smallest multiple of `style.texture_step` that holds the layout.
   4. If `tp["fits"]` is false, split the texture by area (body / interior / wheels), or use tiling textures for repeated surfaces. Do not raise the loss above the class maximum without the user's approval.
   5. Write `plan["texture"]["class"]`, `["loss"]`, `["density"]` and `["min_detail_m"]`.
   6. Write `plan["paint"]["lost_details"]`: the details from the references that are smaller than 1 px (they are not painted), and the details of 1–2 px (they are simplified). The user sees this list in the setup summary.
   Glass gets its own small texture or flat tint at the same density. Non-square textures are fine. Name it `<asset>_<w>` or `<asset>_<w>x<h>`.
6. **Texture-first?** Choose yes for flat-fronted props whose look *is* the front design (chest, wardrobe, radio, door, TV front, curtains). Then the painting defines the rects and the UVs are fitted to it. Otherwise UVs come first.
7. **Set reuse:** if the asset belongs with existing ones, reuse their pixels or meshes: wood, handles, a lamp shade. List the source file and region.
8. **UV rect map:** named rects `(u0,v0,u1,v1)` with at least 2 px padding.
   - each visible rect has the size of its island at `plan["texture"]["density"]`, with square pixels. The hero face does not get extra density. Its detail comes from the paint.
   - closure faces (unseen in the rest pose) get a small rect at a lower density, or share one. List them in `plan["uv"]["exempt"]`.
   - identical faces share one rect (stacking)
   - include rects for decals and free-space extras (logo, remote control, fringe band, knob side strip)
9. **Paint plan:** palette (3–6 muted colours), `light_from` (default `top-left`; must match where the scene light will be), and the base material per rect (photo / procedural / flat). List the pixel details and where the painted shadows go. Choose shadows `"base"` (painted into the texture) or `"layer"` (a separate `<asset>_shadows` texture, for upholstery whose fabric may be swapped).
10. **Setup-driven parts:**
    - moving parts as separate `parts` with `"interact": {"kind", "axis", "min", "max", "pivot"}`, plus cavity and interior parts where they're visible when open
    - glass parts with `"glass": {"type": "blend|clip", "tint", "opacity"}`, plus the contents behind them
    - kit components with `"slot"` and `"plug"`
    - family assets reference `family.json` instead of redefining rects. With `style.family_atlas`, the texture of a variant is one cell of the family atlas (psx-pipeline:variants-kits)
    - collision: for `setup.export.collision = "primitive"`, choose the shape and its size from the silhouette: `{"shape": "cylinder", "size": [radius, height], "offset": [x, y, z]}` in `setup.export.shape`. Use a cylinder for cans and bottles, a box for boxes and furniture, a capsule for long round things
11. **Materials and lights:** standard / emission (strength, inner glow) / alpha clip. Any lights that belong to the asset (inside lamps, shadow off, parented).

**Environment and kit assets:** add `plan.relief` (material per surface, depth, pattern; psx-pipeline:detailing, Material relief), with the tri budget up to 4× for the relief and the collision unchanged.

## plan.json template
```json
{
  "asset": "radio", "brief": "late-90s wooden tabletop radio", "blend": "/abs/path/scene.blend",
  "size_m": [0.22, 0.07, 0.15], "location": [0, 0, 0.52], "tri_budget": 150,
  "texture": {"w": 128, "h": 128, "name": "radio_128", "path": "/abs/pack/prop/s/radio/textures/radio_128.png",
              "source": "/abs/pack/prop/s/radio/textures/radio_128.aseprite", "texture_first": true},
  "reuse": [{"from": "/abs/pack/prop/m/chest/textures/chest_150.png", "what": "handle pill", "src_px": [20, 110, 36, 116]}],
  "parts": [
    {"name": "Radio", "prim": "box", "dims": [0.22, 0.07, 0.15], "loc": [0, 0, 0.6], "ops": ["recess dial: inset+extrude -0.004"],
     "closure": ["bottom"], "mirror": null, "shading": "flat", "link": "main"},
    {"name": "Knob", "prim": "cyl8", "dims": [0.05, 0.05, 0.015], "rot_deg": [90, 22.5, 0], "link": "parent:Radio"}
  ],
  "uv": {"rects": {"front": [0.02, 0.36, 0.98, 0.98], "sides": [0.02, 0.02, 0.6, 0.3], "knob_face": [0.78, 0.02, 0.98, 0.22]}},
  "paint": {"palette": {"wood": [0.33, 0.19, 0.11], "panel": [0.15, 0.15, 0.15], "dial": [0.85, 0.75, 0.55]},
            "light_from": "top-left", "bases": {"front": "procedural wood"},
            "details": ["1px frame 3px in", "dial w/ 2 rows marks", "speaker 2px lines"],
            "shadows": "base", "grime": "hard_light 0.1 + hard_mix 0.04",
            "colors": 16, "hand_layer": null},
  "pack": "/home/<user>/game-assets/<pack>/pack.json",
  "setup": {"class": "prop", "flags": {"interactive": false, "transparent": false}, "size_class": "s",
            "family": null, "kit": null, "export": {"engine": "godot", "format": "glb", "collision": "box"},
            "references": [{"path": "/abs/ref/radio_34.jpg", "angle": "3/4", "use": ["shape"], "quality": "good"}]},
  "materials": [{"name": "Radio", "type": "standard"}],
  "lights": [],
  "status": {}, "log": []
}
```

## Done when
- `plan.json` exists, and every part has dimensions, a link mode and a shading mode.
- The UV rects don't overlap, except deliberate stacks, which are noted.
- Write a 5-line summary for the lead: size, tris, texture, texture-first or not, and what's reused.
