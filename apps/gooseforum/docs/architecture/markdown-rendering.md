# Markdown Rendering Direction

GooseForum will keep Markdown as the canonical authoring format and use a
dual-implementation rendering strategy:

- Server rendering is authoritative for saved and public content.
- Client rendering is used for editor preview and progressive enhancement.
- The two implementations are kept aligned by a shared test specification, not
  by embedding a JavaScript runtime in the Go server.

This keeps the runtime simple while supporting client-side code highlighting
and leaving room for richer rendering such as diagrams and math.

## Goals

- Store user-authored Markdown as the source of truth.
- Render final topic and post HTML on the server with `goldmark`.
- Render editor preview on the client with `markdown-it`.
- Define a Markdown compatibility test suite that both renderers must satisfy.
- Add advanced visual features as client-side enhancements when they are needed.
- Do not render raw HTML from user Markdown as a supported contract.

## Non-Goals

- Do not store rich-text HTML as the canonical content format.
- Do not add an editor runtime to the global site bundle or to server-side
  rendering. Topic publishing loads Vditor only with the publish-page chunk.
- Do not embed Node, `goja`, or another JavaScript runtime in the Go server for
  normal Markdown rendering.
- Do not promise full compatibility with Discourse Markdown extensions.

## Rendering Model

```text
Vditor WYSIWYG
        |
        | emits Markdown
        v
Editor raw Markdown

Other composer raw Markdown
        |
        | optional client preview
        v
markdown-it preview HTML

Editor raw Markdown
        |
        | submit / save
        v
goldmark server HTML
        |
        | persisted rendered_html / page payload
        v
public topic and post display
```

The server result is the trusted result. Client preview should be close enough
for writing, but it is not the security or storage boundary.

## Markdown Compatibility Spec

The project should maintain a small corpus of Markdown fixtures under
`testdata/markdown-compat/`. Each fixture is a themed Markdown file with a
matching assertion file:

```text
testdata/markdown-compat/
  blocks.md
  blocks.json
  inline.md
  inline.json
```

Each fixture contains:

- A Markdown input.
- Expected semantic behavior.
- Allowed HTML differences when exact HTML is not important.

The suite should cover common forum content first:

- headings and generated heading IDs
- paragraphs and hard/soft line breaks
- emphasis, strong, strikethrough, inline code
- fenced code blocks
- ordered and unordered lists
- nested lists
- task lists
- blockquotes
- links and autolinks
- images
- tables
- raw HTML handling, currently treated as unsupported user markup
- escaped Markdown characters
- mixed Chinese and English punctuation

Exact HTML should only be asserted where the public contract depends on it. For
example, task list checkbox attributes and heading anchors matter; incidental
attribute order does not.

Current checks:

```bash
go test ./app/bundles/markdown2html
cd resource && pnpm exec vitest run test/markdown-compat.test.ts
```

Visible blank lines (`Current`, [MADR 0133](../../../../docs/decisions/0133-visible-blank-lines.md))
are the one intentional departure from CommonMark: between top-level blocks,
each blank line after the first in a run renders as
`<p class="gf-blank-line" aria-hidden="true"></p>`, at most three per run. Go
(`app/bundles/markdown2html/blank_lines.go`, `PostMarkdownToHTML` only),
markdown-it (`resource/src/runtime/blank-lines.ts`) and Flutter
(`core/lib/src/markdown/blank_lines.dart`) implement the same line rule and read
`packages/api-contract/fixtures/markdown-blank-lines.json`.

Relative image width (`Current`, [MADR 0131](../../../../docs/decisions/0131-relative-image-width.md))
is a destination fragment, not syntax: `![a](/file/img/a.webp#w=50)`. The server
keeps `src` verbatim and file usage tracking ignores the fragment; Web
`resource/src/styles/prose.css` (and the editor copy in `VditorOfficial.vue`)
sizes images with attribute selectors, and Flutter `GfMarkdownView` uses
`sizedImageRow` from `core/lib/src/markdown/image_width.dart`. Presets, the
160px minimum and editor snapping come from
`packages/api-contract/fixtures/markdown-image-width.json`.

## Server Responsibilities

Server rendering owns:

- final topic and post HTML
- security-sensitive normalization
- link attributes such as `target` and `rel`
- image attributes such as lazy loading and async decoding
- rendered version tracking and rebuild migrations
- SEO and no-JavaScript output

The current server renderer is `goldmark` in
`app/bundles/markdown2html`.

## Client Responsibilities

Client rendering owns:

- editor preview
- topic authoring through Vditor WYSIWYG, with Markdown emitted as the stored value
- lightweight authoring helpers for other composer surfaces
- optional post-render enhancements that do not change stored Markdown

The topic publish page loads Vditor only when its route is opened. It uses a
reduced toolbar, disables editor cache and optional preview renderers, and
packages only the required parser, icon, and locale assets into the embedded
frontend output. The toolbar includes image selection, while project-owned
validation, compression, upload, paste, and drag-and-drop handling remain in
the publish page. A separate Markdown preview is not exposed because Vditor
already provides WYSIWYG authoring. It does not use an external CDN. Vditor
HTML is editor state only; the submitted value remains Markdown.
Dark/light chrome uses Vditor `setTheme`; body text color follows via a local
`content-theme` stylesheet swap plus a CSS binding of `.vditor-reset` to
`--textarea-text-color` (Vditor's base CSS hardcodes light text color, and an
empty `preview.theme.path` would otherwise skip content-theme loading).

The current client preview renderer is centralized in
`resource/src/runtime/markdown.ts`. Pages should call this helper instead of
creating local `MarkdownIt` instances.

