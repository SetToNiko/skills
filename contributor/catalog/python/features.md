# Python features

## Files

`*.py`, `*.pyi`

## Basic

- `functions` Functions and default arguments. Detect: `^\s*def\s+\w+`
- `control-flow` if, for, and while. Detect: `^\s*(for\s+\w.*\bin\b|while\s)`
- `builtin-collections` Lists, tuples, dicts, and sets. Detect: `\b(list|dict|set|tuple)\(|=\s*[\[{]`
- `f-strings` f-strings. Detect: `\bf["']`
- `exceptions` try, except, finally, and raise. Detect: `^\s*(try:|except\b|raise\b)`
- `classes` Classes and methods. Detect: `^\s*class\s+\w+`
- `imports` Imports and modules. Detect: `^\s*(import|from)\s+\w`
- `with-files` with statements for files. Detect: `^\s*with\s+open\(`
- `slicing` Slicing. Detect: `\w\[\s*-?\w*\s*:\s*-?\w*\s*\]`
- `main-guard` The main guard. Detect: `if\s+__name__\s*==\s*['"]__main__['"]`

## Intermediate

- `comprehensions` List, dict, and set comprehensions. Detect: `[\[{(][^\]})]*\bfor\s+\w+(\s*,\s*\w+)*\s+in\b`
- `type-hints` Type hints. Detect: `def\s+\w+\(.*:\s*\w+|\)\s*->\s*\w`
- `decorators` Decorators. Detect: `^\s*@\w`
- `dataclasses` Data classes. Detect: `@dataclass|\bfrom\s+dataclasses\b`
- `context-managers` Custom context managers. Detect: `def\s+__(enter|exit)__|@contextmanager`
- `generators` Generators. Detect: `\byield\b`
- `args-kwargs` *args and **kwargs. Detect: `\*\*?(args|kwargs)\b`
- `lambdas` Lambdas. Detect: `\blambda\b`
- `properties` Properties, class methods, and static methods. Detect: `@(property|classmethod|staticmethod|\w+\.setter)\b`
- `enums` Enums. Detect: `\bclass\s+\w+\((\w+\.)?(Enum|IntEnum|StrEnum|Flag)\)`
- `dunder-methods` Special methods: __repr__, __eq__, __len__. Detect: `def\s+__(repr|str|eq|hash|len|iter|getitem|lt|contains)__`
- `inheritance` Inheritance and super(). Detect: `\bsuper\(\)`
- `pathlib-logging` pathlib and logging. Detect: `\bfrom\s+pathlib\b|\bimport\s+logging\b|\bPath\(`
- `walrus` Assignment expressions. Detect: `\w\s*:=`

## Advanced

- `async` async, await, and asyncio. Detect: `\basync\s+(def|with|for)\b|\bawait\b|\basyncio\.`
- `metaclasses` Metaclasses. Detect: `\bmetaclass\s*=|\btype\(\s*\w+\s*,`
- `descriptors` Descriptors. Detect: `def\s+__(get|set|delete|set_name)__`
- `typing-advanced` Generics, Protocols, TypeVar, and overloads. Detect: `\b(TypeVar|ParamSpec|Protocol|Generic\[|@overload|TypeGuard|Concatenate)\b`
- `match` Structural pattern matching. Detect: `^\s*match\s+.+:\s*$`
- `slots` __slots__. Detect: `\b__slots__\b`
- `abc` Abstract base classes. Detect: `\bABC\b|@abstractmethod`
- `functools-advanced` functools: cache, partial, wraps, singledispatch. Detect: `@(functools\.)?(lru_cache|cache|wraps|singledispatch)\b|\bpartial\(`
- `introspection` Dynamic attribute access and introspection. Detect: `\b(getattr|setattr|hasattr|__getattr__|__dict__|inspect\.)`
- `exec-eval` exec and eval. Detect: `\b(exec|eval)\(`
- `concurrency` Threads and processes. Detect: `\b(threading|multiprocessing|concurrent\.futures)\b`
- `init-subclass` __init_subclass__ and __class_getitem__. Detect: `def\s+__(init_subclass|class_getitem|new)__`
- `exception-groups` Exception groups. Detect: `\bexcept\*|\bExceptionGroup\b`
