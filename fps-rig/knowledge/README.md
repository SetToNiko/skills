# fps-rig knowledge base

Everything the skills are built from, kept separate so the process can be reviewed and changed.

- `sources/` — one file per video / talk, as extracted (techniques, values, gotchas). Never edit
  the meaning of a source file; add a dated "Reviewer note" at the end if a technique proved wrong
  in practice.
- `process-map.md` — skill step → technique → source → alternatives → evidence that triggers a switch.
- `decisions.md` — append-only decision log (user decisions, review changes).
- `review-log.md` — findings from fps-process-review runs (what was measured, what changed).
- `runlog-schema.md` — format of the per-item `fps/fps_runlog.jsonl` that every agent appends to,
  and that the reviewer (and a future performance-tracking skill) reads.

Adding a new source: write `sources/<author>-<topic>.md` (link, scope line, notes), add its letter
to `process-map.md`, fill the "Alternatives" column where it applies, log the addition in
`decisions.md`.
