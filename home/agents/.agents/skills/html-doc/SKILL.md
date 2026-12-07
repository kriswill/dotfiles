---
name: html-doc
description: Author or edit a standalone HTML document (a runbook, operator's manual, report, or reference page meant to be opened directly in a browser rather than served by an app). Applies the house dark/light theme, seeded from the system preference, with a persisted icon toggle, and decides whether the document gets the house contents rail (a collapsible sidebar of its sections). Use whenever writing a .html file that a person will read, including edits to an existing one that lacks the theme or has outgrown its layout.
---

# Standalone HTML documents

Every standalone HTML document gets a dark/light theme. It starts from the
reader's system preference and can be flipped with an icon toggle, whose choice
persists. These documents are read on whatever machine and at whatever hour,
and a hardcoded white page is a real irritation at night.

There is no visible "auto" mode: the system preference seeds the initial value
and is never shown as a state the reader selects. Do not add one.

This is not optional and not something to ask about -- apply it by default.

## What to do

1. Read `assets/theme.html`.
2. Copy its three fragments into the document **verbatim**:
   - **Fragment 1** into `<style>`, at the top. It opens with the house style
     (font import, palette, type rule; see "House style" below): the only part
     a document may change.
   - **Fragment 2** into `<head>`, after `</style>`. It must be in `<head>`.
   - **Fragment 3** as the first thing inside `<body>`.
3. Make every colour in the document resolve through a `var(--...)` from
   fragment 1. A hardcoded hex anywhere else is the bug this skill exists to
   prevent -- it will look correct in one theme and wrong in the other.
4. Decide whether the document gets a contents rail (next section).

## House style

A dark dashboard look; the light theme is derived from it. The fragments carry
the fonts and colours. Use them by role:

| Role | Variable |
| --- | --- |
| links, the main series, a path to follow | `--accent` (blue) |
| now, attention, the one figure that matters | `--orange` |
| done, passing, good | `--aqua` |
| inactive marks, background bars | `--grey` |
| secondary text, axis and table labels | `--muted` |

Type: Inter for prose; IBM Plex Mono for code, figures, labels and table heads.
These complete the look, in the document's own rules:

1. `h1` states the finding in one sentence: Inter 600, about 36px, `text-wrap: balance`.
2. `h2` is a label over a hairline: Plex Mono 500, 14px, uppercase, `letter-spacing: .12em`.
3. Big figures: Plex Mono 500, `font-variant-numeric: tabular-nums`.
4. Table heads: Plex Mono 400, 13px, `--muted`; rows split by `--rule` hairlines.
5. No logo, no gradients, no shadows on content.

Do not retype the fragments from memory or reimplement the toggle. Copying is
the entire point: it is what makes two documents written months apart behave
the same way.

## Contents rail: decide per document

A long document gets a contents rail: its sections listed down a fixed panel on
the left, headed by the page title (which links back to the top), with the
section in view marked as the reader scrolls and a toggle in the top-left
corner. A jump to a section ends with a "you are here" pin and beam in the
margin beside it. The header of `assets/toc.html` describes the behaviour in
full. The rail pays off when readers move around a document instead of reading
it once from the top; anywhere else it is clutter.

Add it when any of these hold:

- five or more `h2` sections;
- more than about three screens of body (roughly 1,500 words, or a few large
  tables or code blocks);
- it is a reference people return to and jump into: a manual, runbook,
  operator's guide, architecture or design document.

Leave it out when:

- the document fits in one or two screens, or has three sections or fewer;
- it is read once, start to finish: a status update, a one-off report, a
  letter, a single short procedure;
- the first screen is the point: a dashboard, one diagram, a form.

In between (four sections, moderate length), add it only if the sections have
subsections a reader would jump between.

Decide again whenever an edit changes the document's shape. An edit that pushes
a document over the line adds the rail; one that shrinks it well under removes
all four fragments, never some of them. An older document with an in-flow
contents box (a list of links under the title) gets the rail in its place if it
qualifies. The verifier prints the section and word counts, with a NOTE when a
document without a rail looks like it needs one or a document with one looks
too short for it.

### Adding the rail

1. Read `assets/toc.html`.
2. Copy TOC fragments 1 to 3 **verbatim**, each right after its theme
   counterpart:
   - **Fragment 1** into `<style>`, after theme fragment 1 and before the
     document's own rules.
   - **Fragment 2** into `<head>`, after theme fragment 2.
   - **Fragment 3** into `<body>`, after theme fragment 3.

   `bun <this skill's directory>/scripts/sync.ts --add-rail <file.html>` does
   exactly this. Add `--panel` and `--shadow` to the document's three palette
   blocks first if its palette predates them (copy them from
   `assets/theme.html`).
3. Fill in **fragment 4**, the skeleton, the only part written per document:
   - the rail's first link is the page title, `href="#top"`, with the `h1`'s
     text (shortened if long);
   - then one `<li>` per `h2`, in document order, with a nested `<ol>` for the
     `h3`s a reader would jump to (not every `h3`);
   - entry text is the heading cut to a few words, plain text with no number:
     CSS numbers the top-level entries 01, 02, ... and the headings can keep
     their own numbers;
   - `<main class="page" id="top">` wraps all of the content, with
     `<div id="here" ...>` as its first child, before the `h1`.
4. Give every `h2` a short kebab-case id, and every `h3` in the rail one too.
   An `h2` that should stay off the rail takes `data-toc-skip`.
5. The column is `.page`, 56rem wide. To change the width, add a `.page` rule
   to the document's own styling. Never put `max-width` on `body`: the rail's
   gutter is `body`'s left padding.

To take the rail out, delete the copies of fragments 1 to 3, the `nav`, and the
`#here` div, and give the column its own styling again.

## When an asset changes

Documents carry copies of the fragments, so a change to `assets/theme.html` or
`assets/toc.html` reaches a document only when it is copied in again. After
changing an asset, run

```sh
bun <this skill's directory>/scripts/sync.ts <file.html> [...]
```

over every document built on it. `git grep -l 'id="theme-toggle"' -- '*.html'
':!**/skills/html-doc/**'` finds the tracked ones. It finds each copy by its first and last lines and replaces it,
and leaves a document's own palette colours alone; a colour new to the asset's
palette is added to each document's three blocks by hand. Then run the
verifier on each.

## Inline SVG diagrams

If the document embeds an SVG, give the `<svg>` an id and scope every rule in its
`<style>` to that id (`#diagram .box { ... }`). A stylesheet inside inline SVG is
**not** scoped to the SVG -- bare `.box` or `text` selectors leak into the whole
page. Map the diagram's own variables onto the page palette on that id, so the
theme toggle drives the diagram too:

```css
#diagram { --fg: var(--ink); --line: var(--rule); --box: var(--bg); }
```

Do not map a variable to itself (`--muted: var(--muted)`) -- that is a cycle and
resolves to nothing. If the diagram and the page already use the same name, just
let it inherit.

Never write a literal `style` tag inside a CSS comment in that stylesheet. The
parser treats it as a real element even inside `/* ... */`, which nests a second
stylesheet, silently drops every rule after it, and paints the diagram in initial
black. The balanced-tag check in the verifier below catches exactly this.

## Adding colours

If the document needs a colour the palette lacks, add it to **all three**
blocks in fragment 1 (`:root`, the `prefers-color-scheme` block, and
`:root[data-theme="dark"]`). A variable defined in only one block silently
falls back to the light value.

## Inline code and tables

Two rough edges show up in almost every document and neither is visible until a
browser lays the text out.

**A short code token must never split across lines.** `.viz-root` broken after
the hyphen renders as two separately-boxed fragments and reads as two different
identifiers. Default inline code to `nowrap`, and keep `box-decoration-break`
for the rare token that still has to wrap:

```css
  code {
    white-space: nowrap;
    -webkit-box-decoration-break: clone;
    box-decoration-break: clone;
  }
  /* Escape hatch: a long path or URL in a narrow column, where wrapping beats
     overflowing. Opt in per element -- never make this the default.
     An ATTRIBUTE, not a class: `.wrap` is the most common name for a page
     container, and `<code class="wrap">` would silently inherit its
     max-width/margin/padding and render as a huge centred block. */
  code[data-wrap] { white-space: normal; overflow-wrap: anywhere; }
  /* Let the CELL rewrap around a wide token instead of stretching the table. */
  th, td { overflow-wrap: break-word; }
```

Rule of thumb: a token over ~24 characters in a table cell or a narrow grid
column gets `<code data-wrap>`. Everything shorter stays whole.

More generally: **a single-word utility class on an inline element is a
collision waiting to happen** -- `wrap`, `box`, `note`, `code` are all in use
as layout classes somewhere. Use an attribute or a namespaced name.

**Give a multi-column table explicit widths** when its columns hold different
kinds of content (a short key beside two prose columns). Left to itself the
browser sizes columns from content and produces ragged, uneven wrapping:

```html
<colgroup><col style="width:24%"><col style="width:34%"><col></colgroup>
```

Neither of these is machine-checkable -- they are what you look for when you
render the document (see below).

## Verify before reporting done

Run the verifier against the finished file:

```sh
bun <this skill's directory>/scripts/verify.ts <file.html>
```

It catches the failure modes that are invisible on a light-mode screen -- a
colour that bypassed the palette, a variable missing from a theme, a script
that does not parse -- and checks that every fragment was copied verbatim from
`assets/`. Retyped fragments drift: one document carried a sun icon with two
wrong line ends until this check existed. For a document with a contents rail
it also checks the skeleton: the title link first, every entry resolving to an
`h2` or `h3` in document order, every `h2` listed, and `main` opening with
`#here`.

Every line must read `ok`. A `NOTE` is advice on the rail decision, not a
failure. The script exits 1 on any `FAIL`.

The verifier checks colour and script, not layout. **Open or screenshot the
finished document and look at it** -- in both themes -- for the things it
cannot see:

- inline code split across a line break (see above);
- an element that inherited styling from a class it did not mean to share --
  the symptom is a small inline thing rendering huge, centred, or overlapping;
- a table column so narrow it wraps every cell to three lines, or one so wide
  it leaves the others cramped;
- text overlapping shapes, or spilling past a `viewBox`, in any inline SVG;
- anything that reads correctly in one theme and wrongly in the other;
- with a rail: the rail beside the column at 1440px wide, the rail closed at
  900px, and entries short enough to fit on one line.

### Rendering headless

Headless Helium takes the screenshots: `--headless=new --use-mock-keychain
--user-data-dir=<fresh dir> --window-size=W,H --screenshot=<file.png>`, with
`--blink-settings=preferredColorScheme=0` for dark and `=1` for light. Three
traps cost time on the rail:

- **A scrolled page does not paint reliably** (blank regions, the top shown
  instead). To look at a section further down, make the window tall enough to
  hold the whole page and crop: `magick in.png -crop WxH+X+Y +repage out.png`.
- **Under `--virtual-time-budget` no animation frames run**, so transitions
  and animations never advance and anything that fades in stays invisible.
  Add `--force-prefers-reduced-motion` to see the resting state.
- **Scroll events do not fire on their own there.** To test behaviour (which
  rail entry is marked, whether `#here` is on), inject a probe script into a
  copy that clicks links on a timer, dispatches
  `window.dispatchEvent(new Event("scroll"))`, and writes what it finds into a
  `<pre>`. Read it with `--dump-dom` and a `--virtual-time-budget`. Put
  `html { scroll-behavior: auto }` in the copy, because smooth scrolling does
  not advance either.

## Why the theme and the rail are shaped the way they are

The rationale for each design choice is in the comment headers of the assets:
`assets/theme.html` (why the theme is always explicit, why source order
matters, why the icon shows the theme you would switch to) and
`assets/toc.html` (why the tracking line is fixed, why a jump holds the
tracker, why the landing avoids `requestAnimationFrame`). Read the header
before changing anything in that asset.
