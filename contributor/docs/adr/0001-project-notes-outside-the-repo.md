# Project notes live outside the project repo

The contributor stores its project notes at `~/.claude/contributor/projects/<project>/`, not in the project repo. The repo stays clean: the notes never show up in `git status`, in the project's history, or in the project's `.gitignore`. This matters most when the user does not own the repo. The cost: the notes are not shared with other maintainers and do not travel with a clone.

## Considered Options

- A `.contributor/` folder in the repo, hidden from git through `.git/info/exclude`: easy to see, but it is clutter in the working tree.
- Committed notes in the repo (for example `docs/contributing/`): every maintainer can see them, but they intrude on projects the user does not own.

The folder changed to `~/contributor-skill/` in ADR 0003. The notes still stay outside the project repo.
