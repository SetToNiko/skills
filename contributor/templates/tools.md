# Tools of {{KEY}}

## Task tracker

- **Tracker:** GitHub Issues | Jira | Linear | other: {{NAME}} | none (use the status page `status.html`, `kit:SKILL.md` section 1)
- **Project or board:** {{KEY_OR_URL}}
- **Connector:** {{CONNECTOR_NAME}} | not connected (recommended on {{DATE}})
- **Status changes:** never | ask each time | for the issues of {{ASSIGNEE}}
- **Pages server:** port {{PORT}} (default 4646) of `kit:scripts/pages-server.ts`
- **QA status:** {{STATUS}} (board column {{COLUMN}}): the status of an issue while the user tests it (`kit:SKILL.md`, section 1, "QA page")

## Git host

- **Host:** GitHub | GitLab | other: {{NAME}}
- **CLI:** `gh` | `glab` | none. Status: logged in | not logged in | missing (recommended on {{DATE}})
- **Pull requests:** opened by the contributor | opened by the user

## Design source

- **Tool and file:** {{TOOL}}: {{FILE_OR_URL}} | none
- **Sync:** code only | update the design too

<!-- "update the design too": when a step makes a screen look different from the design, update the design in the same step (`kit:workflow/05-implement.md`, section 2). -->

## Other tools

<!-- One line for each tool that the project uses and that has an MCP server, a plugin, or a connector for Claude. -->
| Tool | Signal in the project | Connector | Status |
|---|---|---|---|

## Signals found

<!-- The evidence for each tool: file, link, or commit pattern. -->
