# CSS style

CSS has no official style guide. The rules in this file come from the MDN "Guidelines for writing CSS code examples". MDN writes these guidelines for its own examples. A project can use other decisions in its project notes.

## Casing

- `lowercase-identifiers` Use lowercase for all identifiers, such as selectors, functions, and keywords, and use kebab-case for custom identifiers. Exception: the SVG keywords in camelCase, such as `currentColor`. Level: recommended. Source: [Guidelines for writing CSS code examples, Casing](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#casing). Check: violation `^[ \t]*-?-?[a-z][a-z0-9-]*[A-Z][A-Za-z0-9-]*[ \t]*:[ \t]`

## Comments

- `comment-spacing` Put a space after `/*` and before `*/`. Level: recommended. Source: [Guidelines for writing CSS code examples, Comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#comments). Check: violation `/\*[^ \t*!]|[^ \t*]\*/`
- `comment-own-line` Put each comment on its own line, above the code that it describes. Level: recommended. Source: [Guidelines for writing CSS code examples, Comments](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#comments). Check: violation `[;{][ \t]*/\*`
- `comment-purpose` Write a comment only for code that does not document itself, for example a decision that you made for a reason. Level: recommended. Source: [Organizing your CSS, Comment your CSS](https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Styling_basics/Organizing#comment_your_css). Check: review

## Whitespace

- `empty-line-between-blocks` Put an empty line between declaration blocks. Use empty lines between properties only to separate clear groups. Exception: you can omit the empty line between blocks that are closely related, such as variants of one utility class. Level: recommended. Source: [Guidelines for writing CSS code examples, Empty lines](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#empty_lines). Check: review
- `formatter` Use a code formatter for indentation and whitespace. MDN uses Prettier with its own configuration file. Level: recommended. Source: [Guidelines for writing CSS code examples, Choosing a format](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#choosing_a_format). Check: tool `npx prettier --check "**/*.css"`

## Colors

- `color-notation` Use a common named color when the exact color is not important. For a specific color, use `rgb()`. Use `hsl()` only where it has a meaning, such as a color wheel or a gradient. Level: recommended. Source: [Guidelines for writing CSS code examples, Choosing a notation](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#choosing_a_notation). Check: review
- `hex-long` Write a hex color with six or eight digits, not with three or four digits. Level: recommended. Source: [Guidelines for writing CSS code examples, Choosing a notation](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#choosing_a_notation). Check: violation `:[^{;]*#[0-9a-fA-F]{3,4}[ \t]*(;|,|\)|!|$)`
- `color-modern-syntax` Use the space-separated syntax, such as `rgb(31 41 59 / 0.26)`, and use `rgb()` and `hsl()`, not `rgba()` and `hsla()`. Level: recommended. Source: [Guidelines for writing CSS code examples, Choosing a notation](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#choosing_a_notation). Check: violation `\b(rgba|hsla)\(|\b(rgb|hsl)\([^)]*,`
- `color-number-parameters` Use numbers for color parameters and for alpha, not percentages or degrees. Exception: use percentages or degrees where they have a meaning, such as in animations, gradients, or calculations. Level: recommended. Source: [Guidelines for writing CSS code examples, Color parameters](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#color_parameters). Check: review
- `color-omit-alpha-one` Do not write an alpha value of `1`. Level: recommended. Source: [Guidelines for writing CSS code examples, Color parameters](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#color_parameters). Check: violation `\b(rgb|hsl)a?\([^)]*/[ \t]*(1|1\.0+|100%)[ \t]*\)`

## Fonts

- `font-generic-family` Always end a `font-family` list with a generic family name, such as `sans-serif`. Exception: a web-safe font. Level: required. Source: [Guidelines for writing CSS code examples, Specifying font families](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#specifying_font_families). Check: tool `npx stylelint "**/*.css"`
- `font-weight-keywords` Use `normal` in place of `400`, and `bold` in place of `700`. Exception: keep the number for the range of a variable font, or for consistency with similar declarations. Level: recommended. Source: [Guidelines for writing CSS code examples, Specifying font weights](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#specifying_font_weights). Check: review

## Lengths

- `relative-units` Use relative units, such as `em`, `rem`, percentages, and viewport units, as the default. Level: recommended. Source: [Guidelines for writing CSS code examples, Use flexible/relative units](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#use_flexiblerelative_units). Check: review

## Strings

- `double-quotes` Where quotes are optional, use double quotes, for example in attribute selectors, `url()`, and font names. Level: recommended. Source: [Guidelines for writing CSS code examples, Strings](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#strings). Check: violation `^[^"/]*'[^'"]*'`
- `import-plain-string` Write `@import` with a plain string, such as `@import "style.css";`, not with `url()`. Level: recommended. Source: [Guidelines for writing CSS code examples, Strings](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#strings). Check: violation `@import[ \t]+url\(`

## Selectors

- `double-colon-pseudo-elements` Use two colons for pseudo-elements, such as `::before`, not one colon. Level: recommended. Source: [Guidelines for writing CSS code examples, Old pseudo-element selectors](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#old_pseudo-element_selectors). Check: violation `(^|[^:]):(before|after|first-line|first-letter)\b`
- `class-selectors` Use class selectors for styles, and keep IDs for JavaScript and for page anchors. Exception: use an ID selector where an ID has a reason, also to control specificity. Level: recommended. Source: [Guidelines for writing CSS code examples, Use class selectors](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#use_class_selectors). Check: review
- `selector-lists` Use `:is()`, `:where()`, and `:not()` to make selectors shorter, for example `input:not(:checked, :disabled)`, not `input:not(:checked):not(:disabled)`. Level: recommended. Source: [Guidelines for writing CSS code examples, Complex selector lists](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#complex_selector_lists). Check: violation `:not\([^)]*\):not\(`

## Media queries

- `media-range-syntax` Use the range syntax, such as `(width >= 480px)`, not the `min-` and `max-` prefixes. Level: recommended. Source: [Guidelines for writing CSS code examples, Range syntax](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#range_syntax). Check: violation `@media[^{]*\((min|max)-(width|height|aspect-ratio|resolution)[ \t]*:`

## Shorthand properties

- `shorthand-when-all-set` Use the shorthand property when all its longhand properties have a value that is not the default. Exception: when only some longhand properties have a value that is not the default, the shorthand is optional. Level: recommended. Source: [Guidelines for writing CSS code examples, Shorthand properties](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#shorthand_properties). Check: review
- `shorthand-shortest` Use the shortest syntax of a shorthand, such as `margin: 1em;`, not `margin: 1em 1em;`. Level: recommended. Source: [Guidelines for writing CSS code examples, Shorthand properties](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#shorthand_properties). Check: tool `npx stylelint "**/*.css"`
- `shorthand-order` Write the values of a shorthand in the canonical order, such as `border: 1px solid red;`. Level: recommended. Source: [Guidelines for writing CSS code examples, Shorthand properties](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#shorthand_properties). Check: review
- `shorthand-no-mix` For one property, use the shorthand or its longhand properties, never the two together. Level: required. Source: [Guidelines for writing CSS code examples, Shorthand properties](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#shorthand_properties). Check: review

## Animations

- `keyframe-selectors` In a `@keyframes` rule with only the first and the last frame, use `from` and `to`. In a rule with frames between them, use `0%` and `100%`. Level: recommended. Source: [Guidelines for writing CSS code examples, Keyframe selectors](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#keyframe_selectors). Check: tool `npx stylelint "**/*.css"`
