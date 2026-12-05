// bun test (the package's check) or `node test/views.test.mjs`.
// Ours: the view registry (mods/herdr-md/views.js), its front-matter and svg
// views, and what the svg view resolves in a file's CSS (svg-css.js).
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
  assert.equal(lexAll("---\nname: x\n...\n\ntext\n").blocks[0].type, "frontmatter", "closed by ...");
});

t("front matter: a title that is the first key is the document's heading, above the box", () => {
  const bs = lexAll("---\ntitle: 'It''s `a: b`'\nid: n-1\nkind: note\n---\n\nBody.\n").blocks;
  assert.deepEqual(bs.map(b => [b.type, b.from, b.to]), [["heading", 2, 2], ["frontmatter", 3, 3], ["frontmatter", 4, 4], ["paragraph", 7, 7]]);
  assert.deepEqual([bs[0].depth, bs[0].text, bs[0].tokens[0].text], [1, "It's `a: b`", "It's a: b"]);
  assert.ok(bs[1].first && bs[2].last, "the box holds the other rows");
  assert.equal(bs[1].fm.rows[bs[1].r].key, "id");
  assert.equal(viewOf(bs[0]), undefined, "drawn by the viewer as any heading");
  // only when it comes first, and only when it has its text on that line
  assert.deepEqual(lexAll("---\ntype: Decision\ntitle: Later\n---\n").blocks.map(b => b.type), ["frontmatter", "frontmatter"]);
  assert.deepEqual(lexAll("---\ntitle: >-\n  folded\nid: n-1\n---\n").blocks.map(b => b.type), ["frontmatter", "frontmatter", "frontmatter"], "a block scalar stays a row");
  assert.deepEqual(lexAll("---\ntitle: Alone\n---\n\nBody.\n").blocks.map(b => b.type), ["heading", "paragraph"]);
  sameAsWhole("---\ntitle: A title\nid: n-1\n\nkind: note\n---\n" + Array.from({ length: 12 }, (_, i) => `\nParagraph ${i} of some filler text.\n`).join(""), 1);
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
const { default: svgView, svgSize, htmlImage, fit, SCHEME } = await import("../mods/herdr-md/view-svg.js");
const { resolveScheme, mediaMatches, resolveVars, resolve, substitute, rootSpecificity, lightDark } = await import("../mods/herdr-md/svg-css.js");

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

// --- what an SVG's colours depend on (svg-css.js) -----------------------------
t("svg css: var() and light-dark() in a value", () => {
  const vars = { "--a": "#111", "--b": "var(--a)", "--loop": "var(--loop)", "--x": "var(--y)", "--y": "var(--x)", "--pad": " 4px " };
  const sub = (v, ld = "dark") => substitute(v, n => vars[n], ld);
  assert.equal(sub("var(--a)"), "#111");
  assert.equal(sub("1px solid var( --b )"), "1px solid #111");
  assert.equal(sub("var(--none, var(--none2, rgb(1, 2, 3)))"), "rgb(1, 2, 3)");
  assert.equal(sub("var(--none, a, b)"), "a, b", "everything after the first comma is the fallback");
  assert.equal(sub("var(--none,)"), "", "an empty fallback is a value");
  assert.equal(sub("VAR(--pad) var(--pad)"), "4px 4px");
  assert.equal(sub("var(--none)"), null);
  assert.equal(sub("var(--loop)"), null, "a variable that is itself");
  assert.equal(sub("var(--x, red)"), "red", "a cycle takes the fallback");
  assert.equal(sub("light-dark(#fff, #000)"), "#000");
  assert.equal(sub("light-dark(rgb(0, 0, 0), var(--a))", "light"), "rgb(0, 0, 0)");
  assert.equal(sub("light-dark(var(--none), blue)"), "blue", "only the side taken has to resolve");
  assert.equal(sub("light-dark(red)"), null);
  assert.equal(sub("url(#myvar(--a)) --var(--a)"), "url(#myvar(--a)) --var(--a)", "only the functions themselves");
  assert.equal(sub("var(--a"), null, "never closed");
});

t("svg css: which rules set variables on the root", () => {
  const root = new Map([["class", "icon big"], ["id", "logo"], ["data-theme", "dark"]]);
  const spec = s => rootSpecificity(s, root);
  assert.deepEqual([spec("*"), spec("svg"), spec(":root"), spec("svg:root"), spec(".icon"), spec("#logo")], [0, 1, 10, 11, 10, 100]);
  assert.equal(spec("svg.icon.big"), 21);
  assert.equal(spec('[data-theme="dark"]'), 10);
  assert.equal(spec(":root.dark"), -1, "aimed at the root, which has no such class");
  assert.equal(spec("svg[data-theme=light]"), -1);
  assert.equal(spec(":root:hover"), -1);
  assert.equal(spec(".chip"), null, "some other element's");
  assert.equal(spec("rect"), null);
  assert.equal(spec("svg .icon"), null);
  assert.equal(spec(":root > g"), null);
});

t("svg css: variables from the root, by specificity, then order, then its style attribute", () => {
  const svg = (attrs, css) => '<svg ' + attrs + '><style>' + css + '</style><rect fill="var(--c)"/></svg>';
  const fill = s => /<rect fill="([^"]*)"/.exec(resolveVars(s, "dark"))?.[1];
  assert.equal(fill(svg("", ":root{--c:red}")), "red");
  assert.equal(fill(svg("", ":root{--c:red} svg{--c:blue} *{--c:green}")), "red", "specificity over order");
  assert.equal(fill(svg("", "svg{--c:blue} svg{--c:teal}")), "teal", "order between equals");
  assert.equal(fill(svg('style="--c: gold"', ":root{--c:red}")), "gold", "the style attribute over any rule");
  assert.equal(fill(svg("", ":root{--c:red} :root.dark{--c:black}")), "red", "a class the root lacks");
  assert.equal(fill(svg('class="dark"', ":root{--c:red} :root.dark{--c:black}")), "black");
  assert.equal(fill(svg("", "/* c */ :root { --c: red !important; } @media print { :root { --c: black } }")), "red", "comments, !important, other at-rules");
  assert.equal(fill(svg("", "<![CDATA[ :root{--c:red} ]]>")), "red");
  // with the scheme resolved first, the dark block's rules come later and win
  const themed = svg("", ":root{--c:white} @media (prefers-color-scheme: dark){:root{--c:black}}");
  assert.equal(fill(resolveScheme(themed, "dark")), "black");
  assert.equal(fill(resolveScheme(themed, "light")), "white");
  assert.equal(/<rect fill="([^"]*)"/.exec(resolve(themed, "dark"))[1], "black");
});

