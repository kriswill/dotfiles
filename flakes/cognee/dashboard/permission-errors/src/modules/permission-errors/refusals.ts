// A 403 from the local backend is a permission the signed-in account lacks, not
// a lost session. Upstream's localFetch handed every 401 and 403 to
// handleServerErrors, which in local mode sends the browser to /local-login, so
// a superuser deleting a dataset it had no grant on was signed out (2026-12-03).
// The seam in frontend.nix keeps only the 401 on that path: a 403 reaches the
// caller as an HttpError like any other refusal, and this tells the person when
// the refused request was one of their own actions.

import { HttpError } from "./upstream";

const READS = new Set(["GET", "HEAD", "OPTIONS"]);

/** The server's reason for a refusal, or a plain sentence when it gave none. */
export function refusalMessage(error: HttpError): string {
  const reason = error.message && error.message !== error.statusText ? error.message : "";
  return reason || "This account doesn't have permission to do that.";
}

/**
 * Shows a refused write (POST, PUT, PATCH, DELETE). A page's own reads stay
 * quiet: a list or a poll that meets a 403 has its own way to show it, and a
 * notice for each would bury the one the person caused.
 */
export function reportRefusal(method: string, error: unknown): void {
  if (!(error instanceof HttpError) || error.status !== 403) return;
  if (READS.has(method.toUpperCase()) || typeof window === "undefined") return;
  // Loaded on use, so a server-side import of localFetch never evaluates it.
  void import("@mantine/notifications").then(({ notifications }) =>
    notifications.show({ title: "Not allowed", message: refusalMessage(error), color: "red" }),
  );
}
