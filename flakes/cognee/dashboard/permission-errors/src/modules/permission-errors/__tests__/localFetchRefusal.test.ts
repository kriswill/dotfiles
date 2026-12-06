import fetchMock from "jest-fetch-mock";
import localFetch from "@/modules/instances/localFetch";
import handleServerErrors from "@/utils/handleServerErrors";
import { notifications } from "@mantine/notifications";
import { HttpError } from "../upstream";

jest.mock("@/utils/handleServerErrors", () => ({ __esModule: true, default: jest.fn() }));
jest.mock("@mantine/notifications", () => ({ notifications: { show: jest.fn() } }));

const REASON = "Request owner does not have necessary permission: [delete] for all datasets requested.";
const tick = () => new Promise((resolve) => setTimeout(resolve, 0));

beforeEach(() => {
  fetchMock.resetMocks();
  jest.spyOn(console, "log").mockImplementation(() => undefined);
});

test("a refused delete comes back as an HttpError and says why, without signing out", async () => {
  fetchMock.mockResponseOnce(JSON.stringify({ detail: REASON }), { status: 403, statusText: "Forbidden" });
  const refused = localFetch("/v1/datasets/stray", { method: "DELETE" });
  await expect(refused).rejects.toBeInstanceOf(HttpError);
  await expect(refused).rejects.toMatchObject({ status: 403, message: REASON });
  await tick();
  expect(handleServerErrors).not.toHaveBeenCalled();
  expect(notifications.show).toHaveBeenCalledWith({ title: "Not allowed", message: REASON, color: "red" });
});

test("a refused read is an HttpError too, but shows nothing", async () => {
  fetchMock.mockResponseOnce(JSON.stringify({ detail: REASON }), { status: 403, statusText: "Forbidden" });
  await expect(localFetch("/v1/datasets/stray/data")).rejects.toMatchObject({ status: 403 });
  await tick();
  expect(handleServerErrors).not.toHaveBeenCalled();
  expect(notifications.show).not.toHaveBeenCalled();
});

test("a 401 the login can't be renewed from still takes the sign-in path", async () => {
  jest.mocked(handleServerErrors).mockRejectedValueOnce(new Error("Session expired"));
  // A 401 first tries the refresh cookie (upstream 1.6.12); here the backend refuses that too.
  fetchMock.mockResponses(["", { status: 401, statusText: "Unauthorized" }], ["", { status: 401, statusText: "Unauthorized" }]);
  await expect(localFetch("/v1/datasets", { method: "DELETE" })).rejects.toThrow("Session expired");
  expect(fetchMock.mock.calls.map(([url]) => String(url))).toEqual([
    expect.stringMatching(/\/v1\/datasets$/),
    expect.stringMatching(/\/api\/v1\/auth\/refresh$/),
  ]);
  expect(handleServerErrors).toHaveBeenCalledTimes(1);
  expect(notifications.show).not.toHaveBeenCalled();
});

test("a refusal with no reason gets a plain sentence", async () => {
  fetchMock.mockResponseOnce("", { status: 403, statusText: "Forbidden" });
  await expect(localFetch("/v1/datasets/stray", { method: "DELETE" })).rejects.toMatchObject({ status: 403 });
  await tick();
  expect(notifications.show).toHaveBeenCalledWith(expect.objectContaining({ message: "This account doesn't have permission to do that." }));
});
