---
type: Architecture
title: CUE layout
description: How the CUE tree is organized — a package per workload, one collector package, and the language mechanics that force that shape.
tags: [cue, layout, gitops]
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-07T20:00:00Z }
stale_after: 2027-03-06
---

CUE is the composition layer, [replacing kustomize](/decisions/replace-kustomize-with-cue.md). The whole module lives under `cue/`; [repo layout](/architecture/repo-layout.md) places it among the other trees.

# The tree

```
cue/
  cue.mod/                  module github.com/joker9944/k8s-config; gen/ holds the
                            Flux definitions from cue get go
  render.nix                the artifact's derivation, plus the bootstrap layer
  generate.sh               regenerates cue.mod/gen from the running Flux versions
  probe/                    package probe — mutation tests on the schema
  graph/                    package graph — the capability graph as Mermaid,
                            importing the collector
  manifests/                package manifests — the collector, and the
                            `cue cmd render` workflow in manifests_tool.cue
  schema/                   package schema — #Release, #AppRelease, #Bundle,
                            #ConfigBundle, #Hardened, #HardenedPrivileged,
                            #Middlewares, #IngressAnnotations, #TailnetIngress,
                            #ConfigMapFiles, #NamespaceCert, #VolsyncRestic,
                            #AlloyPipeline, #Reserved, #MediaData, #PodCIDR,
                            #ServiceCIDR, #KanidmGroup, #KanidmRef
  infrastructure/
    traefik/
      traefik.cue           package traefik
      files/                plaintext read with @embed
      secrets/*.secret.yaml inert to CUE; copied verbatim by the render step
  apps/
    jellyfin/jellyfin.cue
  clusters/nyx/flux/        package flux — the level-2 Kustomization and its
                            OCIRepository, plus `cue cmd bootstrap`
```

# Running it

```sh
cue cmd --inject out=./out render ./manifests
cue cmd --inject out=.. bootstrap ./clusters/nyx/flux
nix build .#cue-render-nyx-manifests              # the render, hermetically
cue vet -c ./...                                  # includes probe/; also checks.cueVet
```

`cue` comes from the dev shell so `generate.sh`, `render.nix`, `checks.cueVet` and
the artifacts all evaluate with one version. See
[the development environment](/workflows/dev-environment.md).

A workload is a package. `manifests/manifests.cue` imports every one of them into two maps, `infrastructure` and `apps`, whose union is the `#Manifests` instance — one render, one [artifact](/decisions/single-manifests-artifact.md). Naming a bundle there is what deploys it; two different bundles under one name fail to unify, though the same bundle named in both maps does not. The render workflow sits beside it as `manifests_tool.cue`, because a tool file only applies to instances sharing its package clause.

`infrastructure/` holds what the cluster itself runs on; anything consumed as a service is in `apps/`, even when it is built on infrastructure. The split is a folder convention and a subgraph in the [capability graph](/architecture/capability-graph.md) — it is no packaging or ordering boundary.

`#ConfigBundle` is the other kind of bundle: a pile of cluster resources with no namespace of its own, no chart and no releases — the CA chain, the storage classes, the CNPG image catalogs, the tailnet ProxyGroup, a monitor the workload it describes cannot emit itself. It is a package of its own beside the bundle it configures, so `certs-config` sits next to `cert-manager`.

**The kustomize `components/` tree has no successor.** Its contents are definitions in `schema/`:

| Component                                 | Becomes                                                                                                                                 |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| `common-middlewares`                      | `#Middlewares`                                                                                                                          |
| `bjw-s-helm-repository`, `ot-helm-…`      | A `HelmRepository` emitted by `#Bundle` from the chart the releases name                                                                |
| `common-sync-patch`                       | `#Manifests.sync`, which generates the level-3 `Kustomization`s rather than patching them                                               |
| `namespace-cert`, `namespace-cert-kanidm` | `#NamespaceCert`, switched on with `#Bundle.namespaceCert`. Taking the namespace as a parameter retires the kustomize#5953 duplication. |
| `common-kustomizeconfig`                  | Nothing. It teaches kustomize to chase name references; CUE has no such indirection to teach.                                           |
| `komga`'s `kustomization-hack.yaml`       | `#ConfigMapFiles`, whose stable name leaves nothing to chase                                                                            |

Both `PLACEHOLDER` mechanisms go with it — `namespace` is an ordinary field, and the middleware annotation is computed by `#Release`.

**A content edit does not roll pods.** This is the cost of the stable name. `configMapGenerator` renamed a ConfigMap on every edit and `common-kustomizeconfig` chased the new name into `spec.values`, so the HelmRelease changed and Helm rolled the workload. `#ConfigMapFiles` and the secret manifests keep one name forever, so editing `files/config.yml` or a credential changes only that object — the HelmRelease is untouched and nothing restarts. Worse where the mount uses `subPath` (komga, recyclarr), because kubelet never refreshes those files at all. Restart the workload by hand after such an edit.

