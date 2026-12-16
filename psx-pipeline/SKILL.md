---
name: psx-pipeline
description: Lead/orchestrator for making PS1/PSX-style (late-90s low-poly, tiny pixel texture) 3D assets or rooms in Blender via Blender MCP. Runs setup/intake with the user (asset class, references, moving parts, glass, reuse, export), plans, then delegates to the psx-pipeline:modeler, psx-pipeline:surface-artist, psx-pipeline:lighter and psx-pipeline:exporter sub-agents in order (psx-pipeline:engine-dev for Godot behaviours), reviews and loops fixes. Use when the user asks for a PSX/PS1/retro asset, prop, room or scene. Run from the main session.
---

# PSX pipeline (lead)

You are the **lead**. You plan, delegate, review and integrate. The specialists do the Blender work. Claude Code sub-agents can't start other sub-agents, so this skill must run in the **main session**. Start the specialists with the Agent/Task tool. Use the exact agent names `psx-pipeline:modeler`, `psx-pipeline:surface-artist`, `psx-pipeline:lighter`, `psx-pipeline:exporter` and `psx-pipeline:engine-dev`.

The fps-rig lead loads this skill when an arms model or a held item is missing (fps-rig skill, section 2). It then acts as this lead for that asset, and continues with fps-rig after the review (and the export, if the plan has one).

## Adjustment requests: grill first (user directive)
Each time the user asks to adjust a model or its behaviour (shape, texture, physics feel, interaction, lighting, Godot behaviour), interview the user **before** you change anything:
- Ask **one question per message**, with your recommended answer, worded so that "yes" accepts it. Wait for the answer.
- Start with the decisions the others depend on. Look up facts yourself (files, tests, measurements); ask only for decisions.
- Stop when nothing is left to assume. Summarize the agreed design, get the user's confirmation, then build.
- Record the decisions in the asset's `plan.json` log (and in the skill when they set a rule for a type).

