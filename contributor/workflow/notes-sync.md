# Notes sync

Back to `kit:SKILL.md`, section 1, "Notes sync".

The notes of all projects are in one folder: `~/contributor-skill/` (the **notes home**). The user can sync the notes home with a private git repo. Then a session can stop on one machine and continue on a different machine.

The notes home has this layout:

| Path | Contents |
|---|---|
| `sync.md` | The sync settings: "Remote" and "Push" |
| `projects/<key>/` | The notes of one project |
| `defaults/` | The global defaults of each language |
| `test/` | The test sandbox (`kit:workflow/test-mode.md`) |
| `.gitignore` | `test/worktrees/` |

## 1. Setup

Do this section when `~/contributor-skill/sync.md` does not exist.

1. If `~/.claude/contributor/` exists (notes of an older skill version), tell the user. Ask before you move its contents into `~/contributor-skill/`.
2. Ask the user how to sync the notes:
   - **Clone my notes repo:** the user gives the URL. Run `git clone <url> ~/contributor-skill`. If `sync.md` exists in the clone, the setup is done. Go to section 2.
   - **Use a new empty repo:** the user gives the URL of an empty **private** repo. Run `git init` in `~/contributor-skill/`, then `git remote add origin <url>`.
   - **No sync:** the notes stay on this machine. Write "Remote: none".
3. Ask the user if the skill can push the notes repo:
   - **Push without asking:** the skill pushes after each save point (section 3).
   - **Ask before each push:** the skill asks before each push.
4. Write `sync.md`:
   ```
   # Notes sync

   - **Remote:** <url, or none>
   - **Push:** skill | ask
   - **Approved by the user on:** <date>
   ```
5. Write `.gitignore` with the line `test/worktrees/`. Make the first commit: `notes: set up the notes sync`. Push it as "Push" permits.

The notes repo belongs to the skill. The field "Commits" of a project does not apply to it.

## 2. Start of a session

Do these steps before `kit:scripts/project-key.sh`.

1. If "Remote" is not `none`, run `git -C ~/contributor-skill pull --ff-only`.
   - If the pull fails (no network, or the histories diverged), tell the user, and give the error. Ask: **Continue with the local notes**, or **Stop**. Do not merge or rebase the notes yourself.
2. After `project-key.sh`, read the line `Active on:` in `<notes>/INDEX.md`.
   - `none`, or the name of this machine (`hostname`): continue.
   - The name of a different machine: the other session did not hand off. Its last changes can be missing. Tell the user the machine and the date. Ask: **Continue here**, or **Stop**.
3. Write `Active on: <hostname>, <date>` into `INDEX.md`.

## 3. Save points

A save point commits the notes repo. Make a save point at these times:
- at the end of each step of the work loop (Propose, Plan, each implement step, Review, Close)
- after each decision of the user that you record in `decisions.md`
- at a handoff (section 4).

At a save point:
1. Run `git -C ~/contributor-skill add -A`.
2. Commit with the message `<key>: <event>`, for example `owner-repo: step S2 done`.
3. If "Remote" is not `none`, push as "Push" permits.

If nothing changed, do not commit.

## 4. Handoff

Do this section when the user stops the session. Also do it when the user tells you to move the session to a different machine ("pause", "handoff", "continue on my other machine").

1. Make sure that the notes give the next action. Before a plan exists, update the line `Session state:` in `INDEX.md`. From Plan to Close, add a log line to the plan.
2. The code moves only through the project remote. Staged or uncommitted changes stay on this machine. Tell the user. If "Commits" is `contributor`, commit and push the feature branch. If "Commits" is `maintainer`, give the user the commit message and the push advice (`kit:SKILL.md`, section 1).
3. Write `Active on: none` into `INDEX.md`.
4. Make a save point with the event `handoff`. Push it. If "Push" is `ask`, ask now.
5. Tell the user how to continue on the other machine:
   - the first time: `git clone <remote> ~/contributor-skill`
   - after that: start `/contributor` in the project. The session pulls the notes.

## 5. Paths that change between machines

The field "Worktree" of the plan has an absolute path (`kit:templates/plan.md`). The project can be in a different folder on a different machine.

At the start of a return session, if the "Worktree" folder of the active plan does not exist:
- "Location" is `checkout`: write the project root of `project-key.sh` into "Worktree".
- "Location" is `worktree`: get the feature branch from the remote (`git fetch`). Make the worktree again with `git worktree add <new path> <feature branch>`, at the path of `kit:workflow/05-implement.md`, section 1a. Write the new path into "Worktree".

Add a log line to the plan: `moved to <hostname>, Worktree is now <path>`.

## 6. Claude memory does not sync

Claude Code keeps its memory on each machine. The memory does not move with the notes home. Thus, write each rule of the user into the notes (`decisions.md`, `commits.md`, or the language file), also when you save it in memory.
