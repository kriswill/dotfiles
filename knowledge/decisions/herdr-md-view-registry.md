---
type: Decision
title: Add herdr-md View Types as Source Files Behind a Hooks Patch
description: 'Our additions to the herdr-md Markdown viewer are view types kept as plain source files in flakes/herdr/pkgs/herdr-md-views, reached through a small generic hooks patch on upstream''s lexer and renderer, so a new kind of block needs no new patch hunks; YAML front matter is the first.'
tags: [herdr, herdr-md, tooling]
status: stable
generated: { by: claude-code/fable-5.2, at: 2026-12-05T12:40:00-08:00 }
sources:
  - id: subflake-readme
    resource: ../../flakes/herdr/README.md
    title: 'flakes/herdr/README.md (the markdown viewer: patches and view types)'
  - id: views-js
    resource: ../../flakes/herdr/pkgs/herdr-md-views/views.js
    title: 'herdr-md-views/views.js (the registry, and what a view is)'
---

**Where:** [herdr sub-flake](../packages/herdr.md), which builds herdr-md
([store build](herdr-md-store-build.md)).

## Context

herdr-md has no extension point. `lex.js` turns Markdown into tokens and
splits them into blocks, one per cursor stop; `main.js`, one view class of
about 2,200 lines, draws each block in a single `switch` (`block()`) and wraps
it with the gutter, cursor and highlights in `row()`.

On 2026-12-05 Kris wanted the repo's notes to carry YAML front matter and
read well in the viewer. The first version was a patch that passed front
matter off as a table: eight hunks across both files, each a place a bump
could conflict. Kris then asked whether a view could be "an inline module
that defines the code for the view" with the viewer dispatching to it, with
an eye to trying more views (a theme-aware inline SVG renderer next).

## Decision

- **A registry, `views.js`,** lists view objects: a `name` (the block type),
  an optional marked `extension` that recognises the block, an optional
  `guard` against chunk boundaries inside it, an optional `blocks` split into
  cursor stops, a `row` description for the wrapper (padding, margins, frame)
  and a `render`.[^views-js]
- **One file per view** (`view-<name>.js`), with its tests in
  `views.test.mjs`. They are source files in
  `flakes/herdr/pkgs/herdr-md-views/`, copied into the mod by `herdr-md.nix`
  after patching.[^subflake-readme]
- **`herdr-md-views.patch` only adds hooks**, about 40 changed lines: install
  the registry's extensions, honour `guard`, tell the registry whether a
  chunk starts the document, let a view split its token or `claim` one the
  lexer already made, hand its blocks to its `render`, take its row wrapping
  from it, and run its async `prepare` once the document is on screen.
- **Views import nothing from the app.** `render` is handed the element
  builders (`div`, `h_flex`, `v_flex`, `image`, `TextView`, `Editor`) and the
  viewer instance, so a view file loads under bun and its drawing can be
  tested with stand-ins.
- **Tweaks to upstream's own drawing stay patches**: the heading scale and
  colour change upstream code rather than add a block type.

## Consequences

Front matter is `view-frontmatter.js`, drawn by its own code: a grey box with
a row per YAML line. The patch that replaced it is a quarter the size and no
longer touches table drawing. A bump conflicts only if upstream rewrites one
of the hook sites.

A view's rows are their own block type, so the viewer's table-only behaviour
doesn't apply to them: copying a selection takes the rows' source text, and
the picker's preview counts each row as a block.

A view that needs something the hooks don't offer means widening the patch
once, for every view after it. The second view did exactly that the same
day: theme-aware SVG (`view-svg.js`) added `claim` and `prepare`, ten more
changed lines. It takes GitHub's two forms, a single SVG with
`@media (prefers-color-scheme: …)` rules and `<picture>` with a source per
scheme, resolves them for one scheme and has the app draw the resolved copy
from the mod's cache. Kris fixed the scheme at dark for now ("if the viewer
is not theme aware, maybe we patch that in later"). Checked on k: both forms
draw in their dark variants, and a figure asked for at 1.75 times its size
stays sharp, so the app rasterises at the size shown.

CSS variables and `light-dark()` followed, also the same day, with no
change to the patch: a view's helper is one more source file
(`svg-css.js`). The app's image loader painted every `var()` colour black,
so the view replaces each with its value before the file is drawn. It does
that by rewriting text, not by running a cascade: a variable's value is
exact when it comes from a `style` attribute up the tree, from the rule
using it, or from the root, and a guess (the last rule to set it) when it
is scoped by some other selector. A real cascade would mean matching
selectors against an element tree and rewriting rules per element, which
is a CSS engine; root-level variables switched by a media query are what
theme-aware SVGs use in practice. One finding shaped the output: the
loader stops reading a rule or a `style` attribute at a `--x:` declaration
and drops everything after it, so the copy it draws has none.

[^subflake-readme]: flakes/herdr/README.md
[^views-js]: herdr-md-views/views.js
