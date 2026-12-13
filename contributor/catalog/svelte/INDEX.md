# Svelte

- **Kind:** framework
- **Applies when:** the dependency `svelte` is in `deno.json` or `package.json`, or the project has files `*.svelte`
- **Builds on:** `typescript`, `javascript`, `html`, `css`
- **Version:** Svelte 5.57 (docs read on 2026-12-10)
- **Sources:** [Svelte docs](https://svelte.dev/docs/svelte/overview), [Best practices](https://svelte.dev/docs/svelte/best-practices), [Svelte 5 migration guide](https://svelte.dev/docs/svelte/v5-migration-guide), [Compiler warnings](https://svelte.dev/docs/svelte/compiler-warnings), [Svelte CLI](https://svelte.dev/docs/cli/overview), [Svelte AI tools](https://svelte.dev/docs/ai/overview)

| File | Contents | Read it when |
|---|---|---|
| `features.md` | Svelte 5 features in three tiers (runes, template blocks, snippets, directives, styles, context, stores), with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | Event attribute names, component names, attribute quotes, `:global` form, and the Svelte 5 forms of the legacy Svelte 4 syntax | You write components, or you review them |
| `organization.md` | `.svelte.ts` modules, export of state, context in place of shared modules, test files | You add modules, shared state, or tests |
| `tools.md` | vite-plugin-svelte, the `sv` CLI, svelte-check, Prettier and ESLint plugins, the VS Code extension, the Svelte MCP server | You set up or check the tools of a project |
| `practices.md` | State, derived state, effects, props, each blocks, `{@html}`, styles, context, events, stores, lifecycle, TypeScript, tests | You write components, or you review them |

This catalog does not repeat the TypeScript, JavaScript, HTML, or CSS rules. Read those catalogs too. SvelteKit (routing, load functions, `$app` modules) is a separate catalog.
