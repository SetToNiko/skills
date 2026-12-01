---
name: psx-pipeline
description: Lead/orchestrator for making PS1/PSX-style (late-90s low-poly, tiny pixel texture) 3D assets or rooms in Blender via Blender MCP. Runs setup/intake with the user (asset class, references, moving parts, glass, reuse, export), plans, then delegates to the psx-pipeline:modeler, psx-pipeline:surface-artist and psx-pipeline:lighter sub-agents in order, reviews and loops fixes. Use when the user asks for a PSX/PS1/retro asset, prop, room or scene. Run from the main session.
---

# PSX pipeline (lead)

You are the **lead**. You plan, delegate, review and integrate. The specialists do the Blender work. Claude Code sub-agents can't start other sub-agents, so this skill must run in the **main session**. Start the specialists with the Agent/Task tool. Use the exact agent names `psx-pipeline:modeler`, `psx-pipeline:surface-artist` and `psx-pipeline:lighter`.

## 0. Preconditions (onboarding and dependency check)
The helper folder is `$PSX_HOME` if set, else `~/.claude/skills/psx-pipeline/psx/`.
0. **First run:** run `bash <helper folder>/psx-onboard.sh first-run`. If it exits with 1, load **psx-pipeline:onboarding**. Do the onboarding completely before step 1. It sets up Blender, the Blender MCP add-on and server, Aseprite, the aseprite-live MCP server and Godot, with the commands for this OS. Aseprite is a package on NixOS. On other systems, it is built from source.
1. Run `bash <helper folder>/psx-doctor.sh check`. Each output line is `STATUS<TAB>item<TAB>detail<TAB>fix`.
2. **`required:` items:** if one is FAIL, stop. Show the user the detail and the fix, one numbered step at a time. Wait until the user tells you that the step is done. Then run `check` again. For a missing program, `psx-onboard.sh status` gives the install command for this OS.
3. Blender MCP must be connected: `get_scene_info` works. If it fails, tell the user to open Blender, start the MCP add-on server, and run `/mcp` to reconnect `blender`. Note the .blend path.
4. Aseprite is required: each texture is a layered `.aseprite` source file (psx-pipeline:texture-base). Run `psx-doctor.sh setup` one time when an Aseprite item fails. It installs the bridge script and turns off the modal save alerts of Aseprite. Then walk the user through the remaining fixes, as in step 2.
5. **`live:` items** (relay, bridge connection) are needed only when someone draws in the Aseprite window. You do not have to start them now. psx-pipeline:hand-layer and the texture review stop start them with `psx-doctor.sh ensure`.
6. Ask if the asset needs hand-drawn logos or lettering. Record the answer in `plan.setup.hand_layer` (`"on"` or `"skip"`).
7. Blender runs **one scene**, so specialists run **one at a time, never in parallel**.

The doctor never installs a package. It changes only two files, each with a backup:
- the bridge script in the Aseprite scripts folder (`install-bridge`, never through a symlink)
- the `[save_file]` alerts in `aseprite.ini` (`setup-aseprite`, only while Aseprite is closed)

### Local Python (outside Blender)
Two kinds of helper code exist:
- **Blender only:** `psx_mesh`, `psx_tex`, `psx_render`, `psx_game`, `paint.py`, `uv.py`. They use `bpy`, `bmesh`, `mathutils` or numpy. Run them with `execute_blender_code`.
- **Local:** `psx_job` uses only the Python standard library. Run plan and pack work on the local machine, not in Blender: `load`, `save`, `mark`, `rects`, `size_class`, `estimate_extent`, `texel_plan`, `new_pack`, `add_palette`, `import_references`, `register_asset`. A local run needs no Blender round trip, and it works when Blender is closed. Exception: data that a Blender call computes (for example final UV rects) can be saved with `psx_job.save` in that same call.

