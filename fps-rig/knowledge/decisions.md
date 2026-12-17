# Decision log

Append-only. Each entry: date, decision, reason, source (user / review / video). The process
reviewer (fps-process-review) adds entries when a skill changes; never delete — supersede.

## 2026-11-30 — v0.1 (course extraction)
### User decisions (chat)
- Output targets: Godot + Unity. Export skill bakes constraints (IK, finger chain, Child Of to gun_rig) with visual keying on a COPY, exports deform bones only.
- Mag variants: one reload drives all variants. Animate the `mag` bone; export mag mesh separately; every variant's origin at the seat point; engine attaches variant mesh to mag bone (Godot BoneAttachment3D / Unity child of bone). Optional per-variant `mag_grip` empty for engine-side hand IK correction. Separate reloads only for very different grips (drum/extended) or handling.
- After all videos: do a LIMITATIONS PASS (what breaks when using the skills for a variety of animations/weapons) before finalizing.

### Limitations pass — decisions
- v1 archetypes: firearms (all kinds), melee, throwables, utility items, CONSUMABLES (chip bags, bottles, soda cans, canned food, chocolate/granola bars).
- Architecture: weapon_socket deform bone in arms rig carries item motion; item attaches to socket in engine; hands follow item via switchable targets (+snap tool); prop_L/prop_R bones; events manifest for show/hide.
- Arms: low-poly only (used with the PSX asset skill/agent — items will often come from that pipeline). Rigid assignment; works for segmented or continuous low-poly (joint rings split by bone).
- Targets: Blender 4.x (Bone Collections), Godot (.glb, single AnimationPlayer driving both rigs, -loop suffix) + Unity (FBX, Generic, scale at export, no compression). Frame start 1, 30 fps.
- Animation feel: agent blocks + renders FP-camera previews; user reviews.

## 2026-12-01 — packaging
- Plugin format (`.claude-plugin/plugin.json`), lives at `~/.claude/skills/fps-rig/`. (user)
- Default export sampling 60 samples/s, authored at 30 fps. (user Q&A on high-fps games)

## 2026-12-16 — v0.2 (IK + procedural)
- Godot 4.6 is the ONLY engine target; Unity export removed. (user)
- Runtime IK mode C per item: CORRECT (baked + IK correction) or DRIVEN (item-only animation). (user)
- Second-order dynamics (f, zeta, r) shared between Blender and Godot via fp_presets.json. (t3ssel8r)
- Performance monitors kept for a future performance-tracking skill. (user)

## 2026-12-16 — v0.3 (hybrid, Rosen comparison)
- Hybrid: baked clips only for hand-on-item choreography, split into interruptible STAGES; holds
  (idle, ADS, sprint, crouch, low-ready) become single POSES blended by springs at runtime; impact
  spring fed by events; IK = correction layer (DRIVEN for prototyping); per-bone softness via
  SpringBoneSimulator3D. (user chose hybrid after comparison with Rosen talk)
- Every video kept as its own knowledge file; a process-review / QA agent may tweak skills from
  evidence, recording each change here. (user)

## 2026-12-16 — v0.4 (psx-pipeline integration, process from psx-pipeline)
- fps-rig and psx-pipeline serve the same game. The arms and the items are psx-pipeline assets in the same asset pack. fps-rig never models: the lead loads the psx-pipeline skill in the same session for a missing model. (user)
- psx-pipeline models the FPS arms (class `arms`). The first-person and the third-person models stay consistent: one model, same proportions, joint cuts, texture and palette. (user)
- The lead is a skill (`fps-rig`, main session), as in psx-pipeline. `fps-rig-director` is a thin wrapper. (user, after the process comparison)
- Interview style: psx-pipeline style, one question per message with a recommended answer. (user)
- The fps plan `<item asset dir>/fps/plan.json` (psx_job) replaces `fps_brief.md`. All fps files live in `<asset dir>/fps/`. (user, after the process comparison)
- Efficiency rules from psx-pipeline: model per agent, resume at gates, handoff notes, small screenshots, saved scripts, the pack stage log. (user, after the process comparison)
- Keep the number of user gates: there are many open topics in fps-rig. Make gates cheaper by resuming the agent. (user)
- Deferred: held items with FPS arms in the psx Gym. Start only after the pipeline has matured. (user)
- Provision for a future glove and clothing system: the arms are built in layers (skin, garment layers, gloves, accessories) on one rig with the same joint cuts; garments are shells at a fixed clearance; covered skin is hidden by zone, not deleted; gloves replace the hand zone. Rig and skin every layer to the same bones (psx-pipeline:setup section 4c). (user)
- 2026-12-16: Added `fps-animate-actions/references/REQUIRED-pistol-reload-poses.md` (renamed from pistol-reload.md) with 10 reference frames (pose rules and stage key poses for pistol reloads). Reference only; frames are third-party game captures, keep this repo private. (user)
- 2026-12-16: The pistol reload reference is REQUIRED reading for every pistol clip (SKILL.md, step 1, and fps-animator). The F5 hand clips were blocked before it existed and must be re-blocked against it. (user)
