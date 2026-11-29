# Tracker and tools check

Back to the onboarding file that sent you here.

Do this check one time, at onboarding. It writes `<notes>/tools.md` from `kit:templates/tools.md`. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

## 1. Find the signals

Look for these signals in the project and in the summary of the explorer:
- **Task tracker:** issue keys in commits or branch names (for example `PM-15` for Jira or Linear). `#123` references and a `.github/` folder (GitHub Issues). Links to `atlassian.net`, `linear.app`, `github.com/.../issues`, or `gitlab`.
- **Design:** links to `figma.com`, Figma exports in the repo.
- **Diagrams and docs:** links to Lucid, Confluence, Notion, or Google Docs.
- **Git host:** the host of the remote URL (GitHub, GitLab, other).
- **Other tools:** the services in CI configs, and in the docs.

## 2. Check the connected tools

List the MCP servers, connectors, and plugins that this session has (their tool names start with `mcp__<server>__`). For each signal, find the connector that matches it, if the session has one.

For each matched connector, make one read-only call that reaches the project or the site of the signal. Example for Jira: list the accessible sites, then search one issue of the project. If the call fails, or the connector cannot reach the site, handle the connector as not connected. Tell the user the site that the connector reaches and the site of the signal.

For the git host, check its CLI: `gh auth status` for GitHub, `glab auth status` for GitLab. If the CLI is missing or not logged in, handle it as not connected. Then the user opens the pull requests.

## 3. Ask about the gaps

Ask only the questions that the signals and the connected tools do not answer:
- If you do not know the task tracker, ask the user: GitHub Issues, Jira, Linear, other, or none.
- If the tracker has no connected connector, recommend that the user add the Claude plugin or connector for it before you continue.
- For each other tool with a signal and no connected connector, recommend that the user add its connector before you continue. Give the signal that you found.

If the user adds a connector, the user can need to restart the session. Record the state in `tools.md` before the restart.

## 4. Record

Write `tools.md`: the tracker, its project or board, each tool with its signal and its connector, and the status of each recommendation. If the project has no tracker, issues go to `<notes>/issues.md`. Add `tools.md` (and `issues.md`, if you created it) to `INDEX.md`.