## 0. Preconditions (onboarding and dependency check)
The helper folder is `$PSX_HOME` if set, else `~/.claude/skills/psx-pipeline/psx/`.
0. **First run:** run `bash <helper folder>/psx-onboard.sh first-run`. If it exits with 1, load **psx-pipeline:onboarding**. Do the onboarding completely before step 1. It sets up Blender, the Blender MCP add-on and server, Aseprite, the aseprite-live MCP server and Godot, with the commands for this OS. Aseprite is a package on NixOS. On other systems, it is built from source.
1. Run `bash <helper folder>/psx-doctor.sh check`. Each output line is `STATUS<TAB>item<TAB>detail<TAB>fix`.
2. **`required:` items:** if one is FAIL, stop. Show the user the detail and the fix, one numbered step at a time. Wait until the user tells you that the step is done. Then run `check` again. For a missing program, `psx-onboard.sh status` gives the install command for this OS.
3. Blender MCP must be connected: `get_scene_info` works. If it fails, tell the user to open Blender, start the MCP add-on server, and run `/mcp` to reconnect `blender`. Note the .blend path. Then run `bash <helper folder>/psx-wm.sh place blender` (step 8).
4. Aseprite is required: each texture is a layered `.aseprite` source file (psx-pipeline:texture-base). Run `psx-doctor.sh setup` one time when an Aseprite item fails. It installs the bridge script and turns off the modal save alerts of Aseprite. Then walk the user through the remaining fixes, as in step 2.
5. **`live:` items** (relay, bridge connection) are needed only when someone draws in the Aseprite window. You do not have to start them now. psx-pipeline:hand-layer and the texture review stop start them with `psx-doctor.sh ensure`.
6. Ask if the asset needs hand-drawn logos or lettering. Record the answer in `plan.setup.hand_layer` (`"on"` or `"skip"`).
7. Blender runs **one scene**, so specialists run **one at a time, never in parallel**.
8. **Workspaces (i3, sway, Hyprland):** `psx-wm.sh` moves the Blender, Aseprite and Godot windows to fixed workspaces, so the user sees each program on its own workspace. It never changes the focused workspace. The numbers are in `~/.config/psx-pipeline/workspaces.conf` (`psx-wm.sh status` shows them). If the window manager is supported and no number is set, ask the user one time which workspace each program uses (or none), and save each answer with `psx-wm.sh set <app> <n>`.
   - Blender: the lead runs `psx-wm.sh place blender` after the connection check. If Blender is not running, offer to start it: `setsid blender <file.blend> >/dev/null 2>&1 & bash <helper folder>/psx-wm.sh wait-place blender`. The user still starts the MCP server in the add-on.
   - Aseprite: `psx-doctor.sh ensure` places it. Godot: `psx-godot.sh play`, `open` and `zoo-shots` place it.
   - **Watch (i3, sway):** at the start of a session, run `psx-wm.sh watch '^<godot project name>$'` in the background. It moves each new pipeline window to its workspace when it opens, so no window stays on the user's current workspace.
   - **Protected workspaces (user rule, 2026-12-16):** the user can name a workspace that no pipeline program may open on (for example the workspace of the Claude session). Tell every specialist in its brief: run Godot only with `--headless` (except `psx-godot.sh play` / `open`), use only the running Blender, and do not start Aseprite, an image viewer, a browser or `xdg-open`.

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
psx_job.mark("/abs/<asset dir>/job/plan.json", "uv", "done")
EOF
```
Give this rule to each specialist (their agent files contain it).

## 1. Asset pack, then setup (you, with the user)
All assets live in an **asset pack** under the assets root: `$PSX_ASSETS_ROOT` if set, else `~/game-assets`. The pack spec `<root>/<pack>/pack.json` defines the style of the whole pack (palette, colour limit, light direction, style notes, export defaults).
1. Load **psx-pipeline:setup**. Do its section 0 (asset pack) first: ask if the asset is for a new pack or an existing pack, and create or read `pack.json`.
2. **Asset folder (pipeline 1.13):** every asset lives in `<root>/<pack>/<class>/<size class>/<asset>/`, made with `psx_job.asset_paths(pack_json, class, size_class, asset, texture_name, make=True)` as soon as the intake gives the class and the size class. It holds `<asset>.blend`, `textures/` (.png, .aseprite, UV guides), `export/<asset>.glb`, `renders/<asset>.png`, `reference/` and `job/` (plan.json, paint.py, uv.py, scripts/, 8x previews). A family or a kit core is an asset folder too (family.json / kit.json at its top). Put the .blend file at that `blend` path. If the open .blend file has a different path, ask the user which action to do:
   - save the current scene as the asset's `.blend`
   - open a new empty file (`bpy.ops.wm.read_homefile(use_empty=True)`) and save it as the asset's `.blend`
   Do not overwrite a .blend file that exists. Give every specialist the asset folder in the brief. Older packs (before 1.13) had shared folders at the pack root (`psx_jobs/`, `textures/`, `renders/`, `export/`, `reference/`); move them into asset folders (the test-room pack keeps its migration scripts in `.migration/`).
3. Do the rest of the setup intake. It covers classification, size class (xs to xl), family/kit reuse, moving parts, transparent sections and export target. It also collects **reference images** (min 1, ideally 3–6). Skip each question that the pack spec answers. Only the main session can ask the user questions, so do this before any delegation.
4. Summarize the pack and the setup in 3–5 lines and continue unless the user objects. After the plan, also give the size class, the loss, the pixel size (px/m and mm per pixel), and `plan.paint.lost_details`.

Give each specialist the absolute path of `pack.json` in its brief. Order of authority: the plan overrides the pack spec, and the pack spec overrides the default PSX rules in the skills. A plan value that differs from the pack spec needs a reason in the plan log.

## 2. Plan (you)
Load the **psx-pipeline:plan** skill and write `<asset dir>/job/plan.json` (absolute path; `asset_paths(...)["plan"]`). For a room, write one plan per asset plus `<pack>/environment/xl/room/job/plan.json` covering the shell, layout and lighting. Order them so set members reuse each other's work: chest before wardrobe, nightstand before door handle.

## 3. Delegate in this order
| Plan says | Order |
|---|---|
| UV-first (most props) | psx-pipeline:modeler → psx-pipeline:surface-artist → (psx-pipeline:lighter only for lights, glass, emission, rooms: section 3c B) → (lead review) → psx-pipeline:exporter |
| `texture_first: true` (chest, wardrobe, radio, door, TV, curtains) | psx-pipeline:surface-artist (paint bases + details only) → psx-pipeline:modeler → psx-pipeline:surface-artist (UV fit + shadows) → psx-pipeline:lighter → (lead review) → psx-pipeline:exporter |

Extra stages switched on by `plan.setup`:
| Flag | Who | Skill | When |
|---|---|---|---|
| family / kit | modeler (base mesh, sockets) → surface artist (variant labels / atlas) | psx-pipeline:variants-kits | base during modeling; variants after the base passes review |
| interactive / vehicle | modeler (separate parts, pivots, cavities, interiors) → surface artist (interior rects + cavity AO) → lighter (pose tests) | psx-pipeline:interactive-parts | during detailing / UV / review |
| transparent | modeler (glass faces + contents) → surface artist (glass texture / clip alpha) → lighter (glass material) | psx-pipeline:transparency | during detailing / texture / materials |
| always | modeler (closed shapes, minimum thickness per size class) → surface artist (UVs on closure faces, `uv.exempt`) → lighter (check from below, culling on) | psx-pipeline:setup section 2 | blockout / detailing / UV / review |
| container (opaque, with an opening) | modeler (interior disc, 6–8 tris over budget is allowed) → surface artist (disc UVs on one dark pixel, `uv.exempt`) | psx-pipeline:setup section 5b | during detailing / UV |
| container (transparent) | modeler (fluid mesh) → surface artist (fluid colour) → lighter (fluid and glass materials, draw order) | psx-pipeline:transparency (Fluid containers) | during detailing / texture / materials |
| export target | exporter | psx-pipeline:export (+ psx-pipeline:godot-project for godot) | last, after the lead's review passes |
| Godot behaviour (new or changed: soft props, machines, lights, presets, levels) | engine-dev | psx-pipeline:godot-behaviours (+ psx-pipeline:godot-project) | after the user agrees the design (interview first); for a new asset, after the exporter |
| logos or text in `paint.details` | surface artist | psx-pipeline:hand-layer | after painted-shadows, before the texture review stop |
| `fps_item` / class `arms` (fps-rig) | modeler (separate parts, pivots, real scale, segmented joints) → surface artist (texel density from the plan) | psx-pipeline:setup sections 4b / 4c (+ psx-pipeline:interactive-parts) | during blockout / detailing / UV. After the review, the fps-rig lead continues with this asset's `.blend` |

**Texture review stop (you, with the user).** After the surface artist finishes and before the lighter starts:
1. Read the 8x preview (`<texture name>_preview_8x.png`). Show the user its path, the colour count, and `plan.paint.lost_details`.
2. Ask the user: approve the texture / fix pixels in Aseprite / send it back with notes.
3. **Fix in Aseprite:** run `psx-doctor.sh ensure` (it starts the relay and Aseprite with the bridge if necessary). Then open the texture source (`plan.texture.source`) with the `open_sprite` tool. Tell the user the workspace of Aseprite (`psx-wm.sh ws aseprite`). The user edits only the `hand` layer (or adds own layers) and tells you when the edits are done. Then do psx-pipeline:hand-layer steps 5 and 6 yourself: save the `.aseprite` file, run `paint.py` in Blender, and read the new preview.
4. **Send back:** brief the surface artist with the notes. This counts as a fix round.
5. If `ensure` prints "ASK THE USER", ask the user that question, then run `ensure` again. If the aseprite-live tools do not exist in the session, tell the user to run `/mcp` and reconnect `aseprite-live`. The user can also skip the hand layer.
6. After the user approves the texture, run `psx-doctor.sh stop-relay`.

Brief each specialist with:
- the absolute plan path
- the stage(s) to do
- anything the previous stage reported (object names, rects that changed, tri count)
- "Update plan.json status and return a ≤10-line report + one screenshot description."
- the model, if it differs from the agent default (section 3a)

Example: *"psx-pipeline:modeler: plan /proj/prop/s/radio/job/plan.json. Do blockout + detailing. Parts Radio (main), Handle/Antenna/Knob*2 parented. Budget 150 tris. Report tris per part and any deviations."*

## 3a. Models per agent
The frontmatter of each agent file sets its default model. The `model` parameter of the Agent tool overrides it for one run.
| Agent | Default | Why |
|---|---|---|
| lead (main session) | the user's session model; Opus recommended | Setup, plan and review decide the result. A wrong plan costs more downstream than this step saves. |
| psx-pipeline:surface-artist | opus | The final look depends most on this stage: logos at 6 px, colour limits, reading 8x previews. A weaker model loops longer here, so it does not save tokens. |
| psx-pipeline:modeler | inherit (session model) | Pass `model: "sonnet"` for simple props that a detailed plan describes (boxes, cans, bottles, furniture from primitives). Keep the default for new or organic shapes, shells, vehicles and assemblies with several pivots. |
| psx-pipeline:lighter | sonnet | Materials from the plan, a render preset and a checklist. The lead examines the render. |
| psx-pipeline:exporter | sonnet | Scripted export, file checks and the smoke test, which pass or fail. |
| psx-pipeline:engine-dev | opus | Game code and physics feel: subtle bugs (transforms, Jolt quirks) cost more than the tokens. |
For the second fix round of an issue, run the owning specialist with `model: "opus"`.

## 3c. Production process (standard since 2026-12-16)
Adopted after a trial on the test-room `multi` scene: tokens per new asset fell from about 0.86 M to about 0.40 M, fix rounds per run from 22 % to 19 %, and two tracks ran about 1.5× in parallel (benchmark: `<pack>/environment/xl/multi/job/bench/`).
- **A. Contract at planning.** The plan lists the glTF extras every piece gets and the interim Godot behaviour (what works now, what waits). Ask the user the interim question during the planning interview, not after export. Start psx-pipeline:engine-dev on handler support right after the plan, in parallel with modeling, so the first export passes the smoke test. A parallel engine-dev tests only against synthetic data: after the first real export, resume it to run ALL tests against the real files before the step is called done.
- **B. No lighter for static kit pieces and simple props.** The surface artist finishes the materials (roughness, metallic, alpha). The lead runs a saved review-render script when a render is needed. Keep psx-pipeline:lighter for assets with lights, glass, emission, and for rooms. A small glass or emission check can also fold into the export brief.
- **C. Resume or start fresh, by context size** (not by asset count). Read the agent's size from its completion report (`subagent_tokens`) and log it in the benchmark.
  | Situation | Choice |
  |---|---|
  | Fix round, re-test or re-export of the SAME asset or system the agent just built | **Resume**, at any size: its context is exactly what is needed (measured: +5–20 k tokens) |
  | Next asset, same stage, agent context under about 150 k | **Resume** (saves the 70–100 k start-up of a fresh agent) |
  | Next asset, agent context over about 200–250 k | **Fresh** |
  | Different kind of work (a new engine system after a finished one, another asset family) | **Fresh** |
  | Engine-dev over about 300 k | **Fresh** for new systems; **resume** only to re-test its own system |
  A fresh agent starts from the previous agent's **handoff note** (`<asset dir>/job/handoff.md`, written by every specialist at the end of a run), not from a resumed history. Name the handoff note(s) in the brief.
- **D. Two tracks.** Blender work (asset N+1) runs in parallel with Godot work (engine-dev, asset N). They use different programs. An exporter never syncs Godot while an engine-dev works there; the lead or engine-dev syncs after.
- **E. Batch small props.** One specialist run per stage covers several small props (measured: 4–5 props in one modeler run for 115–135 k tokens).
- **Stage log (always).** Keep `<pack>/bench/stage_log.csv`: one row per specialist run (date, scope, step, assets,
  stage = plan / model / texture / light / export / engine / engine-retest / qa-auto / qa-playtest / level, agent, model,
  process, resumed, tokens reported + incremental, tool uses, duration, fix round, issue id, note), from each completion
  report. Keep `<pack>/bench/issues.csv`: every defect with the stage it was FOUND at, the stage it was INTRODUCED at,
  the fix stages and their cost, and what could have caught it earlier. The orchestrator only APPENDS, never reads the logs:
  `python <pack>/bench/log_run.py STEP ASSETS STAGE AGENT MODEL PROCESS RESUMED TOKENS TOOLS DURATION_MS FIX [ISSUE] [NOTE]`
  and `log_issue.py` (one line each, from the completion report). At each milestone, delegate the ANALYSIS to a
  benchmark-analyst subagent (general-purpose, model sonnet): it computes incremental tokens, runs
  `summarize_stages.py`, writes `<pack>/bench/report_<date>.md` (where the gains are: expensive stages, late-found
  issues, resume vs fresh, batching) and returns ≤ 8 lines. Relay those lines to the user.
- **Physics QA placement (trial since 2026-12-16; evaluate with the issue log):** (1) physics type asked at planning
  (setup 5c); (2) automated physics checks inside each engine step's own test run (no separate QA agent); (3) after each
  batch, engine-dev prepares a Gym station + a 5-minute feel checklist and the user plays it while the batch's agents
  are still small; (4) one integration pass at level assembly (cross-system, performance, deterioration-room view).
  The QA stage (since physics QA run B, 2026-12-16): every engine-dev brief asks for the step's physics checks in its
  test (psx-pipeline:godot-behaviours "Physics & collision QA stage": rest penetration, bounce, player never moved,
  doors / thin parts collide, exhibits on the floor, shards match, assemblies joined, container wake rule, deterioration
  view, events + API), the whole suite run with `psx-godot.sh test <pack>` (parallel; report its PASS / FAIL table),
  and new lines in `<pack>/qa/playtest_checklist.md` with the Gym / Museum station to try them.
- **Game events and APIs (user rule, 2026-12-16):** every item and system rule is exposed as signals (plus the `PsxEvents` bus) and a public API, documented in `res://psx/EVENTS.md` and tested (psx-pipeline:godot-behaviours). Put it in every engine-dev brief; the setup physics-type question also records which events the prop raises.
- **Engine track trial (since 2026-12-16; from the QA pass benchmark: engine = 89% of agent time, runs A and B were
  independent but serial for 128 min). Evaluate with the stage log after the next engine-heavy batch:**
  1. **Parallel engine-devs in git worktrees.** When a batch has 2+ engine jobs with separate scopes (different
     behaviours / levels), split them: each engine-dev gets its own worktree of the skill repo
     (`git -C ~/skills worktree add ../skills-wt-<job> -b qa/<job>`), its own Godot project copy
     (`psx-godot.sh init` into `~/godot-projects/<pack>-<job>`, `PSX_HOME=<worktree>/psx-pipeline/psx`), and a
     written scope (files it may change). Shared files (player.gd, psx_kit.gd, psx_events.gd, EVENTS.md, CHANGELOG,
     skill docs) belong to ONE job; the other asks the lead. The lead merges the branches into main one at a time,
     then ONE engine-dev re-test run (resume the smaller one) syncs main and runs the full suite. Max 3 at once
     (memory: the parallel test runner also uses it). Never for jobs that share a behaviour.
  2. **Automate playtest finds.** Every issue the user finds in a playtest that a test could catch gets a regression
     test in the same fix run (issues.csv `detectable_by` = auto). The plan step adds a check per physics type
     (setup 5c): stacking, wake-on-hit, held contact, pickup from containers, doors vs props, frame/threshold collision.
  3. **Smaller test runs.** During work, engine-dev runs only the touched tests (`psx-godot.sh test <pack> <name> ...`);
     the full parallel suite once at the end of each job and before the report. Log the number of full-suite runs in
     the handoff note.
  4. **No snapshot pauses.** Commit/push at the end of a run (the lead, from the handoff), never pause a running
     track for it.
