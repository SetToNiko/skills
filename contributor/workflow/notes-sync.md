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

This section asks one question only. The remote and the push permission come at the end of the setup (section 1a).

1. If `~/.claude/contributor/` exists (notes of an older skill version), tell the user. Ask before you move its contents into `~/contributor-skill/`.
2. Ask the user one question: "Do you have a notes repo of this skill?"
   - **Yes, clone it:** the user gives the URL. Run `git clone <url> ~/contributor-skill`. If `sync.md` exists in the clone, the setup is done. Go to section 2.
   - **No, start local notes:** run `git init` in `~/contributor-skill/`.
3. Write `sync.md`:
   ```
   # Notes sync

   - **Remote:** none
   - **Push:** not set
   - **Approved by the user on:**
   ```
4. Write `.gitignore` with the line `test/worktrees/`. Make the first commit: `notes: set up the notes home`.

The notes repo belongs to the skill. The field "Commits" of a project does not apply to it.

## 1a. Remote and push permission

Do this section at the last step of the onboarding, and at a handoff when "Remote" is `none` or "Push" is `not set`.

1. If "Remote" is `none`, ask the user:
   - **Add a remote:** the user gives the URL of an empty **private** repo. Run `git remote add origin <url>`.
   - **Keep the notes on this machine:** "Remote" stays `none`. Do not ask again at the next onboarding. Ask again only at a handoff.
2. If a remote exists and "Push" is `not set`, ask the user:
   - **Push without asking:** the skill pushes after each save point (section 3).
   - **Ask before each push:** the skill asks before each push.
   - **The user pushes** (`user`): the skill commits the notes and never pushes them. At a save point and at a handoff, tell the user to push the notes repo.
3. Write the answers and the date into `sync.md`. Push the notes as "Push" permits.

## 2. Start of a session

Do these steps before `kit:scripts/project-key.sh`.

1. If "Remote" is not `none`, run `git -C ~/contributor-skill pull --ff-only`.
   - If the pull fails (no network, or the histories diverged), tell the user, and give the error. Ask: **Continue with the local notes**, or **Stop**. Do not merge or rebase the notes yourself.
2. After `project-key.sh`, read the line `Active on:` in `<notes>/INDEX.md`.
   - `none`, or the name of this machine (`hostname`): continue.
   - The name of a different machine: the other session did not hand off. Its last changes can be missing. Tell the user the machine and the date. Ask: **Continue here**, or **Stop**.
3. Write `Active on: <hostname>, <date>` into `INDEX.md`.
4. Start the pages server and the QA wait on `qa/events.log` (`kit:SKILL.md`, section 1, "Status page", "Pages server"). Give the user the 2 local addresses.

## 3. Save points

A save point commits the notes repo. Make a save point at these times:
- at the end of each step of the work loop (Propose, Plan, each implement step, Review, Close)
- after each decision of the user that you record in `decisions.md`
- at a handoff (section 4).

At a save point:
1. Read the results of the QA page and each `review.json` with `handled: false` (`kit:SKILL.md`, section 1, "QA page"). Then update the status page file (section "Status page").
2. Run `git -C ~/contributor-skill add -A`.
3. Commit with the message `<key>: <event>`, for example `owner-repo: step S2 done`.
4. If "Remote" is not `none`, push as "Push" permits. Read the field "Push" again before each push. It does not change during a session, but a summary of an earlier part of the session can drop it.
   - `auto`: push.
   - `ask`: ask the user, then push only on a yes.
   - `user`: do not push. The user pushes. At a handoff, give the user the push command.
   - `not set`: do not push. Section 1a asks for it at the end of the onboarding.

If nothing changed, do not commit.

## 4. Handoff

Do this section when the user stops the session. Also do it when the user tells you to move the session to a different machine ("pause", "handoff", "continue on my other machine").

1. Make sure that the notes give the next action. Before a plan exists, update the line `Session state:` in `INDEX.md`. From Plan to Close, add a log line to the plan. The line gives:
   - the next action, and the step of the plan that it belongs to
   - each open question or approval that waits for the user, with its links (for example the Figma frames of a mockup)
   - each decision that the user made after the last step of the plan, if the plan does not have it yet.
2. The code moves only through the project remote. Staged or uncommitted changes stay on this machine. Tell the user. If "Commits" is `contributor`, commit and push the feature branch. If "Commits" is `maintainer`, give the user the commit message and the push advice (`kit:SKILL.md`, section 1). Do not include local changes that are not part of the plan (for example a local hook or a local config change). Tell the user that they stay on this machine.
3. The skill moves only through its own remote. Run `git -C <kit> status --short`. If the skill has changes (for example a rule of the user that you added to `SKILL.md`, or a new catalog), tell the user. Commit and push them only when the user asks for it (`kit:SKILL.md`, section 1, "Skill repo").
4. List the state that stays on this machine and that the notes do not hold. Write it into the plan log line of step 1, and tell the user. Examples:
   - a local database or app data that the plan changed (for example a reset test database and its backup)
   - a worktree, and files in the scratchpad
   - a machine-specific command (for example a `nix-shell` line that the build needs). Write it into `tools.md` if it is not there.
5. Write `Active on: none` into `INDEX.md`.
6. If "Remote" is `none` or "Push" is `not set`, do section 1a. A move to another machine needs a remote.
7. Make a save point with the event `handoff`. Push it only as "Push" permits (section 3).
8. Tell the user how to continue on the other machine, in this order:
   - the push commands of this machine: project branch, and notes repo (if "Push" is `user`). Also the skill repo, if it has changes that the user did not ask you to push.
   - the first time on the other machine: `git clone <notes remote> ~/contributor-skill`, and clone or pull the skill repo
   - after that: pull the feature branch, then start `/contributor` in the project. The session pulls the notes and continues at the next action of step 1.

## 5. Paths that change between machines

The field "Worktree" of the plan has an absolute path (`kit:templates/plan.md`). The project can be in a different folder on a different machine.

At the start of a return session, if the "Worktree" folder of the active plan does not exist:
- "Location" is `checkout`: write the project root of `project-key.sh` into "Worktree".
- "Location" is `worktree`: get the feature branch from the remote (`git fetch`). Make the worktree again with `git worktree add <new path> <feature branch>`, at the path of `kit:workflow/05-implement.md`, section 1a. Write the new path into "Worktree".

Add a log line to the plan: `moved to <hostname>, Worktree is now <path>`.

## 6. Claude memory does not sync

Claude Code keeps its memory on each machine. The memory does not move with the notes home. Thus, write each rule of the user into the notes (`decisions.md`, `commits.md`, or the language file), also when you save it in memory.
