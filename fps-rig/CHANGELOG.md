# Changelog

## 0.4.0 — 2026-12-16
### Added
- Lead skill `SKILL.md` (skill `fps-rig`, runs in the main session), with the content of the director agent plus: the psx-pipeline interview style, the psx-pipeline handoff (models come from psx-pipeline assets; the lead loads the psx-pipeline skill for a missing model), the file layout in `<asset dir>/fps/`, the fps plan, efficiency rules (model per agent, resume at gates, handoff notes, small screenshots, saved scripts, pack stage log, two tracks) and the deferred Gym integration.
- Agents: `model` defaults (rigger inherit, animator opus, exporter sonnet, process reviewer inherit), a "Working efficiently" section and a handoff note `fps/handoff.md` after each run.
- `knowledge/decisions.md`: the v0.4 decisions.
### Changed
- `fps-rig-director` is a thin wrapper that loads the `fps-rig` skill.
- `fps-setup`: preconditions (Blender MCP, psx-pipeline, asset pack); intake one question per message; models appended from the psx `.blend` files; orientation fixed in the fps file only; files in `<asset dir>/fps/`.
- The fps plan `<item asset dir>/fps/plan.json` (read and written with psx_job) replaces `fps_brief.md` in every skill and agent. The run log moves to `<item asset dir>/fps/fps_runlog.jsonl`.
- `arms_master.blend` lives in `<arms asset dir>/fps/`.
### Fixed
- `fps-setup` named a `psx-asset-artist` agent that does not exist.

## 0.3.0 and earlier
See `knowledge/decisions.md`.
