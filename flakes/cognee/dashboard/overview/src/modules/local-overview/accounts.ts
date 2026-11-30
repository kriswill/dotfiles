// Account names for display. An account's only name is its email, so the
// activity views show the part before the "@". The dashboard lists only the
// signed-in user's own agents; for a superuser the Manage Users list names
// every account, so rows from other accounts get a name too.

import { useMemo } from "react";
import { useQuery } from "@tanstack/react-query";
import { LocalApiError, localApi } from "./localApi";

/** Columns that show an account name keep this many characters (mid-ellipsis beyond it). */
export const ACCOUNT_NAME_CHARS = 14;

/**
 * An account's email without its domain. An agent's address,
 * "name+<parent id>@cognee.agent", drops the "+<parent id>" too: the parent
 * id is not part of its name.
 */
export function emailName(email: string | null | undefined): string | null {
  if (!email) return null;
  const at = email.lastIndexOf("@");
  let local = at > 0 ? email.slice(0, at) : email;
  if (at > 0 && email.slice(at + 1).toLowerCase() === "cognee.agent") local = local.replace(/\+[^+]*$/, "");
  return local || null;
}

/**
 * "coordinator-wowdps" at 12 reads "coord…wowdps": its start and its end both
 * stay readable. An odd character goes to the end, which usually tells
 * accounts apart.
 */
export function middleEllipsis(text: string, max: number): string {
  if (text.length <= max || max < 3) return text;
  const keep = max - 1;
  const head = Math.floor(keep / 2);
  return `${text.slice(0, head)}…${text.slice(text.length - (keep - head))}`;
}

interface AdminUser {
  id: string;
  email: string;
}

/** Every account's email by id, for a superuser; empty for anyone else. */
export function useAccountEmails(): Map<string, string> {
  const query = useQuery({
    queryKey: ["local-overview-account-emails"],
    queryFn: () => localApi<AdminUser[]>("/api/v1/admin/users"),
    staleTime: 5 * 60_000,
    retry: (count, error) => !(error instanceof LocalApiError && (error.status === 401 || error.status === 403)) && count < 2,
  });
  return useMemo(() => new Map((query.data ?? []).map((user) => [user.id, user.email])), [query.data]);
}
