# CSS practices

## Cascade and specificity

- `plan-styles` Plan the styles before you write much CSS, and avoid too many overrides. Level: recommended. Source: [Guidelines for writing CSS code examples, Plan your CSS](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#plan_your_css). Check: review
- `low-specificity` Keep the specificity of selectors as low as possible. A more specific selector is an exception. Level: recommended. Source: [Specificity, The :is(), :not(), :has() and CSS nesting exceptions](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascade/Specificity#the_is_not_has_and_css_nesting_exceptions). Check: review
- `specificity-hack-comment` When you increase specificity with `:is()`, `:not()`, `:has()`, or a duplicate selector, add a comment that tells why. Use a duplicate selector rarely. Level: required. Source: [Specificity, Increasing specificity by duplicating selector](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascade/Specificity#increasing_specificity_by_duplicating_selector). Check: review
- `controlled-specificity` Do not cause specificity changes that surprise the reader, for example with too many `:where()` or with duplicate selectors. Change the order of the declarations, or use an ID selector where an ID has a reason. Level: recommended. Source: [Guidelines for writing CSS code examples, Controlling specificity](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#controlling_specificity). Check: review
- `library-low-specificity` In CSS for other developers, such as a library, use the lowest possible specificity, for example with `:where()`. Level: recommended. Source: [Specificity, The :where() exception](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascade/Specificity#the_where_exception). Check: review

## !important

- `avoid-important` Do not use `!important` to override specificity. Use it only as the last option. Exception: an important declaration for a UI requirement, with a comment that tells why. Level: recommended. Source: [!important, Best practices](https://developer.mozilla.org/en-US/docs/Web/CSS/Reference/Values/important#best_practices). Check: violation `![ \t]*important\b`
- `important-comment` For each `!important`, write a comment that tells the maintainers why the declaration is important and that they must not override it. Level: required. Source: [Specificity, The !important exception](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascade/Specificity#the_!important_exception). Check: review
- `no-important-in-libraries` Never use `!important` in a plugin or a framework that other developers use and cannot control. Level: required. Source: [Specificity, The !important exception](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascade/Specificity#the_!important_exception). Check: review
- `third-party-in-layer` To override third-party CSS, import it into a cascade layer, and do not use `!important`. If the third-party CSS has important declarations, declare a layer with the overrides first. Level: recommended. Source: [Specificity, Precedence over third-party CSS](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascade/Specificity#precedence_over_third-party_css). Check: review

## Features

- `baseline-features` Use a modern CSS feature when it is Baseline, which means that Chrome, Edge, Firefox, and Safari support it. Level: recommended. Source: [Guidelines for writing CSS code examples, Use modern CSS features when supported](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#use_modern_css_features_when_supported). Check: review
- `no-deprecated-features` Do not use features that are not standard, deprecated, or obsolete. Use a prefixed feature only when the standard feature is not available. Level: required. Source: [Guidelines for writing CSS code examples, Follow common best practices](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#follow_common_best_practices). Check: review
- `vendor-prefix-workaround` Use the vendor-prefixed syntax only to work around differences between implementations. Level: recommended. Source: [CSS Snapshot 2026, Vendor-prefixing unstable features](https://www.w3.org/TR/css-2026/#unstable-syntax). Check: review
- `no-syntax-errors` Do not write syntax errors, because the browser ignores the declaration that has the error. Level: required. Source: [Guidelines for writing CSS code examples, Follow common best practices](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#follow_common_best_practices). Check: tool `npx stylelint "**/*.css"`
- `no-redundant-code` Do not write code that has no effect, such as repeated properties, empty declarations, empty comments, or selectors that match no element. Level: required. Source: [Guidelines for writing CSS code examples, Follow common best practices](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#follow_common_best_practices). Check: tool `npx stylelint "**/*.css"`

## Media queries

- `media-ranges-exclusive` Write alternative styles for ranges of width or height so that exactly one style applies at each value. The width and the height can be fractions. Level: recommended. Source: [Guidelines for writing CSS code examples, Range syntax](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#range_syntax). Check: review

## Accessibility

- `reduced-motion` When the user sets `prefers-reduced-motion: reduce`, turn off the motion animations, also the animations that a user action starts. Exception: an animation that is necessary for the function or for the information. Level: recommended. Source: [Using media queries for accessibility, Reduced motion](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Media_queries/Using_for_accessibility#reduced_motion). Check: review
- `color-accessibility` Make sure that people with a color vision deficiency can see the difference between the colors that identify elements. Give text a contrast ratio of 4.5:1 or more. Level: recommended. Source: [Guidelines for writing CSS code examples, Choosing colors](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#choosing_colors). Check: review