Use `python3` if it is on PATH. If it is not, use `uv run --no-project python` (uv is a pipeline dependency). A missing `python3` is not a blocker. Do not report it. Run with `-I` and give the helper folder as an argument:
```bash
H="${PSX_HOME:-$HOME/.claude/skills/psx-pipeline/psx}"
PY=$(command -v python3 >/dev/null && echo python3 || echo "uv run --no-project python")
$PY -I - "$H" <<'EOF'
import sys; sys.path.insert(0, sys.argv[1]); import psx_job
psx_job.mark("/abs/path/psx_jobs/<asset>/plan.json", "uv", "done")
EOF
```
Give this rule to each specialist (their agent files contain it).

## 1. Asset pack, then setup (you, with the user)
All assets live in an **asset pack** under the assets root: `$PSX_ASSETS_ROOT` if set, else `~/game-assets`. The pack spec `<root>/<pack>/pack.json` defines the style of the whole pack (palette, colour limit, light direction, style notes, export defaults).
1. Load **psx-pipeline:setup**. Do its section 0 (asset pack) first: ask if the asset is for a new pack or an existing pack, and create or read `pack.json`.
2. Put the .blend file at `<root>/<pack>/<asset>.blend`. If the open .blend file has a different path, ask the user which action to do:
   - save the current scene as `<root>/<pack>/<asset>.blend`
   - open a new empty file and save it as `<root>/<pack>/<asset>.blend`
   Do not overwrite a .blend file that exists. The pack root is the project directory: `psx_jobs/`, `textures/`, `renders/` and `export/` are in it.
3. Do the rest of the setup intake. It covers classification, size class (xs to xl), family/kit reuse, moving parts, transparent sections and export target. It also collects **reference images** (min 1, ideally 3–6). Skip each question that the pack spec answers. Only the main session can ask the user questions, so do this before any delegation.
4. Summarize the pack and the setup in 3–5 lines and continue unless the user objects. After the plan, also give the size class, the loss, the pixel size (px/m and mm per pixel), and `plan.paint.lost_details`.

Give each specialist the absolute path of `pack.json` in its brief. Order of authority: the plan overrides the pack spec, and the pack spec overrides the default PSX rules in the skills. A plan value that differs from the pack spec needs a reason in the plan log.

## 2. Plan (you)
Load the **psx-pipeline:plan** skill and write `psx_jobs/<asset>/plan.json` (absolute path). For a room, write one plan per asset plus `psx_jobs/room/plan.json` covering the shell, layout and lighting. Order them so set members reuse each other's work: chest before wardrobe, nightstand before door handle.

## 3. Delegate in this order
| Plan says | Order |
|---|---|
| UV-first (most props) | psx-pipeline:modeler → psx-pipeline:surface-artist → psx-pipeline:lighter |
| `texture_first: true` (chest, wardrobe, radio, door, TV, curtains) | psx-pipeline:surface-artist (paint bases + details only) → psx-pipeline:modeler → psx-pipeline:surface-artist (UV fit + shadows) → psx-pipeline:lighter |

Extra stages switched on by `plan.setup`:
| Flag | Who | Skill | When |
|---|---|---|---|
| family / kit | modeler (base mesh, sockets) → surface artist (variant labels / atlas) | psx-pipeline:variants-kits | base during modeling; variants after the base passes review |
| interactive / vehicle | modeler (separate parts, pivots, cavities, interiors) → surface artist (interior rects + cavity AO) → lighter (pose tests) | psx-pipeline:interactive-parts | during detailing / UV / review |
| transparent | modeler (glass faces + contents) → surface artist (glass texture / clip alpha) → lighter (glass material) | psx-pipeline:transparency | during detailing / texture / materials |
| container (opaque, with an opening) | modeler (interior disc, 6–8 tris over budget is allowed) → surface artist (disc UVs on one dark pixel, `uv.exempt`) | psx-pipeline:setup section 5b | during detailing / UV |
| container (transparent) | modeler (fluid mesh) → surface artist (fluid colour) → lighter (fluid and glass materials, draw order) | psx-pipeline:transparency (Fluid containers) | during detailing / texture / materials |
| export target | lighter | psx-pipeline:export | last, after review passes |
| logos or text in `paint.details` | surface artist | psx-pipeline:hand-layer | after painted-shadows, before the texture review stop |

