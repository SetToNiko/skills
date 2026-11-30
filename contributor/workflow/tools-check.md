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

For each connector, give its type to the user: a claude.ai connector (tool names `mcp__claude_ai_<name>__*`), or a Claude Code plugin or MCP server (`mcp__plugin_<name>__*` or `mcp__<name>__*`). A server that has only an `authenticate` tool is installed, but it is not logged in.

For each matched connector, make one read-only call that reaches the project or the site of the signal. Example for Jira: list the accessible sites, then search one issue of the project. If the call fails, or the connector cannot reach the site, handle the connector as not connected. Tell the user the site that the connector reaches and the site of the signal.

If the tracker is connected, search it one time for the rules of the team: a text search for "Definition of Done" (Jira: JQL `text ~ "Definition of Done"`). Copy each rule that you find, with its source issue, into the section "Definition of Done" of `details.md`. If you find none, write "none found".

Ask the user if you can change the status of the issues: never, with a question each time, or for the issues of one assignee. Record the answer in `tools.md`, field "Status changes".

For the git host, check its CLI: `gh auth status` for GitHub, `glab auth status` for GitLab. If the CLI is missing or not logged in, handle it as not connected. Then the user opens the pull requests.

If you found a design signal, ask the user which file is the design source of the screens. Then ask what to do when the code makes a screen look different from the design:
- **Code only:** the design does not change. You tell the user about the difference.
- **Update the design too:** you update the design in the same step.

Record the answers in `tools.md`, section "Design source".

## 3. Ask about the gaps

Ask only the questions that the signals and the connected tools do not answer:
- If you do not know the task tracker, ask the user: GitHub Issues, Jira, Linear, other, or none.
- If the tracker has no connected connector, recommend that the user add the Claude plugin or connector for it before you continue.
- For each other tool with a signal and no connected connector, recommend that the user add its connector before you continue. Give the signal that you found.

There are two ways to connect a tool. Give both to the user:
- **Claude Code plugin or MCP server:** start its `authenticate` tool in this session. Give the user the login URL. The tools become available after the login.
- **claude.ai connector:** the user adds it in claude.ai. This session sees it only after a restart.

Record the state in `tools.md` before a restart. If the access check cannot run in this session, record "Not checked".

## 4. Record

Write `tools.md`: the tracker, its project or board, the design source, each tool with its signal and its connector, and the status of each recommendation. If the project has no tracker, issues go to `<notes>/issues.md`. Add `tools.md` (and `issues.md`, if you created it) to `INDEX.md`.
