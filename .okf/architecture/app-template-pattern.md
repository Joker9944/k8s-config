---
type: Architecture
title: App-template pattern
description: The bjw-s app-template idioms every workload follows, the chart sources, and the OIDC runbooks that sit beside them.
tags: [helm, app-template, conventions]
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-07T23:30:00Z }
---

# Package shape

```
cue/<tree>/<name>/
  <name>.cue                 package <name> — the bundle and its releases
  files/<config>             plaintext, read with @embed
  secrets/restic.secret.yaml the volsync credential, and nothing else
  secrets/<name>.secret.yaml everything else the workload reads
```

Nesting is flat: `apps/servarr/` is one package holding six releases, one namespace and one CNPG cluster; its per-app Secrets and CNPG roles are both derived from `_arrs`. See [the CUE layout](/architecture/cue-layout.md).

# HelmRelease idioms

Almost every workload uses the bjw-s `app-template` chart through `#AppRelease`, which supplies the chart name, the pinned version and `global.alwaysAppendIdentifierToResourceName: true` — which means a release's Service is `<release>-<controller key>`, not `<release>`, wherever the two differ. `#Arr` keeps them separate (`name: "radarr-standard", app: "radarr"`), so the in-cluster DNS name is `radarr-standard-radarr`; a sibling's config that addresses the release name resolves to nothing, and `kubectl get svc` is the only thing that settles it.

- **Values reused within a release are `let` bindings** — `uid`/`gid` for the pod security context and the volsync mover, `portHTTP` for probes and services, `host` for the ingress rule and its TLS entry, `configSize` for the PVC and its `ReplicationDestination`. These were YAML anchors.
- **Hardening is uniform and enforced by the type checker**: `#Hardened` pins `runAsNonRoot`, `seccompProfile: RuntimeDefault`, `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false` and `capabilities.drop: [ALL]`, with `emptyDir` volumes wherever the app insists on writing.
- **Mounts are `globalMounts` unless a release has more than one container.** `advancedMounts: <controller>: <container>: [...]` says the same thing in three times the text when there is only one place it could land; qbittorrent and servarr earn it, nothing else does.
- **`rawResources`** embeds non-chart objects in the release — volsync pairs (spliced in by `#AppRelease` from `backups`, see [backup and restore](/platform/backup-and-restore.md)), CNPG clusters, Traefik `ServersTransport`. **The chart names each from its key and the release**, so a `metadata.name` written into the manifest is silently overridden — which is why `#VolsyncRestic` sets no `metadata` at all and its objects come out `<app>-source-<vol>`. Pick the key for the name you want.
- Image tags are pinned by tag **and** digest (`10.11.11@sha256:…`), which `#Digest` requires and renovate maintains.

# Secrets

A bundle declares its Secrets in `secrets` — keys and where each value comes from, never the value — and `secrets-apply` creates them outside Flux; a few not yet moved are still SOPS manifests in `secretFiles`. The workload reads a Secret through whatever its chart offers — `secretKeyRef`, `envFrom`, `existingSecret`, a mounted volume. No release takes its values from a Secret. See [declared Secrets](/workflows/secrets.md).

# Chart sources

Most releases pull `app-template` from the shared `bjw-s` `HelmRepository`, which `#Bundle.repositories` defaults to. One mounts a chart directly out of a `#GitRepo` narrowed by an `ignore` block — garage (`script/helm/garage`, tag-pinned). The rest declare their upstream as a `#HelmRepo` in the bundle, opencloud's with `type: "oci"`: `opencloud-eu/helm` was archived in favour of a paid offering, and the community fork carrying it on publishes an OCI artifact rather than a chart index.
