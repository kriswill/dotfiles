import React from "react";
import { act, renderHook, waitFor } from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { RetryError, TICKET_POLL_MS, useRetries } from "../retry";
import type { retryApi } from "../retry";

function harness(api: Partial<typeof retryApi>) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  const wrapper = ({ children }: { children: React.ReactNode }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return renderHook(() => useRetries(api as typeof retryApi), { wrapper });
}

afterEach(() => jest.useRealTimers());

it("follows a retried improve by its ticket until it is finished", async () => {
  jest.useFakeTimers();
  const answers = [
    { state: "running" as const, outcome: null },
    { state: "finished" as const, outcome: "succeeded" as const },
  ];
  const ticket = jest.fn(async () => answers.shift()!);
  const { result } = harness({ retry: async () => ({ kind: "improve", ticket: "t1" }), ticket });

  await act(async () => {
    await result.current.start("op-1");
  });
  expect(result.current.states["op-1"]).toEqual({ phase: "queued", ticket: "t1" });

  await act(async () => {
    jest.advanceTimersByTime(TICKET_POLL_MS);
  });
  await waitFor(() => expect(result.current.states["op-1"]).toEqual({ phase: "running", ticket: "t1" }));
  await act(async () => {
    jest.advanceTimersByTime(TICKET_POLL_MS);
  });
  await waitFor(() => expect(result.current.states["op-1"]).toEqual({ phase: "done", outcome: "succeeded" }));
  expect(ticket).toHaveBeenCalledWith("t1");
});

it("says a cognify started, and reports a refusal or a lost run", async () => {
  jest.useFakeTimers();
  const { result } = harness({
    retry: async (id: string) => {
      if (id === "op-c") return { kind: "cognify", ticket: null };
      if (id === "op-x") throw new RetryError(409, "Its session is no longer in the server's cache.");
      return { kind: "improve", ticket: "lost" };
    },
    ticket: async () => {
      throw new RetryError(404, "No improve run with this id is known.");
    },
  });

  await act(async () => {
    await result.current.start("op-c");
    await result.current.start("op-x");
    await result.current.start("op-i");
  });
  expect(result.current.states["op-c"]).toEqual({ phase: "started" });
  expect(result.current.states["op-x"]).toEqual({ phase: "error", message: "Its session is no longer in the server's cache." });

  await act(async () => {
    jest.advanceTimersByTime(TICKET_POLL_MS);
  });
  await waitFor(() => expect(result.current.states["op-i"]).toMatchObject({ phase: "error" }));
});
