# SQL features

SQL as SQLite 3 runs it.

## Files

`*.sql`

## Basic

- `create-table` CREATE TABLE. Detect: `(?i)\bcreate\s+(temp\w*\s+)?table\b`
- `column-types` Column definitions with a declared type. Detect: `(?i)^\s*"?\w+"?\s+(integer|int|text|real|blob|numeric)\b`
- `primary-key` Primary keys. Detect: `(?i)\bprimary\s+key\b`
- `not-null` NOT NULL constraints. Detect: `(?i)\bnot\s+null\b`
- `default` DEFAULT values. Detect: `(?i)\bdefault\s+(\(|'|-?\d|null\b|true\b|false\b|current_)`
- `unique` UNIQUE constraints. Detect: `(?i)\bunique\b`
- `foreign-key` Foreign keys with REFERENCES. Detect: `(?i)\breferences\s+"?\w+"?\s*\(`
- `insert` INSERT. Detect: `(?i)\binsert\s+(or\s+\w+\s+)?into\b`
- `select` SELECT with WHERE. Detect: `(?i)^\s*select\b|\(\s*select\b`
- `update` UPDATE. Detect: `(?i)^\s*update\s+(or\s+\w+\s+)?"?\w+"?(\s+set\b|\s*$)`
- `delete` DELETE. Detect: `(?i)\bdelete\s+from\b`
- `order-by` ORDER BY. Detect: `(?i)\border\s+by\b`
- `join` Joins. Detect: `(?i)\b(inner\s+|left\s+(outer\s+)?|cross\s+)?join\s+"?\w+`
- `comments` Comments. Detect: `^\s*--|/\*`

## Intermediate

- `rowid-alias` INTEGER PRIMARY KEY as the alias of the rowid. Detect: `(?i)\binteger\s+primary\s+key\b`
- `composite-key` Composite primary keys and composite UNIQUE constraints. Detect: `(?i)\b(primary\s+key|unique)\s*\(\s*"?\w+"?\s*,`
- `if-not-exists` IF NOT EXISTS and IF EXISTS. Detect: `(?i)\bif\s+(not\s+)?exists\b`
- `fk-actions` Foreign key actions such as ON DELETE CASCADE. Detect: `(?i)\bon\s+(delete|update)\s+(cascade|set\s+null|set\s+default|restrict|no\s+action)\b`
- `conflict-clause` INSERT OR IGNORE and the other conflict clauses. Detect: `(?i)\b(insert|update)\s+or\s+(ignore|replace|abort|fail|rollback)\b|\bon\s+conflict\s+(ignore|replace|abort|fail|rollback)\b`
- `aliases` Table and column aliases. Detect: `(?i)\b(from|join)\s+"?\w+"?\s+as\s+\w+|\bselect\b.*\w\s+as\s+"?\w+"?\s*(,|$|\bfrom\b)`
- `group-by` GROUP BY and aggregate functions. Detect: `(?i)\bgroup\s+by\b|\b(count|sum|avg|min|max|group_concat)\s*\(`
- `subqueries` Subqueries with IN and EXISTS. Detect: `(?i)\b(in|exists)\s*\(\s*select\b`
- `transactions` BEGIN, COMMIT, ROLLBACK, and SAVEPOINT. Detect: `(?i)^\s*(begin(\s+(deferred|immediate|exclusive))?(\s+transaction)?|commit(\s+transaction)?|end\s+transaction|rollback(\s+to\s+\w+)?|savepoint\s+\w+|release(\s+savepoint)?\s+\w+)\s*;`
- `pragma-foreign-keys` PRAGMA foreign_keys. Detect: `(?i)\bpragma\s+foreign_keys\b`
- `alter-table` ALTER TABLE. Detect: `(?i)\balter\s+table\b`
- `indexes` Indexes. Detect: `(?i)\bcreate\s+(unique\s+)?index\b`
- `views` Views. Detect: `(?i)\bcreate\s+(temp\w*\s+)?view\b`
- `check` CHECK constraints. Detect: `(?i)\bcheck\s*\(`
- `parameters` Statement parameters such as ?1 and :name. Detect: `(?i)\?\d+\b|[=(,]\s*\?\s*[,);]|[=(,]\s*[:@$][a-z_]\w*`

## Advanced

- `triggers` Triggers. Detect: `(?i)\bcreate\s+(temp\w*\s+)?trigger\b`
- `cte` Common table expressions, also recursive ones. Detect: `(?i)^\s*with(\s+recursive)?\s*$|\bwith\s+(recursive\s+)?"?\w+"?(\s*\([^)]*\))?\s+as\s*(not\s+)?(materialized\s+)?\(`
- `window-functions` Window functions. Detect: `(?i)\bover\s*\(|\bover\s+\w+\s*[,)]|\bwindow\s+\w+\s+as\b`
- `strict` STRICT tables. Detect: `(?i)\)\s*(without\s+rowid\s*,\s*)?strict\b`
- `without-rowid` WITHOUT ROWID tables. Detect: `(?i)\bwithout\s+rowid\b`
- `type-affinity` Type affinity, typeof, and CAST. Detect: `(?i)\b(typeof|cast)\s*\(`
- `upsert` UPSERT with ON CONFLICT DO. Detect: `(?i)\bdo\s+(update\s+set|nothing)\b`
- `returning` The RETURNING clause. Detect: `(?i)\breturning\b`
- `autoincrement` AUTOINCREMENT. Detect: `(?i)\bautoincrement\b`
- `generated-columns` Generated columns. Detect: `(?i)\bgenerated\s+always\s+as\b|\bas\s*\(.*\)\s*(stored|virtual)\b`
- `deferred-fk` Deferred foreign keys. Detect: `(?i)\bdeferrable\s+initially\s+deferred\b|\bpragma\s+defer_foreign_keys\b`
- `schema-pragmas` Pragmas that change the schema or its version. Detect: `(?i)\bpragma\s+(\w+\.)?(user_version|schema_version|writable_schema|legacy_alter_table)\b`
- `json` JSON functions and operators. Detect: `(?i)\bjsonb?(_\w+)?\s*\(|->>?\s*'`
- `collate` Collating sequences. Detect: `(?i)\bcollate\s+(binary|nocase|rtrim|\w+)\b`
