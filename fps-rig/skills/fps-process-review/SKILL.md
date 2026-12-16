---
name: fps-process-review
description: Review and improve the fps-rig plugin's own process from evidence — run logs, user feedback, validation output and Godot performance monitors — by comparing each step against the per-video knowledge files and their alternatives, then proposing and (after approval) applying small skill edits with a decision-log entry. Use after a production run, when a step felt slow/ugly/fragile, or when the user asks for a QA or process review.
---

# fps-process-review — QA of the pipeline itself

The plugin's skills are a *chosen* combination of four sources (Stenfors course, Lucky's Godot IK,
t3ssel8r's second-order dynamics, Rosen's procedural talk). This skill keeps that choice honest.
Plugin root = the folder that contains `.claude-plugin/plugin.json`.

## Inputs (read all that exist)
1. `<item asset dir>/fps/fps_runlog.jsonl` — per-step evidence (`knowledge/runlog-schema.md`).
2. `<item asset dir>/fps/plan.json` — what was asked for, IK mode, baked-vs-runtime split, decision log. Also `<pack>/bench/stage_log.csv` (tokens per stage) and `issues.csv`.
3. The user's feedback in this conversation (quote it).
4. Latest `F.validate(...)` output and any Godot monitor readings the user pasted
   (`fps_anim/<bundle>/rig_us`, `socket_modifier_us`, `sod_updates_total`).
5. `knowledge/process-map.md`, `knowledge/decisions.md`, `knowledge/review-log.md`.

## Procedure
1. **Group evidence by process-map row.** For each row compute: runs, mean iterations, mean
   duration, rejections, recurring issues/notes.
2. **Flag rows** that meet any trigger:
   - iterations ≥ 3 on average, or any `rejected` verdict;
   - the same issue text in ≥ 2 runs;
   - the row's "Switch when" condition is observed;
   - runtime cost above the user's budget (ask for one if none is set; default 300 µs per bundle);
   - a validate issue that recurs after being "fixed".
3. **Diagnose from the sources, not from memory.** Re-read the relevant `knowledge/sources/*.md`
   sections for the current technique AND each alternative. State what the evidence says and which
   source behaviour explains it.
4. **Propose the smallest change** per flagged row: a parameter/preset change, a reordered step, a
   switch to the alternative technique for that archetype only, or a new check in fps-validate.
   Write it as an exact edit (file, old text → new text). Note the expected effect and how the next
   run will show whether it worked.
5. **Ask the user** to approve each change (one message, numbered). Never edit skills without approval.
   Never rewrite a `knowledge/sources/` file's content; add a dated "Reviewer note" line instead.
6. **Apply approved changes**, then:
   - append a dated entry to `knowledge/decisions.md` (decision, reason, evidence, row);
   - append the review to `knowledge/review-log.md` (inputs read, findings table, changes, verdicts);
   - update the row in `knowledge/process-map.md` if the current technique changed;
   - bump `.claude-plugin/plugin.json` version (patch for presets/wording, minor for technique switches).
7. Report: findings table (row | evidence | change | status) and what to watch on the next run.

## Guardrails
- One technique switch per row per review; give it a run before judging again.
- Keep course-derived numbers marked (C) unless evidence contradicts them; then mark the new value
  with the review date.
- Performance findings: record numbers, don't optimise speculatively — the future performance skill
  owns deep profiling; this skill only decides process changes.
- If evidence is thin (< 2 runs for a row), say so and recommend what to log next time instead of
  changing anything.
