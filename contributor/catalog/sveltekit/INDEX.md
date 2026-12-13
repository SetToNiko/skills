# SvelteKit

- **Kind:** framework
- **Applies when:** the dependency `@sveltejs/kit` is in `deno.json` or `package.json`
- **Builds on:** `svelte`, `typescript`
- **Version:** SvelteKit 2.65 (docs read on 2026-12-10)
- **Sources:** the official pages below.
  - SvelteKit docs at the tag `@sveltejs/kit@2.65.1`: [Routing](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/10-routing.md), [Loading data](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/20-load.md), [Page options](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/40-page-options.md), [State management](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/50-state-management.md), [Environment variables](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/70-environment-variables.md)
  - [Project structure](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md), [Project types](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/25-project-types.md), [Static site generation](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/25-build-and-deploy/50-adapter-static.md), [Single-page apps](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/25-build-and-deploy/55-single-page-apps.md)
  - [Advanced routing](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/30-advanced/10-advanced-routing.md), [Hooks](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/30-advanced/20-hooks.md), [Errors](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/30-advanced/25-errors.md), [Command Line Interface](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/98-reference/52-cli.md), [Integrations](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/60-appendix/20-integrations.md), [FAQ](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/60-appendix/10-faq.md), [Migrating to SvelteKit v2](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/60-appendix/30-migrating-to-sveltekit-2.md)
  - [$app/state](https://svelte.dev/docs/kit/$app-state), [$app/navigation](https://svelte.dev/docs/kit/$app-navigation), [Tauri: SvelteKit](https://v2.tauri.app/start/frontend/sveltekit/)

The site `svelte.dev/docs/kit` now shows the docs of SvelteKit 3. SvelteKit 3 removes `$app/stores` and changes `$lib` to `#lib`. It also moves the configuration out of `svelte.config.js`. Thus most source links of this catalog go to the docs of version 2.65.1 in the repository `sveltejs/kit`. These are the same pages. The two reference pages `$app/state` and `$app/navigation` link to svelte.dev, because the repository makes them from the type files.

| File | Contents | Read it when |
|---|---|---|
| `features.md` | SvelteKit features in three tiers (routes, load functions, `$app` modules, page options, errors, hooks, adapters), with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | Links, generated types, the `$lib` alias, the `error` and `redirect` calls, `$app/state` and runes | You write route code, or you review it |
| `organization.md` | The project structure, route folders, route groups, `$lib` and `$lib/server`, hooks files, page options in layouts | You add routes, modules, or configuration |
| `tools.md` | The `sv` CLI, `svelte-kit sync`, Vite, svelte-check, adapter-static, Vitest, Playwright | You set up or check the tools of a project |
| `practices.md` | State on the server and in context, load functions, errors, navigation, SPA mode, adapter-static, Tauri | You write route code, or you review it |

This catalog does not repeat the rules of the Svelte language (runes, template syntax, styles) or of TypeScript. Read `svelte/` and `typescript/` too.
