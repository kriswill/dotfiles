import { act, renderHook, waitFor } from "@testing-library/react";
import getDatasets from "@/modules/datasets/getDatasets";
import getDatasetDataCount from "@/modules/datasets/getDatasetDataCount";
import deleteDataset from "@/modules/datasets/deleteDataset";
import { loadGraphModelsConfig } from "@/modules/configuration/userConfiguration";
import { useBrainsData } from "@/app/(app)/datasets/useBrainsData";
import { HttpError } from "../upstream";

// The same stand-ins upstream's useBrainsData tests use.
jest.mock("@/modules/datasets/getDatasets");
jest.mock("@/modules/datasets/getDatasetDataCount");
jest.mock("@/modules/datasets/createDataset");
jest.mock("@/modules/datasets/deleteDataset");
jest.mock("@/modules/datasets/deleteDatasetData");
jest.mock("@/modules/datasets/cognifyDataset");
jest.mock("@/modules/configuration/userConfiguration");
jest.mock("@/modules/ingestion/useBrainUpload", () => ({
  useBrainUpload: () => ({ isUploading: false, stage: "idle", progress: { stage: "idle" }, upload: jest.fn() }),
}));
jest.mock("@/modules/billing/useLowBalanceUploadWarning", () => ({
  useLowBalanceUploadWarning: () => ({ pendingWarning: null, isEstimating: false, confirmUpload: jest.fn(), cancel: jest.fn() }),
}));
jest.mock("@/modules/datasets/useDatasetStatuses", () => ({ useDatasetStatuses: () => ({ statusDetails: {} }) }));
jest.mock("@/modules/datasets/useDatasetProcessing", () => ({
  useDatasetProcessing: () => ({ data: undefined, isError: false, refetch: jest.fn() }),
}));
jest.mock("@/modules/analytics", () => ({ trackEvent: jest.fn() }));
const mockCogniInstance = { instanceId: "t-1", fetch: jest.fn().mockResolvedValue({ ok: false }) };
jest.mock("@/modules/tenant/TenantProvider", () => ({
  useCogniInstance: () => ({ cogniInstance: mockCogniInstance, isInitializing: false }),
}));
jest.mock("@/ui/layout/FilterContext", () => ({ useFilter: () => ({ datasets: [], refreshDatasets: jest.fn() }) }));

const stray = { id: "03fe9f40", name: "stray", createdAt: "2026-12-03T00:37:00Z" };

beforeEach(() => {
  jest.mocked(loadGraphModelsConfig).mockResolvedValue({ models: [], outdatedDatasets: [] });
  jest.mocked(getDatasetDataCount).mockResolvedValue(0);
  mockCogniInstance.fetch.mockResolvedValue({ ok: false });
  jest.mocked(getDatasets).mockResolvedValue([stray] as never);
  jest.spyOn(console, "error").mockImplementation(() => undefined);
});

afterEach(() => jest.resetAllMocks());

test("a refused delete puts the dataset back: the list reloads from the server", async () => {
  jest.mocked(deleteDataset).mockRejectedValue(new HttpError(403, "Forbidden", "no delete permission"));
  const { result } = renderHook(() => useBrainsData());
  await waitFor(() => expect(result.current.datasets.map((d) => d.id)).toEqual(["03fe9f40"]));
  const loadsBefore = jest.mocked(getDatasets).mock.calls.length;

  act(() => result.current.handleDelete(result.current.datasets[0]));

  await waitFor(() => expect(jest.mocked(getDatasets).mock.calls.length).toBeGreaterThan(loadsBefore));
  await waitFor(() => expect(result.current.datasets.map((d) => d.id)).toEqual(["03fe9f40"]));
});

test("a delete that succeeds leaves it out without a reload", async () => {
  jest.mocked(deleteDataset).mockResolvedValue(new Response(null, { status: 200 }));
  const { result } = renderHook(() => useBrainsData());
  await waitFor(() => expect(result.current.datasets).toHaveLength(1));
  const loadsBefore = jest.mocked(getDatasets).mock.calls.length;

  act(() => result.current.handleDelete(result.current.datasets[0]));

  await waitFor(() => expect(result.current.datasets).toHaveLength(0));
  expect(jest.mocked(getDatasets).mock.calls.length).toBe(loadsBefore);
});
