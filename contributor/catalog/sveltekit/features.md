# SvelteKit features

## Files

`*.svelte`, `*.ts`, `*.js`

## Exclude

`vite.config.js`, `vite.config.ts`, `playwright.config.js`, `playwright.config.ts`, `*.d.ts`

## Basic

- `lib-alias` Imports with the `$lib` alias. Detect: `from\s+['"]\$lib/`
- `page-props` Page and layout props from `./$types`. Detect: `\b(?:PageProps|LayoutProps|PageData|LayoutData)\b`
- `app-state-page` The `page` object of `$app/state`. Detect: `import\s*\{[^}]*\bpage\b[^}]*\}\s*from\s*['"]\$app/state['"]`
- `goto` Programmatic navigation with `goto`. Detect: `\bgoto\(`
- `route-params` Route parameters. Detect: `\bpage\.params\b|\bload\(\s*\{[^}]*\bparams\b`
- `page-url` The URL of the current page. Detect: `\bpage\.url\b`

## Intermediate

- `universal-load` Universal load functions in `+page.ts` and `+layout.ts`. Detect: `\b(?:PageLoad|LayoutLoad)\b`
- `page-options` Page options. Detect: `export\s+const\s+(?:ssr|csr|prerender|trailingSlash)\s*=`
- `error-helper` The `error` helper. Detect: `\berror\(\s*[45]\d\d\s*,`
- `redirect-helper` The `redirect` helper. Detect: `\bredirect\(\s*3\d\d\s*,`
- `error-page` Error pages with `page.error` and `page.status`. Detect: `\bpage\.(?:error|status)\b`
- `page-data` Data of all loads through `page.data`. Detect: `\bpage\.data\b`
- `app-environment` The `browser`, `dev`, and `building` values. Detect: `from\s+['"]\$app/env(?:ironment)?['"]`
- `adapter-static` adapter-static. Detect: `['"]@sveltejs/adapter-static['"]`

## Advanced

- `server-load` Server load functions. Detect: `\b(?:PageServerLoad|LayoutServerLoad)\b`
- `server-routes` `+server` request handlers. Detect: `\bRequestHandler\b|export\s+(?:async\s+)?function\s+(?:GET|POST|PUT|PATCH|DELETE|OPTIONS|HEAD|fallback)\s*\(`
- `form-actions` Form actions. Detect: `export\s+const\s+actions\s*=`
- `hooks` Hooks. Detect: `export\s+(?:async\s+)?(?:function|const)\s+(?:handle|handleError|handleFetch|init|reroute|transport)\b`
- `invalidation` Manual invalidation and load dependencies. Detect: `\b(?:invalidate|invalidateAll|depends)\(`
- `parent-data` Parent data with `await parent()`. Detect: `\bawait\s+parent\(\)`
- `navigation-hooks` beforeNavigate, afterNavigate, and onNavigate. Detect: `\b(?:beforeNavigate|afterNavigate|onNavigate)\(`
- `shallow-routing` Shallow routing with pushState and replaceState. Detect: `(?:^|[^.\w])(?:pushState|replaceState)\(`
- `env-modules` Environment variable modules. Detect: `['"]\$(?:env/(?:static|dynamic)/(?:public|private)|app/env/(?:public|private))['"]`
- `app-paths` Paths from `$app/paths`. Detect: `from\s+['"]\$app/paths['"]`
- `snapshots` Snapshots. Detect: `export\s+const\s+snapshot\s*=`
- `route-groups` Route groups and layout resets. Detect: none
