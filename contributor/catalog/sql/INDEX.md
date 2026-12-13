# SQL

- **Kind:** language
- **Applies when:** files `*.sql`
- **Builds on:** none
- **Version:** SQLite 3.55.0 (docs read on 2026-12-10)
- **Sources:** [SQL As Understood By SQLite](https://www.sqlite.org/lang.html), [CREATE TABLE](https://www.sqlite.org/lang_createtable.html), [ALTER TABLE](https://www.sqlite.org/lang_altertable.html), [Datatypes In SQLite](https://www.sqlite.org/datatype3.html), [STRICT Tables](https://www.sqlite.org/stricttables.html), [Foreign Key Support](https://www.sqlite.org/foreignkeys.html), [Quirks, Caveats, and Gotchas](https://www.sqlite.org/quirks.html)
- **Sources for statements:** [SQL Language Expressions](https://www.sqlite.org/lang_expr.html), [SQLite Keywords](https://www.sqlite.org/lang_keywords.html), [Comments](https://www.sqlite.org/lang_comment.html)
- **Sources for transactions and tools:** [Transaction](https://www.sqlite.org/lang_transaction.html), [CREATE TRIGGER](https://www.sqlite.org/lang_createtrigger.html), [The WITH Clause](https://www.sqlite.org/lang_with.html), [SQLite Autoincrement](https://www.sqlite.org/autoinc.html), [Pragma statements](https://www.sqlite.org/pragma.html), [Command Line Shell For SQLite](https://www.sqlite.org/cli.html)

The catalog describes SQL as SQLite 3 runs it. Other SQL databases have different rules.

| File | Contents | Read it when |
|---|---|---|
| `features.md` | SQL features in three tiers, with Detect regexes | The walk-through, the drift check, the review |
| `style.md` | String literals, quotes for identifiers, comments, the end of a statement | You write SQL, or you review SQL |
| `organization.md` | Schema files, parent keys, user_version, the position of triggers and CTEs | You add schema files, or you review the structure |
| `tools.md` | The sqlite3 shell, the integrity pragmas, SQLFluff, sql-formatter | You set up or check the tools of a project |
| `practices.md` | Foreign keys, keys and constraints, type affinity, queries, transactions, schema changes | You write SQL, or you review SQL |

SQLite has no official style guide for names, case, or layout. The rules come from the language reference and the quirks page.
