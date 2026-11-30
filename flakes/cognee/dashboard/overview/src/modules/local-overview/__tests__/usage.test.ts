import { formatSeconds, formatUsd, parseUtc, stackSeries, totalsByKind, workKind } from "../usage";
import type { OperationTally } from "../usage";

const op = (name: string, calls: number, tokens: number, cost: number): OperationTally => ({
  name, calls, failed: 0, noop: 0, tokens_in: tokens, tokens_out: 0, embedding_tokens: 0,
  cost_usd: cost, median_s: null, p95_s: null,
});

it("files each operation under the work it does", () => {
  expect(workKind("memify_pipeline")).toBe("improve");
  expect(workKind("cognify_pipeline")).toBe("remember");
  expect(workKind("search")).toBe("recall");
  expect(workKind("delete")).toBe("forget");
  expect(workKind("something_new")).toBe("other");
  expect(workKind(null)).toBe("other");
});

it("folds operations into kinds, costliest first, and drops kinds with no calls", () => {
  const kinds = totalsByKind([
    op("recall", 70, 5_000, 0.001),
    op("improve", 19, 2_000_000, 1.2),
    op("cognify_pipeline", 4, 50_000, 0.04),
    op("remember", 9, 0, 0),
    op("forget", 0, 0, 0),
  ]);
  expect(kinds.map((k) => k.kind)).toEqual(["improve", "remember", "recall"]);
  expect(kinds[1]).toMatchObject({ calls: 13, tokens: 50_000, cost_usd: 0.04 });
});

it("stacks each bar in dollars when priced and in tokens otherwise", () => {
  const series = [{ t: "2026-11-30T08:00:00+00:00", ops: {
    improve: { calls: 2, failed: 0, tokens: 1000, cost_usd: 0.5 },
    memify_pipeline: { calls: 1, failed: 1, tokens: 500, cost_usd: 0.25 },
    recall: { calls: 3, failed: 0, tokens: 10, cost_usd: 0.001 },
  } }];
  const [dollars] = stackSeries(series, true);
  expect(dollars.values.improve).toBeCloseTo(0.75);
  expect(dollars.calls).toBe(6);
  const [tokens] = stackSeries(series, false);
  expect(tokens.values.improve).toBe(1500);
  expect(tokens.total).toBe(1510);
});

it("reads the activity feed's zoneless timestamps as UTC", () => {
  expect(parseUtc("2026-11-30T17:20:19.365281")).toBe(Date.parse("2026-11-30T17:20:19.365Z"));
  expect(parseUtc("2026-11-30T17:20:19+00:00")).toBe(Date.parse("2026-11-30T17:20:19Z"));
  expect(parseUtc(null)).toBeNaN();
});

it("formats small spend and short durations so they still say something", () => {
  expect(formatUsd(0)).toBe("$0");
  expect(formatUsd(0.0037)).toBe("$0.0037");
  expect(formatUsd(1.554)).toBe("$1.55");
  expect(formatSeconds(0.065)).toBe("65 ms");
  expect(formatSeconds(4.94)).toBe("4.9 s");
  expect(formatSeconds(107)).toBe("1m 47s");
  expect(formatSeconds(null)).toBe("–");
});