# The schema

`#Release` is a HelmRelease with the chart as a parameter (`chart`, `version`, `sourceKind`, `sourceName`), because most of the fleet outside `apps/` runs a foreign chart. `#AppRelease` embeds it and adds what the bjw-s app-template needs: the chart name, the identifier suffix, and the keyed `values.ingress.<key>` the middleware annotations are placed into. A foreign chart splices `ingressAnnotations` at whatever path its own schema uses.

The annotations come from `#IngressAnnotations`, which derives the middleware reference from the namespace it is handed — that is what stops an ingress from naming another namespace's middleware. It is a separate definition because one chart can need more than one of them. It always writes the `router.tls` and `router.entrypoints` annotations: no chart in the fleet supplies them itself.

`#TailnetIngress` is the same shape for [the other ingress path](/platform/networking-and-ingress.md), holding the class, the proxy-group annotation and the host derived from a label. `#Release.tailnet` switches between the two: it picks which definition fills `ingressAnnotations`, exposes `ingressClass` for the chart to place, and collapses `chain` and `extraMiddlewares` to sentinels so a chain on a tailnet ingress conflicts instead of being ignored. kube-prometheus-stack straddles both — grafana public, alertmanager and prometheus on the tailnet — so it builds its instances by hand and leaves the release's own pair unused.

`#Release.crds` switches on the `install`/`upgrade` block — `crds: CreateReplace` with three remediation retries. It only bites on a chart with a Helm `crds/` directory at a chart root, which is four of the fleet: traefik, redis-operator, kube-prometheus-stack (its `crds` subchart) and nvidia-device-plugin (its node-feature-discovery subchart). cert-manager, cnpg, barman-cloud and volsync render their CRDs as ordinary templates — `templates/crds/` and a subchart _named_ `crds` both count as templates — so the flag never reaches them. garage is a third shape: it _has_ a CRD, `garagenodes.deuxfleurs.fr`, but the chart ships only RBAC to create it and garage creates it itself at startup for Kubernetes discovery — the live object carries no Helm ownership metadata, so Helm has nothing to adopt. `#Release.postRenderers` passes kustomize patches through to the HelmRelease, for what a chart exposes no knob for — opencloud mounts the private CA bundle that way. `#GitRepo` takes `branch` or `tag` plus an optional `ignore` because its three users differ on both axes, and only one of them is a chart: garage pins a tag and ships one directory, external-snapshotter pins a tag and takes the whole repository, and cnpg-artifacts tracks `main` for one directory.

`#Bundle` takes `middlewares` (off where there is no ingress), `namespaceCert` (an in-cluster certificate off the private CA, for a workload that serves TLS to Traefik rather than plain HTTP), `repositories` (defaulting to the bjw-s one, replaced by a bundle on a foreign chart) and `namespaceLabels` (Pod Security admission).

`#AlloyPipeline` is the same shape for logs: it takes a workload's `.alloy` file and emits both the ConfigMap the alloy sidecar collects and the `logs.vonarx.online/pipeline` label the workload's pods have to carry, because a pipeline that claims pods no pod claims back is silently dead. See [observability](/platform/observability.md).