t("svg css: style attributes scope variables to an element and what is inside it", () => {
  const out = resolveVars('<svg style="--c: red"><g style="--c: blue; --w: 2"><rect id="a" fill="var(--c)" stroke-width="var(--w)"/><g style="--c: green"><rect id="b" fill="var(--c)"/></g><rect id="c" style="--c: pink; fill: var(--c); stroke: var(--none)"/><rect id="d" fill="var(--c)"/></g><rect id="e" fill="var(--c)" stroke-width="var(--w)"/></svg>', "dark");
  const tag = id => new RegExp('<rect id="' + id + '"[^>]*>').exec(out)[0];
  assert.equal(tag("a"), '<rect id="a" fill="blue" stroke-width="2"/>');
  assert.equal(tag("b"), '<rect id="b" fill="green"/>');
  assert.equal(tag("c"), '<rect id="c" style="fill: pink;"/>', "its own, and a declaration with no value is dropped");
  assert.equal(tag("d"), '<rect id="d" fill="blue"/>', "a self-closing sibling's variables don't leak");
  assert.equal(tag("e"), '<rect id="e" fill="red" />', "outside the group; an attribute with no value is dropped");
});

t("svg css: style rules use their own variables, then the root's, then anyone's", () => {
  const out = resolveVars('<svg><style>:root{--fg:white}.chip{--c:green;fill:var(--c);stroke:var(--fg)}.warn{--c:orange}.other{fill:var(--c);color:var(--nope);opacity:var(--nope, .5)}</style><rect class="chip"/></svg>', "dark");
  assert.match(out, /:root\{\}\.chip\{fill: green;stroke: white\}\.warn\{\}/, "and no variable is left behind");
  assert.match(out, /\.other\{fill: orange;opacity: \.5\}/, "the last rule to set it; an unresolvable declaration is dropped");
});

