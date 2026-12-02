// The upstream contract: every import the dataset ontology note takes from
// the Cognee dashboard's own source goes through this file. A rename or
// removal upstream breaks the build here, in one place.

export { useCogniInstance } from "@/modules/tenant/TenantProvider";
export type { CogneeInstance } from "@/modules/instances/types";
// The backend's own origin, for the account routes, as Manage Users calls it.
export { getLocalApiUrl } from "@/modules/users/getLocalApiUrl";