`#VolsyncRestic` declares its credential Secret itself, as a [declared Secret](/workflows/secrets.md) built from the `s3-backup` item, its `resticItem` (`restic-<app>` unless set) and its `repositoryPath` (`<app>/<vol>` unless set — kanidm's repository lives at `kanidm-cluster/data`, and a changed path starts an empty repository rather than moving the backups), so a [backup](/platform/backup-and-restore.md) and the credential it cannot run without are declared together. A repository still on SOPS sets `secretFile` to `<workload>/secrets/restic.secret.yaml` instead. It exposes the `<app>-restic-<vol>` name the Secret and the `ReplicationSource` have to agree on. `#Bundle.secretFiles` is derived from the backups still on a file plus `extraSecretFiles`, deduplicated through a struct, because a workload usually keeps its restic credential in the same file as its other Secrets. CUE holds the path and never the ciphertext, so it can force the credential to be _named_ and its file shipped, but nothing confirms the file contains it.

**No release takes its values from a Secret.** `spec.valuesFrom` merges the payload into the release, so the material stops being a Secret the moment the chart renders — loki's S3 credentials landed in a plain `ConfigMap` that way. Every workload uses its chart's own mechanism instead: `secretKeyRef` and `envFrom` where the chart offers them, and for loki `-config.expand-env=true` with the credentials injected per component. `#Release` carries no field for the old shape, so a bundle cannot reintroduce it.

`#Reserved` holds the one node taint and the three shapes that answer it — an `Exists` toleration, an `Equal` one, and the taint string longhorn takes instead of a pod-spec toleration. `#MediaData` is the NFS export the media apps read, declared open so a workload can add its own mounts. `#PodCIDR` and `#ServiceCIDR` are the cluster's own networks, named once because a workload that trusts the reverse proxy or firewalls its egress has to repeat them. All exist to keep a cluster address out of many files; see [the cluster](/platform/cluster-nyx.md).

Exceptions are named definitions rather than softened constraints, so `grep` finds every one: `#HardenedWritableRoot` for a container that cannot run on a read-only root, and `#HardenedPrivileged` for one that must run privileged — Kubernetes rejects `privileged: true` together with `allowPrivilegeEscalation: false`, so that definition drops the field rather than the constraint. Both are policy. There are no others: a workload that would need one is a workload that has to change.

# The render is CUE

`cue cmd --inject out=<dir> render ./manifests`, run from `cue/` because secret
paths are module-relative, writes the artifact root. Every task — the
directories, the manifests, the copied secrets, the sync file — is produced by a
comprehension over `manifests.bundles`, so adding a workload adds its files with
nothing in the workflow to edit.

```
<out>/
  sync/nyx-manifests-sync.yaml  the level-3 Kustomizations
  <bundle>/manifests.yaml       everything the bundle declares
  <bundle>/*.secret.yaml        copied byte for byte
```

`nix build .#cue-render-nyx-manifests` runs the same command hermetically with `$out` as the artifact root, so [the publish workflow](/workflows/images-and-ci.md) needs no path surgery. Its source is `cue.mod`, `schema/`, `apps/`, `infrastructure/` and `manifests/`, so `probe/` and `graph/` edits rebuild nothing. Its `checkPhase` asserts the render holds `sync/` before anything is installed, because a render that lost it still produces a pushable artifact — one that reconciles as empty and would prune every workload.

A flake source is the git tree, so an unstaged new file is invisible to `nix build` while `cue cmd` in the working directory sees it. Adding a `files/` entry and building fails as `@embed: open files/<name>: no such file or directory` until it is `git add`ed.

The sync manifests sit in `sync/` rather than at the artifact root because
[a generated kustomization walks subdirectories](/architecture/flux-topology.md).
`#Manifests.sync` generates them, which is what retires `common-sync-patch`: interval,
timeout, prune, `sourceRef` and `decryption` were that component's entire content.

Secrets are copied with `tool/file.Read` into `tool/file.Create`. That is not the
thing the rules forbid — what is forbidden is `@embed` on a SOPS file, which puts
ciphertext into a `.cue` file and reproduces the shape `forbid_secrets` rejects.
The copy happens at command time, lands in no source file, and decrypts nothing.

A workload's plaintext files and SOPS secrets live in its own package; [secrets and SOPS](/workflows/secrets-sops.md) has the naming rule each file has to match.

# What the mechanics force

Verified against cue v0.16.1. Each of these eliminated a layout that otherwise looked reasonable.

| Mechanic                                                                             | Consequence                                                                                                                                                                    |
| ------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `cue export ./...` evaluates instances separately rather than merging them           | A fleet-wide expression needs a package importing each workload by name. There is no glob import.                                                                              |
| `@tag` values do not reach imported packages — injection hits only the root instance | Tags cannot live in `schema/`. Prefer `@embed` and keep the layout free of them.                                                                                               |
| `@embed` cannot refer to a parent directory                                          | A workload's plaintext files must sit at or below its own package. This is what makes the workload the package.                                                                |
| `@embed(glob=…)` yields a map keyed by relative path                                 | A file set needs no enumeration.                                                                                                                                               |
| A package name must be an identifier, so a hyphenated directory cannot supply one    | Most imports carry an explicit qualifier: `import cm ".../cert-manager:certmanager"`.                                                                                          |
| `cue vet ./...` does span every package                                              | Validation stays one command.                                                                                                                                                  |
| `cue export -e` parses `a.b-c` as subtraction                                        | A hyphenated bundle key needs a bracket selector — `manifests.rendered["cert-manager"]`.                                                                                       |
| References resolve by declaration, not by embedding                                  | A derived definition must redeclare (`host: _`) every field it reads from the one it embeds.                                                                                   |
| A closed definition used as an element type rejects anything but itself              | Constrain a collection by what the consumer reads (`[...{out: #HelmRelease, ...}]`), not by the definition name. This bit `#Bundle.releases` and `#Manifests.bundles` in turn. |
| A `_tool.cue` only applies to instances sharing its package clause                   | The render workflow lives beside the collector, in `package manifests`.                                                                                                        |
| A disjunction discards bottom branches                                               | "This must be rejected" is expressible in CUE, so the schema's own tests are `cue vet` input rather than a shell harness. `probe/#Verdict` is the idiom.                       |
| `cue vet` without `-c` reports incompleteness without naming the field               | `checks.cueVet` and the docs use `-c`. A container that never sets a hardening field is incomplete, not conflicting, so `-c=false` misses it entirely.                         |

# Open

The rendered bytes depend on the `cue` version, which comes unpinned from nixpkgs: 0.16.1 and 0.17.1 order YAML keys differently, so a `flake.lock` bump republishes the artifact without changing any resource.
