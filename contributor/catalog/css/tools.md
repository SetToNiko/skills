# CSS tools

The CSS Working Group of the W3C makes the specifications. It does not make a formatter or a linter. The status `documented` means that MDN names or describes the tool.

## Format

- `prettier` Prettier. Status: documented. Use: formats CSS, SCSS, and Less. MDN formats its CSS examples with Prettier. Command: `npx prettier --check "**/*.css"`. Config: `.prettierrc.json`. Checks: formatter, double-quotes. Source: [Guidelines for writing CSS code examples, Choosing a format](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#choosing_a_format)
- `biome-format` Biome formatter. Status: community. Use: formats CSS with the same tool as JavaScript and JSON. Command: `npx @biomejs/biome format .`. Config: `biome.json`. Checks: formatter, double-quotes. Source: [Biome CSS rules](https://biomejs.dev/linter/css/rules/)

## Lint

- `stylelint` Stylelint. Status: community. Use: finds errors and checks conventions in CSS. The shared configuration `stylelint-config-standard` turns on a set of rules. Turn on more rules for this catalog: `selector-pseudo-element-colon-notation`, `color-hex-length` (`"long"`), `color-function-notation`, `color-function-alias-notation`, `media-feature-range-notation`, `font-family-no-missing-generic-family-keyword`, `declaration-no-important`, `shorthand-property-no-redundant-values`, `keyframe-selector-notation`, `import-notation` (`"string"`), `selector-not-notation`, `no-descending-specificity`, `no-invalid-position-at-import-rule`, `declaration-block-no-duplicate-properties`, `block-no-empty`, `comment-no-empty`, `comment-whitespace-inside`. Command: `npx stylelint "**/*.css"`. Config: `stylelint.config.mjs`. Checks: double-colon-pseudo-elements, hex-long, color-modern-syntax, media-range-syntax, font-generic-family, avoid-important, shorthand-shortest, keyframe-selectors, import-plain-string, selector-lists, specificity-order, import-first, no-redundant-code, no-syntax-errors, comment-spacing. Source: [Stylelint, Getting started](https://stylelint.io/user-guide/get-started)
- `biome-lint` Biome linter. Status: community. Use: lints CSS. The rules `useGenericFontNames`, `noImportantStyles`, `noDescendingSpecificity`, `noInvalidPositionAtImportRule`, `noDuplicateProperties`, `noEmptyBlock`, and `useBaseline` agree with rules of this catalog. Command: `npx @biomejs/biome lint .`. Config: `biome.json`. Checks: font-generic-family, avoid-important, specificity-order, import-first, no-redundant-code, baseline-features. Source: [Biome CSS rules](https://biomejs.dev/linter/css/rules/)
- `w3c-css-validator` W3C CSS Validation Service. Status: official. Use: finds syntax errors in a stylesheet, from a URI, a file upload, or direct input. Command: none. Config: none. Checks: no-syntax-errors. Source: [W3C CSS Validation Service](https://jigsaw.w3.org/css-validator/)

## Debug

- `browser-devtools` Browser developer tools (Inspector and CSS editor). Status: documented. Use: shows the rules that apply to an element in the order of specificity, turns declarations on and off, and edits values live. Command: none. Config: none. Checks: none. Source: [What are browser developer tools?, The Inspector: DOM explorer and CSS editor](https://developer.mozilla.org/en-US/docs/Learn_web_development/Howto/Tools_and_setup/What_are_browser_developer_tools#the_inspector_dom_explorer_and_css_editor)
