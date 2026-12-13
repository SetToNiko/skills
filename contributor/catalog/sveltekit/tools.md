# SvelteKit tools

## Build

- `sv` The `sv` CLI. Status: official. Use: makes a new project (`sv create`), and adds integrations such as Prettier, ESLint, Vitest, Playwright, and adapters (`sv add`). Command: `npx sv create`. Config: none. Checks: none. Source: [Integrations, Add-ons](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/60-appendix/20-integrations.md#add-ons)
- `sv-migrate` The `sv migrate` command. Status: official. Use: changes the code for a new version. `sv migrate app-state` changes most uses of `$app/stores` in components to `$app/state`. The SvelteKit 2 migration removes `throw` before `error` and `redirect`. Command: `npx sv migrate app-state`. Config: none. Checks: app-state-not-stores, no-throw-helpers. Source: [Migrating to SvelteKit v2, SvelteKit 2.12: $app/stores deprecated](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/60-appendix/30-migrating-to-sveltekit-2.md#sveltekit-212-appstores-deprecated)
- `svelte-kit-sync` svelte-kit sync. Status: official. Use: makes the `tsconfig.json` and the generated `./$types` of the routes. The `prepare` script of a new project runs it. Command: `svelte-kit sync`. Config: `svelte.config.js`. Checks: none. Source: [Command Line Interface, svelte-kit sync](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/98-reference/52-cli.md#svelte-kit-sync)
- `vite` Vite. Status: documented. Use: starts the development server (`vite dev`), builds the app (`vite build`), and runs the built app locally (`vite preview`). Command: `vite build`. Config: `vite.config.js`. Checks: none. Source: [Command Line Interface](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/98-reference/52-cli.md)
- `adapter-static` adapter-static. Status: official. Use: prerenders the app as static files. With the `fallback` option, it makes an SPA. With `strict`, it stops the build when a page is not prerendered and there is no fallback. Command: none. Config: `svelte.config.js`. Checks: none. Source: [Static site generation, Options](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/25-build-and-deploy/50-adapter-static.md#options)

## Lint

- `svelte-check` svelte-check. Status: official. Use: type-checks the project from the command line, with the generated types of the routes. Command: `svelte-check --tsconfig ./tsconfig.json`. Config: `tsconfig.json`. Checks: none. Source: [Routing, $types](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/10-routing.md#types)

## Test

- `vitest` Vitest. Status: documented. Use: unit tests. The tests are in `src`, with the extension `.test.js`. Command: `vitest`. Config: `vite.config.js`. Checks: none. Source: [Project structure, src](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#src)
- `playwright` Playwright. Status: documented. Use: browser tests. The tests are in the folder `tests`. Command: `playwright test`. Config: `playwright.config.js`. Checks: none. Source: [Project structure, tests](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#tests)
