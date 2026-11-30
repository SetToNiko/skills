# The notes home is a git repo that the user can sync

The notes of all projects, the global defaults, and the test sandbox are in one folder: `~/contributor-skill/`. The user can push this folder to a private git repo. A session can then stop on one machine and continue on a different machine. The skill pulls at the start of each session, commits at each save point, and pushes when `sync.md` permits it. A line `Active on:` in the `INDEX.md` of each project shows which machine has the active session.

This decision changes the folder of ADR 0001 from `~/.claude/contributor/` to `~/contributor-skill/`. The notes still stay outside the project repo.

## Considered Options

- A branch for the notes in the project repo: the teammates and the owner of the repo would get the notes. This is a problem when the user does not own the repo.
- A cloud drive or a file sync tool: no history, and no clear error when two machines change the same file.
- Keep `~/.claude/contributor/` and make it a git repo: that folder is in the config folder of Claude Code. A user does not expect a repo there. The user selected a folder in the home folder.

## Consequences

- Claude memory does not sync. The skill writes each rule of the user into the notes.
- The field "Worktree" of a plan has an absolute path. On a different machine, the skill finds the path again (`kit:workflow/notes-sync.md`, section 5).
- Staged and uncommitted code does not move with the notes. At a handoff, the code goes through the project remote.
