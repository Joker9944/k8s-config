# Workflows

What to do, and what the tooling does for you.

- [Adding an app](adding-an-app.md) - the end-to-end sequence, including what Flux cannot do for you.
- [Development environment](dev-environment.md) - what the Nix flake provides.
- [Declared Secrets](secrets.md) - a Secret declared in CUE without its values, and the script that resolves and applies it.
- [Secrets and SOPS](secrets-sops.md) - how a filename decides its encryption rule.
- [Formatting and cspell](formatting-and-cspell.md) - the pre-commit suite and the spellchecker's dictionaries.
- [Commit conventions](commit-conventions.md) - the conventional-commit policy and what each scope covers.
- [Images, CI and dependency updates](images-and-ci.md) - Nix-built OCI images, signing, and renovate.
- [Jellyfin's config](jellyfin-config.md) - where Jellyfin keeps its settings and how to reach them.
- [Diagnosing opencloud's memory](opencloud-memory.md) - one process, no pprof, and the bleve merge that bounds the limit.
- [Reclaiming opencloud file revisions](opencloud-revisions.md) - unbounded versions, the purge tool, and what it cannot reach.
