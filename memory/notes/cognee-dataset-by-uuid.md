# The dotfiles Cognee store is addressed by UUID 60eccd45; a name creates a second dataset

id: n-5f043544ec
kind: how-it-works
date: 2026-12-02
source: GET /api/v1/datasets as dotfiles-claude, 2026-12-02; .claude/settings.json
verified: 2026-12-02 eb26412b

Dataset 60eccd45-bd3c-5328-b532-c8c09bdc236a is named `dotfiles` (formerly dotfiles-knowledge) and owned by `dotfiles-sync@mini.home.lan`. A dataset name resolves only among datasets the principal owns, so a session naming `dotfiles` would create a second, empty one under its own account. Pin it by id in `COGNEE_PLUGIN_DATASET` and `COGNEE_PLUGIN_READ_DATASET_IDS`. A dataset id is uuid5 of name, owner and tenant, so a store recreated under the same name and owner gets the same id.
