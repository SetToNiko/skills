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
