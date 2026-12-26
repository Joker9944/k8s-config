# Update Log

## 2026-12-26

- qbittorrent's gluetun also sets `DNS_SERVER=off`; v3.41.4 hangs at startup on `DNS_KEEP_NAMESERVER` alone — [networking and ingress](/platform/networking-and-ingress.md)

## 2026-12-10

- volsync stays over Longhorn backups; the CSI driver successor is an open decision — [storage driver successor](/decisions/storage-driver-successor.md)
- A jellyfin plugin upgrade that renames the plugin leaves the old version loaded beside it — [Jellyfin's config](/workflows/jellyfin-config.md)
- `base`'s pin is shared as `#BaseImage` — [images and CI](/workflows/images-and-ci.md)
- `base` 1.1.0 adds grep and sed — [images and CI](/workflows/images-and-ci.md)
- jellyfin's SSO client secret is written into the plugin's config from kaniop's Secret at start — [identity](/platform/identity-kanidm.md)
- prowlarr's OAuth2 secret reaches Traefik's plugin on Traefik's next configuration rebuild, without a restart — [identity](/platform/identity-kanidm.md)
- Consumers of a kanidm OAuth2 client's Secret carry a Reloader annotation, so a rotated client secret rolls them — [identity](/platform/identity-kanidm.md), [certificates and PKI](/platform/certificates-and-pki.md)
- `#VolsyncRestic.cacheCapacity` sizes the restic cache; jellyfin raises it to 4Gi — [backup and restore](/platform/backup-and-restore.md)
- A stale restic lock is cleared through `spec.restic.unlock` — [backup and restore](/platform/backup-and-restore.md)

## 2026-12-09

- `restic-nyx` runs restic against a backup repository from the vault alone, and is how a repository password rotates; the restic credential is no longer described as a SOPS file — [backup and restore](/platform/backup-and-restore.md), [dev environment](/workflows/dev-environment.md)

## 2026-12-08

- `garage` is a wrapper on the dev shell's PATH, not a shellHook alias, so it works under direnv in any shell — [dev environment](/workflows/dev-environment.md), [storage](/platform/storage.md)
- servarr's role Secrets carry `cnpg.io/reload`, so CNPG applies a rotated password; `#Secret` takes labels — [backup and restore](/platform/backup-and-restore.md), [declared Secrets](/workflows/secrets.md)
- SOPS is gone: no `.sops.yaml`, no `decryption` on level 3, no `sops-age` in bootstrap, no `secretFiles` plumbing; its guardrail moved to declared Secrets — [declared Secrets](/workflows/secrets.md), [Flux topology](/architecture/flux-topology.md), [CUE layout](/architecture/cue-layout.md), [dev environment](/workflows/dev-environment.md), [formatting and cspell](/workflows/formatting-and-cspell.md)
- Secret values live in 1Password — [decision](/decisions/secrets-out-of-repo.md)
- `#VolsyncRestic.repositoryPath` overrides the `<app>/<vol>` path; certs-config and kanidm-cluster leave SOPS, which leaves no Secret in it — [CUE layout](/architecture/cue-layout.md)

## 2026-12-07

- servarr's per-app Secrets are derived from `_arrs` — [app-template pattern](/architecture/app-template-pattern.md)
- A value that needs a trailing newline appends it as a literal; 1Password drops it — [declared Secrets](/workflows/secrets.md)
- `secrets-apply` labels its Secrets and annotates each with its items' last 1Password edit; a moved Secret drops Flux's leftover metadata — [declared Secrets](/workflows/secrets.md)
- Each restic repository's password is the vault item `restic-<app>` — [CUE layout](/architecture/cue-layout.md), [adding an app](/workflows/adding-an-app.md)
- Moving a Secret off SOPS annotates it as `secrets-apply`, because Flux takes over fields of any `kubectl*` manager — [declared Secrets](/workflows/secrets.md)
- Secrets can be declared in CUE and applied by `secrets-apply`; `#VolsyncRestic` declares its own credential unless `secretFile` is set — [declared Secrets](/workflows/secrets.md), [CUE layout](/architecture/cue-layout.md), [adding an app](/workflows/adding-an-app.md)
- gotify reads its database connection from the CNPG-generated `gotify-cnpg-app` — [backup and restore](/platform/backup-and-restore.md)

## 2026-12-06

- opencloud provisions its groups, OAuth2 client and LDAP service account through kaniop; no `kanidm-oidc.txt` remains — [identity — kanidm](/platform/identity-kanidm.md), [IDM layout](/platform/kanidm-idm-layout.md), [app-template pattern](/architecture/app-template-pattern.md), [adding an app](/workflows/adding-an-app.md), [capability graph](/architecture/capability-graph.md)

## 2026-11-26

- `LokiWatchdog` heartbeat, watched by `LokiRulerNotSending` in Prometheus — [observability](/platform/observability.md)
- Traefik's access log redacts the credential headers — [networking and ingress](/platform/networking-and-ingress.md)
- Loki's ruler reads `loki_rule` ConfigMaps from every namespace and alerts through Alertmanager; kanidm replication divergence is the first rule — [observability](/platform/observability.md)
- `AppErrorLogFlood` alerts on any app logging over 1 error/s for 15m — [observability](/platform/observability.md)

## 2026-11-23

- Level-3 Kustomizations are back on `MirrorPrune`; only the `nyx-manifests` level 2 orphans — [flux topology](/architecture/flux-topology.md)
- Tiers are gone: every bundle ships in the one `nyx-manifests` artifact, collected by `cue/manifests` — [one manifests artifact](/decisions/single-manifests-artifact.md), [flux topology](/architecture/flux-topology.md), [CUE layout](/architecture/cue-layout.md), [images, CI and dependency updates](/workflows/images-and-ci.md)
- Workloads sit directly under `cue/apps/` and `cue/infrastructure/`; the tree is a folder and a graph subgraph, nothing more — [CUE layout](/architecture/cue-layout.md), [capability graph](/architecture/capability-graph.md), [adding an app](/workflows/adding-an-app.md)
- Level-2 and level-3 Kustomizations orphan their objects on deletion; the `MirrorPrune` default cascades — [flux topology](/architecture/flux-topology.md)
- `nyx_admins` → `headlamp_admins`, the only cluster-admin grant; one client per consumer, headlamp's trusted by the kube-apiserver — [kanidm IDM layout](/platform/kanidm-idm-layout.md), [identity — kanidm](/platform/identity-kanidm.md)
- `base` is published — [images, CI and dependency updates](/workflows/images-and-ci.md)

## 2026-11-21

- kaniop's upgrade checks are on and Renovate tracks `kanidm/server` again; the image stays pinned in the CR — [identity — kanidm](/platform/identity-kanidm.md)
- `kanidm/server` minors go through `ai-triage` like majors; majors need no dashboard approval — [images, CI and dependency updates](/workflows/images-and-ci.md)

## 2026-11-18

- valheim in the new `apps/games` tier, reached over a UDP splice on the edge that bypasses Traefik; its `config` claim ships without `dataSourceRef` — [networking and ingress](/platform/networking-and-ingress.md), [flux topology](/architecture/flux-topology.md), [backup and restore](/platform/backup-and-restore.md), [the cluster](/platform/cluster-nyx.md)

## 2026-11-16

- attic and the `apps/dev` tier are removed; the Nix cache is harmonia on mother, in nix-config — [nix cache decision](/decisions/nix-cache-not-in-cluster.md), [storage](/platform/storage.md), [flux topology](/architecture/flux-topology.md), [CUE layout](/architecture/cue-layout.md), [backup and restore](/platform/backup-and-restore.md)

## 2026-11-15

- A claim whose `ReplicationDestination` is absent never binds — [backup and restore](/platform/backup-and-restore.md)
- attic is the tailnet-only Nix binary cache on Garage, with its index in an unbacked CNPG cluster, in the new `apps/dev` tier — [storage](/platform/storage.md), [flux topology](/architecture/flux-topology.md), [backup and restore](/platform/backup-and-restore.md)
- `infrastructure/` is for what the cluster runs on; where a new tier is registered — [CUE layout](/architecture/cue-layout.md)
- servarr's kanidm group and clients are kaniop CRs; Sonarr and Radarr sign in natively as one user, prowlarr stays on the plugin — [identity — kanidm](/platform/identity-kanidm.md), [app-template pattern](/architecture/app-template-pattern.md)
- audiobookshelf, jellyfin and komga provision their kanidm groups and clients through kaniop; `#KanidmOAuth2Client` carries what every client shares — [identity — kanidm](/platform/identity-kanidm.md), [capability graph](/architecture/capability-graph.md)
- grafana's kanidm groups and client are kaniop CRs; its client credentials come from the kaniop Secret — [identity — kanidm](/platform/identity-kanidm.md), [capability graph](/architecture/capability-graph.md)
- traefik owns its ServiceMonitor and dashboard again; kube-prometheus-stack must never need `ingress` — [observability](/platform/observability.md), [capability graph](/architecture/capability-graph.md)
- Grafana is its own leaf bundle; kube-prometheus-stack needs no capability, and must never need `kanidm` — [observability](/platform/observability.md), [capability graph](/architecture/capability-graph.md), [identity — kanidm](/platform/identity-kanidm.md)
- The capability graph is a Mermaid flowchart generated from `cue/graph` by a pre-commit hook; edges carry their capability — [capability graph](/architecture/capability-graph.md), [CUE layout](/architecture/cue-layout.md), [formatting and cspell](/workflows/formatting-and-cspell.md)
- gotify maps its client credentials with `secretKeyRef` rather than `envFrom` — [identity — kanidm](/platform/identity-kanidm.md)
- gotify's kanidm groups and client are kaniop CRs; namespaces opt in by label; service accounts stay manual (kaniop#1127) — [identity — kanidm](/platform/identity-kanidm.md), [kanidm IDM layout](/platform/kanidm-idm-layout.md), [capability graph](/architecture/capability-graph.md)
- kaniop's admin Secret goes stale when pod 0 is restored — [identity — kanidm](/platform/identity-kanidm.md)

## 2026-11-14

- Grafana maps `grafana_users` to Editor; `grafana_editors` is gone — [kanidm IDM layout](/platform/kanidm-idm-layout.md)
- kanidm groups, clients and service accounts as they exist in the database; servarr shares `servarr_admins`; grafana and komga files gain their live-only settings — [kanidm IDM layout](/platform/kanidm-idm-layout.md), [identity — kanidm](/platform/identity-kanidm.md)
- kanidm pods spread one per node with a PodDisruptionBudget; volumes stay replicated because an empty pod needs a manual refresh — [identity — kanidm](/platform/identity-kanidm.md)
- Traefik pins kanidm clients to one pod by cookie; auth sessions and cookie keys are per pod — [identity — kanidm](/platform/identity-kanidm.md)
- kanidm-cluster runs three replicas with `primaryNode` unset; a diverged pod is recovered by setting it temporarily — [identity — kanidm](/platform/identity-kanidm.md)
- The app-template kanidm and its replication are gone; kaniop's primary semantics and the empty-primary wipe; kanidm's log pipeline claimed through kaniop's managed-by label — [identity — kanidm](/platform/identity-kanidm.md), [observability](/platform/observability.md), [certificates and PKI](/platform/certificates-and-pki.md), [capability graph](/architecture/capability-graph.md)
- kanidm-cluster backs up its primary volume through volsync, source only; kaniop's backup is experimental and `disableUpgradeChecks` does not gate it — [identity — kanidm](/platform/identity-kanidm.md), [backup and restore](/platform/backup-and-restore.md), [capability graph](/architecture/capability-graph.md)
- opencloud reads LDAPS from the kaniop cluster (`kanidm.kanidm-system:3636`); the app-template instance serves no clients — [identity — kanidm](/platform/identity-kanidm.md)
- kustomize-controller strips `kubectl`-set fields from objects it applies — [flux topology](/architecture/flux-topology.md)
- `idm.vonarx.online` served by the kaniop cluster; mutual-pull replication with the app-template instance, which keeps LDAPS — [identity — kanidm](/platform/identity-kanidm.md), [capability graph](/architecture/capability-graph.md)
- kanidm 1.12.0 replication certificates are unusable (kanidm#4709); how kaniop wires an external node — [identity — kanidm](/platform/identity-kanidm.md)

## 2026-11-13

- `kanidm` capability and the kaniop-managed `kanidm-cluster`; kaniop rejects kanidm 1.12 and cannot restore its backups — [identity — kanidm](/platform/identity-kanidm.md), [capability graph](/architecture/capability-graph.md)
- kaniop operator installed as `kanidm-operator` in `kanidm-system`, managing nothing yet — [identity — kanidm](/platform/identity-kanidm.md), [capability graph](/architecture/capability-graph.md)
- jellyseerr has a pipeline: ANSI stripped, winston level promoted — [observability](/platform/observability.md)

## 2026-11-12

- pgadmin and the `utility` tier are gone; CNPG is reached with `kubectl cnpg psql` — [flux topology](/architecture/flux-topology.md), [capability graph](/architecture/capability-graph.md)
- `LokiCanaryDuplicateEntries` reads the canary's metric test; the duplicate counter measures tail reconnect replays — [observability](/platform/observability.md)
- `app` is set at the source for flux, tailscale proxies, volsync movers and redis-operator; longhorn's manager-created pods and k3s addons are escape hatches — [telemetry label convention](/platform/telemetry-labels.md), [observability](/platform/observability.md)
- qbittorrent resolves through kube-dns: gluetun's `DNS_KEEP_NAMESERVER` replaces `ndots:1` — [networking and ingress](/platform/networking-and-ingress.md)
- qbittorrent resolves under ClusterFirst at `ndots:1` with gluetun as a native sidecar; gluetun takes its local resolver from the pod's `resolv.conf` — [networking and ingress](/platform/networking-and-ingress.md)
- Country filtering is wopr's; Traefik loads only the oidc plugin and every public ingress gets `chain-basic`, with no `chain` field — [networking and ingress](/platform/networking-and-ingress.md), [adding an app](/workflows/adding-an-app.md)
- The canary's selector also names a stream label, and its `stream="stdout"` default matched nothing — [observability](/platform/observability.md)
- The Gotify bridge rejects alerts without a `description` annotation — [observability](/platform/observability.md)
- Alloy drops the canary's stderr, which otherwise feeds back into the stream it reads — [observability](/platform/observability.md)
- The canary alone is read from its CRI files, for the `stream` label its default selector needs — [observability](/platform/observability.md), [telemetry label convention](/platform/telemetry-labels.md)
- Alloy's storage path is a hostPath, so file positions survive a restart — [observability](/platform/observability.md)

## 2026-11-10

- The gotify slack webhook plugin is gone, and with it `gomod-cap` and the whole plugin-ABI constraint on the image — [images, CI and dependency updates](/workflows/images-and-ci.md), [development environment](/workflows/dev-environment.md)
- gotify disables a setting with an empty value, not an absent one; an unset `GOTIFY_PLUGINSDIR` crashloops on a read-only root — [observability](/platform/observability.md)
- gotify runs upstream's image; a repo-built image's hand-set `tag` cannot track a versioned upstream payload — [observability](/platform/observability.md), [images, CI and dependency updates](/workflows/images-and-ci.md)
- Jellyfin's SSO comes from the fork that kept 9p4's plugin GUID, not from the newer oidc plugin — [jellyfin's SSO plugin](/decisions/jellyfin-sso-plugin.md)
- `PluginRepositories` lives in `system.xml`, a dashboard save rewrites the file from memory, and a plugin upgrade stages a second directory until restart — [jellyfin's config](/workflows/jellyfin-config.md)
- Clients grant the legacy `groups` scope, so consumer role lists carry the SPN suffix; `groups_name` drops it — [identity — kanidm](/platform/identity-kanidm.md)
- Per-library `options.xml`: `ImageFetchers`/`MetadataFetchers` are the enabled sets, the `*Order` lists only rank them — [jellyfin's config](/workflows/jellyfin-config.md)

## 2026-11-09

- Loki and Alloy are scraped; loki's `monitoring` carries the mixin, and its `rules` are a dependency of `LokiRequestLatency` rather than of the dashboards — [observability](/platform/observability.md)
- loki-canary writes to stdout so Alloy is inside the loop it measures, which makes its stream the one place `pod` stays indexed — [observability](/platform/observability.md), [telemetry label convention](/platform/telemetry-labels.md)
- Nothing upstream alerts on the canary; `loki_canary_duplicate_entries_total` is the tell for the clustering-ring failure — [observability](/platform/observability.md)
- Renovate majors labelled `ai-triage`, a queue a review-only Claude triage workflow drains — [images, CI and dependency updates](/workflows/images-and-ci.md)

## 2026-11-08

- Recyclarr: env-var indirection for base_url and api_key, implicit secret resolution, and the unmanageable profile language — [recyclarr](/workflows/recyclarr.md)
- `alwaysAppendIdentifierToResourceName` makes a Service `<release>-<controller key>`, so recyclarr's sibling URLs needed the suffix — [app-template pattern](/architecture/app-template-pattern.md)
- A `ttlSecondsAfterFinished` under 15m deletes the Job before `KubeJobFailed` can fire — [observability](/platform/observability.md)
- jellyseerr runs upstream's renamed seerr image but keeps every old name; the image's `npm start` forwards SIGTERM, so upstream's `init: true` advice needs no Kubernetes answer — [jellyseerr is now seerr](/decisions/jellyseerr-is-now-seerr.md)
- The servarr *arr releases set `upgradeRetries: 0` and a 20m timeout: a rollback cannot undo a Postgres schema migration, and helm must not judge a still-migrating pod — [helm remediation policy](/decisions/helm-remediation-policy.md)

## 2026-11-06

- Traefik's dashboard is upstream's contrib JSON, vendored beside its monitor; its SLO panels pin the `0.3` and `1.2` buckets — [observability](/platform/observability.md)
- Traefik's RED metrics are scraped; the `traefik-observability-config` bundle holds the monitor and renames the exposed `service` label to `backend` — [observability](/platform/observability.md)
- A bundle at or below L2 cannot own a ServiceMonitor; `kube-prometheus-stack → traefik` is the second live near-miss, and counts are 30/33 over seven levels — [capability graph](/architecture/capability-graph.md)
- wopr's node-exporter is scraped by the fleet's only `ScrapeConfig`, under `job="node-exporter"`, and Prometheus is pinned to a tunnel-terminating node for it — [observability](/platform/observability.md)
- An out-of-cluster static target carries none of the five required metric labels but `job` and `instance` — [telemetry label convention](/platform/telemetry-labels.md)

## 2026-11-04

- openaudible is retired; counts are 29/32 over seven levels and no selkies image is left in the fleet — [capability graph](/architecture/capability-graph.md)

## 2026-11-03

- The cluster is behind CGNAT; public traffic arrives over a WireGuard tunnel from an edge VPS and lands on NodePort 30443 — [networking and ingress](/platform/networking-and-ingress.md)
- A wrong `proxyProtocol.trustedIPs` makes `country-whitelist` fail open, because geoblock reads the hub's address as a local request — [networking and ingress](/platform/networking-and-ingress.md)
- MetalLB and both `load-balancer*` capabilities are gone; no `LoadBalancer` service is left in the fleet — [capability graph](/architecture/capability-graph.md)
- blocky is retired; the cluster serves no LAN DNS and gotify is the only Postgres cluster with no off-cluster copy — [backup and restore](/platform/backup-and-restore.md)
- `ingress-spoke` is the second repo-consumed node label, placing the Traefik DaemonSet on the tunnel-terminating nodes — [the nyx cluster](/platform/cluster-nyx.md)
- Counts are 30/33 over seven levels; `longhorn` and `pgadmin` are roots and `traefik` stays at L2 on `cert-manager → certs-config` — [capability graph](/architecture/capability-graph.md)
- Six operational ingresses move to the tailnet; the `tls` block names no Secret but is mandatory, because a rule host unequal to the full MagicDNS name is dropped — [networking and ingress](/platform/networking-and-ingress.md)
- `chain-network-internal-whitelist` and `network-internal-whitelist` are gone; everything Traefik serves is now public — [networking and ingress](/platform/networking-and-ingress.md)
- `#TailnetIngress` and the `tailnet` switch on `#Release`, which collapses the middleware fields to sentinels — [CUE layout](/architecture/cue-layout.md)
- Each tailnet ingress is a Tailscale Service whose advertisement needs `autoApprovers.services`, or it waits on manual approval — [networking and ingress](/platform/networking-and-ingress.md)
- `longhorn → traefik` is retired and the `ingress` fan-in drops to 10 — [capability graph](/architecture/capability-graph.md)
- Adding an app now starts by choosing an ingress path — [adding an app](/workflows/adding-an-app.md)
- Prometheus and Alertmanager are on the tailnet; the bundle keeps its middleware set for grafana — [observability](/platform/observability.md)
- A `tailscale` capability and the `tailscale-config` bundle; the counts are 33/41 and `ProxyGroup` becomes the second CR kstatus may not read, this time under a `wait` — [capability graph](/architecture/capability-graph.md)
- Tailnet ingress bypasses the middleware chains, and spreading the ProxyGroup is a `ProxyClass` concern because the operator supplies none — [networking and ingress](/platform/networking-and-ingress.md)
- The proxies run in the operator's own namespace, from a fieldRef with no separate knob, which is why it is named `tailscale` — [networking and ingress](/platform/networking-and-ingress.md)
- The MetalLB pool and its two pinned addresses are in `192.168.1.128/25`; the `/23` whitelist already spanned both — [networking and ingress](/platform/networking-and-ingress.md)

## 2026-11-02

- Three reclaim RecurringJobs, one per mechanism: the clone snapshot Longhorn never reaps, the removed snapshot stuck as volume-head's parent, and untrimmed slack — plus `actualSize` vs kubelet `usedBytes` as the measurement, and orphans needing a manual delete — [storage](/platform/storage.md)

## 2026-10-28

- App-level log configuration comes before an Alloy pipeline; garage's JSON mode and its two `RUST_LOG` directives — [observability](/platform/observability.md)
- Pipelines promote `level` only, bar two fields with a named consumer; the request-field extraction dropped fleet-wide — [observability](/platform/observability.md)
- Structured metadata gets an admission test; `container_runtime` named as the second constant the anchor rules out — [telemetry labels](/platform/telemetry-labels.md)
- The index is cut to the convention's five: `pod` and `node` demoted in `loki.process.common`, `instance` dropped, `container_runtime` no longer derived — [observability](/platform/observability.md)

## 2026-10-27

- opencloud revisions are unbounded and `revisions purge` is how they are reclaimed; the fractional-seconds blind spot — [reclaiming revisions](/workflows/opencloud-revisions.md)
- nextcloud retired; the cloud tier is opencloud alone, which already served both its hosts — [capability graph](/architecture/capability-graph.md)
- Garage's only cloud consumer is opencloud — [storage](/platform/storage.md)
- blocky and gotify are the two Postgres clusters with no off-cluster copy — [backup and restore](/platform/backup-and-restore.md)
- Ten workloads ship a `kanidm-oidc.txt` — [identity](/platform/identity-kanidm.md)
- kube-prometheus-stack is now the two-ingress case `#IngressAnnotations` exists for — [CUE layout](/architecture/cue-layout.md)
- The `user_oidc` claim-pairing citation dropped with its client — [claim mapping](/reference/oidc-claim-mapping.md)

## 2026-10-25

- Eleven providers gate on readiness via `wait`; `healthChecks` dropped fleet-wide and the per-bundle timeout that replaces the flat one — [capability graph](/architecture/capability-graph.md)
- Upgrade rollback-and-retry, no install remediation, and why longhorn is exempt — [decision](/decisions/helm-remediation-policy.md)
- `certs-config` waits on its whole chain; the trust Bundles are deliberately ungated; `cloudflare-staging` removed — [certificates](/platform/certificates-and-pki.md)
- Destinations ship disabled, and the install timeout a restore bootstrap needs — [backup and restore](/platform/backup-and-restore.md)
- Level-3 ordering derived from a closed capability enum; the graph, its chains and its cycle hazards — [capability graph](/architecture/capability-graph.md)
- Tiers are packaging boundaries only; level-2 dependsOn removed and the ordering sections moved out — [flux topology](/architecture/flux-topology.md)
- Claims that a whole tier waits on something corrected to the capability chain that actually does — [certificates](/platform/certificates-and-pki.md), [storage](/platform/storage.md), [networking](/platform/networking-and-ingress.md), [adding an app](/workflows/adding-an-app.md)
- A selected ServiceMonitor can still 401; the scrape class that carries the token and why the endpoint cannot — [observability](/platform/observability.md)
- Capability-gated chart templates render only on upgrade, and the explicit `target` a post-renderer then needs — [flux topology](/architecture/flux-topology.md)
- `moverTolerations` exists as of volsync 0.17.0; the mover scheduling gap moved to `#VolsyncRestic` — [backup and restore](/platform/backup-and-restore.md)

## 2026-10-17

- Prometheus metric labels: job/instance, operator-derived target labels, `honor_labels` collisions and cardinality — [reference](/reference/prometheus-metric-labels.md)
- Loki stream labels, the `limits_config` ceilings, and which Alloy construct sets each kind — [reference](/reference/loki-stream-labels.md)
- Target label set for logs and metrics, `cluster` as the selector anchor, and `job` ruled out as a cross-signal key — [telemetry label convention](/platform/telemetry-labels.md)

## 2026-10-18

- `discover_service_name` narrowed to `app`, so `unknown_service` is the conformance signal, and a fallback may not invent a plausible name — [telemetry label convention](/platform/telemetry-labels.md)
- The operator's target labels split universal from pod-only — [telemetry label convention](/platform/telemetry-labels.md)
- A cross-signal dashboard belongs with Grafana, not with either store — [observability](/platform/observability.md)

## 2026-10-05

- opencloud is one Go process for all services, pprof is off, and a bleve merge that OOMs retries forever — [diagnosing opencloud's memory](/workflows/opencloud-memory.md)
- The bleve index, not the decomposedfs metadata, is the data volume's largest tenant — [storage](/platform/storage.md)

## 2026-10-02

- Jellyfin's config stays in its volume rather than being extracted into `files/` and overlaid back — [decision](/decisions/jellyfin-config-not-declared.md)
- Where Jellyfin keeps its settings, how to read them, and what a direct file edit bypasses — [jellyfin's config](/workflows/jellyfin-config.md)
- Jellyfin's transcode and cache scratch moved out of the backed-up volume, and what actually bounds it — [jellyfin's config](/workflows/jellyfin-config.md), [storage](/platform/storage.md)
- Jellyfin's metrics endpoint measured and rejected; a `/metrics` endpoint is not on its own a reason to scrape — [decision](/decisions/jellyfin-metrics-not-scraped.md), [observability](/platform/observability.md)
- Denying one path takes `replacePathRegex`, because a middleware is scoped to a router — [networking and ingress](/platform/networking-and-ingress.md)
- A `rawResource`'s name comes from its key and the release, so a `metadata.name` in the manifest is overridden — [app-template pattern](/architecture/app-template-pattern.md)
- The chart's `*SelectorNilUsesHelmValues` defaults silently excluded every ServiceMonitor outside the chart — [observability](/platform/observability.md)
- `globalMounts` is the single-container idiom; `advancedMounts` is for multi-container releases — [app-template pattern](/architecture/app-template-pattern.md)
- MetalLB's second pinned address is blocky's, jellyfin's autodiscovery service having gone — [networking and ingress](/platform/networking-and-ingress.md)

## 2026-09-27

- gluetun answers NOERROR/0 instead of NXDOMAIN, halting musl's search walk on the inherited tailnet suffix; curl and nslookup both hide it — [networking and ingress](/platform/networking-and-ingress.md)
- opencloud's data volume doubles as the tus staging area, so it is sized for the largest single upload and leaks a failed one — [storage](/platform/storage.md)
- opencloud's chart is an OCI `#HelmRepo` from the community fork, not a `#GitRepo` pinned by commit — [app-template pattern](/architecture/app-template-pattern.md)
- `#GitRepo`'s three users are no longer all charts — [CUE layout](/architecture/cue-layout.md)
- A foreign chart's own `image.tag` default is invisible to renovate — [images, CI and dependency updates](/workflows/images-and-ci.md)

## 2026-09-16

- The device plugin's node election is a label the chart's affinity names, not feature discovery — [the nyx cluster](/platform/cluster-nyx.md)
- `events.alloy` maps the cluster event's own `type` to a level and drops the three Flux steady-state reasons — [observability](/platform/observability.md)
- `#Release.crds` drops off the six releases whose charts have no Helm `crds/` directory — [CUE layout](/architecture/cue-layout.md)

## 2026-09-11

- The CA certs pin `rotationPolicy: Never`; cert-manager ≥ 1.18's `Always` default would orphan old-key leaves the moment a CA renews — [certificates and PKI](/platform/certificates-and-pki.md)
- stakater's reloader joins the controllers tier to roll kanidm on cert renewal; subPath mounts never update in place — [certificates and PKI](/platform/certificates-and-pki.md)
- loki's chart repointed to the grafana-community OSS lineage; grafana.github.io's loki is GEL-only from 7.x — [observability](/platform/observability.md)
- opencloud moves user state to kanidm over read-only LDAPS; client id corrected to `openclouddesktop` — [kanidm](/platform/identity-kanidm.md)
- `#Release` gains a `postRenderers` passthrough — [CUE layout](/architecture/cue-layout.md)
- OpenCloud runs one kanidm client for all four of its apps, steered onto it by webfinger — [kanidm](/platform/identity-kanidm.md)
- `groups_names` is not a kanidm scope, and a scope map grants a near-miss silently — [kanidm OIDC clients and claims](/reference/oidc-claim-mapping.md)
- opencloud's chart mounts a `proxy-config` ConfigMap it never emits, so the bundle ships an empty one to unblock the pod — [app-template pattern](/architecture/app-template-pattern.md)
- `#GitRepo` gains `commit`, the only pin available for a chart repository that publishes no tags — [app-template pattern](/architecture/app-template-pattern.md)
- `#IngressAnnotations` loses its `preset` flag: no chart in the fleet writes the tls and entrypoint annotations itself — [CUE layout](/architecture/cue-layout.md)
- kanidm folds an OAuth2 `client_id` on both the create and the token path, so a vendor's mixed-case ID is registrable — [kanidm OIDC clients and claims](/reference/oidc-claim-mapping.md)
- opencloud is the first public OAuth2 client, the first with several clients per workload, and the first authorised by a claim map — [kanidm](/platform/identity-kanidm.md)
- `decomposeds3` splits a file between Garage and the data volume, so neither half restores alone — [storage](/platform/storage.md)
- jellyfin's Serilog output gets a log pipeline — [observability](/platform/observability.md)

## 2026-09-10

- A `reference/` tree holds upstream behaviour read off pinned source, and makes `sources` mandatory for what lands there — [reference](/reference/index.md)
- kanidm's scope-to-claim mapping is documented from source; `legalname` reaches no claim and claim maps are group-keyed — [kanidm OIDC claim mapping](/reference/oidc-claim-mapping.md)
- The loki gateway is quietened at the chart and classified by Loki itself, so it needs no pipeline — [observability](/platform/observability.md)
- gotify parses as zerolog console; its own `/health` suppression is loopback-only, so the probes always logged — [observability](/platform/observability.md)
- klog is parsed by format rather than by claim label, so one pipeline covers every k8s controller — [observability](/platform/observability.md)
- kanidm's lines fold into one record per kopid, so its detected_level is the worst level in a request — [observability](/platform/observability.md)
- Migrating a workload onto a pipeline double-ships once; the newline strip defeats Loki's duplicate drop — [observability](/platform/observability.md)
- kanidm and audiobookshelf move to their own pipelines, emptying the base config of app-specific stages — [observability](/platform/observability.md)
- A parsed `level` must be lowercased before it becomes structured metadata; detected_level copies its case and the dashboard's matcher is case-sensitive — [observability](/platform/observability.md)
- RE2's `$` does not match before a trailing newline, so every `stage.regex` in the fleet had silently never matched — [observability](/platform/observability.md)
- `alloy fmt -w` joins pre-commit, so .alloy formatting is canonical rather than hand-matched — [observability](/platform/observability.md)
- The claim label's fail-closed behaviour is accepted rather than inverted; the cost is permanent, the exposure only edit-sized — [observability](/platform/observability.md)
- Alloy loads a directory as one graph, so a workload's log pipeline ships in its own package and a sidecar collects it — [observability](/platform/observability.md)
- `#AlloyPipeline` emits the claim label and the pipeline ConfigMap together, keying both off the app name — [CUE layout](/architecture/cue-layout.md)
- Alloy's clustering ring is switched on; without it every DaemonSet replica tailed every pod and Loki's duplicate-drop hid the 4× push — [observability](/platform/observability.md)
- The kanidm logs dashboard is retired for a fleet-wide one under loki, filtered by namespace and level — [observability](/platform/observability.md)
- Alloy's `stage.regex` captures reach no labels stage, so `detected_level` is the only log level — and the label API cannot enumerate it — [observability](/platform/observability.md)
- An unstaged new file is invisible to `nix build` but not to `cue cmd`, so a fresh `files/` entry fails as a missing `@embed` — [CUE layout](/architecture/cue-layout.md)
- Grafana's Loki datasource moves to `loki-gateway`; a `loki-read` URL 404s the ruler the alerting page reads — [observability](/platform/observability.md)
- `NodeMemoryHighUtilization` is replaced locally: `MemAvailable` omits the ZFS ARC, so the stock rule reads 95% on an 11%-used `mother` — [observability](/platform/observability.md)
- The mixin dashboards keep reading `MemAvailable` and disagreeing with the alert; the divergence is accepted rather than fixed — [observability](/platform/observability.md)
- Naming `route.routes` replaces the chart's default list, taking the Watchdog null route with it — [observability](/platform/observability.md)

## 2026-09-09

- Renovate holds metallb at `>0.16.1` until the merged upstream ServiceL2Status fix ships — [networking and ingress](/platform/networking-and-ingress.md)
- node-exporter and kube-proxy are scraped over the host network, so a firewall rule blinds whole nodes while their pods stay `Ready` — [observability](/platform/observability.md)
- No node's clock is disciplined; `NodeClockNotSynchronising` is fleet-wide, not a `kipp` fault — [observability](/platform/observability.md)
- kube-proxy is scraped through hand-built Endpoints; k3s leaves no pod for the chart to select — [observability](/platform/observability.md)
- Grafana's Alertmanager datasource has no backend, so a server-side health check always 500s — [observability](/platform/observability.md)
- MetalLB's `servicel2status` controller loops permanently and drives the API error-budget burn — [networking and ingress](/platform/networking-and-ingress.md)
- Alloy runs two sources into one writer, and the pod branch carries per-app drop and regex stages — [observability](/platform/observability.md)
- Grafana has no persistence: a UI-authored dashboard is a scratch buffer and the MCP service account dies with the pod — [observability](/platform/observability.md)
- `mcp-grafana` joins the dev shell, which parses a gitignored `.env` as data — [dev environment](/workflows/dev-environment.md)
- The gotify receiver's URL carries a `?token=`, so it lives in a mounted SOPS Secret read via `url_file` — [observability](/platform/observability.md)
- The bridge's `GOTIFY_TOKEN` is mandatory at startup but unread once receivers carry their own token — [observability](/platform/observability.md)
- Gotify authenticates against kanidm natively; local auth stays on as break-glass — [observability](/platform/observability.md)
- v3 list env vars are bare CSV, so the v2 `[a,b]` form silently became one bracketed element — [observability](/platform/observability.md)
- kanidm matches a custom-scheme redirect as an opaque origin, on confidential clients too — [identity — kanidm](/platform/identity-kanidm.md)
- A hostPath or root container needs `enforce: privileged` on its namespace; the fleet's labels answer to Talos and are not cargo cult — [the nyx cluster](/platform/cluster-nyx.md)
- jellyfin reads `chronos/media-data` through `#MediaDataHost`, a hostPath, instead of looping back through `mother`'s own nfsd — [storage](/platform/storage.md)
- `safeNaming` is on: kubernetesCRD-generated names join with `_`, and the chart emits the flag only when true — [networking and ingress](/platform/networking-and-ingress.md)
- The startup error burst and the encoded-characters warning are both noise that no configuration removes — [networking and ingress](/platform/networking-and-ingress.md)
- kanidm's ServersTransport moved off the deprecated `rootCAsSecrets` to `rootCAs` — [identity — kanidm](/platform/identity-kanidm.md)
- A plugin Middleware is keyed by the static registration name, not the module path; a mismatch 404s silently — [networking and ingress](/platform/networking-and-ingress.md)
- The traefik chart's values schema is closed, so a key a chart major renamed away fails the release — [networking and ingress](/platform/networking-and-ingress.md)
- Selkies images need `MAX_RES`; Xvfb's shm framebuffer leaks into the pod-scoped IPC namespace across restarts — [app-template pattern](/architecture/app-template-pattern.md)
- nextcloud is a Garage consumer; S3 is its primary object store, so its Longhorn volume holds only the server tree — [storage](/platform/storage.md)
- Loki's volumes join `longhorn-local-strict`, and scheduling counts reserved size against a whole-disk ceiling — [storage](/platform/storage.md)
- GPU injection moved to the `nvidia-cdi` handler; the annotation path and the phantom GPU taint recorded — [the nyx cluster](/platform/cluster-nyx.md)
- `generic-device-plugin` advertises `devic.es/tun`, not the `squat.ai` name upstream renamed away from — [the nyx cluster](/platform/cluster-nyx.md)
- An automerged digest bump on a `latest` pin is an unreviewed upstream change — [images, CI and dependency updates](/workflows/images-and-ci.md)
- Restores rotate `_archiveTo` into `_recoverFrom`; the recovery bootstrap needs its own archive destination empty — [backup and restore](/platform/backup-and-restore.md)
- Only servarr backs Postgres up; blocky, gotify and nextcloud have no off-cluster copy — [backup and restore](/platform/backup-and-restore.md)
- A `ScheduledBackup` can fail for months while the `Cluster` stays `Ready` — [backup and restore](/platform/backup-and-restore.md)
- The cluster networks are k3s's `10.42`/`10.43`, and the Talos-era kubeadm defaults had survived in five places — [networking and ingress](/platform/networking-and-ingress.md)
- `bootstrap.sh` is a working procedure again, with the version literal and the re-run caveat that matter — [Flux topology](/architecture/flux-topology.md)
- The snapshot-CRD edge, the discovery cache that outlives it, and the critical path a cold bootstrap walks — [Flux topology](/architecture/flux-topology.md)
- The apex and wildcard ACME challenges share one TXT name and are validated in sequence — [certificates and PKI](/platform/certificates-and-pki.md)
- What `dependsOn` does not guarantee, the undeclared CRD edges a cold bootstrap trips, and the retry cadence — [Flux topology](/architecture/flux-topology.md)
- The cosign identity regex needs GitHub's owner casing, unlike the GHCR path beside it — [Flux topology](/architecture/flux-topology.md)
- The GPU reaches pods via CDI; the `nvidia` RuntimeClass is k3s's and the handler does not exist — [the nyx cluster](/platform/cluster-nyx.md)
- Media NFS export is `/chronos/media-data`; the `/mnt` prefix was a TrueNAS altroot artefact — [storage](/platform/storage.md)
- Every replication destination is enabled for the bootstrap restore, and what leaving one enabled actually costs — [backup and restore](/platform/backup-and-restore.md)

## 2026-09-08

- Renovate's flux manager is enabled and owns `gotk-components.yaml`, which `generate.sh` also reads — [images, CI and dependency updates](/workflows/images-and-ci.md)
- `flux bootstrap` and renovate both write `gotk-components.yaml`; `--version` is what keeps them from fighting — [Flux topology](/architecture/flux-topology.md)
- Prettier excludes `clusters/nyx/flux` so flux's own manifests survive a bump intact — [formatting and cspell](/workflows/formatting-and-cspell.md)
- Node inventory is four k3s nodes (`tars`, `kipp`, `case`, `mother`); the capacity and performance labels are gone — [the nyx cluster](/platform/cluster-nyx.md)
- `mother` is reserved with `vonarx.online/reserved=storage:NoSchedule`, retiring the `weak-node` taint — [the nyx cluster](/platform/cluster-nyx.md)
- `#Reserved` and `#MediaData` keep the taint and the NFS address out of the workload packages — [CUE layout](/architecture/cue-layout.md)
- Media NFS moved to `mother` at `192.168.0.24`; only jellyfin still reads the `nfs-host` preference — [storage](/platform/storage.md)
- volsync exposes no mover toleration, which a reserved node makes load-bearing — [backup and restore](/platform/backup-and-restore.md)
- `abiotic-factor-server` and `steamcmd` retired, taking the flake's only unfree allowance with them — [images, CI and dependency updates](/workflows/images-and-ci.md)
- Machine configuration moved to `nix-config`; the cluster concept keeps only the node facts the manifests schedule against — [the nyx cluster](/platform/cluster-nyx.md)
- `clusters/nyx/` is the Flux entry point and nothing else — [repo layout](/architecture/repo-layout.md)
- The dev shell drops `talosctl` and `talhelper`; the flake has no third-party inputs left — [development environment](/workflows/dev-environment.md)
- The whole-file SOPS rule has no users left — [secrets and SOPS](/workflows/secrets-sops.md)
- Renovate reads only `*.cue`; the YAML, `Dockerfile` and `pre-commit` managers are gone — [images, CI and dependency updates](/workflows/images-and-ci.md)
- The image manager cannot tell the probe fixture from a dependency, so `cue/probe/` is excluded by path — [images, CI and dependency updates](/workflows/images-and-ci.md)
- `checks.cueVet` vets the CUE module, so `nix flake check` covers the house rules — [development environment](/workflows/dev-environment.md)
- The house-style and Flux API-surface checks are CUE under `probe/`; `verify.sh` and the `backupSecrets` export it read are gone — [CUE layout](/architecture/cue-layout.md)
- Nothing checks that a backup's credential file holds the Secret it names — [backup and restore](/platform/backup-and-restore.md)
- CI publishes and cosign-signs one OCI artifact per tier, gated on a hash of the rendered tree — [images, CI and dependency updates](/workflows/images-and-ci.md)
- A tier's derivation sees only `schema/` and its own directory, and `$out` is the artifact root — [CUE layout](/architecture/cue-layout.md)
- `devShells.ci` gains `fluxcd` and has a second consumer — [development environment](/workflows/dev-environment.md)
- Level 2 verifies each artifact against the publishing workflow's keyless cosign identity on `main` — [Flux topology](/architecture/flux-topology.md)

## 2026-09-07

- kustomize deleted; the CUE module is the tree, under `cue/` — [repo layout](/architecture/repo-layout.md)
- `verify.sh` checks that a backup's credential Secret is in the file the backup names — [CUE layout](/architecture/cue-layout.md)
- A stable ConfigMap or Secret name means a content edit rolls nothing — [CUE layout](/architecture/cue-layout.md)
- Level 2 reads a per-tier OCI artifact, which nothing publishes yet — [Flux topology](/architecture/flux-topology.md)
- The `components/` concept retired with the tree it described — [CUE layout](/architecture/cue-layout.md)
- One secret shape, and the package shape that replaces the overlay directory — [app-template pattern](/architecture/app-template-pattern.md)
- Renovate reads `.cue` through regex managers; the stock flux ones are off — [images, CI and dependency updates](/workflows/images-and-ci.md)
- The onboarding sequence is CUE, not kustomize — [adding an app](/workflows/adding-an-app.md)
- Only talhelper still uses the whole-file SOPS rule — [secrets and SOPS](/workflows/secrets-sops.md)
- `cue/` splits into three commit scopes — [commit conventions](/workflows/commit-conventions.md)
- No CUE release takes its values from a Secret; `spec.valuesFrom` leaks the payload into the render — [CUE layout](/architecture/cue-layout.md)
- The volsync credential Secret is an input of `#VolsyncRestic`, and `#Bundle.secretFiles` derives from it — [CUE layout](/architecture/cue-layout.md)
- Nothing in the kustomize tree binds a backup to the Secret it needs — [backup and restore](/platform/backup-and-restore.md)
- Every registered configuration drift corrected in CUE; the register is retired — [CUE layout](/architecture/cue-layout.md)
- `metallb.io` is the annotation domain; `metallb.universe.tf` is deprecated upstream — [networking and ingress](/platform/networking-and-ingress.md)
- `dataSourceRef` is immutable, so every backed-up volume declares one up front — [backup and restore](/platform/backup-and-restore.md)
- A sops MAC spans every document in a multi-document file — [secrets and SOPS](/workflows/secrets-sops.md)
- A green gate means every disagreement is allowlisted, not that the trees agree — [decision](/decisions/replace-kustomize-with-cue.md)
- `cue` single-sourced from the dev shell, so nothing evaluates the tree with a second version — [development environment](/workflows/dev-environment.md)

## 2026-09-06

- The whole fleet renders to a deployable tree with `cue cmd`, no shell step — [CUE layout](/architecture/cue-layout.md)
- Level-3 Kustomizations modelled as `#Tier.sync`, which retires `common-sync-patch` — [CUE layout](/architecture/cue-layout.md)
- A generated `kustomization.yaml` walks subdirectories, so sync manifests need their own — [Flux topology](/architecture/flux-topology.md)
- The four `infrastructure/nyx/config` cluster singletons ported behind a new `#ConfigBundle` — [CUE layout](/architecture/cue-layout.md)
- A SOPS filename and its encrypted body can disagree indefinitely, and re-encrypting is what breaks it — [secrets and SOPS](/workflows/secrets-sops.md)
- All 16 `infrastructure/base` workloads ported; `#NamespaceCert`, `#HardenedPrivileged`, the `crds` preset and git tags added — [CUE layout](/architecture/cue-layout.md)
- barman-cloud installs from its own chart instead of a kustomize remote resource — [backup and restore](/platform/backup-and-restore.md)
- `#NamespaceCert` retires the `namespace-cert` component pair and its kustomize#5953 workaround — [CUE layout](/architecture/cue-layout.md)
- cspell's secret ignore widened to `*secret.yaml`, which the migrated filenames need — [formatting and cspell](/workflows/formatting-and-cspell.md)
- `#Release` split from `#AppRelease`, and `#Bundle` parameterized on middlewares, repositories and namespace labels — [CUE layout](/architecture/cue-layout.md)
- Two more CUE mechanics that decide the layout: bracket selectors and reference resolution — [CUE layout](/architecture/cue-layout.md)
- `#ConfigMapFiles` supersedes the per-app `nameReference` hack — [CUE layout](/architecture/cue-layout.md)
- sops's YAML indent pinned to 2, which its default of 4 was breaking — [secrets and SOPS](/workflows/secrets-sops.md)
- The CUE tree reads nothing outside itself, so every whole-file secret must convert — [CUE layout](/architecture/cue-layout.md)
- Whole-file secrets are on their way out with kustomize — [secrets and SOPS](/workflows/secrets-sops.md)
- Target CUE tree: a package per workload, a collector per tier, no `components/` successor — [CUE layout](/architecture/cue-layout.md)
- `cspell-dicts` is an out-of-tree checkout rather than a submodule, and `nil` left the hook suite — [formatting and cspell](/workflows/formatting-and-cspell.md)
- Fidelity is machine-checked by `gate.sh` across every resource, not sampled — [decision](/decisions/replace-kustomize-with-cue.md)

## 2026-09-05

- conform's conventional-commit policy and the tree-shaped scope allowlist — [commit conventions](/workflows/commit-conventions.md)
- cspell hook dropped from the suite, cue-fmt and conform added — [formatting and cspell](/workflows/formatting-and-cspell.md)
- Replace kustomize with CUE, with delivery and secret handling — [decision](/decisions/replace-kustomize-with-cue.md)
- Why the generated Secret's hash suffix matters, not just that it propagates — [app-template pattern](/architecture/app-template-pattern.md)
- `experiments/` added to the tree listing — [repo layout](/architecture/repo-layout.md)
- Initial bundle: repo layout, Flux topology, kustomize components, app-template pattern — [architecture](/architecture/index.md)
- Initial bundle: Talos cluster, networking, PKI, identity, storage, backup, observability — [platform](/platform/index.md)
- Initial bundle: adding an app, dev environment, secrets, formatting, images and CI — [workflows](/workflows/index.md)
