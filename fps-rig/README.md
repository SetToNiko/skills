# fps-rig — FPS arms + item rigging, animation and Godot 4.6 runtime (Claude Code plugin)

Turns low-poly first-person arms + items (firearms, melee, throwables, utility items, consumables)
into rigged, animated bundles for **Godot 4.6**, with a runtime layer for IK and procedural motion.
Sources (one file each in `knowledge/sources/`):
- David Stenfors — *Blender FPS Rigging & Animation* (24 videos; Unreal/Unity parts dropped)
- Lucky — Godot 4.6 inverse kinematics walkthrough
- t3ssel8r — *Giving Personality to Procedural Animations using Math* (second-order dynamics)
- David Rosen (Wolfire) — *An Indie Approach to Procedural Animation* (GDC)
Companion to the PSX asset plugin (items can come straight from it).

## Install
Put this folder at `~/.claude/skills/fps-rig/` (auto-loads as `fps-rig@skills-dir`), or
`claude --plugin-dir ~/path/fps-rig`. Keep it in git; bump `version` in `.claude-plugin/plugin.json`.
Start: load the `fps-rig` skill in a normal session (or `claude --agent fps-rig-director`).
Namespaced: `/fps-rig:fps-setup`, agents `fps-rig:fps-rigger` and so on.
Needs Blender 4.2+ with Blender MCP, Godot 4.6 for the runtime layer, and the **psx-pipeline** plugin:
the arms and the items are psx-pipeline assets in the same asset pack (fps-rig never models).

## Layout
- `SKILL.md` — the lead skill (interview, psx-pipeline handoff, files, phases, efficiency rules)
- `agents/` — `fps-rig-director` (thin main-agent wrapper of the lead skill) → `fps-rigger`, `fps-animator`, `fps-exporter`;
  `fps-process-reviewer` (QA: reviews and tweaks the skills from evidence)
- `skills/` (16):
  setup → arms-armature → arms-controls → arms-skin → scene-setup → item-rig → item-link →
  poses (hold library) → animate-actions (stages) (+ procedural, + optional animate-loops) → validate →
  export-godot → godot-runtime (+ mechanism: firearm parts by simulation); **process-review**
- `knowledge/` — `sources/` (one file per video/talk), `process-map.md` (step → technique → source →
  alternatives → switch triggers), `decisions.md`, `review-log.md`, `runlog-schema.md`
- `skills/fps-setup/scripts/fpslib.py` — Blender helpers, incl. `SOD` second-order dynamics,
  step-response plots, `sod_pass` / `lag_follow` / `recoil_pass`, IK target bones
- `skills/fps-godot-runtime/addon/fps_anim/` — Godot addon: `SecondOrderDynamics`, `FpPoseModifier3D`,
  `FpSocketModifier3D`, `FpRig` (holds, stage sequencer, impacts, IK, monitors), import script + event
  relay, `fp_presets.json` (shared with Blender), `FpMechanism` + `FpMechanismDef` (generic firearm mechanism
  solver, skill fps-mechanism) with `mechanisms/*.json` (glock19, revolver_da, pump_shotgun, smg_open_bolt) and
  headless `tests/`
- references: `conventions.md`, `archetypes.md`, `timing.md`

## Key decisions (full log: knowledge/decisions.md)
- Hybrid (Rosen): holds are single poses blended by springs; hand-on-item actions are short
  interruptible stage clips with random variants; one impact spring accents events; IK corrects.
- `weapon_socket` carries the item; item rig bone-parented to it; hands follow the item.
- IK mode C per item: CORRECT (baked clips + runtime IK keeps hands on `ik_grip_*`) or DRIVEN
  (only the item is animated, arms always IK-solved). Clip events `ik_L=off/on/<bone>` steer hands.
- Procedural sway / bob / landing / recoil / ADS via f-ζ-r second-order dynamics, stable under lag
  spikes (k2 clamp; pole-zero matching optional). Same maths and presets in Blender and Godot.
- Performance monitors (`fps_anim/...`) ready for the future performance-tracking skill.
- Blender 4.x Bone Collections; frame 1 start; 30 fps authoring; baked at 60 samples/s on export.

## Status
Blender + Godot code written against Blender 4.2–5.x and Godot 4.6 APIs; Python syntax-checked and
the SOD maths unit-tested, but **not yet run in live Blender/Godot**. Godot IK node settings are
configured in the inspector (exact 4.6 scripting API not relied on).