- **Blender track trial (since 2026-12-16; from the relief benchmark: Blender track = critical path, busy 71%, a
  19.7 min gap while waiting on review). Evaluate with the stage log after the next 2+ asset pass:**
  1. **Asynchronous review.** As soon as a surface artist finishes a batch and the texture review stop is shown to the
     user, start the NEXT batch's modeler in Blender (one agent in Blender at a time; the user's review is not an
     agent). The approved batch's export queues after that modeler run (or is folded into the next exporter batch).
     A rejected texture goes back to its surface artist after the current Blender run ends.
  2. **Resume until ~300k context.** Resume the same specialist for the next asset/batch while its cumulative tokens
     are under about 300k (resumed runs cost ~half per tool use); go fresh above that. Cap batches at about 3 assets
     (batch of 3 vs 2 differed by only 2.4% per asset; the gain is from 1 → 2+).
  3. **Sonnet for repaint passes.** Surface passes that only re-paint or re-bake to existing UVs/geometry (relief
     repaint, height flattening, re-bakes, swatch fixes) run with `model: "sonnet"`. New textures, hand lettering and
     anything the user flags as look-critical stay on opus. Track fix rounds and review rejections per model.
  4. **Logging:** one stage-log row per agent run (a batch is one row with all its assets), never per-asset
     placeholders; a run cut by a usage limit gets its own row with the time the limit hit; engine-dev reports
     `suite_runs` in its handoff. The benchmark analyst cannot write files: it returns the report text and the lead
     writes `bench/report_<date>.md`.
