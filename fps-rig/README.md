# FPS Rig & Animation pack (Claude Code + Blender MCP)

Turns low-poly first-person arms + items (firearms, melee, throwables, utility items, consumables)
into rigged, animated bundles for **Godot** and **Unity**. Workflow extracted from David Stenfors'
*Blender FPS Rigging & Animation* (YouTube playlist, 24 videos used; Unreal part skipped) and extended
after a limitations pass. Companion to the PSX asset pack (items can come straight from it).

## Install (self-contained plugin)
Put this folder at `~/.claude/skills/fps-rig/` — Claude Code auto-loads a plugin kept in the skills
directory (as `fps-rig@skills-dir`). Or load it per session with `claude --plugin-dir ~/path/fps-rig`.
Update it in place (git repo recommended) and bump `version` in `.claude-plugin/plugin.json`.
Plugin skills/agents are namespaced: `/fps-rig:fps-setup`, agent `fps-rig:fps-rig-director`.
 Requires Blender 4.2+ with the
Blender MCP add-on connected to Claude Code (tools `execute_blender_code`, `get_scene_info`,
`get_object_info`, `get_viewport_screenshot`).

Start with the orchestrator as the main agent so it can delegate:
```
claude --agent fps-rig-director
```

## Layout
- `agents/` — `fps-rig-director` (orchestrator) → `fps-rigger`, `fps-animator`, `fps-exporter`
- `skills/` (13):
  setup → arms-armature → arms-controls → arms-skin → scene-setup → item-rig → item-link →
  poses → animate-loops → animate-actions → validate → export-godot / export-unity
- `skills/fps-setup/scripts/fpslib.py` — shared Blender helpers (bootstrapped as a module once per session)
- `skills/fps-setup/references/conventions.md` — names, axes, clip/action pairing (read first)
- `skills/fps-item-rig/references/archetypes.md` — parts, hand targets, clips, events per item type
- `skills/fps-animate-actions/references/timing.md` — frame/beat starting points
- `skills/fps-export-*/engine/` — Godot import script + signal relay; Unity AssetPostprocessor + event receiver
- `docs/source-notes/` — per-video notes and the decisions made in chat

## Key decisions vs. the course
- `weapon_socket` deform bone carries the item; item rig is bone-parented to it; hands follow the
  item via switchable Child Of targets (no-pop switch helper). Handles throws, hand-offs, left-hand items.
- `prop_L/prop_R` bones + `evt:*` markers → events manifest → engine Call Method tracks / AnimationEvents.
- Blender 4.x Bone Collections; frame 1 start; 30 fps authoring; export stretched + baked at 60 samples/s.
- One .blend per item bundle; arms from a master file.
- Godot: one .glb per item, one AnimationPlayer drives arms + item. Unity: `SK_FP_<item>.fbx` +
  `SK_FP_<item>@<clip>.fbx`, one Animator drives both.

## Status
Written against Blender 4.2–5.x Python API and **not yet run in a live Blender session**. Expect a
shakedown pass: run the pistol path end to end first and fix what breaks.
