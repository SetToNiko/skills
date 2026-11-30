# Drift check

Back to `kit:SKILL.md`, section 4.

The notes can be old. Other people can commit after your last session. Do this check at the start of each return session.

First, compare with the remote. Run `git ls-remote origin <current branch>`. If the remote tip is not `git rev-parse HEAD`, tell the user. Ask:
- **Pull first:** the user pulls, or approves that you run `git pull --ff-only`. Then continue.
- **Continue with the local state:** the check covers only the local commits.

If the branch has no remote, continue.

1. Get the commit of the field "Checked at commit" in `<notes>/details.md`. Call it `<last>`.
2. If `<last>` is the same as `git rev-parse HEAD`, the notes are current. Do step 6 only.
3. If `<last>` is not in the history (`git merge-base --is-ancestor <last> HEAD` fails), tell the user, and ask if you do a full exploration again (`kit:workflow/00-onboard-contribute.md`, section 2).
4. Get the changes:
   - `git log --format='%h %s' <last>..HEAD`
   - `git diff --stat <last>..HEAD`
   - `git diff <last>..HEAD --` with the manifests, build files, and configs of the formatter, linter, commits, and CI.
   - The file extensions that are new since `<last>`.
5. Find the relevant changes:
   - **A new language:** do `kit:workflow/catalog-import.md` if necessary, then `kit:workflow/feature-walkthrough.md` for that language.
   - **New intermediate or advanced features** in an existing language: look in the changed source files with the detection hints of the catalog. Do `kit:workflow/feature-walkthrough.md` for these features only.
   - **A changed config, command, or convention:** update the note that it changes.
   - **A changed structure** (new modules, moved folders): update `architecture.md`.
   If you found relevant changes, give the user a summary of 5 lines or fewer, then update the notes. If not, say nothing about the drift check.
6. Check the connectors in `tools.md`. If a recorded connector is not available in this session, tell the user, and recommend that the user add it again. For each connector with the status "Not checked", do the access check of `kit:workflow/tools-check.md`, section 2.
7. Write `git rev-parse HEAD` into the field "Checked at commit".