t("svg css: light-dark() follows the file's color-scheme", () => {
  const svg = style => '<svg ' + style + '><rect fill="light-dark(#fff, #000)"/></svg>';
  const fill = (s, scheme) => /<rect fill="([^"]*)"/.exec(resolveVars(s, scheme))[1];
  assert.equal(fill(svg('style="color-scheme: light dark"'), "dark"), "#000");
  assert.equal(fill(svg('style="color-scheme: light dark"'), "light"), "#fff");
  assert.equal(fill(svg('style="color-scheme: dark"'), "light"), "#000", "a file that is only dark");
  assert.equal(fill(svg(""), "dark"), "#fff", "no color-scheme is light, as in CSS");
  assert.equal(lightDark("<svg><style>:root { color-scheme: only light } @media (prefers-color-scheme: dark) and (x) {}</style></svg>", "dark"), "light");
});

t("svg css: text, names and files without variables are left alone", () => {
  const plain = '<?xml version="1.0"?><svg><style>.a{fill:red}/* c */</style><rect class="a"/></svg>';
  assert.equal(resolveVars(plain, "dark"), plain, "untouched, comments and all");
  // The image loader stops reading a block at a custom property, so those go even when nothing uses them.
  assert.equal(resolveVars('<svg><style>.a{--x:1;fill:red}</style><rect style="--y: 2; fill: blue"/></svg>', "dark"), '<svg><style>.a{fill:red}</style><rect style="fill: blue"/></svg>');
  const out = resolveVars('<svg style="--c: red"><!-- fill="var(--c)" --><title>var(--c)</title><text aria-label="var(--c)" data-x="var(--c)" fill="var(--c)" style="font-family: &quot;A B&quot;; stroke: var(--c)">var(--c)<![CDATA[var(--c)]]></text></svg>', "dark");
  assert.equal(out, '<svg style=""><!-- fill="var(--c)" --><title>var(--c)</title><text aria-label="var(--c)" data-x="var(--c)" fill="red" style="font-family: &quot;A B&quot;; stroke: red">var(--c)<![CDATA[var(--c)]]></text></svg>');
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
  const calls = [], files = { "/docs/icon.svg": ICON, "/docs/plain.svg": '<svg width="10" height="20"/>', "/docs/vars.svg": '<svg width="8" height="8" style="--c: #abc"><rect fill="var(--c)"/></svg>' };
  const md = { file: "/docs/readme.md", rd: async p => { p = p.replace("/./", "/"); if (!(p in files)) throw new Error("ENOENT"); return files[p]; } };
  const io = { exec: async (cmd, args) => { calls.push([cmd, ...args]); return { code: 0, stdout: "" }; }, appHome: () => "/app", dirname: p => p.slice(0, p.lastIndexOf("/")) || "/" };
  const list = [{ type: "svg", href: "./icon.svg" }, { type: "svg", href: "plain.svg?raw=1" }, { type: "svg", href: "gone.svg" }, { type: "svg", href: "https://example.com/x.svg" }, { type: "svg", href: "vars.svg" }];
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
  assert.equal(calls.filter(c => c[0] === "sh").length, 3);
  assert.ok(calls.filter(c => c[0] === "sh")[2][4].includes('<rect fill="#abc"/>'), "variables are resolved too");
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
