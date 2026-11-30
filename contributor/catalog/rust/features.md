# Rust features

## Files

`*.rs`

## Basic

- `fn` Functions. Detect: `\bfn\s+\w+`
- `let-mut` Variables, mutability, and shadowing. Detect: `\blet\s+(mut\s+)?\w+`
- `struct` Structs. Detect: `\bstruct\s+\w+`
- `enum` Enums. Detect: `\benum\s+\w+`
- `match` match and if let. Detect: `\bmatch\s+.+\{|\bif\s+let\b`
- `loops` loop, while, and for loops. Detect: `\b(for\s+\w+\s+in|while|loop)\b`
- `option-result` Option and Result. Detect: `\b(Option|Result)<|\b(Some|None|Ok|Err)\b`
- `references` Shared and mutable borrows. Detect: `&mut\s+\w|&\w`
- `impl-methods` impl blocks and methods. Detect: `^\s*impl\b`
- `modules` Modules and use paths. Detect: `^\s*(pub\s+)?(mod|use)\s+`
- `vec-string` Vec, String, and slices. Detect: `\b(Vec|String)\b|vec!\[`
- `derive` Derive attributes. Detect: `#\[derive\(`

## Intermediate

- `traits` Trait definitions and implementations. Detect: `\btrait\s+\w+|\bimpl\b.*\bfor\s+\w`
- `generics` Generic types and functions with trait bounds. Detect: `\b(fn|struct|enum|impl)\s*\w*\s*<\s*\w+\s*:|\bwhere\b`
- `question-mark` The ? operator. Detect: `\)\?[;.)]`
- `closures` Closures. Detect: `\|[\w\s,:&]*\|\s*[\w{(]|\bmove\s*\|`
- `iterators` Iterator adapters: map, filter, collect. Detect: `\.(iter|into_iter|map|filter|collect|fold|filter_map)\s*\(`
- `hashmap` HashMap, HashSet, and BTreeMap. Detect: `\b(HashMap|HashSet|BTreeMap|BTreeSet)\b`
- `lifetimes` Explicit lifetime parameters. Detect: `<'\w+|&'\w+\s`
- `smart-pointers` Box, Rc, and RefCell. Detect: `\b(Box|Rc|RefCell|Cell|Weak)<`
- `error-types` Custom error types, From conversions, thiserror, anyhow. Detect: `impl\s+(std::error::)?Error\s+for|impl\s+From<|\bthiserror\b|\banyhow\b`
- `trait-objects` Trait objects with dyn. Detect: `\bdyn\s+\w`
- `impl-trait` impl Trait in arguments and return types. Detect: `(->|:)\s*impl\s+\w`
- `tests` Unit and integration tests. Detect: `#\[(cfg\(test\)|test)\]`
- `pattern-advanced` Pattern guards, bindings, and slice patterns. Detect: `\w+\s*@\s*\w|=>\s*.*\bif\b|\[\s*\w+\s*,\s*\.\.`
- `const-static` const and static items. Detect: `^\s*(pub\s+)?(const|static)\s+[A-Z_]+\s*:`

## Advanced

- `unsafe` Unsafe blocks, functions, and traits. Detect: `\bunsafe\b`
- `macro-rules` Declarative macros. Detect: `\bmacro_rules!`
- `proc-macro` Procedural macros. Detect: `#\[proc_macro|\bproc_macro\b`
- `async` async functions, .await, and runtimes. Detect: `\basync\s+(fn|move|\{)|\.await\b`
- `threads-sync` Threads, Arc, Mutex, and channels. Detect: `\b(Arc|Mutex|RwLock|mpsc|thread::spawn|AtomicU\w*|AtomicBool)\b`
- `assoc-types` Associated types and associated consts. Detect: `^\s*type\s+\w+\s*(:|=|;)`
- `gat-hrtb` Generic associated types and higher-ranked trait bounds. Detect: `\bfor\s*<'|type\s+\w+\s*<`
- `pin` Pin and self-referential types. Detect: `\bPin<|\bUnpin\b`
- `phantom` PhantomData and type-state patterns. Detect: `\bPhantomData\b`
- `ffi` FFI with extern blocks. Detect: `\bextern\s+"C"|#\[no_mangle\]|#\[repr\(C\)\]`
- `const-generics` Const generics. Detect: `<\s*const\s+\w+\s*:`
- `deref-operators` Deref and operator overloading traits. Detect: `impl\s+(std::ops::)?(Deref|DerefMut|Add|Sub|Mul|Index|IndexMut)\b`
- `cow` Cow and borrow traits. Detect: `\bCow<|\bimpl\s+Borrow<`
- `raw-pointers` Raw pointers. Detect: `\*(const|mut)\s+\w`
