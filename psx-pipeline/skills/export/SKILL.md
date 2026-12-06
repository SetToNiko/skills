---
name: export
description: Export finished PS1/PSX-style assets from Blender via Blender MCP to a game engine (Godot/GLB, Unity/FBX, Unreal/FBX) — origins, transforms, naming, collision proxies, keeping nearest-neighbour filtering, custom props for interactive parts, sockets and kits, families as separate files. Final step when plan.setup.export is set.
---

# PSX export

## Load
Same as psx-pipeline:variants-kits (`psx_game`).

## Pre-flight (fix, don't just report)
1. **Transforms:** scale applied on all meshes. Rotation applied except on movable parts posed at rest. The root sits at the world origin for export (move it, export, restore).
2. **Origins:**
   - props: bottom centre (sits on the floor)
   - movable parts: pivots (psx-pipeline:interactive-parts)
   - kit components: plug points
   - family items: bottom centre
3. **Names:** `<Asset>`, `<Asset>_<Part>`, `SOCKET_<slot>`, materials `<asset>`, images `<asset>_<px>`. Use the project's convention from plan.setup.export if it has one.
4. **Collision** (if requested). Use `plan.setup.export.collision`:
   - **`primitive`** (default for physics props): a box, cylinder, capsule or sphere. It is cheaper and more stable than a convex hull in a scene with many bodies. Do not export a collision mesh. Use `psx_game.mark_collision(root, shape, size, offset)` on the root object, and one call on each moving part. The values export as glTF extras or FBX user properties. Fit the size to the real silhouette, not to the bounding box of small details.
   - `convex`: a simple convex proxy mesh, one per moving part. Unreal `UCX_<Asset>_NN`, Godot `<Asset>-convcolonly` (import hint), Unity `<Asset>_collider`. Collision gets no material.
   - `none`.
   Tell the user how to build a primitive shape in Godot: a `RigidBody3D` (or `StaticBody3D`) with a `CollisionShape3D` of the type and size in `psx_collision` and `psx_collision_size`. Godot is Y up, so the Blender offset (x, y, z) becomes (x, z, -y). Godot 4.3 and later import glTF extras as node metadata. Tell the user to examine this on their Godot version.
5. **Temporary stuff out:** review cameras and lights removed. Lamp lights that belong to the asset can stay (glTF exports punctual lights) or be dropped, depending on plan.export.
6. **Modifiers** applied or acceptable: glTF/FBX apply them on export via the options below.

## Export
`export_asset(root, "<asset dir>/export/<asset>.<glb|fbx>", engine="godot"|"unity"|"unreal"|"gltf")`
- **Families:** one file per variant, or one file with every variant as a separate object. Atlas families share the texture file. A family with `variant_strategy: "atlas_offset"` (psx-pipeline:variants-kits A.4) exports **one** GLB: only its export object, with the `psx_variants` offsets as extras. Godot applies the offset per instance (`psx_atlas.gdshader`).
- **Kits:** one file per component, sockets included as empties, plus the core.
- Custom props (`psx_interact`, `psx_min`/`psx_max`, `psx_kit`/`psx_slot`) go as glTF extras or FBX user properties.
- `psx_body` = `"separate"` (string) on each root object of an asset that holds several independent physics props in one GLB (a pair of shoes). Each such root becomes its own RigidBody3D with its own collider from its `psx_collision*` extras and its mass from `psx_mass`. Do not join the objects. Without it, the engine makes one body for the whole file.

## Filtering in engine (tell the user)
- glTF: Blender writes **NEAREST** samplers for Closest images.
- Godot 4, for each texture that the .glb file imports:
  1. Open the material of the imported mesh. Set `texture_filter` to **Nearest** if it has a different value. The project setting `rendering/textures/canvas_textures/default_texture_filter` is for 2D canvas items. It does not set 3D materials.
  2. In the Import dock, set Compress Mode to **Lossless**. VRAM compression makes small pixel textures blurry.
  3. In the Import dock, set Mipmaps Generate to **on**. Then set the material `texture_filter` to **Nearest Mipmap**. The pixels stay sharp near the camera, and small props at a distance do not shimmer. The mipmaps add about 33 % memory. A texture that the player sees only close up (a held item) can also use mipmaps off and **Nearest**.
  4. For a family with an atlas, all variants share one material and one texture. Use `MultiMeshInstance3D` for static clutter (shelves of stock): one draw call for many copies. Make an object a `RigidBody3D` only when the player can touch it.
  5. **Lighting mode** (`plan.paint.lighting`): for `hybrid` and `engine`, set the material `shading_mode` to **Per-Vertex** (the PS1 lit each vertex and blended the colours over the triangle). For many assets, the project setting `rendering/shading/overrides/force_vertex_shading` does this for the whole project. For `painted`, set `shading_mode` to **Unshaded**, because the light is in the texture.
- Unity: set Filter Mode **Point**, Compression **None**, Generate Mip Maps off for the crispest result.
- Unreal: texture group **2D Pixels (unfiltered)** or Filter **Nearest**, mip gen NoMipmaps.

## Verify
Re-import the file into an empty Blender scene (via `execute_blender_code`, in a temporary new scene) and check object count, names, sockets, custom props and that the textures are embedded or found. Report file paths and sizes, and mark status `export`.

## Godot project (engine godot)
After the verify step, load **psx-pipeline:godot-project**. Run `psx-godot.sh sync <pack folder>`, then `psx-godot.sh check <pack folder>`. The pack project (Hub, Zoo, Gym, Museum) then shows the new asset, and the smoke test confirms it in the engine. Report the smoke test result.