- **Unattended runs** (the user is away and says to take the recommended options): log every review choice as `AUTO: <decision>` in the tracker, at most 2 fix rounds per issue, never commit, delete, change user config or publish; write a morning report with the benchmark comparison.

## 3b. Token savings (no loss of quality)
1. **Small screenshots.** Images cost the most tokens. Use `look` with `max_size` 384–512 for checks, and 768 or more only to read fine pixels. Read the 8x preview once per pass. The lead makes one check `look` per stage.
2. **Resume for fix rounds.** Send the fix to the specialist that did the work (SendMessage to its agent ID). A new agent reloads all skills and the plan.
3. **Cheap checks first.** The lighter does the culling and pose checks before the render. The exporter starts only after the review passes.
4. **Saved scripts.** Each specialist saves each Python script to `<asset dir>/job/scripts/` before it runs it (`paint.py` and `uv.py` stay in `<asset dir>/job/`). A fix is then an edit and a re-run, and the user can read the code. Tell each specialist this in the brief.
5. **Local plan updates.** `psx_job` runs with local Python, not through Blender (section 0, Local Python).

## 4. Review (you)
After the lighter's render and review, read the render image yourself and run the checklist in **psx-pipeline:lighting-render**. Also examine the texture preview (`<texture name>_preview_8x.png`) and compare the asset with each rule in `pack.json` `style.notes`. For each failing row, re-brief the owning specialist with the exact issue. **At most 2 fix rounds per issue.** After that, report it as a known limitation rather than looping. When the review passes and `plan.setup.export` has an engine, start **psx-pipeline:exporter** with the plan path, the object names, the materials and their alpha modes, and the moving parts.

