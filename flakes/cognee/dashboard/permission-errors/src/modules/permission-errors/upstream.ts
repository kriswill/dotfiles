// The upstream contract: every import the permission-errors feature takes from
// the Cognee dashboard's own source goes through this file. A rename or removal
// upstream breaks the build here, in one place.

export { HttpError } from "@/services/http";
