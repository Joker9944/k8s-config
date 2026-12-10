---
type: Reference
title: Development environment
description: What the Nix flake provides — the envParts list that drives both the dev shell and the runnable apps, plus the CI and pre-commit shells.
tags: [nix, flake, dev-shell, tooling]
resource: flake.nix
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-09T10:00:00Z }
---

# The dev shell

`nix develop` (or direnv) enters `devShells.k8s`, which is also `devShells.default`.

Tools are declared **once** in the `envParts` list — a package plus an optional `shellHook` — and that one list is consumed twice: `devShells.k8s` takes the packages and concatenates the hooks, while `apps` maps each entry to `nix run .#<mainProgram>`. Adding a tool means adding one attrset.

| Package           | Hook                                                        |
| ----------------- | ----------------------------------------------------------- |
| `kubectl`         | bash completion                                             |
| `fluxcd`          | bash completion                                             |
| `kubernetes-helm` | bash completion                                             |
| `secrets-apply`   | — see [declared Secrets](/workflows/secrets.md)             |
| `garage`          | — runs the Garage CLI inside the `garage-0` pod             |
| `restic-nyx`      | — see [backup and restore](/platform/backup-and-restore.md) |
| `cue`             | —                                                           |
| `grafana-alloy`   | —                                                           |
| `mcp-grafana`     | reads a gitignored `.env` when one exists                   |

`.env` is the one file the shell reads that git does not track: it holds the Grafana credential the MCP server in `.mcp.json` expands, and nothing else consumes it.

`cue` is here because it has to be single-sourced: [the render](/architecture/cue-layout.md) and its scripts must all evaluate with one version, since two versions order YAML keys differently and would produce artifacts that differ byte for byte without differing in any resource. `generate.sh` takes `cue` from this shell; `checks.cueVet` takes the same one from the flake.

# Other shells

- `devShells.preCommitHooks` — derived from `checks.preCommitHooks`, see [formatting and cspell](/workflows/formatting-and-cspell.md).
- `devShells.ci` — `skopeo`, `jq`, `cosign`, `fluxcd`. Entered explicitly by both publish workflows as `nix develop .#ci`; see [images and CI](/workflows/images-and-ci.md). `fluxcd` is here as well as in `envParts` because the shells share nixpkgs, so CI pushes artifacts with the version the repo develops against.

# Flake outputs

- `packages` — three programs (`sops-pre-commit`, `capability-graph`, `secrets-apply`), three OCI images, `cue-render-nyx-manifests` and `cue-render-bootstrap`.
- `apps` — generated from `envParts`.
- `checks.default` = `checks.preCommitHooks`; `checks.cueVet` vets the CUE module, so `nix flake check` covers both.
- `formatter` — a wrapper running `pre-commit run --all-files` against the generated config, so `nix fmt` runs the whole hook suite rather than a formatter.
