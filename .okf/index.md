---
okf_version: "0.2"
---

# k8s-config

GitOps configuration for **nyx** — a four-node Kubernetes cluster reconciled by Flux, serving `vonarx.online`. Start with [repository layout](architecture/repo-layout.md); it names every top-level tree and points at the CUE module everything else lives in.

# Architecture

- [Repository layout](architecture/repo-layout.md) - the top-level trees and the one CUE module.
- [Flux topology](architecture/flux-topology.md) - the three-level Kustomization graph, its artifacts and their signature verification.
- [Capability graph](architecture/capability-graph.md) - how level-3 ordering is derived, the chains it produces, and the cycles that must not be closed.
- [App-template pattern](architecture/app-template-pattern.md) - the shape every workload package takes.
- [CUE layout](architecture/cue-layout.md) - the CUE tree: a package per workload, one collector.

# Platform

- [The nyx cluster](platform/cluster-nyx.md) - node inventory, the label and taint scheme, and what lives outside this repo.
- [Networking and ingress](platform/networking-and-ingress.md) - the WireGuard edge the cluster is reached through, Traefik and its middleware chain, and the tailnet ingress path beside them.
- [Certificates and PKI](platform/certificates-and-pki.md) - the public ACME wildcard, the private CA chain, and how both are distributed.
- [Identity — kanidm](platform/identity-kanidm.md) - the OIDC provider, and how clients are registered.
- [kanidm IDM layout](platform/kanidm-idm-layout.md) - the tier → app group model, the OAuth2 clients and service accounts that live only in kanidm.
- [Storage](platform/storage.md) - the three Longhorn classes, NFS media, and Garage object storage.
- [Backup and restore](platform/backup-and-restore.md) - volsync/restic for PVCs, CNPG/barman-cloud for Postgres.
- [Observability](platform/observability.md) - Prometheus, Loki, Alloy, and the Gotify alerting path.
- [Telemetry label convention](platform/telemetry-labels.md) - the label set to aim at, why `cluster` is an anchor, and why the two signals spell the service differently.

# Reference

- [kanidm OIDC clients and claims](reference/oidc-claim-mapping.md) - how a client_id resolves, which claim carries which attribute, and what never leaves kanidm.
- [Prometheus metric labels in Kubernetes](reference/prometheus-metric-labels.md) - what `job` and `instance` mean, which labels a Kubernetes target carries, and how a label collision is resolved.
- [Loki stream labels and how Alloy sets them](reference/loki-stream-labels.md) - what a label costs, when a value belongs in structured metadata or a filter expression, and which Alloy construct sets each.

# Decisions

- [Replace kustomize with CUE](decisions/replace-kustomize-with-cue.md) - CUE composes, Flux and app-template stay, manifests ship as a signed OCI artifact.
- [One manifests artifact](decisions/single-manifests-artifact.md) - every bundle ships in `nyx-manifests`; tiers are gone and rendering stays in CI.
- [Jellyfin's config is not declared](decisions/jellyfin-config-not-declared.md) - the settings stay in the volume; the repo declares the deployment.
- [Jellyfin is not scraped](decisions/jellyfin-metrics-not-scraped.md) - 361 series of .NET runtime internals, nothing about playback.
- [Jellyfin's SSO plugin is the maintained fork](decisions/jellyfin-sso-plugin.md) - the fork shares 9p4's plugin GUID, so adopting it is an upgrade rather than a migration.
- [Jellyseerr is now seerr](decisions/jellyseerr-is-now-seerr.md) - the image follows the rename; the namespace, PVC, restic repo and host do not.
- [Upgrades roll back, installs do not](decisions/helm-remediation-policy.md) - rollback-and-retry on upgrade; install remediation is an uninstall that would delete Postgres.
- [Secret values live in 1Password](decisions/secrets-out-of-repo.md) - declared in CUE without values, applied by a local script; no ciphertext in git, no vault token in the cluster.
- [volsync stays; Longhorn's successor is open](decisions/storage-driver-successor.md) - restic over Longhorn backups; the driver shortlist and the constraints that decide it.
- [The Nix binary cache is not in the cluster](decisions/nix-cache-not-in-cluster.md) - harmonia on mother, in nix-config; attic redirected clients to Garage's in-cluster endpoint.

# Workflows

- [Adding an app](workflows/adding-an-app.md) - the end-to-end sequence, including what Flux cannot do for you.
- [Development environment](workflows/dev-environment.md) - what the Nix flake provides.
- [Declared Secrets](workflows/secrets.md) - a Secret declared in CUE without its values, and the script that resolves and applies it.
- [Formatting and cspell](workflows/formatting-and-cspell.md) - the pre-commit suite and the spellchecker's dictionaries.
- [Commit conventions](workflows/commit-conventions.md) - the conventional-commit policy and what each scope covers.
- [Images, CI and dependency updates](workflows/images-and-ci.md) - Nix-built OCI images, signing, and renovate.
- [Recyclarr](workflows/recyclarr.md) - how it reaches the *arrs, what it cannot manage, and why a broken sync is quiet.
- [Jellyfin's config](workflows/jellyfin-config.md) - where Jellyfin keeps its settings and how to reach them.
- [Diagnosing opencloud's memory](workflows/opencloud-memory.md) - one process, no pprof, and the bleve merge that bounds the limit.
- [Reclaiming opencloud file revisions](workflows/opencloud-revisions.md) - unbounded versions, the purge tool, and what it cannot reach.
