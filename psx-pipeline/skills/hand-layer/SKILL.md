---
name: hand-layer
description: Draw logos, lettering and small symbols of a PS1/PSX-style texture on the hand layer of its .aseprite source, in the live Aseprite editor through the aseprite-live MCP server. The artist watches and corrects the pixels by hand. paint.py then merges all layers into the texture. Use after psx-pipeline:painted-shadows, when the 8x preview shows logos or text that do not read.
---

# PSX hand layer (live Aseprite)

Code makes poor letters and symbols at 3–6 px. In this step, you draw them on the `hand` layer of the texture source file in the live Aseprite editor. The artist can correct each pixel. The `hand` layer is above `code:details` and below `code:ao` and `code:light`, so the painted shading also darkens it.

## Preconditions (automatic start)
1. If `plan.setup.hand_layer` is `"skip"`, do not do this stage.
2. The texture source exists: `plan["texture"]["source"]` (default `<asset dir>/textures/<texture name>.aseprite`). `paint.py` makes it (psx-pipeline:painted-shadows, Finish). If it does not exist, stop and report it.
3. Run `bash <helper folder>/psx-doctor.sh ensure` with a timeout of 4 minutes. It does these steps:
   1. It turns off the modal save alerts of Aseprite.
   2. It starts the relay in the background if no relay answers (log: `~/.cache/psx-pipeline/relay.log`).
   3. It starts Aseprite with the bridge script if the bridge is not connected, and waits until the bridge connects.
4. Read each line of the output. If a line says "ASK THE USER", stop and report the line to the lead. The lead asks the user, then runs `ensure` again. Two cases need the user:
   - Aseprite runs already without the bridge: the user selects File > Scripts > claude-bridge.
   - Aseprite asks to trust the bridge script (the first start, and after each change of the script): the user grants full trust.
5. Call the `status` tool of the aseprite-live MCP server. The live backend must be connected. If the aseprite-live tools do not exist in the session, stop and report it. The lead tells the user to run `/mcp` and reconnect `aseprite-live`.

## Coordinates
- `psx_tex`: y = 0 is the **bottom** row.
- Aseprite: y = 0 is the **top** row.
- Convert each point: `x_ase = x`, `y_ase = H - 1 - y`.

## Steps
1. **Open the source:** `open_sprite(source)`. If it is open already, make it active with `set_active_sprite`. `list_layers` must show `hand`. The `ref:uvguide` layer is hidden. Show it with `set_layer_visibility` while you draw, and hide it again before step 5.
2. **Find the target layer:** the draw tools draw on the active layer, and no tool reports which layer is active. Do this test before you draw:
   1. `draw_pixels` with one pixel in a free corner of the canvas.
   2. Read the alpha of that pixel on each layer with `run_lua` (`findLayer(s, name):cel(1)`, `cel.image:getPixel(x - cel.position.x, y - cel.position.y)`, `app.pixelColor.rgbaA`). The alpha must be > 0 on `hand` only.
   3. Erase the test pixel: `draw_pixels` with the colour `#00000000` at the same point. Do not use `undo()`: in the live editor it can report success and keep the pixel.
   If the pixel is on a different layer, erase it the same way, and stop. Ask the lead to tell the artist to click the `hand` layer. Then do the test again.
3. **Show the area:** `set_editor_view` with a zoom to the rect that you draw in, so the artist can watch.
4. **Draw only the items in your brief.** Use `draw_pixels` for glyphs and symbols (maximum 4096 pixels in each call). Use `draw_line` and `draw_rectangle` for straight parts. Rules:
   - Use only palette colours of the plan or the pack. Fully opaque pixels. No anti-aliasing.
   - Draw the unshaded colours. `code:ao` (and `code:light` in the painted mode) shades the `hand` layer in the merge.
   - Where a code pixel below must not show, paint the unshaded background colour over it on `hand`.
   - Stay inside the rect of the item, with the plan padding.
   - At this size, a glyph is a simplified shape. Keep the strokes that the eye uses to recognize it. Drop the other strokes.
   - Obey `plan.paint.logo_direction` and each pack note (for example "Brand safety").
   - Each `draw_*` call is one undo step for the artist. Use one call for each glyph or each part of a symbol.
5. **Save:** `save_sprite(source)`. Always give the `.aseprite` path.
6. **Merge and examine:** run `paint.py` in Blender. It syncs the code layers (`hand` does not change), merges all visible layers, and writes the texture and the 8x preview. In live mode it uses the open sprite, so unsaved edits are included. Read the new 8x preview. Compare each item with the reference image.
7. Record in the plan log: the items that you drew and the glyph sizes. Then `psx_job.mark(path, "hand_layer", "done")`.

## Artist corrections (the lead controls this step)
Only the main session can talk to the user. After your report, the lead shows the 8x preview to the user. If the user corrects pixels in Aseprite:
1. The user edits only the `hand` layer (or adds own layers) and tells the lead that the edits are done.
2. The lead (or you, if the lead briefs you again) does steps 5 and 6 again.
`watch_changes` and `get_watched_changes` count the edits of the artist. Use them to confirm that edits exist.

## Rules
- Never edit the texture PNG directly. All hand work goes in the `hand` layer of the source.
- Never draw on the `code:*` or `ref:*` layers. `paint.py` replaces them at each run.
- Never use `export_layers`, `export_sprite`, or `save_sprite` with a `.png` path. These save a copy of a layered sprite, and Aseprite can show a modal alert that blocks the bridge until the user clicks it. If you need a flat image of one layer, use `run_lua` with `Image:saveAs`.
- A call can fail silently while a modal dialog is open in Aseprite. After each save, confirm that the file time changed.
- Do not run Lua with the MCP tools for file access outside the pack folder.
