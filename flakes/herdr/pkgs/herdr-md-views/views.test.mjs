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

// --- the svg view -----------------------------------------------------------
const { default: svgView, resolveScheme, mediaMatches, svgSize, htmlImage, fit, SCHEME } = await import("../mods/herdr-md/view-svg.js");

const ICON = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
  <style>
    .icon { fill: #24292f; }
    @media (prefers-color-scheme: dark) {
      .icon { fill: #f0f6fc; }
    }
  </style>
  <circle class="icon" cx="50" cy="50" r="40" />
</svg>`;

t("svg: a media query's scheme", () => {
  assert.equal(mediaMatches("(prefers-color-scheme: dark)", "dark"), true);
  assert.equal(mediaMatches(" screen and (prefers-color-scheme:light) ", "dark"), false);
  assert.equal(mediaMatches("not (prefers-color-scheme: light)", "dark"), true);
  assert.equal(mediaMatches("(min-width: 600px)", "dark"), null);
  assert.equal(mediaMatches(undefined, "dark"), null);
});

t("svg: prefers-color-scheme blocks are resolved, in place", () => {
  assert.equal(SCHEME, "dark");
  const dark = resolveScheme(ICON, "dark"), light = resolveScheme(ICON, "light");
  assert.ok(!/@media/.test(dark) && !/@media/.test(light));
  // dark keeps both rules, base first, so the dark one wins the cascade
  assert.ok(dark.indexOf("#24292f") >= 0 && dark.indexOf("#f0f6fc") > dark.indexOf("#24292f"));
  assert.ok(light.includes("#24292f") && !light.includes("#f0f6fc"));
  // a light block before a dark one, nested braces, and an unrelated query
  const css = "a{x:1}@media (prefers-color-scheme: light){a{x:2}b{y:{z}}}@media (min-width:1px){a{x:3}}@media (prefers-color-scheme: dark){a{x:4}}c{}";
  assert.equal(resolveScheme(css, "dark"), "a{x:1}@media (min-width:1px){a{x:3}}a{x:4}c{}");
  assert.equal(resolveScheme(css, "light"), "a{x:1}a{x:2}b{y:{z}}@media (min-width:1px){a{x:3}}c{}");
  assert.equal(resolveScheme("x @media (prefers-color-scheme: dark) { never closed", "dark"), "x @media (prefers-color-scheme: dark) { never closed");
  assert.equal(resolveScheme("<svg/>", "dark"), "<svg/>");
});

t("svg: the size it asks for", () => {
  assert.deepEqual(svgSize(ICON), { w: 100, h: 100 });
  assert.deepEqual(svgSize('<svg width="240" height="120px" viewBox="0 0 24 12">'), { w: 240, h: 120 });
  assert.deepEqual(svgSize('<svg width="48" viewBox="0 0 24 12">'), { w: 48, h: 24 });
  assert.deepEqual(svgSize("<svg viewBox='0,0,300,150'>"), { w: 300, h: 150 });
  assert.equal(svgSize('<svg width="100%">'), null);
});

t("svg: <picture> and <img> blocks", () => {
  const pic = `<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./logo-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="./logo-light.svg">
  <img alt="Project Logo" src="./logo-light.svg">
</picture>`;
  assert.deepEqual(htmlImage(pic, "dark"), { href: "./logo-dark.svg", alt: "Project Logo", width: undefined, height: undefined });
  assert.equal(htmlImage(pic, "light").href, "./logo-light.svg");
  assert.deepEqual(htmlImage('<p align="center"><img src="a.svg" width="200" alt=""></p>'), { href: "a.svg", alt: "", width: 200, height: undefined });
  assert.equal(htmlImage("<p>Text and <img src='a.svg'></p>"), null, "text beside it");
  assert.equal(htmlImage("<img src='a.svg'><img src='b.svg'>"), null, "two images");
  assert.equal(htmlImage("<div>nothing</div>"), null);
});

t("svg: a lone svg image, picture or img becomes one svg block; anything else is left alone", () => {
  const md = "![Theme-aware icon](./icon.svg)\n\n<picture>\n  <source media=\"(prefers-color-scheme: dark)\" srcset=\"./logo-dark.svg\">\n  <img alt=\"Logo\" src=\"./logo-light.svg\">\n</picture>\n\n" +
    "<img src=\"wide.svg\" width=\"320\">\n\n![photo](./photo.png)\n\nText with ![inline](./icon.svg) inside.\n\n![a](a.svg) ![b](b.svg)\n";
  const bs = lexAll(md).blocks;
  assert.deepEqual(bs.map(b => [b.type, b.from, b.href ?? null]), [
    ["svg", 1, "./icon.svg"], ["svg", 3, "./logo-dark.svg"], ["svg", 8, "wide.svg"],
    ["paragraph", 10, null], ["paragraph", 12, null], ["paragraph", 14, null],
  ]);
  assert.equal(bs[0].caption, "Theme-aware icon");
  assert.equal(bs[1].caption, "", "an HTML image has no caption");
  assert.equal(bs[2].width, 320);
  assert.equal(viewOf(bs[0]), svgView);
  sameAsWhole(md + Array.from({ length: 8 }, (_, i) => `\nFiller ${i}.\n`).join(""), 1);
});

t("svg: fitting the column", () => {
  assert.deepEqual(fit({ w: 100, h: 100 }, {}, 700), { w: 100, h: 100 });
  assert.deepEqual(fit({ w: 1400, h: 700 }, {}, 700), { w: 700, h: 350 });
  assert.deepEqual(fit({ w: 100, h: 100 }, { width: 320 }, 700), { w: 320, h: 320 });
  assert.deepEqual(fit({ w: 200, h: 100 }, { height: 50 }, 700), { w: 100, h: 50 });
  assert.deepEqual(fit({ w: 100, h: 2000 }, {}, 700), { w: 28, h: 560 });
});

// Top-level await, since prepare is async and t() is not.
{
  const calls = [], files = { "/docs/icon.svg": ICON, "/docs/plain.svg": '<svg width="10" height="20"/>' };
  const md = { file: "/docs/readme.md", rd: async p => { p = p.replace("/./", "/"); if (!(p in files)) throw new Error("ENOENT"); return files[p]; } };
  const io = { exec: async (cmd, args) => { calls.push([cmd, ...args]); return { code: 0, stdout: "" }; }, appHome: () => "/app", dirname: p => p.slice(0, p.lastIndexOf("/")) || "/" };
  const list = [{ type: "svg", href: "./icon.svg" }, { type: "svg", href: "plain.svg?raw=1" }, { type: "svg", href: "gone.svg" }, { type: "svg", href: "https://example.com/x.svg" }];
  await svgView.prepare(md, list, io);
  assert.match(list[0].fig.path, /^mods\/herdr-md\/\.cache\/svg\/[0-9a-f]+-dark\.svg$/);
  assert.deepEqual([list[0].fig.w, list[0].fig.h], [100, 100]);
  assert.deepEqual([list[1].fig.w, list[1].fig.h], [10, 20]);
  assert.deepEqual(list[2].fig, { missing: true });
  assert.deepEqual(list[3].fig, { remote: true });
  assert.deepEqual(calls[0], ["mkdir", "-p", "/app/mods/herdr-md/.cache/svg"]);
  const write = calls.find(c => c[0] === "sh");
  assert.ok(!/@media/.test(write[4]) && write[4].includes("#f0f6fc"), "the resolved text is what gets written");
  assert.equal(write[5], `/app/${list[0].fig.path}`);
  assert.equal(calls.filter(c => c[0] === "sh").length, 2);
  n++; console.log("ok  ", "svg: prepare writes the resolved copy and records its size");
}

t("svg: render draws the cached figure at its fitted size, or says why not", () => {
  const rec = name => { const o = { name, calls: [] }; const p = new Proxy(o, { get: (x, k) => k in x ? x[k] : (...a) => { if (k === "when") { if (a[0]) a[1](p); } else x.calls.push([k, ...a]); return p; } }); return p; };
  const kit = { div: () => rec("div"), v_flex: () => rec("v_flex"), image: path => { const e = rec("image"); e.calls.push(["path", path]); return e; } };
  const th = { surface: "#111", dim: "#888" };
  const drawn = svgView.render({ colW: 700 }, { href: "a.svg", alt: "A", caption: "A", fig: { path: "mods/herdr-md/.cache/svg/x-dark.svg", w: 1400, h: 700 } }, "b0", th, kit);
  const kids = drawn.calls.filter(c => c[0] === "child").map(c => c[1]);
  assert.equal(kids[0].name, "image");
  assert.deepEqual(kids[0].calls, [["path", "mods/herdr-md/.cache/svg/x-dark.svg"], ["w", 700], ["h", 350]]);
  assert.deepEqual(kids[1].calls.at(-1), ["child", "A"]);
  const says = b => svgView.render({ colW: 700 }, b, "b0", th, kit).calls.at(-1)[1];
  assert.match(says({ href: "a.svg", alt: "" }), /a\.svg$/);
  assert.match(says({ href: "a.svg", alt: "A", fig: { missing: true } }), /A \(not found\)$/);
  assert.match(says({ href: "https://x/a.svg", alt: "", fig: { remote: true } }), /not fetched\)$/);
});

console.log(`${n} passed`);
