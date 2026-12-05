// Ours (kriswill/dotfiles, flakes/herdr/pkgs/herdr-md-views): view types added
// to herdr-md without editing its renderer. herdr-md-views.patch gives lex.js
// and main.js a few generic hooks that consult this registry; everything a
// view type does lives in its own view-<name>.js file, listed in VIEWS below.
//
// A view is a plain object:
//
//   name        the block type its tokens and blocks carry (`tok.type`)
//   extension   ctx => a marked block extension that recognises it in the
//               source and returns a token of that type (optional: a view may
//               also be given tokens some other way)
//   guard       text => the index before which no chunk may start, or -1
//               (optional; for a block that can hold blank lines)
//   claim       tok => a block of this view's type (or several) to stand in
//               for a token the lexer already made, a paragraph or an HTML
//               block say, or null to leave it alone (optional)
//   prepare     async (md, blocks, io) => whatever its blocks need before
//               they can be drawn in full, such as a figure in the cache.
//               It runs once the document is on screen and leaves its
//               results on the blocks; `io` is { exec, readTextFile, appHome,
//               theme, dirname } (optional)
//   blocks      tok => the cursor stops it splits into, each with `type: name`
//               and the `raw` text of its own source lines (optional: without
//               it the token is one block)
//   row         how the viewer's row wrapper treats one of its blocks
//               (optional): `pad` (px above the first text line, for the line
//               number), `margin(el, block)` on the outer row, and
//               `frame(el, block, theme)` on the block's own box, in place of
//               the default padded, rounded one
//   render      (md, block, id, theme, kit) => the element for one block.
//               `md` is the viewer (md.inline(id, markdown) draws inline
//               Markdown; md.colW is the column width), `kit` holds the
//               element constructors (div, h_flex, v_flex, image, TextView,
//               Editor). A view file imports nothing from the app, so it loads
//               under bun or node for tests.
//
// `ctx.first` is true while the chunk being lexed starts the document
// (lexChunk sets it), for a view that only exists on the first line.
import frontmatter from "./view-frontmatter.js";
import svg from "./view-svg.js";

export const VIEWS = [frontmatter, svg];

const byName = new Map(VIEWS.map(v => [v.name, v]));
export const viewOf = tok => byName.get(tok?.type);
export const ctx = { first: true };
export const extensions = VIEWS.flatMap(v => (v.extension ? [v.extension(ctx)] : []));
export const guard = text => Math.max(-1, ...VIEWS.map(v => v.guard?.(text) ?? -1));

// The blocks a view puts in a token's place, or null when none claims it.
export function claim(tok) {
  for (const v of VIEWS) {
    const b = v.claim?.(tok);
    if (b) return Array.isArray(b) ? b : [b];
  }
  return null;
}

// Every view prepares its own blocks. One view failing leaves the others, and
// the document, alone: its blocks just stay as they were.
export async function prepare(md, blocks, io) {
  for (const v of VIEWS) {
    if (!v.prepare) continue;
    const mine = blocks.filter(b => b.type === v.name);
    if (!mine.length) continue;
    try { await v.prepare(md, mine, io); } catch (e) { for (const b of mine) b.viewError ??= String(e); }
  }
}
