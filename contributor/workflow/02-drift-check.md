# Drift check

Back to `kit:SKILL.md`, section 4. `kit:workflow/04-plan.md`, section 7 also uses steps 4 to 7.

The notes can be old. Other people can commit after your last session. Do this check at the start of each return session.

**The base branch.** The check compares the notes with the base branch, not with the current branch.
- `<base>`: the field "Base branch" of the plan with the status `active` or `review`. If there is no such plan, the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||'`.
- Run `git fetch origin <base>`. `<tip>` is `git rev-parse origin/<base>`. If the repository has no remote, `<tip>` is `git rev-parse <base>`.

First, compare the current branch with the remote. Run `git ls-remote origin <current branch>`. If the remote tip is not `git rev-parse HEAD`, tell the user. Ask:
- **Pull first:** the user pulls, or approves that you run `git pull --ff-only`. Then continue.
- **Continue with the local state:** the work folder stays as it is.

If the branch has no remote, continue.

1. Get the commit of the field "Checked at commit" in `<notes>/details.md`. Call it `<last>`.
2. If `<last>` is the same as `<tip>`, the notes are current. Do step 6 only.
3. If `<last>` is not in the history (`git merge-base --is-ancestor <last> <tip>` fails), tell the user, and ask if you do a full exploration again (`kit:workflow/00-onboard-contribute.md`, sections 1 and 2).
4. Get the changes:
   - `git log --format='%h %an %s' <last>..<tip>`
   - `git diff --stat <last>..<tip>`
   - `git diff <last>..<tip> --` with the manifests, build files, and configs of the formatter, linter, commits, and CI.
   - The file extensions that are new since `<last>`.

   The commits of a plan with the status `active` or `review` are not drift. If its feature branch exists, add `--not <feature branch>` to the `git log` command. Leave the changes of the plan out of steps 5 and 7. Close updates the notes for them (`kit:workflow/07-close.md`).
5. Find the relevant changes:
   - **A new language, or a new framework in the manifests:** do `kit:workflow/catalog-import.md`, then `kit:workflow/feature-walkthrough.md` for that catalog. Add it to `details.md`, section "Languages and frameworks".
   - **A new version of a language or a framework in the manifests:** do `kit:workflow/catalog-import.md`, section 4. A minor version updates the catalog. A major version asks the user.
   - **New intermediate or advanced features** in an existing language: look in the changed source files with the detection hints of the catalog. Look only in the code of the user (`details.md`, field "Authors of the user"). Do `kit:workflow/feature-walkthrough.md` for these features only. For the features in code of other people, write one line in `architecture.md` as a fact. Do not ask the user to approve them (`kit:SKILL.md`, section 1, "Code of other people").
   - **A changed config, command, or convention:** update the note that it changes.
   - **A changed structure** (new modules, moved folders): update `architecture.md`.
   If you found relevant changes, give the user a summary of 5 lines or fewer, then update the notes. If not, say nothing about the drift check.
6. Check the connectors in `tools.md`. If a recorded connector is not available in this session, tell the user, and recommend that the user add it again. For each connector with the status "Not checked", do the access check of `kit:workflow/tools-check.md`, section 2.
7. Write `<tip>` into the field "Checked at commit". If a plan has the status `review`, do not do this step. Close writes the field after it updates the notes for the plan.
