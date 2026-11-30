// The upstream contract: every import the self-hosted Overview panels take
// from the Cognee dashboard's own source goes through this file. A rename or
// removal upstream breaks the build here, in one place.

export { useCogniInstance } from "@/modules/tenant/TenantProvider";
export type { CogneeInstance } from "@/modules/instances/types";
export { useFilter } from "@/ui/layout/FilterContext";
export type { Agent, Dataset } from "@/ui/layout/FilterContext";
export { agentDisplayName } from "@/modules/agents/getAgents";
export { channelDisplayName, channelForSessionId, normalizeActivityRows, viaChannel } from "@/modules/sessions/getSessions";
export type { PipelineRun, SessionRow } from "@/modules/sessions/getSessions";
export { timeAgo } from "@/utils/timeAgo";
// The backend's own origin, for the dashboard-cookie routes (retry), as Manage Users calls it.
export { getLocalApiUrl } from "@/modules/users/getLocalApiUrl";

// The four stubbed Overview panels and the frame and tokens they share. The
// replacements keep each stub's props, so OverviewPage passes them unchanged.
export { AsciiFrame } from "@/app/(app)/dashboard/partials/redesign/AsciiFrame";
export { FONT, T } from "@/app/(app)/dashboard/partials/redesign/mono";
export { RangeToggle } from "@/app/(app)/dashboard/partials/redesign/RangeToggle";
export type { DashRange } from "@/app/(app)/dashboard/partials/redesign/RangeToggle";
export type { FlowAgent, FlowSource, NodeStatus } from "@/app/(app)/dashboard/partials/redesign/MemoryFlowDiagram";
export type { CostPanel } from "@/app/(app)/dashboard/partials/redesign/CostPanel";
export type { PerformancePanel } from "@/app/(app)/dashboard/partials/redesign/PerformancePanel";
export type { ActivityPanel } from "@/app/(app)/dashboard/partials/redesign/ActivityPanel";
export type { MemoryFlowDiagram } from "@/app/(app)/dashboard/partials/redesign/MemoryFlowDiagram";

// The /activity page, upstream's Cloud notice, renders ActivityPage; its
// links in (`?via=` from an agent's dialog, `?session=` from Connections)
// are upstream's.
