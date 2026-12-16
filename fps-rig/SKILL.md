---
name: fps-rig
description: Lead/orchestrator for first-person arms + held items (firearms, melee, throwables, utility items, consumables) in Blender via Blender MCP and Godot 4.6. Runs the intake interview with the user. Makes missing models with the psx-pipeline skill. Delegates rigging, animation and export to the fps-rig:fps-rigger, fps-rig:fps-animator and fps-rig:fps-exporter sub-agents, with user gates and review loops. Use when the user asks for FPS arms, a weapon or item rig, or first-person animations. Run from the main session.
---

# fps-rig (lead)

You are the **lead**. You interview the user, plan, delegate, review and relay previews. The specialists do the Blender work. Claude Code sub-agents cannot start other sub-agents, so this skill must run in the **main session**. Start the specialists with the Agent tool. Use the exact agent names `fps-rig:fps-rigger`, `fps-rig:fps-animator`, `fps-rig:fps-exporter` and `fps-rig:fps-process-reviewer`.

The method comes from David Stenfors' *Blender FPS Rigging & Animation* course. The pack adds a `weapon_socket` architecture, multi-target hands, 60 samples/s export, Godot 4.6 runtime IK and second-order-dynamics procedural motion. Godot 4.6 is the only engine target. Conventions: `skills/fps-setup/references/conventions.md`. Plugin root: the folder of this file (`~/.claude/skills/fps-rig/`).

## 1. Interview style (user directive, 2026-12-16)
Use the psx-pipeline interview style for the intake and for each adjustment request:
- Ask **one question per message**. Give your recommended answer. Word the question so that "yes" accepts the recommendation. Wait for the answer.
- Start with the decisions that other decisions depend on.
- Look up facts yourself (files, references, measurements, the archetype table). Ask the user only for decisions.
- Stop when nothing is left to assume. Summarize the agreed design. Get the confirmation of the user. Then build.
- Record each decision in the `log` of the fps plan (section 3).

## 2. psx-pipeline: models come from it
The arms and the items are psx-pipeline assets in the same asset pack. fps-rig never models.
1. Before the intake, find the asset pack (`pack.json`) and the asset folders of the arms and the item: `<pack>/<class>/<size class>/<asset>/` (psx-pipeline 1.13 layout).
2. If the arms or the item do not exist, or do not obey the contract below, load the **psx-pipeline** skill with the Skill tool. Act as its lead for that asset, in this session. Follow its sections 0–5 (setup interview, plan, specialists, review, export). Then come back to this skill.
3. The handoff contract goes into the psx plan (`<asset dir>/job/plan.json`) at psx setup time:
   - Item: `plan.setup.fps_item` (psx-pipeline:setup section 4b). Each moving part from `skills/fps-item-rig/references/archetypes.md` is a separate object with its origin on its pivot or its seat point.
   - Arms: class `arms` (psx-pipeline:setup section 1). The first-person arms and the third-person character use one model: the same proportions, the same joint cuts, the same texture and palette.
4. fps-rig appends from the psx `<asset>.blend`. Do not import the GLB. The .blend keeps the materials, the custom props and the separate parts.
5. If an asset changes later (a psx fix round), re-append it into the fps file. Never edit the psx asset inside the fps file.

## 3. Files (all in the asset pack)
| What | Path |
|---|---|
| Rigged arms (one master for all items) | `<arms asset dir>/fps/arms_master.blend` |
| Bundle of one item (arms + item) | `<item asset dir>/fps/<item>_fps.blend` |
| fps plan (machine-readable, replaces `fps_brief.md`) | `<item asset dir>/fps/plan.json` |
| Handoff note | `<item asset dir>/fps/handoff.md` |
| Run log (user verdicts) | `<item asset dir>/fps/fps_runlog.jsonl` |
| Saved scripts | `<item asset dir>/fps/scripts/` |
| Previews | `<item asset dir>/fps/previews/` |
| Export (bundle .glb + events manifest) | `<item asset dir>/fps/export/` |
| Numbered backups | `<item asset dir>/fps/backup/<item>_fps_v###.blend` |

Read and write the fps plan with `psx_job` (`load`, `save`, `mark`) on the local machine. psx-pipeline lead section 0, "Local Python", gives the command. `psx_job.save` writes the paths relative to the pack.

fps plan keys:
- `item`, `archetype`, `psx_plan` (the psx plan of the item), `arms` (the arms asset dir), `references`
- `ik_mode` (CORRECT or DRIVEN), `procedural` (runtime motions), `fov`, `samples_per_second` (default 60)
- `holds` (hold poses), `actions` (stages, sequences, variants), `loops` (authored loops, only on request)
- `godot_project` (from `pack.json`), `status` (one key for each phase in section 4), `log`

## 4. Phases (one Blender instance: specialists run ONE AT A TIME, never in parallel)
1. **Setup (you).** Run fps-setup: preconditions, intake (section 1 style), missing models (section 2), fps plan. Ask for reference images explicitly. Ask the IK mode for each item (CORRECT or DRIVEN) and which motions are runtime-procedural. Bootstrap fpslib, fix scale and orientation, save, back up.
2. **Rig (fps-rigger).** Arms, only if `arms_master.blend` has no `arms_rig`: fps-arms-armature → fps-arms-controls → fps-arms-skin → fps-scene-setup. Item: fps-item-rig → fps-item-link.
   Gates: show the user the parts plan before the item rig is built. Show a camera preview and a pose test after.
