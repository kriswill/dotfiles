"use client";

import { createContext, useContext, useEffect, useState, type ReactElement, type ReactNode } from "react";
import { useCogniInstance } from "./upstream";
import { readDatasetOntology, type DatasetOntology } from "./serverOntology";

const DatasetOntologyContext = createContext<DatasetOntology | null>(null);

/**
 * Reads the dataset's own ontology on the server for the components below
 * it. Mounted around the dataset page; outside it, or until the read
 * arrives, the Ontology menu reads as upstream's.
 */
export function DatasetOntologyScope({ datasetId, children }: { datasetId: string | null; children: ReactNode }): ReactElement {
  const { cogniInstance } = useCogniInstance();
  const [found, setFound] = useState<{ datasetId: string; ontology: DatasetOntology | null } | null>(null);

  useEffect(() => {
    if (!datasetId || !cogniInstance) return;
    const controller = new AbortController();
    readDatasetOntology(cogniInstance, datasetId, controller.signal)
      .then((ontology) => {
        if (!controller.signal.aborted) setFound({ datasetId, ontology });
      })
      .catch(() => undefined);
    return () => controller.abort();
  }, [datasetId, cogniInstance]);

  const ontology = found !== null && found.datasetId === datasetId ? found.ontology : null;
  return <DatasetOntologyContext.Provider value={ontology}>{children}</DatasetOntologyContext.Provider>;
}

const faint = { color: "rgba(237,236,234,0.45)", fontWeight: 400 } as const;

/** The Ontology button's text while the account has picked none of its own. */
export function AutomaticOntologyLabel(): ReactElement {
  const ontology = useContext(DatasetOntologyContext);
  if (!ontology) return <>Automatic</>;
  return (
    <span title={`Automatic: this dataset's ontology on the server, ${ontology.key}`}>
      {ontology.key} <span style={faint}>from dataset</span>
    </span>
  );
}

/**
 * The menu's Automatic choice, which sends no ontology: the server then
 * uses the dataset's own. A pick of the account's own is sent with every
 * build started here and wins over it.
 */
export function AutomaticOntologyItem({ overridden }: { overridden: boolean }): ReactElement {
  const ontology = useContext(DatasetOntologyContext);
  return (
    <>
      Automatic
      {ontology && (
        <span style={{ ...faint, display: "block", fontSize: 11, lineHeight: 1.4, marginTop: 2, whiteSpace: "normal" }}>
          Uses {ontology.key}, set on this dataset{ontology.owner ? ` by ${ontology.owner}` : ""}.
          {overridden ? " Builds started here use your pick instead." : ""}
        </span>
      )}
    </>
  );
}
