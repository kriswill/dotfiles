import { expect, test } from "bun:test";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { changes, check, checkAll, formatList, lookup, newest, parsePins, refs, save } from "./main";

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

// A stand-in executable, so the errors are the ones execFile really throws.
async function withGit(script: string, use: (git: string) => Promise<void>) {
  const dir = mkdtempSync(join(tmpdir(), "pin-watch-git-"));
  try {
    const git = join(dir, "git");
    writeFileSync(git, `#!/bin/sh\n${script}\n`, { mode: 0o755 });
    await use(git);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

test("only tag lookups ask the server for tags alone", async () => {
  await withGit(`for arg; do printf '${sha}\\t%s\\n' "$arg"; done`, async (git) => {
    const args = async (selector: string) => [...(await refs("owner/repo", selector, { git })).keys()];
    const url = "https://github.com/owner/repo.git";
    const head = ["-c", "credential.helper=", "ls-remote"];
    expect(await args("refs/tags/v*")).toEqual([...head, "--tags", url, "refs/tags/v*", "refs/tags/v*^{}"]);
    expect(await args("refs/heads/main")).toEqual([...head, url, "refs/heads/main", "refs/heads/main^{}"]);
    expect(await args("HEAD")).toEqual([...head, url, "HEAD", "HEAD^{}"]);
  });
});

test("a failed git lookup reports its reason, not the command", async () => {
  const failure = async (script: string, timeout?: number) => {
    let error = "";
    await withGit(script, async (git) => {
      const result = await check(pkg, (p) => lookup(p, (repo, selector) => refs(repo, selector, { git, timeout })));
      if (result.status === "error") error = result.error;
    });
    return error;
  };
  expect(await failure("exec sleep 5", 200)).toBe("Error: git ls-remote timed out after 0.2 s");
  expect(await failure("echo 'remote: Not here.' >&2; echo 'fatal: no such host' >&2; echo hint >&2; exit 128")).toBe(
    "Error: fatal: no such host",
  );
  expect(await failure("echo 'some other problem' >&2; exit 1")).toBe("Error: some other problem");
  expect(await failure("exit 1")).toContain("Command failed");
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

test("a version series can be narrower than a major version", () => {
  expect(rule("tags owner/repo v* 1.86.x", 'version = "1.86.1";').current).toBe("1.86.1");
  expect(newest(["v1.85.9", "v1.86.2", "v1.87.0"], "v*", "1.86.x")).toBe("1.86.2");
  expect(() => rule("tags owner/repo v* 1.86.x", 'version = "1.87.0";')).toThrow("matching stable version");
});

test("a manifest field is a version string or a list of numbers", async () => {
  const pin = rule("json https://example.com/latest?os=linux&arch=x64 full.version", 'version = "2.0.9";');
  const answer = (data: unknown) => check(pin, (p) => lookup(p, undefined, async (url: string) => {
    expect(url).toBe("https://example.com/latest?os=linux&arch=x64");
    return Response.json(data);
  }));
  expect(await answer({ full: { version: [2, 0, 10] } })).toMatchObject({ status: "update", latest: "2.0.10" });
  expect(await answer({ full: { version: "2.0.9" } })).toMatchObject({ status: "current" });
  expect(await answer({ full: {} })).toMatchObject({ status: "error", error: "Error: no full.version" });
  expect(await answer({ full: { version: "nightly" } })).toMatchObject({ status: "error" });
  expect(() => rule("json http://example.com/latest version", 'version = "2.0.9";')).toThrow("https manifest");
  const failed = await checkAll([pin], undefined, async () => { throw new Error("offline"); });
  expect(formatList(failed, { links: true })).toBe("example  2.0.9 → unavailable  example.com");
});

test("a pin can live in a JSON file beside the rule, and stay quiet", async () => {
  const files: Record<string, string> = { "flakes/x/flake.lock": JSON.stringify({ nodes: { up: { locked: { rev: sha } } } }) };
  const parse = (words: string) =>
    parsePins("flakes/x/nix/a.nix", `# pin-watch: example ref owner/repo HEAD ${words}\nsource = 1;`, (f) => files[f]!)[0];
  const pin = parse("../flake.lock#nodes.up.locked.rev quiet");
  expect(pin).toMatchObject({ file: "flakes/x/flake.lock", current: sha, quiet: true });
  expect(() => parse("../flake.lock#nodes.gone.rev")).toThrow("flakes/x/flake.lock: no nodes.gone.rev");
  expect(() => parse("../../../../x.json#a")).toThrow("outside the checkout");
  const latest = "b".repeat(40);
  const loud = { ...parse("../flake.lock#nodes.up.locked.rev"), name: "loud" };
  const results = await Promise.all([pin, loud].map((p) => check(p, async () => ({ latest, url: "upstream" }))));
  expect(changes(results, {})).toEqual({ notified: { example: latest, loud: latest }, newUpdates: ["loud"] });
});

test("a Perforce release line counts only once it has the file", async () => {
  const pin = rule("perforce P4V.dmg", 'version = "2026.4";');
  const site = (lines: Record<string, string>, folder = "bin.macosx12u") => async (url: string) => {
    const path = url.replace("https://cdist2.perforce.com/perforce/", "");
    const line = path.split("/")[0];
    if (!path) return new Response(Object.keys(lines).map((l) => `<a href="${l}/">${l}/</a>`).join("\n"));
    if (path === `${line}/`) return new Response(`<a href="bin.linux26x86_64/">x</a><a href="${folder}/">y</a>`);
    expect(path).toBe(`${line}/${folder}/SHA256SUMS`);
    return new Response(`${"f".repeat(64)} *${lines[line]}\n`);
  };
  const ask = (request: any) => check(pin, (p) => lookup(p, undefined, request));
  const now = { "r26.3": "P4V.dmg", "r26.4": "P4V.dmg", "r26.5": "p4d.tgz", "r26.10": "other-P4V.dmg" };
  expect(await ask(site(now))).toMatchObject({ status: "current", latest: "2026.4" });
  expect(await ask(site({ ...now, "r26.10": "P4V.dmg", "r26.9": "P4V.dmg" }, "bin.macosx13u"))).toMatchObject({
    status: "update",
    latest: "2026.10",
    url: "https://cdist2.perforce.com/perforce/r26.10/bin.macosx13u/SHA256SUMS",
  });
  expect(await ask(site({ "r27.1": "P4V.dmg" }))).toMatchObject({ status: "error" });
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
  const rows = formatList([update, current]).split("\n");
  expect(rows).toEqual(["example      1.9.0 → 1.10.0     owner/repo", "head     aaaaaaaaa → aaaaaaaaa  owner/repo"]);
  expect(formatList([update], { links: true })).toBe(`example  1.9.0 → 1.10.0  \x1b]8;;${url}\x1b\\owner/repo\x1b]8;;\x1b\\`);
  expect(formatList([current], { links: true })).toContain(`https://github.com/owner/repo/commit/${sha}`);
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
  expect(formatList(failed, { links: true })).toBe("example  1.9.0 → unavailable  owner/repo");
  const retry = await checkAll([pkg], { ...report, results: failed }, async () => ({ latest: "1.9.0", url: "ok" }));
  expect(retry[0].status).toBe("current");
});

test("color marks updates and failures, dims the rest, and keeps the columns", async () => {
  const update = await check(pkg, async () => ({ latest: "1.10.0", url: "https://github.com/owner/repo" }));
  const same = await check({ ...pkg, name: "same" }, async () => ({ latest: "1.9.0", url: "https://github.com/owner/repo" }));
  const failed = await check({ ...pkg, name: "failed" }, async () => { throw new Error("offline"); });
  const rows = [update, same, failed];
  const colored = formatList(rows, { color: true });
  expect(colored.replace(/\x1b\[[\d;]*m/g, "")).toBe(formatList(rows));
  const [first, second, third] = colored.split("\n");
  expect(first).toContain("\x1b[33m1.9.0\x1b[0m → \x1b[1;32m1.10.0");
  expect(second).toContain("\x1b[2m1.9.0\x1b[0m\x1b[2m → \x1b[0m\x1b[2m1.9.0");
  expect(third).toContain("\x1b[31munavailable");
});