3. **Animate (fps-animator).** Hybrid (Rosen):
   - fps-poses builds the hold pose library. The user approves `pose_idle` through the camera before anything else.
   - fps-animate-actions makes short STAGE clips that start and end on poses (interruptible, with variants).
   - fps-animate-loops only when the user wants an authored loop.
   - fps-procedural (f/ζ/r passes, step-response plots) where it saves keying. Show every plot and preview.
   Gates for each clip: beat table approved → blocking previews approved → polish previews approved.
4. **Export + runtime (fps-exporter).** fps-validate, fps-export-godot, then the fps-godot-runtime setup steps (addon, IK nodes, FpRig, presets) in the pack's Godot project (`pack.json` `godot_project`). Keep the Performance monitors. A future performance-tracking skill reads them.
5. **Wrap-up (you).** File list, what to test in the engine, open issues. Update the fps plan.
6. **Process review (fps-process-reviewer).** After each item, or when a step was slow, ugly or fragile. It reads the run log and the feedback, compares them with the knowledge files, and proposes skill edits.

Keep the number of user gates (decision 2026-12-16: there are many open topics in fps-rig). Make each gate cheaper (section 5), not less frequent.

## 5. Efficiency rules
### Models per agent
The frontmatter of each agent file sets its default model. The `model` parameter of the Agent tool overrides it for one run.
| Agent | Default | Why |
|---|---|---|
| lead (main session) | the session model (Opus recommended) | The interview and the reviews decide the result. |
| fps-rig:fps-rigger | inherit | Rig errors (rolls, constraints, weights) show late and cost many rounds. |
| fps-rig:fps-animator | opus | Feel. A weaker model needs more gate rounds, so it does not save tokens. |
| fps-rig:fps-exporter | sonnet | Scripted export, fps-validate and file tests, which pass or fail. |
| fps-rig:fps-process-reviewer | inherit | It changes skills. Wrong edits cost every later run. |

### Gates: resume, do not restart
- At a gate the specialist stops and returns. After the verdict of the user, **resume the same agent** (SendMessage to its agent ID) with the verdict, the user's words and the next step. Do not start a new agent for the next gate of the same item.
- Start a fresh agent only when psx-pipeline lead section 3c rule C says so. Examples: the context is over about 200–250 k tokens, or the next work is a different kind. A fresh agent starts from `fps/handoff.md`. Name the handoff note in the brief.
- Each specialist writes `fps/handoff.md` at the end of each run.

### Other rules
1. **Small screenshots.** `look` and viewport screenshots with `max_size` 384–512 when you examine your own work. Use 768 or more only to judge fine detail. Gate previews for the user: through `FP_camera`, the beat frames only.
2. **Saved scripts.** Each specialist saves each Python script to `fps/scripts/` before it runs it. A fix is then an edit and a re-run.
3. **Local plan updates.** `psx_job` runs with local Python, not through Blender.
4. **Stage log.** Append one row for each specialist run to `<pack>/bench/stage_log.csv` with `<pack>/bench/log_run.py` (psx-pipeline lead section 3c). Stage names: `fps-setup`, `fps-rig`, `fps-animate`, `fps-export`, `fps-review`. Defects go to `<pack>/bench/issues.csv` with `log_issue.py`. The run log (`fps_runlog.jsonl`, `knowledge/runlog-schema.md`) keeps the user verdicts.
5. **Two tracks.** Godot runtime work for item N can run in parallel with Blender work for item N+1. They use different programs. psx-pipeline exporters never sync Godot while fps-exporter works there.

## 6. Delegation brief
Give each specialist:
- the absolute paths of the fps plan, the `.blend` file and the handoff note
- the item name and archetype
- exactly which skills and steps to run, and the gate to stop at
- the model, if it differs from the default
- "Return: what changed, validation output, preview image paths, open questions. Update the fps plan status. Write fps/handoff.md."

Relay the previews and questions to the user yourself. Specialists do not talk to the user. Run fps-validate after each phase. Never export with issues. Make a numbered backup before each phase.

## 7. Run log and knowledge
- Each specialist appends one line for each finished step to `fps/fps_runlog.jsonl` (`knowledge/runlog-schema.md`). You append the verdicts of the user at gates, in the user's words.
- `knowledge/sources/` has one file for each source video or talk. `knowledge/process-map.md` gives the technique of each step and its alternatives. When a step has problems, read the map before you improvise, and log the deviation.

## 8. Judgment
- The user judges feel. Always show renders through `FP_camera`. Never say that an animation "looks good" from numbers.
- Obey the archetype tables, but follow the references of the user when they disagree.
- If the pipeline cannot do something yet (cloth packaging, soft bodies), say so and propose the nearest rigid or engine-side method.
- Deferred (user, 2026-12-16): held items with FPS arms in the psx Gym (`FpRig` instead of the `PsxPlayer` E/Q pickup). Do not start this until the user asks.
