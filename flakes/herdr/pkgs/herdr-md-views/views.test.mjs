// bun test (the package's check) or `node test/views.test.mjs`.
// Ours: the view registry (mods/herdr-md/views.js) and its front-matter view.
import assert from "node:assert/strict";
import { marked, lexAll, blocks } from "../mods/herdr-md/lex.js";
import { VIEWS, viewOf } from "../mods/herdr-md/views.js";
import { rows } from "../mods/herdr-md/view-frontmatter.js";

let n = 0;
const t = (name, f) => { f(); n++; console.log("ok  ", name); };

// Lexed in chunks or whole, a document gives the same blocks on the same lines.
const strip = toks => toks.filter(x => x.type !== "space");
const norm = tok => JSON.parse(JSON.stringify(tok, (k, v) => k === "from" || k === "to" ? undefined : k === "raw" && typeof v === "string" ? v.replace(/\s+$/, "") : v));
function sameAsWhole(text, size) {
  const whole = marked.lexer(text), chunked = lexAll(text, size);
  assert.ok(chunked.chunks > 1, "the text was split");
  assert.deepEqual(strip(chunked.tokens).map(norm), strip(whole).map(norm), "same tokens");
  assert.deepEqual(chunked.blocks.map(x => [x.type, x.from, x.to]), blocks(text, whole).map(x => [x.type, x.from, x.to]), "same line numbers");
}

t("every view has a name, a render, and is found by its block type", () => {
  for (const v of VIEWS) {
    assert.equal(typeof v.name, "string");
    assert.equal(typeof v.render, "function");
    assert.equal(viewOf({ type: v.name }), v);
  }
  assert.equal(viewOf({ type: "paragraph" }), undefined);
  assert.equal(viewOf(null), undefined);
});

const fm = "---\nid: n-1\nkind: note\n\nsource:\n  - 'it''s `a: b`'\n  - second\ntitle: \"say \\\"hi\\\"\"\nempty:\n---\n";
const doc = fm + "\n# Title\n\nBody.\n";

t("front matter: a row per YAML line, an array's name beside its first item", () => {
  assert.deepEqual(rows("id: n-1\nkind: note\n\nsource:\n  - 'it''s `a: b`'\n  - second\ntitle: \"say \\\"hi\\\"\"\nempty:\n"), [
    { key: "id", value: "n-1", from: 1, to: 1 },
    { key: "kind", value: "note", from: 2, to: 2 },
    { key: "source", value: "it's `a: b`", from: 4, to: 5 },
    { key: "", value: "second", from: 6, to: 6 },
    { key: "title", value: 'say "hi"', from: 7, to: 7 },
    { key: "empty", value: "", from: 8, to: 8 },
  ]);
});

t("front matter: its rows are blocks on their own source lines", () => {
  const bs = lexAll(doc).blocks;
  assert.deepEqual(bs.map(b => [b.type, b.from, b.to]), [
    ["frontmatter", 2, 2], ["frontmatter", 3, 3], ["frontmatter", 5, 6], ["frontmatter", 7, 7], ["frontmatter", 8, 8], ["frontmatter", 9, 9],
    ["heading", 12, 12], ["paragraph", 14, 14],
  ]);
  assert.ok(bs[0].first && bs[5].last && !bs[1].first && !bs[1].last, "the box's ends");
  assert.equal(bs[2].fm.rows[bs[2].r].key, "source");
  assert.equal(lexAll("---\ntitle: x\n...\n\ntext\n").blocks[0].type, "frontmatter", "closed by ...");
});

t("front matter: only a document's first block", () => {
  const types = src => lexAll(src).blocks.map(b => b.type);
  assert.deepEqual(types("Intro.\n\n---\nkey: value\n---\n"), ["paragraph", "hr", "heading"]);
  assert.deepEqual(types("---\n\nJust text\n\n---\n"), ["hr", "paragraph", "hr"]);
  assert.deepEqual(types("> ---\n> key: value\n> ---\n"), ["blockquote"]);
  assert.equal(marked.lexer("> ---\n> key: value\n> ---\n")[0].tokens[0].type, "hr");
});

t("front matter: chunked lexing agrees with whole-file lexing", () => {
  // Split small, the blank line inside the front matter starts no chunk.
  sameAsWhole(doc + Array.from({ length: 12 }, (_, i) => `\nParagraph ${i} of some filler text.\n`).join(""), 1);
  // A later chunk that happens to start with one is still a rule and a heading.
  sameAsWhole(Array.from({ length: 6 }, (_, i) => `Filler paragraph ${i}.\n`).join("\n") + "\n---\nkey: value\n---\n\nEnd.\n", 1);
});

t("front matter: render builds a label and a value per row", () => {
  // A stand-in for the element builders: each records the calls chained on it.
  const rec = name => { const o = { name, calls: [] }; const p = new Proxy(o, { get: (x, k) => k in x ? x[k] : (...a) => { x.calls.push([k, ...a]); return p; } }); return p; };
  const kit = { div: () => rec("div"), h_flex: () => rec("h_flex"), v_flex: () => rec("v_flex") };
  const md = { inline: (id, text) => ({ inline: text, id }) };
  const b = lexAll(doc).blocks[2];
  const out = viewOf(b).render(md, b, "b2", { ansi4: "#8ba4b0" }, kit);
  assert.equal(out.name, "h_flex");
  const kids = out.calls.filter(c => c[0] === "child").map(c => c[1]);
  assert.equal(kids.length, 2);
  assert.deepEqual(kids[0].calls.find(c => c[0] === "child"), ["child", "source"]);
  assert.deepEqual(kids[0].calls.find(c => c[0] === "text_color"), ["text_color", "#8ba4b0"]);
  assert.deepEqual(kids[1].calls.find(c => c[0] === "child")[1], { inline: "it's `a: b`", id: "b2-2" });
});

console.log(`${n} passed`);
