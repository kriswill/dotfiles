import { render, screen } from "@testing-library/react";
import { SpendBody } from "../SpendPanel";
import type { Usage } from "../usage";

const tally = { calls: 0, failed: 0, noop: 0, tokens_in: 0, tokens_out: 0, embedding_tokens: 0, cost_usd: 0 };

const usage = (over: Partial<Usage> = {}): Usage => ({
  range: "24h", since: null, until: "2026-11-30T18:00:00+00:00", bucket_seconds: 3600,
  llm_model: "openai/gpt-5.6-luna", embedding_model: "BAAI/bge-small-en-v1.5",
  rates: { input_per_m: 0.2, output_per_m: 1.2 },
  totals: { ...tally, calls: 191, failed: 11, tokens_in: 1_709_688, tokens_out: 615_502, cost_usd: 1.0805 },
  operations: [
    { ...tally, name: "recall", calls: 118, tokens_in: 4000, cost_usd: 0.0017, median_s: 0.065, p95_s: 1 },
    { ...tally, name: "improve", calls: 22, failed: 11, tokens_in: 1_600_000, tokens_out: 600_000, cost_usd: 1.0383, median_s: 107, p95_s: 800 },
  ],
  series: [
    { t: "2026-11-30T16:00:00+00:00", ops: { improve: { calls: 22, failed: 11, tokens: 2_200_000, cost_usd: 1.0383 } } },
    { t: "2026-11-30T17:00:00+00:00", ops: { recall: { calls: 118, failed: 0, tokens: 4000, cost_usd: 0.0017 } } },
  ],
  datasets: [], agents: [],
  ...over,
});

it("totals spend at the model's list rate and shows where it went", () => {
  render(<SpendBody usage={usage()} />);
  expect(screen.getByText("$1.08")).toBeInTheDocument();
  expect(screen.getByText(/2.3M tokens over 191 operations, last 24 hours/)).toBeInTheDocument();
  const kinds = screen.getAllByRole("listitem").map((li) => li.textContent);
  expect(kinds[0]).toMatch(/^Improve.*\$1\.04/);
  expect(kinds[1]).toMatch(/^Recall/);
  expect(screen.getByText(/gpt-5.6-luna list rates \(\$0.20 in, \$1.20 out per million\)\. 11 of these/)).toBeInTheDocument();
});

it("falls back to tokens for a model without a list price", () => {
  render(<SpendBody usage={usage({ rates: null, llm_model: "ollama/local-model" })} />);
  expect(screen.getByText("2.3M")).toBeInTheDocument();
  expect(screen.getByText(/no rate for local-model, so spend is shown in tokens/)).toBeInTheDocument();
});

it("says so when the window is empty", () => {
  render(<SpendBody usage={usage({ range: "7d", totals: tally, operations: [], series: [] })} />);
  expect(screen.getByText("No operations in the last 7 days.")).toBeInTheDocument();
});
