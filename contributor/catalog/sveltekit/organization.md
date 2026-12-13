# SvelteKit organization

## Project files

- `src-required` Keep `src/routes` and `src/app.html`. All other folders and files of `src` are optional. Level: required. Source: [Project structure, src](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#src). Check: review
- `app-html-body` In `src/app.html`, put `%sveltekit.body%` in a `<div>` or in another element, not directly in `<body>`. Level: recommended. Source: [Project structure, src](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#src). Check: review
- `hooks-files` Put the client hooks in `src/hooks.client.js`, the server hooks in `src/hooks.server.js`, and the universal hooks in `src/hooks.js`. Level: required. Source: [Hooks, Shared hooks](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/30-advanced/20-hooks.md#shared-hooks). Check: review
- `static-minimal` Keep few files in `static/`. Import the assets in the code, so that Vite gives each asset a name from the hash of its contents. Exception: a file that must keep its name, such as `robots.txt`. Level: recommended. Source: [Project structure, static](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#static). Check: review
- `kit-dev-dependencies` Put `@sveltejs/kit`, `svelte`, and `vite` in the `devDependencies` of `package.json`. Level: required. Source: [Project structure, package.json](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#packagejson). Check: review
- `tsconfig-extends` Let your `tsconfig.json` extend the generated `.svelte-kit/tsconfig.json`. To change `include` or `exclude`, use the setting `typescript.config`. Level: recommended. Source: [Project structure, tsconfig.json](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#tsconfigjson). Check: review
- `generated-folder` Do not edit the files in `.svelte-kit`. SvelteKit makes them again on each `dev` or `build`. Level: recommended. Source: [Project structure, .svelte-kit](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#svelte-kit). Check: review

## Routes

- `route-folders` Make a route with a folder in `src/routes`. Give the route files the prefix `+`. Level: required. Source: [Routing](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/10-routing.md). Check: review
- `colocate-route-modules` Keep a component or a module that only one route uses in the folder of that route. Put a component or a module that many routes use in `$lib`. Level: recommended. Source: [Routing, Other files](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/10-routing.md#other-files). Check: review
- `lib-server` Put the library code that must run only on the server in `src/lib/server`. Level: recommended. Source: [Project structure, src](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#src). Check: review
- `route-groups` To give some routes a different layout without a change to the URL, put them in a `(group)` folder. Exception: for one route, or when the groups become deeply nested, use composition or an `if` block. Level: recommended. Source: [Advanced routing, When to use layout groups](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/30-advanced/10-advanced-routing.md#when-to-use-layout-groups). Check: review
- `server-route-extension` Give the folder of a `+server` route a file extension, such as `foo.json`. Then prerendering does not make a file and a folder with the same name. Level: recommended. Source: [Page options, Route conflicts](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/40-page-options.md#route-conflicts). Check: review

## Page options

- `app-options-root-layout` Export a page option for the whole app from the root `+layout.js`. A child layout or a page can change the value. Level: recommended. Source: [Page options](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/40-page-options.md). Check: review