Current client enhancement:

- Fenced code blocks with an explicit, recognized language are highlighted
  with the Highlight.js common-language build.
- Saved topic/post HTML and Markdown editor previews use the same Vue directive
  and highlighter adapter. The adapter is loaded dynamically only after a
  `language-*` code block is detected.
- Language auto-detection is disabled. Unknown and unlabelled languages remain
  escaped plain-text code blocks, and a load failure leaves the server or
  Markdown-it output unchanged.
- Inline `$...$`/`\(...\)` and block `$$...$$`/`\[...\]`/`\begin{...}` math is rendered with KaTeX by the
  `v-math-render` directive. The KaTeX chunk (JS, CSS and fonts) is loaded
  lazily only after a math marker is detected outside code blocks, and ships
  inside the single binary via the go:embed asset pipeline. Detection uses a
  brace-balanced scan with MathJax-style inline guards (delimiters must not sit
  next to whitespace, inline math cannot span lines) so prices and shell
  variables stay literal; render failures leave the original text unchanged.
- KaTeX renders from text input only — `trust`/raw-HTML output is never
  enabled — so math content stays escaped and cannot execute script.
- Fenced ` ```mermaid ` code blocks are rendered as SVG by the
  `v-content-enhancements` directive on saved topic/post HTML, reply quotes and
  revision history, and by the Vditor toolbar preview. Its `preview.parse`
  hook synchronously claims preview-only `language-mermaid` nodes before
  Vditor calls its internal legacy adapter, then uses the same lazy chunk
  and serial render queue via `enhanceVditorMermaidPreview`. The Mermaid chunk (JS) is imported only after a
  `language-mermaid` block is detected, so pages without diagrams keep the
  base bundle unchanged, and a failed chunk load resets the cached promise so
  a later render can retry. Rendering uses strict Mermaid settings
  (`securityLevel: strict`, `suppressErrorRendering`) and follows the site
  dark/light theme: the shared instance is re-initialized whenever the theme
  flips during an SPA session, so diagrams rendered afterwards pick up the
  new theme without a page reload. Every failure — including input over
  50,000 characters — keeps the original source code block with an error
  marker. In saved content, a successful render replaces the whole `code-copy`
  wrapper (the `v-code-copy` directive wraps `<pre>` blocks), so no dangling
  copy button is left behind. In the toolbar preview, a successful render
  replaces only the preview holder contents, and disconnected stale holders
  are ignored. Server-side goldmark output and the stored Markdown are
  never modified, and the two rendering paths stay version-aligned because
  the editor preview shares the same lazy Mermaid chunk as the directive.

Client enhancement libraries should decorate already-rendered content, load
lazily (preferably by detecting matching code fences or inline markers), and
stay out of the base forum bundle until real usage justifies them. They should
not change the canonical Markdown storage format.

## Feature Policy

Add Markdown features in this order:

1. Add or update compatibility fixtures.
2. Make `goldmark` pass the server expectations.
3. Make `markdown-it` preview match the semantic behavior.
4. Add client enhancement only if static HTML is not enough.
5. Document any accepted preview/final differences.

This avoids turning editor behavior into the content contract by accident.

## Current Decision

GooseForum should continue with dual implementation:

- `goldmark` for authoritative server rendering.
- `markdown-it` for client preview.
- fixture-based compatibility tests to keep them aligned.
- Highlight.js as a client-only, explicit-language code enhancement.
- Vditor WYSIWYG as a publish-page-only authoring UI that emits Markdown.
- client-only optional renderers for diagrams and math.

The `goja` experiment is useful as a reference, but it should not replace the
current approach unless the Markdown dialect becomes too complex to keep aligned
with tests.

Math protection: the server and preview renderers now replace math segments
with unique placeholders before Markdown parsing and restore them in the
rendered HTML. This keeps typographer, emphasis parsing, and paragraph splitting
from corrupting `$...$`/`$$...$$`. Restored math segments are HTML-escaped
(`html.EscapeString` in Go, the equivalent on the markdown-it preview side) so
raw HTML inside `$...$` cannot bypass the renderer's raw-HTML filtering. The
client enhancer still scans rendered text nodes, so historical HTML created
before the rendered-version bump may keep a split inline expression literal
until posts are re-rendered.

LaTeX delimiter support (`Current`) applies to saved topic/post rendering and the
shared Markdown preview. Environment markers remain in the TeX passed to KaTeX,
so alignment and matrix syntax keep their meaning. Supported environments are
`equation`, `equation*`, `align`, `align*`, `aligned`, `gather`, `gather*`, `split`,
`cases`, `matrix`, `pmatrix`, `bmatrix`, `vmatrix`, and `Vmatrix`; `multline` is not
supported by the bundled KaTeX and stays literal. The rendered HTML version is
incremented so existing posts can be refreshed with the new delimiter protection.

The Flutter app (`Current`) applies the same segment rule: Markdown bodies swap math for tokens before
parsing and render them with `flutter_math_fork`; server HTML (Wiki, course reviews) wraps math found
in text nodes outside `pre`/`code`/`script`/`style`/`textarea`. The shared
`packages/api-contract/fixtures/markdown-math-segments.json` keeps Go, Web and Flutter on one rule.

Vditor WYSIWYG preserves these alternate delimiters in emitted Markdown, but its
inline preview still recognizes its native dollar syntax. Users who need a live
editor preview can use the existing inline/block math toolbar buttons. The
alternate-delimiter editor preview is `Planned` and is separate from read-side
rendering. Existing non-code text containing paired `\(` / `\[` delimiters now
renders as math; use inline code or fenced code for literal regex/path examples.
