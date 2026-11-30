// Retrying a failed operation from the Activity page (backend/local_overview.py).
// The server says which failed operations can run again and why not; a retry
// runs in the background as the account the operation ran as. An improve
// answers with a ticket, read here until the run is finished; a cognify just
// starts, and shows in the feed.

import { useCallback, useEffect, useRef, useState } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { getLocalApiUrl } from "./upstream";

export interface RetryVerdict {
  retryable: boolean;
  kind?: "improve" | "cognify";
  reason: string;
}

export type RetryState =
  | { phase: "sending" }
  | { phase: "queued" | "running"; ticket: string }
  | { phase: "done"; outcome: "succeeded" | "failed" | "noop" | null }
  | { phase: "started" }
  | { phase: "error"; message: string };

export class RetryError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

/** How often a retried improve's ticket is read. */
export const TICKET_POLL_MS = 5_000;
/** The most failed operations asked about at once (the route's own limit). */
export const MAX_ASKED = 200;

async function call<T>(path: string, method: "GET" | "POST", body?: unknown): Promise<T> {
  const headers: Record<string, string> = {};
  // The backend refuses a retry that does not declare it came from here.
  if (method === "POST") headers["X-Cognee-Admin"] = "1";
  if (body !== undefined) headers["Content-Type"] = "application/json";
  let response: Response;
  try {
    response = await fetch(`${getLocalApiUrl()}${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
      credentials: "include",
      cache: "no-store",
      redirect: "error",
    });
  } catch {
    throw new RetryError(0, "Could not reach the server.");
  }
  if (!response.ok) {
    let detail = `The server answered ${response.status}.`;
    try {
      const parsed = (await response.json()) as { detail?: unknown };
      if (typeof parsed?.detail === "string" && parsed.detail) detail = parsed.detail;
    } catch {
      // No JSON body to read.
    }
    throw new RetryError(response.status, detail);
  }
  return (await response.json()) as T;
}

export const retryApi = {
  retryable: (operationIds: string[]) =>
    call<Record<string, RetryVerdict>>("/api/v1/local-overview/retryable", "POST", { operation_ids: operationIds }),
  retry: (operationId: string) =>
    call<{ kind: "improve" | "cognify"; ticket: string | null }>(
      `/api/v1/local-overview/retry/${encodeURIComponent(operationId)}`,
      "POST",
    ),
  ticket: (ticket: string) =>
    call<{ state: "queued" | "running" | "finished"; outcome: "succeeded" | "failed" | "noop" | null }>(
      `/api/v1/improve/${encodeURIComponent(ticket)}`,
      "GET",
    ),
};

/**
 * What the server says about each of these failed operations. Only a
 * superuser may ask; for anyone else the query fails with 403 and the page
 * offers no retry at all.
 */
export function useRetryable(operationIds: string[]) {
  const asked = operationIds.slice(0, MAX_ASKED);
  return useQuery({
    queryKey: ["local-activity-retryable", asked.join(",")],
    queryFn: () => retryApi.retryable(asked),
    enabled: asked.length > 0,
    staleTime: 30_000,
    refetchInterval: 60_000,
    retry: (count, error) => !(error instanceof RetryError && error.status === 403) && count < 2,
  });
}

/** Retries started from this page, by operation id, each followed to its end. */
export function useRetries(api: typeof retryApi = retryApi) {
  const queryClient = useQueryClient();
  const [states, setStates] = useState<Record<string, RetryState>>({});
  const statesRef = useRef(states);
  statesRef.current = states;
  const set = useCallback((id: string, state: RetryState) => setStates((all) => ({ ...all, [id]: state })), []);

  const start = useCallback(
    async (operationId: string) => {
      const current = statesRef.current[operationId];
      if (current && current.phase !== "error" && current.phase !== "done") return;
      set(operationId, { phase: "sending" });
      try {
        const answer = await api.retry(operationId);
        if (answer.kind === "improve" && answer.ticket) set(operationId, { phase: "queued", ticket: answer.ticket });
        else set(operationId, { phase: "started" });
        void queryClient.invalidateQueries({ queryKey: ["local-activity"] });
      } catch (error) {
        set(operationId, { phase: "error", message: error instanceof Error ? error.message : "The retry failed." });
      }
    },
    [api, queryClient, set],
  );

  const following = Object.entries(states).filter(
    (entry): entry is [string, Extract<RetryState, { ticket: string }>] =>
      entry[1].phase === "queued" || entry[1].phase === "running",
  );
  const followKey = following.map(([id, state]) => `${id}:${state.ticket}`).join(",");

  useEffect(() => {
    if (!followKey) return;
    const timer = setInterval(() => {
      for (const [id, state] of following) {
        api
          .ticket(state.ticket)
          .then((answer) => {
            if (answer.state === "finished") {
              set(id, { phase: "done", outcome: answer.outcome });
              void queryClient.invalidateQueries({ queryKey: ["local-activity"] });
              void queryClient.invalidateQueries({ queryKey: ["local-activity-retryable"] });
            } else if (answer.state !== state.phase) {
              set(id, { phase: answer.state, ticket: state.ticket });
            }
          })
          .catch((error: unknown) => {
            // 404: the server lost the run (a restart); say so and allow another try.
            if (error instanceof RetryError && error.status === 404) {
              set(id, { phase: "error", message: "The server lost the retried run; try again." });
            }
          });
      }
    }, TICKET_POLL_MS);
    return () => clearInterval(timer);
    // following is derived from states; followKey names exactly what it holds.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [followKey, api, queryClient, set]);

  return { states, start };
}
