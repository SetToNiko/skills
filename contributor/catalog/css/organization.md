# CSS organization

## Stylesheets

- `common-styles-first` Put the common styles first in the stylesheet, before the styles of specific components or pages. Level: recommended. Source: [Organizing your CSS, Create logical sections in your stylesheet](https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Styling_basics/Organizing#create_logical_sections_in_your_stylesheet). Check: review
- `section-comments` Put a block of comments between the logical sections of a stylesheet, so that a reader can find each section quickly. Level: recommended. Source: [Organizing your CSS, Comment your CSS](https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Styling_basics/Organizing#comment_your_css). Check: review
- `split-large-stylesheets` Break a large stylesheet into several smaller stylesheets. Level: recommended. Source: [Organizing your CSS, Break large stylesheets into multiple smaller ones](https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Styling_basics/Organizing#break_large_stylesheets_into_multiple_smaller_ones). Check: review
- `team-style-guide` When the project has a style guide, follow it. The style guide of the team wins over personal preferences. Level: recommended. Source: [Organizing your CSS, Does your project have a coding style guide?](https://developer.mozilla.org/en-US/docs/Learn_web_development/Core/Styling_basics/Organizing#does_your_project_have_a_coding_style_guide). Check: review
- `import-first` Put all `@import` rules before all other at-rules and style rules. Exception: `@charset` and `@layer` statement rules can come before them. Level: required. Source: [CSS Cascading and Inheritance Level 5, Importing style sheets](https://www.w3.org/TR/css-cascade-5/#at-import). Check: tool `npx stylelint "**/*.css"`

## Order of rules and declarations

- `specificity-order` Put a rule with a higher specificity after the rules with a lower specificity. Level: recommended. Source: [Guidelines for writing CSS code examples, Ordering](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#ordering). Check: tool `npx stylelint "**/*.css"`
- `related-properties-together` Keep related properties together in a declaration block. Level: recommended. Source: [Guidelines for writing CSS code examples, Ordering](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#ordering). Check: review
- `custom-properties-first` Declare the custom properties at the top of a declaration block. Level: recommended. Source: [Guidelines for writing CSS code examples, Ordering](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#ordering). Check: review
- `custom-properties-root` Declare the global custom properties on the `:root` pseudo-class. Exception: you can declare a custom property on a smaller scope when you have a reason to limit its scope. Level: recommended. Source: [Using CSS custom properties, Using the :root pseudo-class](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascading_variables/Using_custom_properties#using_the_root_pseudo-class). Check: review

## Media queries

- `mobile-first` Write the styles for narrow screens first. Then add the styles for wider screens in the media queries that follow. Level: recommended. Source: [Guidelines for writing CSS code examples, Mobile-first media queries](https://developer.mozilla.org/en-US/docs/MDN/Writing_guidelines/Code_style_guide/CSS#mobile-first_media_queries). Check: review
