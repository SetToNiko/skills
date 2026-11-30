# HTML features

## Files

`*.html`, `*.htm`

## Basic

- `document-structure` Doctype, head, and body. Detect: `<!doctype\s+html|<!DOCTYPE\s+html`
- `headings-paragraphs` Headings and paragraphs. Detect: `<(h[1-6]|p)[\s>]`
- `links-images` Links and images. Detect: `<(a|img)\s`
- `lists` Lists. Detect: `<(ul|ol|li)[\s>]`
- `div-span` div and span. Detect: `<(div|span)[\s>]`
- `attributes-class-id` class and id attributes. Detect: `\s(class|id)=["']`
- `basic-forms` Forms, input, and button. Detect: `<(form|input|button)[\s>]`
- `meta-link-script` meta, link, and script elements. Detect: `<(meta|link|script)[\s>]`

## Intermediate

- `semantic` Semantic elements: header, nav, main, section, article, footer. Detect: `<(header|nav|main|section|article|aside|footer)[\s>]`
- `tables` Tables. Detect: `<(table|thead|tbody|th)[\s>]`
- `form-validation` Form validation attributes and labels. Detect: `\s(required|pattern|minlength|maxlength)[\s=>]|<label[\s>]`
- `responsive-images` Responsive images. Detect: `<picture[\s>]|\ssrcset=`
- `media` Audio and video. Detect: `<(audio|video|source|track)[\s>]`
- `data-attributes` Data attributes. Detect: `\sdata-[\w-]+=`
- `aria` ARIA roles and attributes. Detect: `\s(role|aria-[\w-]+)=`
- `viewport-meta` The viewport meta tag. Detect: `name=["']viewport["']`
- `iframe` Inline frames. Detect: `<iframe[\s>]`
- `script-loading` Script loading: defer, async, and modules. Detect: `<script[^>]*\s(defer|async|type=["']module["'])`

## Advanced

- `templates-slots` template and slot elements. Detect: `<(template|slot)[\s>]`
- `custom-elements` Custom elements. Detect: `<[a-z]+-[a-z-]+[\s>]`
- `dialog-details` dialog, details, and popovers. Detect: `<(dialog|details|summary)[\s>]|\spopover[\s=>]`
- `canvas-svg` Inline canvas and SVG. Detect: `<(canvas|svg)[\s>]`
- `preload-hints` Resource hints: preload, prefetch, preconnect. Detect: `rel=["'](preload|prefetch|preconnect|modulepreload|dns-prefetch)["']`
- `security-attrs` Security attributes: CSP, SRI, sandbox, rel=noopener. Detect: `\s(integrity|sandbox|crossorigin)=|http-equiv=["']Content-Security-Policy|rel=["'][^"']*noopener`
- `structured-data` Structured data: microdata and JSON-LD. Detect: `\sitemprop=|\sitemscope|application/ld\+json`
- `inert-contenteditable` inert and contenteditable. Detect: `\s(inert|contenteditable)[\s=>]`
