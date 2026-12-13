# Tracker and tools check

Back to the onboarding file that sent you here.

Do this check one time, at onboarding. It writes `<notes>/tools.md` from `kit:templates/tools.md`. Sections 1 and 2 are part of the discovery: they ask no question. Section 3 asks the questions, later in the onboarding. In setup, do not mark an option as "(Recommended)" (`kit:SKILL.md`, section 1).

An issue tracker with an MCP connector is strongly recommended. With it, the skill reads the issues and the Definition of Done, proposes work from the issues, and updates the issue status. Without it, these steps depend on the user.

## 1. Find the signals

Look for these signals in the project and in the summary of the explorer:
- **Task tracker:** issue keys in commits or branch names (for example `PM-15` for Jira or Linear). `#123` references and a `.github/` folder (GitHub Issues). Links to `atlassian.net`, `linear.app`, `github.com/.../issues`, or `gitlab`.
- **Design:** links to `figma.com`, Figma exports in the repo.
- **Diagrams and docs:** links to Lucid, Confluence, Notion, or Google Docs.
- **Git host:** the host of the remote URL (GitHub, GitLab, other).
- **Other tools:** the services in CI configs, and in the docs.

## 2. Check the connected tools

Do not ask a question in this section. Keep each gap for the summary of the onboarding.

1. List the MCP servers, connectors, and plugins that this session has (their tool names start with `mcp__<server>__`). For each signal, find the connector that matches it, if the session has one.
2. For each connector, record its type: a claude.ai connector (tool names `mcp__claude_ai_<name>__*`), or a Claude Code plugin or MCP server (`mcp__plugin_<name>__*` or `mcp__<name>__*`). A server that has only an `authenticate` tool is installed, but it is not logged in.
3. For each matched connector, make one read-only call that reaches the project or the site of the signal. Example for Jira: list the accessible sites, then search one issue of the project. If the call fails, or the connector cannot reach the site, record the connector as not connected. Record the site that the connector reaches and the site of the signal.
4. If the tracker is connected, search it one time for the rules of the team: a text search for "Definition of Done" (Jira: JQL `text ~ "Definition of Done"`). Copy each rule that you find, with its source issue, into the section "Definition of Done" of `details.md`. If you find none, write "none found". This step owns the section. If the explorer still runs, keep the rules, and write them after it is done.
5. For the git host, check its CLI: `gh auth status` for GitHub, `glab auth status` for GitLab. If the CLI is missing or not logged in, record it as not connected. Then the user opens the pull requests.
6. If you found a design signal, record the tool and the file in `tools.md`, section "Design source". Leave the field "Sync" empty. Implement asks it at the first visual change (`kit:workflow/05-implement.md`, section 2). If the project gives no design file, or two or more, write a "Not clear:" item. When the user gives the file in the summary, do the read-only call of step 3 for it.
7. Write `tools.md` with the facts of sections 1 and 2. Add it to `INDEX.md` after the explorer is done.

## 3. Questions

Do this section in the decisions part of the onboarding. Ask only the questions that the signals and the connected tools do not answer:
- If you do not know the task tracker, ask the user: GitHub Issues, Jira, Linear, other, or none.
- If the tracker is connected, ask the user if you can change the status of the issues. The options are: never, with a question each time, or for the issues of one assignee. Record the answer in `tools.md`, field "Status changes".
- If the tracker has no connected connector, tell the user that an MCP connector for the tracker is strongly recommended. Give the reason (see the start of this file). Recommend that the user adds it.
- For each other tool with a signal and no connected connector, recommend that the user adds its connector. Give the signal that you found.

There are two ways to connect a tool. Give both to the user:
- **Claude Code plugin or MCP server:** start its `authenticate` tool in this session. Give the user the login URL. The tools become available after the login.
- **claude.ai connector:** the user adds it in claude.ai. This session sees it only after a restart.

Do not wait for a connector. Record the state in `tools.md`, and continue the onboarding. If the access check cannot run in this session, record "Not checked". The drift check of the next session does the access check (`kit:workflow/02-drift-check.md`, step 6).

## 4. Record

Update `tools.md` with these items:
- the tracker, its project or board, and the status rule
- the design source
- each tool with its signal, its connector, and the status of each recommendation. If the project has no tracker, local issues go on the status page `<notes>/status.html`. See `kit:SKILL.md`, section 1, "Status page".
