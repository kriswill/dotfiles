# Architecture report · visual contract

Read [html-doc](../html-doc/SKILL.md) first. It owns the theme, navigation,
colour variables, diagram rules and verifier. Treat the review as a reference
with a contents rail. Start with one finding, the scope, revision, date, and a
short legend. Let the reader compare the designs without opening a repository,
a video or another page. Include the evidence, not just links to it.

## Reproducible path

Write your own Markdown using [the fictional example](example.md) as a pattern.
Use one plain-text `#` title, short unique `##` sections for the scope, each
candidate and the recommendation. Keep section names stable across revisions.
Start each candidate with `**Strong**`, `**Worth exploring**` or
`**Speculative**` alone on a line. Supply consecutive fenced `before` and
`after` blocks, one node per line, in flow order. Prefix only where meaningful:

| Syntax | Meaning | Encoding |
| --- | --- | --- |
| Plain line | Module or caller | Solid box, blue directional arrow |
| `~ ` | Seam | Dashed rule and explicit label |
| `! ` | Leaked knowledge or decision | Orange left edge and label |
| `+ ` | Proposed deep module | Heavy aqua edge and label |

Keep entry point and observable result aligned across the pair. Show where
knowledge moved. Use specific verbs. Never encode meaning only by colour.
A badge describes confidence, not urgency. Explain what would falsify the
recommendation and state what was not tested.

Run from a **new private output directory** with `review.md` already written:

```sh
S="$HOME/.agents/skills"
bun --no-install --no-env-file "$S/improve-codebase-architecture/scripts/render.ts" review.md index.html --preview
bun --no-install --no-env-file "$S/html-doc/scripts/verify.ts" index.html
```

`--preview` adds the Designs breadcrumb and index metadata only. Omit it for a
local file. The renderer reads the installed `html-doc` assets, removes the
network font import, generates the rail, and refuses existing output. It is a
starter for linear flows, not a parser for arbitrary Markdown: no raw HTML,
images or local links. Use HTTPS citations only. Keep the reasoning in the
Markdown, even if you draw custom figures.

For branching dependencies, use paired inline SVG or CSS instead of flattening
branches into a sequence. Follow `html-doc` directly for that edition. Give
SVG a unique ID, scoped selectors, `viewBox`, accessible title and description;
use `var(--ink)`, `var(--panel)`, `var(--rule)`, `var(--muted)`, `var(--accent)`,
`var(--orange)` and `var(--aqua)` for the same roles. Stack comparisons on
narrow screens. No external diagram renderer, font, stylesheet or script.

Run the verifier on the **final** HTML. Exercise the rail, anchors and theme
switch, compare both themes at desktop and phone widths, inspect diagram text
and lines for clipping, and check the source for accidental disclosures.
Report the outcome and limits. For Preview use its staging checks as well.
