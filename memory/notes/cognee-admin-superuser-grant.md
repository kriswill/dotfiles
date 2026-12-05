---
title: 'cognee-admin grant refuses superusers: "HTTP 403: Superusers'' access is not changed here"'
id: n-2f859bf931
kind: how-it-works
date: 2026-12-03
source: cognee-admin grant on mini, 2026-12-02 (kris@kris.net on a new a2a dataset)
---

mini's operator socket (`cognee-admin`) won't grant or revoke dataset permissions for a superuser account such as Kris's. To give Kris access to a new dataset, Kris adds Kris's account with Share on the dataset's dashboard page, or the dataset's owner grants it through the permissions API. The socket also has no delete operation, by design: a dataset is deleted by an account with delete on it, usually Kris in the dashboard. Being a superuser doesn't grant delete: on a dataset where Kris's account has no grant, the server answers 403 (added 2026-12-03); the dashboard shows it as Not allowed (`permission-errors`), no longer signing Kris out. With Kris's OK, grant a non-superuser delete through the socket and send `DELETE /api/v1/datasets/<id>` with that account's key. Address the dataset by its URL `/datasets/<id>` when two datasets share a name.
