# CSS features

## Files

`*.css`, `*.scss`, `*.sass`, `*.less`

## Basic

- `selectors` Type, class, and id selectors. Detect: `^\s*[.#]?[a-zA-Z][\w-]*\s*\{`
- `box-model` Margin, padding, border, width, and height. Detect: `^\s*(margin|padding|border|width|height)\s*:`
- `colors-text` Colors and text properties. Detect: `^\s*(color|background(-color)?|font(-\w+)?|text-\w+|line-height)\s*:`
- `units` Units: px, em, rem, and percent. Detect: `\d(px|em|rem|%)\b`
- `display` display: block, inline, and none. Detect: `display\s*:\s*(block|inline|inline-block|none)`
- `pseudo-classes` Basic pseudo-classes: hover, focus, active. Detect: `:(hover|focus|active|visited)\b`
- `comments` Comments. Detect: `/\*`

## Intermediate

- `flexbox` Flexbox. Detect: `display\s*:\s*(inline-)?flex\b|\bflex(-\w+)?\s*:`
- `grid` CSS grid. Detect: `display\s*:\s*(inline-)?grid\b|\bgrid-template`
- `media-queries` Media queries. Detect: `@media\b`
- `custom-properties` Custom properties (CSS variables). Detect: `--[\w-]+\s*:|var\(--`
- `positioning` Positioning and z-index. Detect: `position\s*:\s*(absolute|relative|fixed|sticky)|\bz-index\s*:`
- `transitions` Transitions. Detect: `\btransition(-\w+)?\s*:`
- `pseudo-elements` Pseudo-elements: before, after. Detect: `::?(before|after|placeholder|marker)\b`
- `structural-selectors` Combinators and structural pseudo-classes. Detect: `:(nth-child|nth-of-type|first-child|last-child|not)\(|\s>\s`
- `calc` calc(). Detect: `\bcalc\(`
- `transforms` Transforms. Detect: `\btransform\s*:`
- `font-face` Web fonts with @font-face. Detect: `@font-face\b`
- `sass-nesting` Sass or native nesting. Detect: `^\s+&[\w:.-]`

## Advanced

- `animations` Keyframe animations. Detect: `@keyframes\b|\banimation(-\w+)?\s*:`
- `container-queries` Container queries. Detect: `@container\b|\bcontainer(-type|-name)?\s*:`
- `cascade-layers` Cascade layers. Detect: `@layer\b`
- `has-is-where` :has(), :is(), and :where(). Detect: `:(has|is|where)\(`
- `clamp-minmax` clamp(), min(), and max(). Detect: `\b(clamp|min|max)\(`
- `logical-properties` Logical properties. Detect: `\b(margin|padding|inset|border)-(inline|block)(-start|-end)?\s*:`
- `supports` Feature queries with @supports. Detect: `@supports\b`
- `subgrid` Subgrid. Detect: `\bsubgrid\b`
- `scroll-snap` Scroll snap. Detect: `\bscroll-snap-\w+\s*:`
- `sass-advanced` Sass mixins, functions, and control flow. Detect: `@(mixin|include|function|each|for|if|use|forward)\b`
- `color-functions` Modern color functions. Detect: `\b(oklch|oklab|color-mix|lch|lab)\(`
