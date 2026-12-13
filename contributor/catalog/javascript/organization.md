# JavaScript organization

## Modules

- `module-strict` Module code is always strict mode code, and a module needs no `"use strict"` directive. Level: required. Source: [ECMAScript 2026, Strict Mode Code](https://tc39.es/ecma262/2026/multipage/ecmascript-language-source-code.html#sec-strict-mode-code). Check: review
- `module-extension` For modules in a browser, MDN uses the `.js` extension, because more people know `.js` than `.mjs`. Level: recommended. Source: [MDN Modules, Aside: .mjs versus .js](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Modules#aside_%E2%80%94_.mjs_versus_.js). Check: review
- `module-mime-type` The server must send each module with a JavaScript MIME type, such as `text/javascript`, in the `Content-Type` header. Level: required. Source: [MDN Modules, Aside: .mjs versus .js](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Modules#aside_%E2%80%94_.mjs_versus_.js). Check: review
- `top-level-await-portable` If an example must run in all environments, do not use top-level `await`, because CommonJS does not support it. Level: recommended. Source: [MDN JS code examples, Asynchronous methods](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/JavaScript#asynchronous_methods). Check: review
- `dynamic-import-workers` Do not call `import()` in a service worker or in a worklet, because there `import()` rejects. Level: required. Source: [MDN Modules, Dynamic module loading](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Modules#dynamic_module_loading). Check: review

## Node.js packages

- `node-type-field` A package author always puts the `"type"` field in `package.json`, also when all sources are CommonJS. Level: required. Source: [Node.js Packages, Introduction](https://nodejs.org/api/packages.html#introduction-1). Check: review
- `node-explicit-module-system` Make the module system of each file explicit with the `.mjs` or `.cjs` extension, or with the `"type"` field. An ambiguous file makes Node.js slower. Level: recommended. Source: [Node.js Packages, Introduction](https://nodejs.org/api/packages.html#introduction-1). Check: review
- `node-exports-field` For a new package, use the `"exports"` field. Exception: a package for Node.js 10 or older needs the `"main"` field. In an existing package, `"exports"` is a breaking change, unless it exports each entry point that the package had before. Level: recommended. Source: [Node.js Packages, Package entry points](https://nodejs.org/api/packages.html#package-entry-points). Check: review
