// Ours: YAML front matter as a key/value panel (see views.js for what a view is).
//
// `---` on the file's first line through the next `---` or `...` line, holding
// at least one `key:`. Plain Markdown reads that as a rule and then a setext
// heading. Here it is one grey box with a row per YAML line: a top-level
// `key: value` shows the key as a label, in the heading colour, and its value
// beside it; an indented line (a list item, a nested key) continues the value
// column under the key above it. A key with nothing after its colon shares a
// row with the first indented line below it, so an array's name sits beside
// its first item. Values are inline Markdown, so `code` and links draw.
//
// A `title:` that is the first key is the document's title: it is drawn as
// the level-1 heading above the box (the viewer's own heading, so it folds,
// is found by heading motions and names the section), and has no row.
//
// Each row is its own cursor stop and carries the source lines it came from,
// so line numbers and highlights land on the right line.
const FRONT = /^---[^\S\n]*\n([\s\S]*?\n)?(?:---|\.\.\.)[^\S\n]*(?:\n|$)/;
const match = src => { const m = FRONT.exec(src); return m && /^[\w-]+[^\S\n]*:/m.test(m[1] || "") ? m : null; };

const unquote = v => {
  const q = v[0];
  if (v.length > 1 && (q === "'" || q === '"') && v.endsWith(q)) return q === "'" ? v.slice(1, -1).replace(/''/g, "'") : v.slice(1, -1).replace(/\\(["\\])/g, "$1");
  return v;
};
const item = line => unquote(line.trim().replace(/^-\s+/, ""));

// The rows of a front-matter body: { key, value, from, to }, where from/to are
// line indexes within the whole block (line 0 is the opening ---).
export function rows(body) {
  const out = [], lines = body.split("\n");
  for (let k = 0; k < lines.length; k++) {
    const line = lines[k];
    if (!line.trim()) continue;
    const kv = /^([\w-]+)[^\S\n]*:(?:[^\S\n]+(.*))?$/.exec(line);
    let value = kv ? unquote((kv[2] || "").trim()) : item(line), last = k;
    if (kv && !value) {
      let j = k + 1;
      while (j < lines.length && !lines[j].trim()) j++;
      if (j < lines.length && /^\s/.test(lines[j])) { last = j; value = item(lines[j]); }
    }
    out.push({ key: kv ? kv[1] : "", value, from: k + 1, to: last + 1 });
    k = last;
  }
  return out;
}

const CH = 15 * 0.62, PAD_X = 12, PAD_Y = 7;   // the viewer's body text and table cell padding

export default {
  name: "frontmatter",

  extension: ctx => ({
    name: "frontmatter", level: "block",
    tokenizer(src, tokens) {
      // Only the document's first block: not a later chunk, not inside a quote or a list.
      if (!ctx.first || tokens !== this.lexer.tokens || tokens.length) return;
      const m = match(src);
      if (!m) return;
      const found = rows(m[1] || ""), t = found[0];
      // A title on the first key, with its text on that line (not a block scalar).
      const titled = Boolean(t && t.key === "title" && t.value && t.from === t.to && !/^[>|][+-]?\d*$/.test(t.value));
      return { type: "frontmatter", raw: m[0], rows: found, titled };
    },
  }),

  // No chunk starts at a blank line inside the front matter.
  guard(text) { const m = match(text); return m ? m[0].length - 1 : -1; },

  blocks(tok) {
    const lines = tok.raw.replace(/\n+$/, "").split("\n");
    const raw = row => lines.slice(row.from, row.to + 1).join("\n");
    // Blocks get their line numbers in source order, so only a title that
    // comes first can go above the box.
    const t = tok.rows[0];
    const out = tok.rows.slice(tok.titled ? 1 : 0).map((row, k) => ({ type: "frontmatter", fm: tok, r: k + (tok.titled ? 1 : 0), raw: raw(row) }));
    out.forEach((b, k) => { b.first = k === 0; b.last = k === out.length - 1; });
    if (tok.titled) out.unshift({ type: "heading", depth: 1, text: t.value, tokens: [{ type: "text", text: t.value.replace(/[*_`]/g, "") }], raw: raw(t) });
    return out.length ? out : [tok];
  },

  row: {
    pad: 8,
    margin: (el, b) => el.when(Boolean(b.first), e => e.mt(8)).when(Boolean(b.last), e => e.mb(8)),
    // One grey box across the rows: a faint tint of the foreground (a theme's
    // surface and border can be the background's own colour), the table border
    // around it, no lines or stripes between rows.
    frame: (el, b, t) => el.overflow_hidden().border_x(1).border_color(t.border).bg(t.foreground + "0d")
      .when(Boolean(b.first), e => e.border_t(1).rounded_t(8)).when(Boolean(b.last), e => e.border_b(1).rounded_b(8)),
  },

  render(md, b, id, t, { div, h_flex, v_flex }) {
    const fm = b.fm ?? b;
    const keyW = PAD_X * 2 + Math.ceil(CH * Math.max(1, ...fm.rows.slice(fm.titled ? 1 : 0).map(r => r.key.length)));
    // The label stays on its value's first line when the value wraps.
    const one = (row, k) => h_flex().items_start()
      .child(div().w(keyW).flex_none().px(PAD_X).py(PAD_Y).font_semibold().text_color(t.ansi4).child(row.key))
      .child(div().flex_1().min_w(0).px(PAD_X).py(PAD_Y).child(md.inline(`${id}-${k}`, row.value)));
    // A whole token (never split into rows): every row in one box.
    return b.fm ? one(fm.rows[b.r], b.r) : v_flex().children(fm.rows.map(one));
  },
};
