# Backlog of the contributor skill

Ideas of the user for later revision sessions. Do not apply an item without the approval of the user. At the start of a revision session, ask the user about each open item.

## Next (approved by the user)

- **Language conformity pass** (from the user, 2026-11-30). The user can ask for a pass that compares the project with each facet of its catalogs (ADR 0005). The user approved it as the pass after the catalog facets. Design it with the user one decision at a time. `scripts/check-rules.sh` already runs the `violation` rules on a whole project.

## Open

- **Measure the review list size** (2026-11-30). A review subagent checks a diff with known violations, with lists of different sizes of `review` rules. Count the misses. Use the result to check the limit of 25 `review` rules for each facet file.

## Done

- **Catalog facets** (2026-11-30). ADR 0005. One folder for each catalog with five facets, framework catalogs, `scripts/check-rules.sh`. Full facets for Kotlin, Android, and Compose.
