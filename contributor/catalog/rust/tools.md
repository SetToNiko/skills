# Rust tools

## Build

- `cargo` Cargo. Status: official. Use: builds the package, gets the dependencies, and runs the other tools. The package layout follows the Cargo conventions. Command: `cargo build`. Config: `Cargo.toml`. Checks: layout-src, layout-target-dirs, layout-multi-file-target. Source: [The Cargo Book, Package Layout](https://doc.rust-lang.org/cargo/guide/project-layout.html)
- `rustc` The Rust compiler and its lints. Status: official. Use: compiles the code. The warn-by-default lints `non_camel_case_types`, `non_snake_case`, and `non_upper_case_globals` check the names. The lints `missing_docs` and `missing_debug_implementations` are off by default, and you must turn them on. Command: `cargo check`. Config: `[lints.rust]` in `Cargo.toml`. Checks: name-types-upper-camel, name-functions-snake, name-variables-snake, name-modules-snake, name-constants-screaming, doc-public-items, debug-public-types. Source: [The rustc book, Warn-by-default lints](https://doc.rust-lang.org/rustc/lints/listing/warn-by-default.html)

## Format

- `rustfmt` rustfmt. Status: official. Use: formats the code in the default Rust style. `cargo fmt` reads the edition from `Cargo.toml`. Set `style_edition = "2024"` in `rustfmt.toml` so that `rustfmt` and `cargo fmt` give the same result. Use `#[rustfmt::skip]` for code that rustfmt must not change. Command: `cargo fmt --check`. Config: `rustfmt.toml` or `.rustfmt.toml`. Checks: indent-four, block-indent, trailing-comma, blank-lines, trailing-whitespace, single-derive, formatting-rustfmt, import-sort, import-list-order, import-normalize. Source: [rustfmt, Configuring Rustfmt](https://github.com/rust-lang/rustfmt#configuring-rustfmt)

## Lint

- `clippy` Clippy. Status: official. Use: more than 800 lints in groups. The group `clippy::all` (correctness, suspicious, style, complexity, perf) is on by default. The groups `pedantic` and `restriction` are off by default. Select single lints from `restriction`, and do not turn on the full group. To make warnings fail CI, set `CARGO_BUILD_WARNINGS=deny` or `[build] warnings = "deny"` in `.cargo/config.toml`. Command: `cargo clippy`. Config: `clippy.toml`, `.clippy.toml`, or `[lints.clippy]` in `Cargo.toml`. Checks: name-conversions, doc-errors-section, doc-panics-section, doc-safety-section, module-file-path, glob-imports, expect-over-unwrap, new-and-default. Source: [Clippy, Usage](https://doc.rust-lang.org/clippy/usage.html)

## Test

- `cargo-test` cargo test. Status: official. Use: compiles and runs the unit tests, the integration tests in `tests/`, and the documentation tests. Command: `cargo test`. Config: `[[test]]` in `Cargo.toml`. Checks: none. Source: [The Rust Programming Language, Test Organization](https://doc.rust-lang.org/book/ch11-03-test-organization.html)

## Docs

- `rustdoc` rustdoc. Status: official. Use: makes HTML documentation from the doc comments, and runs the code examples as tests. Its lints, for example `broken_intra_doc_links` and `missing_crate_level_docs`, check the documentation. Command: `cargo doc`. Config: `[lints.rustdoc]` in `Cargo.toml`. Checks: none. Source: [The rustdoc book, Lints](https://doc.rust-lang.org/rustdoc/lints.html)
