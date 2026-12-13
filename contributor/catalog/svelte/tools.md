# Svelte tools

## Build

- `vite-plugin-svelte` vite-plugin-svelte. Status: official. Use: compiles Svelte components in Vite. SvelteKit also uses it. `vitePreprocess` from this package preprocesses TypeScript in components. Command: none. Config: `vite.config.js`, `svelte.config.js`. Checks: none. Source: [Getting started, Alternatives to SvelteKit](https://svelte.dev/docs/svelte/getting-started#Alternatives-to-SvelteKit)
- `sv` The Svelte CLI. Status: official. Use: makes a new project (`sv create`), and adds official or community add-ons to a project (`sv add`), such as Prettier, ESLint, Vitest, Playwright, and the AI tools. Command: `npx sv <command>`. Config: none. Checks: none. Source: [Svelte CLI, Overview](https://svelte.dev/docs/cli/overview)
- `sv-migrate` sv migrate. Status: official. Use: changes the code of a project from one Svelte or SvelteKit version to the next. `npx sv migrate svelte-5` changes the legacy syntax to runes, event attributes, and snippets. Commit the project before the migration, and examine the diff after it. Command: `npx sv migrate svelte-5`. Config: none. Checks: none. Source: [sv migrate](https://svelte.dev/docs/cli/sv-migrate)

## Format

- `prettier-svelte` Prettier with prettier-plugin-svelte. Status: official. Use: formats `.svelte` files. `npx sv add prettier` installs it and writes the configuration. Command: `npx prettier --write .`. Config: `.prettierrc`, `.prettierignore`. Checks: none. Source: [sv add prettier](https://svelte.dev/docs/cli/prettier)

## Lint

- `svelte-check` svelte-check. Status: official. Use: finds compiler errors, compiler warnings (such as unused CSS, accessibility, and deprecated syntax), and TypeScript errors in `.svelte` files. Use it in CI. `sv check` runs the `svelte-check` of the project. Command: `npx sv check`. Config: `tsconfig.json`. Checks: implicit-state, no-component-class, export-snippets, ts-type-only, no-on-directive, no-slot, no-svelte-component, no-svelte-self, no-script-context, attribute-no-quotes, component-capital. Source: [sv check](https://svelte.dev/docs/cli/sv-check), [TypeScript](https://svelte.dev/docs/svelte/typescript), [Compiler warnings](https://svelte.dev/docs/svelte/compiler-warnings)
- `eslint-plugin-svelte` ESLint with eslint-plugin-svelte. Status: official. Use: finds and corrects problems in the code. `npx sv add eslint` installs it and writes `eslint.config.js`. Command: `npx eslint .`. Config: `eslint.config.js`. Checks: none. Source: [sv add eslint](https://svelte.dev/docs/cli/eslint)
- `svelte-mcp` Svelte MCP server and its CLI. Status: official. Use: gives the Svelte docs to an AI agent, and examines Svelte code with `svelte-autofixer`. Run the autofixer again until it gives no issues or suggestions. Command: `npx -y @sveltejs/mcp svelte-autofixer <file>`. Config: none. Checks: none. Source: [Svelte AI tools, CLI](https://svelte.dev/docs/ai/cli)

## Test

- `vitest` Vitest. Status: documented. Use: unit tests and component tests in Vite projects. `npx sv add vitest` sets it up. Command: `npx vitest`. Config: `vite.config.js`. Checks: none. Source: [Testing, Unit and component tests with Vitest](https://svelte.dev/docs/svelte/testing#Unit-and-component-tests-with-Vitest)
- `playwright` Playwright. Status: documented. Use: end-to-end tests of the full application. `npx sv add playwright` sets it up. Command: `npx playwright test`. Config: `playwright.config.js`. Checks: none. Source: [Testing, End-to-end tests with Playwright](https://svelte.dev/docs/svelte/testing#End-to-end-tests-with-Playwright)

## Debug

- `svelte-vscode` Svelte for VS Code. Status: official. Use: shows errors in the editor, and has the command "Migrate Component to Svelte 5 Syntax". Command: none. Config: none. Checks: none. Source: [Getting started, Editor tooling](https://svelte.dev/docs/svelte/getting-started#Editor-tooling)
- `svelte-devtools` Svelte DevTools in Vite DevTools. Status: official. Use: examines components, reactivity, and performance in the page. `npx sv add devtools` installs it. Command: none. Config: `vite.config.js`. Checks: none. Source: [sv add devtools](https://svelte.dev/docs/cli/devtools)