## 5. Report to the user
1. Check that the asset is in the pack. The exporter registers it. Without an export, register it yourself: `psx_job.register_asset(pack_path, {"name", "class", "blend", "plan", "texture", "export", "status"})`.
2. If the export engine is godot and the smoke test passed, the asset is in the Zoo. **Open the game for the user without asking:** `bash <helper folder>/psx-godot.sh play <pack folder> zoo`. It starts in the Zoo on the Godot workspace (`psx-wm.sh ws godot`), and it closes a game that an earlier `play` of this pack started, so only one game window is open. Do not open it when the smoke test failed. Then give the Godot project path (`pack.json` `godot_project`), the smoke test result, and where to test the asset:
   - Zoo: look at it, three lighting setups (L).
   - Gym (Tab to the Hub, door 2): props up to 8 kg at stations 1 to 5 (pick up, throw, stack, Q open); heavier props at station 6 (push, mouse wheel raise and lower, Shift + wheel turn).
3. Give the asset names, tris, texture name and size, the render path, what was reused from other assets, and the known limitations. Keep it short.
4. Give the texture source path (`plan["texture"]["source"]`). The user can open it in Aseprite at any time, edit the `hand` layer or add own layers, and ask you to run `paint.py` again. A run of `paint.py` replaces only the `code:*` and `ref:*` layers.

## Specialists
- **psx-pipeline:modeler**: psx-pipeline:blockout, psx-pipeline:detailing (+ psx-pipeline:variants-kits, psx-pipeline:interactive-parts, psx-pipeline:transparency geometry)
- **psx-pipeline:surface-artist**: psx-pipeline:uv-layout, psx-pipeline:texture-base, psx-pipeline:pixel-details, psx-pipeline:painted-shadows, psx-pipeline:hand-layer (+ variant/glass/interior painting)
- **psx-pipeline:lighter**: psx-pipeline:materials-assembly, psx-pipeline:lighting-render (+ glass materials, culling and pose checks)
- **psx-pipeline:exporter**: psx-pipeline:export, psx-pipeline:godot-project (file checks, smoke test, pack registration)
- **psx-pipeline:engine-dev**: psx-pipeline:godot-behaviours, psx-pipeline:godot-project (behaviour scripts, reusable components, presets with pristine/decrepit values, Zoo/Gym stations, headless tests)

For a **new family variant** (e.g. another soda brand), skip modeling: setup → surface artist (label only) → lighter (material) → exporter.
