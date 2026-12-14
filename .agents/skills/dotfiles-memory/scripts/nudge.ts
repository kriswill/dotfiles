#!/usr/bin/env bun
// Claude Code Stop hook (project settings): once per session, when the session has committed
// work and written no memory note at all, ask whether it learned something a later session
// should act on. Silent otherwise. Reads the hook payload on stdin; never fails the stop.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

type Payload = { session_id?: string; transcript_path?: string; stop_hook_active?: boolean };

const COMMIT = /\bgit\b(?:\s+-C\s+\S+)?\s+commit\b(?![^\n]*--dry-run)/;
const NOTE_PATH = /(^|[\s/"'])memory\/notes\/[\w.-]+\.md\b/;

/** Index of the last commit and the last note write among the session's tool calls. */
export function scan(transcript: string): { lastCommit: number; lastNote: number } {
  let i = 0, lastCommit = -1, lastNote = -1;
  for (const line of transcript.split("\n")) {
    if (!line.includes('"tool_use"')) continue;
    let entry: any;
    try { entry = JSON.parse(line); } catch { continue; }
    for (const block of entry?.message?.content ?? []) {
      if (block?.type !== "tool_use") continue;
      i++;
      const input = block.input ?? {};
      if (block.name === "Bash" && COMMIT.test(String(input.command ?? ""))) lastCommit = i;
      const touched = ["Write", "Edit", "MultiEdit"].includes(block.name)
        ? String(input.file_path ?? "")
        : block.name === "Bash" ? String(input.command ?? "") : "";
      if (NOTE_PATH.test(touched) || /notes\.ts\s+sync\b/.test(touched)) lastNote = i;
    }
  }
  return { lastCommit, lastNote };
}

export const REASON =
  "Before you stop: this session committed work and wrote no memory note. " +
  "If it taught something a later session on any host should act on (a decision or preference of Kris's, " +
  "a lesson that cost time, a non-obvious how-it-works), write one note per finding as memory/README.md " +
  "and the dotfiles-memory skill describe, commit it and run notes.ts sync. If nothing qualifies, say so " +
  "in one line and stop. (Asked once per session.)";

if (import.meta.main) {
  try {
    const p: Payload = JSON.parse(await Bun.stdin.text());
    if (p.stop_hook_active || !p.session_id || !p.transcript_path || !existsSync(p.transcript_path)) process.exit(0);
    const dir = join(tmpdir(), "dotfiles-memory-nudge");
    const mark = join(dir, p.session_id.replace(/[^\w-]/g, ""));
    if (existsSync(mark)) process.exit(0);
    const { lastCommit, lastNote } = scan(readFileSync(p.transcript_path, "utf8"));
    // Any note written (or synced) counts: a note is usually written, then committed with the work.
    if (lastCommit < 0 || lastNote >= 0) process.exit(0);
    mkdirSync(dir, { recursive: true });
    writeFileSync(mark, new Date().toISOString());
    // additionalContext, not decision "block": both give the model one more turn, but a block
    // is shown as "Stop hook reported a problem" and this one as "Stop hook says".
    console.log(JSON.stringify({ hookSpecificOutput: { hookEventName: "Stop", additionalContext: REASON } }));
  } catch {
    // A broken payload or transcript must never block the stop.
  }
  process.exit(0);
}
