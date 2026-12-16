import { expect, test } from "bun:test";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { check, checkAll, formatList, lookup, newest, parsePins, save } from "./main";

const sha = "a".repeat(40);
const rule = (strategy: string, pin: string) => parsePins("test.nix", `# pin-watch: example ${strategy}\n${pin}`)[0];
const pkg = rule("tags owner/repo v*", 'version = "1.9.0";');

test("literal pins follow local edits, including flake tags and unstable base versions", () => {
  expect(pkg.file).toBe("test.nix:2");
  expect(rule("tags owner/repo v*", 'url = "github:owner/repo/v1.0.1";').current).toBe("1.0.1");
  expect(rule("tags owner/repo v*", 'version = "1.1.2-unstable-2026-10-11";').current).toBe("1.1.2");
  expect(() => rule("tags owner/repo v*", 'url = "github:owner/other/v1.0.1";')).toThrow("test.nix:2");
  expect(() => rule("tags owner/repo v*", "version = pin.version;")).toThrow("literal");
  expect(() => rule("ref owner/repo heads/main", 'rev = "1234567";')).toThrow("SHA");
});

test("stable numeric ordering, exact prefix, no prereleases or unrelated major lines", () => {
  expect(newest(["v9.0.0", "drv-v1.9.0", "drv-v1.10.0", "drv-v1.11.0-rc.1", "drv-v2026.1.2"], "drv-v*", "1.x")).toBe(
    "1.10.0",
  );
  expect(() => newest(["v1.0.0"], "*", "*")).toThrow("no stable tag");
});

test("an older latest release is not an upgrade", async () => {
  const release = rule("release owner/repo *", 'version = "1.2.0";');
  const result = await check(release, (p) => lookup(p, undefined, async () => Response.json({ tag_name: "1.1.9" })));
  expect(result.status).toBe("current");
});

test("refs compare commits, peeling annotated tags and rejecting missing refs", async () => {
  const tag = rule("ref owner/repo tags/current", `rev = "${sha}";`);
  const refs = new Map([
    ["refs/tags/current", "b".repeat(40)],
    ["refs/tags/current^{}", sha],
  ]);
  expect((await lookup(tag, async () => refs)).latest).toBe(sha);
  const branch = rule("ref owner/repo heads/current", `rev = "${sha}";`);
  await expect(lookup(branch, async () => refs)).rejects.toThrow("missing refs/heads/current");
  refs.set("refs/heads/current", "b".repeat(40));
  expect((await check(branch, (p) => lookup(p, async () => refs))).status).toBe("update");
});

test("a republished flat file is compared by its exact filename and SRI", async () => {
  const pin = rule(
    "sha256sums",
    `url = "https://cdist2.perforce.com/dir/P4V.dmg";\nhash = "sha256-${"A".repeat(43)}=";`,
  );
  const request = async (url: string) => {
    expect(url).toBe("https://cdist2.perforce.com/dir/SHA256SUMS");
    return new Response(`${"0".repeat(64)}  other-P4V.dmg\n${"f".repeat(64)} *P4V.dmg\n`);
  };
  expect((await lookup(pin, undefined, request)).latest).toBe(`sha256-${Buffer.alloc(32, 255).toString("base64")}`);
});

test("cache records failed lookups without repeating alerts; failed delivery retries", async () => {
  const dir = mkdtempSync(join(tmpdir(), "pin-watch-"));
  try {
    const cache = join(dir, "report.json");
    const report = async (latest: string) => ({
      checkedAt: "now",
      results: [
        await check(pkg, async () => {
          if (!latest) throw new Error("offline");
          return { latest, url: "upstream" };
        }),
      ],
    });
    const calls: string[] = [];
    const send = async (path: string, notify = false) => {
      expect(notify).toBe(true);
      const saved = JSON.parse(readFileSync(path, "utf8"));
      expect(saved.newUpdates).toEqual(["example"]);
      calls.push(saved.results[0].latest);
    };
    await save(await report("1.10.0"), cache, send);
    await save(await report(""), cache, send);
    expect(JSON.parse(readFileSync(cache, "utf8")).results[0].status).toBe("error");
    await save(await report("1.10.0"), cache, send);
    await expect(
      save(await report("1.11.0"), cache, async () => {
        throw new Error("failed");
      }),
    ).rejects.toThrow("failed");
    await save(await report("1.11.0"), cache, send);
    expect(calls).toEqual(["1.10.0", "1.11.0"]);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("list aligns pins and wraps only the upstream label in a terminal link", async () => {
  const url = "https://github.com/owner/repo/tree/v1.10.0";
  const update = await check(pkg, async () => ({ latest: "1.10.0", url }));
  const ref = rule("ref owner/repo HEAD", `rev = "${sha}";`);
  const current = await check({ ...ref, name: "head" }, async () => ({ latest: sha, url: "unused" }));
  const rows = formatList([update, current], false).split("\n");
  expect(rows).toEqual(["example      1.9.0 → 1.10.0     owner/repo", "head     aaaaaaaaa → aaaaaaaaa  owner/repo"]);
  expect(formatList([update], true)).toBe(`example  1.9.0 → 1.10.0  \x1b]8;;${url}\x1b\\owner/repo\x1b]8;;\x1b\\`);
  expect(formatList([current], true)).toContain(`https://github.com/owner/repo/commit/${sha}`);
});

test("list reuses only recent, successful results for the same local pin and selector", async () => {
  const result = await check(pkg, async () => ({ latest: "1.10.0", url: "https://github.com/owner/repo" }));
  const report = { checkedAt: new Date().toISOString(), results: [result] };
  const offline = async () => { throw new Error("offline"); };
  expect(await checkAll([pkg], report, offline)).toEqual([result]);
  const changed = rule("tags owner/repo v* 1.x", 'version = "1.9.0";');
  for (const pin of [changed, { ...pkg, current: "1.9.1" }]) {
    expect((await checkAll([pin], report, offline))[0].status).toBe("error");
  }
  const failed = await checkAll([pkg], { ...report, checkedAt: "2000-01-01T00:00:00Z" }, offline);
  expect(formatList(failed, true)).toBe("example  1.9.0 → unavailable  owner/repo");
  const retry = await checkAll([pkg], { ...report, results: failed }, async () => ({ latest: "1.9.0", url: "ok" }));
  expect(retry[0].status).toBe("current");
});
