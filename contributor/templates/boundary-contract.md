# Boundary contract: {{TITLE}}

- **Plan:** `{{PLAN_PATH}}`
- **Scope:** feature | change | system
- **Approved by the user on:** {{DATE}}

## Architecture

<!-- The components of the feature and how they relate. A few lines or a small diagram. -->

## Connection points

<!-- The existing code that the feature calls or plugs into. One line each: path, symbol, and how the feature uses it. -->

## API boundary layers

<!-- For each layer that the feature touches (for example UI, domain, data, network), the interface that the feature uses or adds. -->

## Frozen interfaces

<!--
The public APIs, types, schemas, and endpoints that the contributor must not change.
One line each. The boundary check reads this format:
- `path/to/file.ext`: `symbol`
Example:
- `src/api/routes.rs`: `register_routes`
-->

## Owns

<!--
The files and folders that the contributor can change. A folder ends with "/". New files go in an owned folder.
One line each. The boundary check reads this format:
- `src/feature/`
- `tests/feature_test.rs`
-->

## Acceptance criteria

<!-- The conditions for "done". Each condition must be possible to check: a command, a test, or an observable behavior. -->

## Crossings

<!-- Each approved boundary crossing: date, file or symbol, reason, and a link to the usage guide in the plan log. -->
