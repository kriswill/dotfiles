// A dataset's own ontology on the server (fork 1.6.11+custom.1): set with
// PUT /api/v1/datasets/{id}/schema and read back from the same route as
// `ontology_key` and `ontology_owner_id`, the account that uploaded it.
// Extraction on the dataset uses it whenever a call names no ontology, for
// every account that writes there. Upstream's dashboard stores its own pick
// per signed-in account and lists only that account's uploads, so it shows
// neither the setting nor, when another account set it, the ontology.

import { getLocalApiUrl, type CogneeInstance } from "./upstream";

export interface DatasetOntology {
  key: string;
  /** Who uploaded it, as this session can name them: "you", an email, or null. */
  owner: string | null;
}

interface SchemaBody {
  ontology_key?: unknown;
  ontology_owner_id?: unknown;
}

/** The dataset's ontology, or null when it has none or the read fails. */
export async function readDatasetOntology(instance: CogneeInstance, datasetId: string, signal?: AbortSignal): Promise<DatasetOntology | null> {
  let body: SchemaBody | null;
  try {
    const response = await instance.fetch(`/v1/datasets/${encodeURIComponent(datasetId)}/schema`, { signal });
    if (!response.ok) return null;
    body = (await response.json()) as SchemaBody | null;
  } catch (error) {
    if (signal?.aborted) throw error;
    return null;
  }
  const key = typeof body?.ontology_key === "string" ? body.ontology_key.trim() : "";
  if (!key) return null;
  const ownerId = typeof body?.ontology_owner_id === "string" ? body.ontology_owner_id : null;
  return { key, owner: ownerId ? await ownerName(ownerId, signal) : null };
}

async function readAccountRoute<T>(path: string, signal?: AbortSignal): Promise<T | null> {
  try {
    const response = await fetch(`${getLocalApiUrl()}${path}`, { credentials: "include", cache: "no-store", redirect: "error", signal });
    return response.ok ? ((await response.json()) as T) : null;
  } catch (error) {
    if (signal?.aborted) throw error;
    return null;
  }
}

/**
 * "you" for the signed-in account. A superuser gets any other account's
 * email from the Manage Users list; anyone else gets null, since no route
 * names another account to them.
 */
export async function ownerName(ownerId: string, signal?: AbortSignal): Promise<string | null> {
  const me = await readAccountRoute<{ id?: unknown; is_superuser?: unknown }>("/api/v1/users/me", signal);
  if (me?.id === ownerId) return "you";
  if (me?.is_superuser !== true) return null;
  const accounts = await readAccountRoute<{ id: string; email: string }[]>("/api/v1/admin/users", signal);
  return (Array.isArray(accounts) ? accounts : []).find((account) => account.id === ownerId)?.email ?? null;
}
