# JavaScript features

## Files

`*.js`, `*.mjs`, `*.cjs`, `*.jsx`

## Basic

- `let-const` let and const. Detect: `\b(let|const)\s+\w+`
- `functions` Function declarations and arrow functions. Detect: `\bfunction\s+\w+|=>`
- `control-flow` if, switch, for, and while. Detect: `\b(switch|for|while)\s*\(`
- `arrays` Arrays and their basic methods. Detect: `\.(push|pop|slice|indexOf|includes)\(`
- `objects` Object literals and property access. Detect: `=\s*\{\s*\w+\s*:`
- `template-literals` Template literals. Detect: `\x60[^\x60]*\$\{`
- `modules` ES modules: import and export. Detect: `^\s*(import|export)\s`
- `strict-equality` Strict equality. Detect: `===|!==`
- `dom-basics` DOM queries and event listeners. Detect: `\b(querySelector|getElementById|addEventListener)\(`
- `try-catch` try, catch, and throw. Detect: `\btry\s*\{|\bthrow\s+new\b`

## Intermediate

- `array-methods` map, filter, reduce, find. Detect: `\.(map|filter|reduce|find|some|every|flatMap)\(`
- `destructuring-spread` Destructuring and spread. Detect: `\.\.\.\w|(const|let)\s*[\[{]`
- `classes` Classes and inheritance. Detect: `\bclass\s+\w+`
- `promises` Promises. Detect: `\bnew\s+Promise\b|\.then\(|Promise\.(all|race|allSettled|any)\(`
- `async-await` async functions and await. Detect: `\basync\b|\bawait\b`
- `optional-chaining` Optional chaining and nullish coalescing. Detect: `\?\.|\?\?`
- `closures` Closures and higher-order functions. Detect: `return\s+(function|\(?\w*\)?\s*=>)`
- `fetch` fetch and JSON. Detect: `\bfetch\(|JSON\.(parse|stringify)\(`
- `map-set` Map and Set. Detect: `\bnew\s+(Map|Set|WeakMap|WeakSet)\b`
- `default-rest` Default and rest parameters. Detect: `\(\s*\w+\s*=\s*[^=>]|\(\.\.\.\w+\)`
- `commonjs` CommonJS modules. Detect: `\brequire\(|module\.exports`
- `getters-setters` Getters, setters, and static members. Detect: `^\s*(get|set|static)\s+\w+\s*\(`

## Advanced

- `prototypes` Prototypes and prototype manipulation. Detect: `\.prototype\b|Object\.(create|setPrototypeOf|getPrototypeOf)\(`
- `this-binding` Explicit this binding: call, apply, bind. Detect: `\.(call|apply|bind)\(\s*this\b`
- `generators` Generators and async iterators. Detect: `function\s*\*|\byield\b|for\s+await\b`
- `symbols-proxies` Symbols, Proxy, and Reflect. Detect: `\b(Symbol\(|Symbol\.\w|new\s+Proxy|Reflect\.)`
- `private-fields` Private class fields and methods. Detect: `#[a-z_]\w*\s*[=(;]|this\.#\w`
- `property-descriptors` Property descriptors and object freezing. Detect: `Object\.(defineProperty|defineProperties|freeze|seal|getOwnPropertyDescriptor)\(`
- `workers` Web Workers and shared memory. Detect: `\bnew\s+(Worker|SharedWorker)\(|\bSharedArrayBuffer\b|\bAtomics\.`
- `dynamic-import` Dynamic import. Detect: `\bimport\(`
- `eval-function` eval and the Function constructor. Detect: `\beval\(|\bnew\s+Function\(`
- `tagged-templates` Tagged template literals. Detect: `\w\x60`
- `weakrefs` WeakRef and FinalizationRegistry. Detect: `\b(WeakRef|FinalizationRegistry)\b`
- `labels-comma` Labeled statements. Detect: `^\s*[a-zA-Z_]\w*:\s*(for|while|do)\b`
