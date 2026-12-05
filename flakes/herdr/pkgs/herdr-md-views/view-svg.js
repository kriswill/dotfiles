// Ours: SVG images drawn as vector figures that follow a colour scheme, the
// way GitHub shows them (see views.js for what a view is).
//
// GitHub has two ways to make an SVG theme-aware, and this view takes both:
//
//   - one file with CSS inside: `@media (prefers-color-scheme: dark) { … }` in
//     its <style>, embedded as an ordinary image, `![alt](icon.svg)` or
//     `<img src="icon.svg">`;
//   - <picture> with a <source media="(prefers-color-scheme: dark)" srcset=…>
//     per scheme and an <img> fallback.
//
// The app's image loader draws an SVG's colours as written and knows nothing
// of media queries, so the scheme is resolved here: the rules of the matching
// @media block are kept in place, those of the other scheme dropped, and the
// result written to the mod's cache, which is what gets drawn. The scheme is
// SCHEME below, dark for now: the viewer has theme colours but no dark/light
// flag.
//
// A paragraph or HTML block that is only such an image becomes one `svg`
// block. Anything else (an SVG beside text, several images) is left to the
// viewer's own image drawing.
export const SCHEME = "dark";

const CACHE = "mods/herdr-md/.cache/svg";
const MAX_H = 560;                 // as the viewer's own images: never taller
const MAX_TEXT = 200 * 1024;       // a resolved copy is passed to sh as an argument

