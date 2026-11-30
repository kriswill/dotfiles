// Requests to this server's own routes (admin, local overview) with the
// dashboard's session cookie, the way Manage Users makes them.

import { getLocalApiUrl } from "./upstream";

export class LocalApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

export async function localApi<T>(path: string, method: "GET" | "POST" = "GET", body?: unknown): Promise<T> {
  const headers: Record<string, string> = {};
  // The backend refuses a change that does not declare it came from here.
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
    throw new LocalApiError(0, "Could not reach the server.");
  }
  if (!response.ok) {
    let detail = `The server answered ${response.status}.`;
    try {
      const parsed = (await response.json()) as { detail?: unknown };
      if (typeof parsed?.detail === "string" && parsed.detail) detail = parsed.detail;
    } catch {
      // No JSON body to read.
    }
    throw new LocalApiError(response.status, detail);
  }
  return (await response.json()) as T;
}