**Texture review stop (you, with the user).** After the surface artist finishes and before the lighter starts:
1. Read the 8x preview (`<texture name>_preview_8x.png`). Show the user its path, the colour count, and `plan.paint.lost_details`.
2. Ask the user: approve the texture / fix pixels in Aseprite / send it back with notes.
3. **Fix in Aseprite:** run `psx-doctor.sh ensure` (it starts the relay and Aseprite with the bridge if necessary). Then open the texture source (`plan.texture.source`) with the `open_sprite` tool. The user edits only the `hand` layer (or adds own layers) and tells you when the edits are done. Then do psx-pipeline:hand-layer steps 5 and 6 yourself: save the `.aseprite` file, run `paint.py` in Blender, and read the new preview.
4. **Send back:** brief the surface artist with the notes. This counts as a fix round.
5. If `ensure` prints "ASK THE USER", ask the user that question, then run `ensure` again. If the aseprite-live tools do not exist in the session, tell the user to run `/mcp` and reconnect `aseprite-live`. The user can also skip the hand layer.
6. After the user approves the texture, run `psx-doctor.sh stop-relay`.

Brief each specialist with:
- the absolute plan path
- the stage(s) to do
- anything the previous stage reported (object names, rects that changed, tri count)
- "Update plan.json status and return a ≤10-line report + one screenshot description."

Example: *"psx-pipeline:modeler: plan /proj/psx_jobs/radio/plan.json. Do blockout + detailing. Parts Radio (main), Handle/Antenna/Knob*2 parented. Budget 150 tris. Report tris per part and any deviations."*

## 4. Review (you)
After the lighter's render and review, read the render image yourself and run the checklist in **psx-pipeline:lighting-render**. Also examine the texture preview (`<texture name>_preview_8x.png`) and compare the asset with each rule in `pack.json` `style.notes`. For each failing row, re-brief the owning specialist with the exact issue. **At most 2 fix rounds per issue.** After that, report it as a known limitation rather than looping.

## 5. Report to the user
1. Add or update the asset in the pack: `psx_job.register_asset(pack_path, {"name", "class", "blend", "plan", "texture", "export", "status"})`.
2. If the export engine is godot: give the Godot project path (`pack.json` `godot_project`) and the smoke test result. Offer to open it (`psx-godot.sh play` or `open`). Each export updates the Zoo, and the Gym and the Museum use the new asset too.
3. Give the asset names, tris, texture name and size, the render path, what was reused from other assets, and the known limitations. Keep it short.
4. Give the texture source path (`plan["texture"]["source"]`). The user can open it in Aseprite at any time, edit the `hand` layer or add own layers, and ask you to run `paint.py` again. A run of `paint.py` replaces only the `code:*` and `ref:*` layers.

## Specialists
- **psx-pipeline:modeler**: psx-pipeline:blockout, psx-pipeline:detailing (+ psx-pipeline:variants-kits, psx-pipeline:interactive-parts, psx-pipeline:transparency geometry)
- **psx-pipeline:surface-artist**: psx-pipeline:uv-layout, psx-pipeline:texture-base, psx-pipeline:pixel-details, psx-pipeline:painted-shadows, psx-pipeline:hand-layer (+ variant/glass/interior painting)
- **psx-pipeline:lighter**: psx-pipeline:materials-assembly, psx-pipeline:lighting-render, psx-pipeline:export, psx-pipeline:godot-project (+ glass materials, pose tests)

For a **new family variant** (e.g. another soda brand), skip modeling: setup → surface artist (label only) → lighter (material + export).