const isSvg = href => /\.svg(?:[?#].*)?$/i.test(href || "");
const attr = (tag, name) => {
  const m = new RegExp(`\\b${name}\\s*=\\s*(?:"([^"]*)"|'([^']*)'|([^\\s>]+))`, "i").exec(tag || "");
  return m ? (m[1] ?? m[2] ?? m[3]) : undefined;
};
const px = v => { const m = /^\s*([\d.]+)\s*(px)?\s*$/i.exec(v ?? ""); return m ? Number(m[1]) : undefined; };

// Does a media query select `scheme`? null: it says nothing about colour schemes.
export function mediaMatches(query, scheme) {
  const m = /prefers-color-scheme\s*:\s*(dark|light)/i.exec(query || "");
  if (!m) return null;
  const hit = m[1].toLowerCase() === scheme;
  return /\bnot\b/i.test(query) ? !hit : hit;
}

// An SVG's text with its prefers-color-scheme @media blocks resolved for
// `scheme`: a matching block is replaced by its own rules, where it stood (so
// the cascade is unchanged); the other scheme's is removed. Other @media
// blocks are left as they are.
export function resolveScheme(svg, scheme = SCHEME) {
  let out = "", pos = 0;
  const re = /@media\b([^{}]*)\{/gi;
  for (let m; (m = re.exec(svg));) {
    const hit = mediaMatches(m[1], scheme);
    if (hit === null) continue;
    let depth = 1, i = re.lastIndex;
    for (; i < svg.length && depth; i++) { const c = svg[i]; if (c === "{") depth++; else if (c === "}") depth--; }
    if (depth) break;   // an unclosed block: leave the rest alone
    out += svg.slice(pos, m.index) + (hit ? svg.slice(re.lastIndex, i - 1) : "");
    pos = re.lastIndex = i;
  }
  return out + svg.slice(pos);
}

// The size an SVG asks for, in px: its width/height, else its viewBox.
export function svgSize(svg) {
  const root = /<svg\b[^>]*>/i.exec(svg)?.[0] ?? "";
  let w = px(attr(root, "width")), h = px(attr(root, "height"));
  const vb = (attr(root, "viewBox") || "").trim().split(/[\s,]+/).map(Number);
  const vw = vb.length === 4 && vb[2] > 0 ? vb[2] : undefined, vh = vb.length === 4 && vb[3] > 0 ? vb[3] : undefined;
  if (w && !h && vw && vh) h = w * vh / vw;
  if (h && !w && vw && vh) w = h * vw / vh;
  w ??= vw; h ??= vh;
  return w && h ? { w, h } : null;
}

// What an HTML block shows, if it is only a <picture> or an <img>:
// { href, alt, width, height }. A <picture>'s source for `scheme` wins, then
// one with no media, then its <img>.
export function htmlImage(raw, scheme = SCHEME) {
  const html = raw.trim();
  const img = /<img\b[^>]*>/i.exec(html)?.[0];
  if (!img || (html.match(/<img\b/gi) || []).length !== 1) return null;
  // Nothing but layout tags around it: <p align>, <div>, <a>, <picture>, <source>.
  if (html.replace(/<\/?(?:p|div|a|picture|source|img|center|br)\b[^>]*>/gi, "").trim()) return null;
  let href = attr(img, "src");
  if (/<picture\b/i.test(html)) {
    const sources = [...html.matchAll(/<source\b[^>]*>/gi)]
      .map(s => ({ media: attr(s[0], "media"), src: (attr(s[0], "srcset") || "").trim().split(/[\s,]+/)[0] })).filter(s => s.src);
    const pick = sources.find(s => mediaMatches(s.media, scheme) === true) ?? sources.find(s => !s.media);
    if (pick) href = pick.src;
  }
  return href ? { href, alt: attr(img, "alt") || "", width: px(attr(img, "width")), height: px(attr(img, "height")) } : null;
}

// The svg block a token becomes, or null.
export function claim(tok) {
  let pic = null, caption = "";
  if (tok.type === "paragraph" && tok.tokens) {
    const shown = tok.tokens.filter(x => !(x.type === "text" && !x.text.trim()) && x.type !== "br");
    if (shown.length === 1 && shown[0].type === "image") { pic = { href: shown[0].href, alt: shown[0].text || "" }; caption = pic.alt; }
    else if (/^\s*<(?:picture|img|p|div|a|center)\b/i.test(tok.raw)) pic = htmlImage(tok.raw);
  } else if (tok.type === "html") pic = htmlImage(tok.raw);
  if (!pic || !isSvg(pic.href)) return null;
  return { type: "svg", raw: tok.raw, href: pic.href, alt: pic.alt, caption, width: pic.width, height: pic.height };
}

function fnv(str) { let h = 0x811c9dc5; for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 0x01000193); } return (h >>> 0).toString(16); }

// Read each block's SVG, resolve it for SCHEME and put the copy the app will
// draw in the cache: block.fig = { path, w, h } | { missing } | { remote } | { big }.
async function prepare(md, list, { exec, appHome, dirname }) {
  const root = `${appHome()}/${CACHE}`;
  let made = false;
  for (const b of list) {
    if (/^[a-z]+:\/\//i.test(b.href)) { b.fig = { remote: true }; continue; }
    const abs = b.href.startsWith("/") ? b.href : `${dirname(md.file)}/${decodeURIComponent(b.href.replace(/[?#].*$/, ""))}`;
    let text;
    try { text = await md.rd(abs); } catch { text = null; }
    if (typeof text !== "string" || !/<svg\b/i.test(text)) { b.fig = { missing: true }; continue; }
    const out = resolveScheme(text);
    if (out.length > MAX_TEXT) { b.fig = { big: true }; continue; }
    const size = svgSize(out) ?? { w: 300, h: 150 };   // the CSS default for a replaced element with no size
    const name = `${fnv(out)}-${SCHEME}.svg`;
    if (!made) { await exec("mkdir", ["-p", root]); made = true; }
    const wrote = await exec("sh", ["-c", 'test -f "$2" || printf %s "$1" > "$2"', "svg", out, `${root}/${name}`]);
    b.fig = wrote.code === 0 ? { path: `${CACHE}/${name}`, ...size } : { missing: true };
  }
}

// The box a figure is drawn in: the size it asks for (an <img width> or
// height wins, keeping the shape), never wider than the column or taller
// than MAX_H.
export function fit(fig, b, colW) {
  let w = fig.w, h = fig.h;
  if (b.width && b.height) { w = b.width; h = b.height; }
  else if (b.width) { h = fig.h * b.width / fig.w; w = b.width; }
  else if (b.height) { w = fig.w * b.height / fig.h; h = b.height; }
  if (w > colW) { h = h * colW / w; w = colW; }
  if (h > MAX_H) { w = w * MAX_H / h; h = MAX_H; }
  return { w: Math.round(w), h: Math.round(h) };
}

export default {
  name: "svg",
  claim,
  prepare,
  row: { pad: 8 },

  render(md, b, id, t, { div, v_flex, image }) {
    const f = b.fig;
    const note = why => div().my(6).px(12).py(8).rounded(6).bg(t.surface).text_color(t.dim).text_size(13).child(`🖼  ${b.alt || b.href}${why}`);
    if (!f) return note("");
    if (!f.path) return note(f.remote ? " (remote image not fetched)" : f.big ? " (too large to recolour)" : " (not found)");
    const { w, h } = fit(f, b, md.colW);
    return v_flex().my(8).gap(6).items_center()
      .child(image(f.path).w(w).h(h))
      .when(Boolean(b.caption), el => el.child(div().text_size(13).text_color(t.dim).italic().child(b.caption)));
  },
};
