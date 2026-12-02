# cognee-admin grant refuses superusers: "HTTP 403: Superusers' access is not changed here"

id: n-2f859bf931
kind: how-it-works
date: 2026-12-02
source: cognee-admin grant on mini, 2026-12-02 (kris@kris.net on a new a2a dataset)

mini's operator socket (`cognee-admin`) won't grant or revoke dataset permissions for a superuser account such as Kris's. To give Kris access to a new dataset, he adds himself with Share on the dataset's dashboard page, or the dataset's owner grants him through the permissions API. The socket also has no delete operation, by design: a dataset is deleted by an account with delete on it, usually Kris in the dashboard. Address the dataset by its URL `/datasets/<id>` when two datasets share a name.
