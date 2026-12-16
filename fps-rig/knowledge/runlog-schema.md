# Run log — `fps_runlog.jsonl` (one per item, `<item asset dir>/fps/`)

Every agent appends one JSON object per finished skill step. It is the evidence the process
reviewer uses, and the input for the future performance-tracking skill. Append with a plain file
write (one line, no pretty-printing).

```json
{"ts": "2026-12-16T14:02:00-05:00", "agent": "fps-animator", "skill": "fps-animate-actions",
 "step": "reload_mag_in stage: blocking", "item": "pistol", "archetype": "pistol",
 "process_map_row": 10, "technique": "baked stage clip",
 "duration_min": 18, "tool_calls": 23, "iterations": 3, "user_reviews": 1,
 "user_verdict": "approved|changes|rejected", "user_notes": "mag pops at join",
 "issues": ["pop at stage join frame 1"], "validate_issues": 0,
 "runtime": {"rig_us": null, "socket_modifier_us": null},
 "suggestion": "maybe spring-blend join instead of matching poses exactly"}
```

Fields:
- `process_map_row` — the row in `process-map.md` this step implements (lets the reviewer group).
- `iterations` — preview → feedback → fix cycles. High counts = inefficient step.
- `user_verdict` / `user_notes` — copy the user's words; the reviewer weighs these most.
- `runtime` — fill when Godot monitors were read (`fps_anim/<bundle>/rig_us`, `socket_modifier_us`).
- `suggestion` — the agent's own idea for improving the step (optional, never acted on directly).
