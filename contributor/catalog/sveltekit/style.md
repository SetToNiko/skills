# SvelteKit style

## Links and navigation

- `link-element` Use `<a>` elements to go between routes. SvelteKit has no framework-specific `<Link>` component. Level: recommended. Source: [Routing, +page.svelte](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/10-routing.md#pagesvelte). Check: review

## Generated types

- `route-types` Type a load function with its type from `./$types`: `PageLoad`, `PageServerLoad`, `LayoutLoad`, or `LayoutServerLoad`. Type the props of a page with `PageProps` and the props of a layout with `LayoutProps`. Exception: you can omit these types, because the Svelte IDE tools and svelte-check add them. Level: recommended. Source: [Routing, $types](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/10-routing.md#types). Check: review

## Imports

- `lib-alias` Import the shared modules of `src/lib` with the `$lib` alias. Level: recommended. Source: [Project structure, src](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/10-getting-started/30-project-structure.md#src). Check: violation `from\s+['"](?:\.\./)+lib/`

## Errors and redirects

- `no-throw-helpers` Call `error(...)` and `redirect(...)` without `throw`. In SvelteKit 2, the call itself throws the exception. Level: recommended. Source: [Migrating to SvelteKit v2, redirect and error are no longer thrown by you](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/60-appendix/30-migrating-to-sveltekit-2.md#redirect-and-error-are-no-longer-thrown-by-you). Check: violation `\bthrow\s+(?:error|redirect)\(`

## App state

- `page-with-runes` Read the values of `page` from `$app/state` with runes, for example with `$derived`. Do not read them in a `$:` statement, because that value does not change after the first load. Level: required. Source: [$app/state, page](https://svelte.dev/docs/kit/$app-state#page). Check: violation `^\s*\$:\s.*\bpage\.(?:url|params|data|state|error|status|route|form)\b`

## Page options

- `trailing-slash-not-ignore` Do not set `trailingSlash` to `'ignore'`. Relative paths then have two meanings, and `/x` and `/x/` are two different URLs. Level: recommended. Source: [Page options, trailingSlash](https://github.com/sveltejs/kit/blob/%40sveltejs/kit%402.65.1/documentation/docs/20-core-concepts/40-page-options.md#trailingslash). Check: violation `trailingSlash\s*=\s*['"]ignore['"]`
