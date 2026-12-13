# JavaScript tools

TC39 writes the language specification, but it makes no tools. Thus no tool has the status `official`. A tool is `documented` when MDN names it.

## Build

- `node` Node.js. Status: documented. Use: runs JavaScript outside the browser. MDN calls it the industry standard. Command: `node <file>`. Config: `package.json`. Checks: none. Source: [MDN Client-side tooling overview, Environment](https://developer.mozilla.org/en-US/docs/Learn_web_development/Extensions/Client-side_tools/Overview#environment)
- `npm` npm. Status: documented. Use: installs packages, and runs the scripts of `package.json`. Node.js installs it. Command: `npm install`. Config: `package.json`. Checks: none. Source: [MDN Client-side tooling overview, Environment](https://developer.mozilla.org/en-US/docs/Learn_web_development/Extensions/Client-side_tools/Overview#environment)
- `bun` Bun. Status: documented. Use: a runtime that replaces Node.js, with a package manager and a test runner. Command: `bun run <file>`. Config: `bunfig.toml`, `package.json`. Checks: none. Source: [MDN Client-side tooling overview, Environment](https://developer.mozilla.org/en-US/docs/Learn_web_development/Extensions/Client-side_tools/Overview#environment)
- `deno` Deno. Status: community. Use: a runtime with a formatter, a linter, and a test runner. Command: `deno run <file>`. Config: `deno.json`. Checks: none. Source: [Deno, Linting and formatting](https://docs.deno.com/runtime/fundamentals/linting_and_formatting/)

## Format

- `prettier` Prettier. Status: documented. Use: formats the code. MDN formats its JavaScript examples with it. Command: `npx prettier . --check`. Config: `.prettierrc`, `.prettierignore`. Checks: format-prettier. Source: [MDN JS code examples, Choosing a format](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#choosing_a_format)
- `deno-fmt` Deno formatter. Status: community. Use: formats the code with the dprint engine. Command: `deno fmt --check`. Config: `deno.json`. Checks: none. Source: [Deno, Linting and formatting](https://docs.deno.com/runtime/fundamentals/linting_and_formatting/)
- `biome-format` Biome formatter. Status: community. Use: formats the code. `biome check` runs the formatter and the linter together. Command: `npx biome check`. Config: `biome.json`. Checks: none. Source: [Biome, Getting started](https://biomejs.dev/guides/getting-started/)

## Lint

- `eslint` ESLint. Status: documented. Use: finds possible errors and breaks of good practice. The config `js/recommended` turns on the recommended rules. Use `eslint-config-prettier` with Prettier. Command: `npx eslint .`. Config: `eslint.config.js`. Checks: no-with, no-legacy-octal. Source: [ESLint, Getting started](https://eslint.org/docs/latest/use/getting-started)
- `deno-lint` Deno linter. Status: community. Use: lints JavaScript and TypeScript files. Command: `deno lint`. Config: `deno.json`. Checks: none. Source: [Deno, Linting and formatting](https://docs.deno.com/runtime/fundamentals/linting_and_formatting/)
- `biome-lint` Biome linter. Status: community. Use: lints the code. `biome check` runs the formatter and the linter together. Command: `npx biome check`. Config: `biome.json`. Checks: none. Source: [Biome, Getting started](https://biomejs.dev/guides/getting-started/)

## Test

- `node-test` Node.js test runner. Status: documented. Use: runs the test files, such as `*.test.js` and the files in `test/`, each in its own process. Command: `node --test`. Config: none. Checks: none. Source: [Node.js Test runner, Running tests from the command line](https://nodejs.org/api/test.html#running-tests-from-the-command-line)
- `jest` Jest. Status: documented. Use: a test framework. MDN also names Mocha and Jasmine. Command: `npx jest`. Config: `jest.config.js`. Checks: none. Source: [MDN Client-side tooling overview, Post development](https://developer.mozilla.org/en-US/docs/Learn_web_development/Extensions/Client-side_tools/Overview#post_development)

## Docs

- `jsdoc` JSDoc. Status: community. Use: makes an HTML documentation site from the `/**` comments, in the folder `out/`. Command: `jsdoc <file>`. Config: none. Checks: jsdoc-start. Source: [JSDoc, Getting started](https://jsdoc.app/about-getting-started)
