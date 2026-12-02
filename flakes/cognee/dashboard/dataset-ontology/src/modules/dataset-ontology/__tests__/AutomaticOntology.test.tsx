import { MantineProvider } from "@mantine/core";
import { act, fireEvent, render, screen } from "@testing-library/react";
import fetchMock from "jest-fetch-mock";
import MemoryCustomizationBar from "@/app/(app)/datasets/[id]/partials/MemoryCustomizationBar";
import { DatasetOntologyScope } from "../DatasetOntology";

let mockInstance: { name: string; instanceId: string; fetch: jest.Mock } | null = null;
jest.mock("@/modules/tenant/TenantProvider", () => ({ useCogniInstance: () => ({ cogniInstance: mockInstance }) }));

const OWNER = "5988afb9-e790-49ef-b590-4847d3a90814";

function schema(ontologyKey: string | null, ownerId: string | null = OWNER) {
  return jest.fn().mockResolvedValue({ ok: true, json: async () => ({ graph_schema: null, custom_prompt: null, ontology_key: ontologyKey, ontology_owner_id: ontologyKey ? ownerId : null }) });
}

// The account routes: who is signed in, and for a superuser every account.
function accounts(me: { id: string; is_superuser: boolean }, list: { id: string; email: string }[] = []) {
  fetchMock.mockResponse(async (request) => {
    if (request.url.endsWith("/api/v1/users/me")) return JSON.stringify(me);
    if (request.url.endsWith("/api/v1/admin/users")) return me.is_superuser ? JSON.stringify(list) : { status: 403, body: "{}" };
    return { status: 404, body: "{}" };
  });
}

// Upstream's bar, as the dataset page mounts it: inside the dataset's scope.
async function bar(fetch: jest.Mock | null, selectedOntologyKey: string | null = null, datasetId: string | null = "cognee") {
  mockInstance = fetch && { name: "local", instanceId: "local", fetch };
  render(
    <MantineProvider>
      <DatasetOntologyScope datasetId={datasetId}>
        <MemoryCustomizationBar
          graphModels={[]} selectedModelId={null} onSelectModel={jest.fn()} onEditModel={jest.fn()} onCreateModel={jest.fn()}
          customPrompts={{}} selectedPromptName={null} onSelectPrompt={jest.fn()} onEditPrompt={jest.fn()} onCreatePrompt={jest.fn()}
          ontologies={{}}
          selectedOntologyKey={selectedOntologyKey} onSelectOntology={jest.fn()} onDeleteOntology={jest.fn()} onUploadOntology={jest.fn()}
        />
      </DatasetOntologyScope>
    </MantineProvider>,
  );
  await act(async () => { await new Promise((resolve) => setTimeout(resolve, 0)); });
}

// The third button is the Ontology menu's. Mantine mounts the dropdown a tick
// after the click, into a portal that starts hidden.
async function openOntologyMenu(): Promise<HTMLElement> {
  fireEvent.click(screen.getAllByRole("button")[2]);
  await act(async () => { await new Promise((resolve) => setTimeout(resolve, 50)); });
  return screen.getByRole("menu", { hidden: true });
}

beforeEach(() => fetchMock.resetMocks());

test("Automatic names the dataset's ontology and, for a superuser, who set it", async () => {
  accounts({ id: "kris", is_superuser: true }, [{ id: OWNER, email: "cognee@mini.home.lan" }]);
  const fetch = schema("cognee-glossary");
  await bar(fetch);
  expect(fetch.mock.calls[0][0]).toBe("/v1/datasets/cognee/schema");
  expect(screen.getAllByRole("button")[2]).toHaveTextContent("cognee-glossary from dataset");
  const menu = await openOntologyMenu();
  expect(menu).toHaveTextContent("Uses cognee-glossary, set on this dataset by cognee@mini.home.lan.");
  expect(menu).not.toHaveTextContent("your pick");
});

test("the signed-in owner is 'you'", async () => {
  accounts({ id: OWNER, is_superuser: false });
  await bar(schema("cognee-glossary"));
  expect(await openOntologyMenu()).toHaveTextContent("set on this dataset by you.");
  expect(fetchMock.mock.calls.map(([url]) => String(url))).not.toContainEqual(expect.stringContaining("/admin/"));
});

test("another account goes unnamed for an account that is not a superuser", async () => {
  accounts({ id: "reader", is_superuser: false });
  await bar(schema("cognee-glossary"));
  expect(await openOntologyMenu()).toHaveTextContent("Uses cognee-glossary, set on this dataset.");
});

test("a pick of the account's own shows as upstream's, and the note says it wins", async () => {
  accounts({ id: "kris", is_superuser: true }, [{ id: OWNER, email: "cognee@mini.home.lan" }]);
  await bar(schema("cognee-glossary"), "mine");
  expect(screen.getAllByRole("button")[2]).toHaveTextContent(/^mine$/);
  expect(await openOntologyMenu()).toHaveTextContent("Builds started here use your pick instead.");
});

test.each([
  ["the dataset has no ontology", () => schema(null)],
  ["the schema read is refused", () => jest.fn().mockResolvedValue({ ok: false, status: 404, json: async () => ({}) })],
  ["the schema read throws", () => jest.fn().mockRejectedValue(new Error("No connection to the server."))],
])("the menu reads as upstream's when %s", async (_label, makeFetch) => {
  accounts({ id: "kris", is_superuser: true });
  await bar(makeFetch());
  expect(screen.getAllByRole("button")[2]).toHaveTextContent(/^Automatic$/);
  expect(await openOntologyMenu()).not.toHaveTextContent("set on this dataset");
});

test.each([
  ["no instance is connected", null, "cognee"],
  ["no dataset is in scope", schema("cognee-glossary"), null],
])("nothing is read while %s", async (_label, fetch, datasetId) => {
  await bar(fetch, null, datasetId);
  expect(fetch?.mock.calls ?? []).toHaveLength(0);
  expect(screen.getAllByRole("button")[2]).toHaveTextContent(/^Automatic$/);
});
