---
type: Playbook
title: Backup and restore
description: The two independent backup systems — volsync/restic for PVCs and CNPG/barman-cloud for Postgres — and the manual steps each restore requires.
tags: [volsync, restic, cnpg, barman, backup, disaster-recovery]
status: stable
<<<<<<< Updated upstream
generated: { by: claude-code/opus-5, at: 2026-12-10T10:30:00Z }
=======
generated: { by: claude-code/opus-5-5, at: 2026-12-09T10:00:00Z }
>>>>>>> Stashed changes
---

Both systems push off-cluster to third-party S3. Nothing is backed up into [Garage](/platform/storage.md).

# volsync + restic (PVC data)

A backed-up app declares a `#VolsyncRestic`, which emits two objects into the release's `rawResources` under the names `source-<volume>` / `dest-<volume>`:

|               | `source-<vol>`                                | `dest-<vol>`             |
| ------------- | --------------------------------------------- | ------------------------ |
| Kind          | `ReplicationSource`                           | `ReplicationDestination` |
| `enabled`     | `true`                                        | **`false`**              |
| Trigger       | `schedule: "@daily"`                          | `manual: restore-once`   |
| `copyMethod`  | `Clone`                                       | `Snapshot`               |
| Storage class | `longhorn-local-lax` (cache on `longhorn`)    | `longhorn`               |
| Retention     | 7 daily / 4 weekly, prune every 7d            | —                        |
| Cache         | `cacheCapacity`, 1Gi unless the app raises it | —                        |

The PVC references the destination through `dataSourceRef`, and the mover runs under the app's own uid/gid so restored files keep their ownership.

**Restore is deliberately two-step and manual.** The destination normally ships disabled, so a reconcile never restores by itself. To recover: set `dest-<vol>.enabled: true`, let the destination populate a snapshot, then let the PVC bind from it. Leaving it enabled afterwards is the failure mode to watch for — the manual trigger fires once, but a PVC recreated later restores from that stale snapshot instead of starting empty.

`#VolsyncRestic` ships every destination `enabled: false`, so none render and the cluster has no `ReplicationDestination`s at all. A restore bootstrap flips them, and that is the one case where an install takes a long time: the PVC populates from the snapshot inside the Helm install, which is why `#Release.installTimeout` is 60m while the ordinary timeout is 10m.

That generous install timeout is not merely cautious. `upgradeRetries` does not apply to an install, and install remediation is left off deliberately — there it is an _uninstall_, and gotify's Postgres `Cluster` is Helm-managed with no `resource-policy`, so one would garbage-collect its instance PVCs through the Cluster's `ownerReference`. That database has no off-cluster copy. An install that overruns its timeout therefore just sits failed until the spec changes or someone forces a reconcile, which is the safe direction to fail in.

`dataSourceRef` is immutable once the PVC exists, so a volume that ships without one can never gain it by reconcile — the PVC has to be recreated. Every app-template volume therefore declares it up front, whether or not a restore is ever wanted. The converse bites a new app: the claim binds only through its destination, so one created while `dest-<vol>` is absent sits `Pending` indefinitely on `VolSyncPopulatorReplicationDestinationMissing`, with nothing to populate it from. The exceptions are [kanidm-cluster](/platform/identity-kanidm.md), whose claim template belongs to an operator: it ships the source alone, naming the operator's claim through `pvc`; and valheim, a new app whose `config` claim ships without the reference so it can bind at all — a restore there recreates the claim with it.

Repository credentials (`RESTIC_REPOSITORY`, `RESTIC_PASSWORD`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`) live in a per-app, per-volume Secret named `<app>-restic-<vol>`, which [`#VolsyncRestic`](/workflows/secrets.md) declares itself, so a backup and the credential it cannot run without are declared together. A Secret `secrets-apply` has not applied surfaces only on the first scheduled run.

## Reaching a repository

`restic-nyx <app> <repository-path> [restic args…]` (dev shell) runs restic against `k8s-pvc-backup/<repository-path>` — `<app>/<vol>` unless `repositoryPath` overrides it — with the S3 credentials from `s3-backup` and the password from `restic-<app>`, read through `RESTIC_PASSWORD_COMMAND`. Without restic arguments it opens a shell with that environment. It needs only the vault, not the cluster.

A repository opens with any of its keys, so its password rotates without a gap, and the vault holds one that opens it throughout:

1. `restic-nyx <app> <path> key add` — opens with the vault's password and prompts for the new one.
2. Save the new password to `restic-<app>`, then `secrets-apply`.
3. `restic-nyx <app> <path> key remove <old-id>` — the vault's password is now the new key.

# CNPG + barman-cloud (Postgres)

The plugin is a HelmRelease of its own in the `cnpg` namespace, `plugin-barman-cloud` from the same chart repository the operator comes from. The operator finds it by the `cnpg.io/pluginName` label on its `Service`, not by the release name.

`cue/apps/servarr` is the only workload that backs Postgres up, through four objects:

- **`ObjectStore`** (`barmancloud.cnpg.io/v1`) named `storj` — `s3://k8s-cnpg-backup` at `https://gateway.storjshare.io`, 30d retention, gzip WAL, credentials from `backup-s3-credentials`.
- **`Cluster`** — three instances with required pod anti-affinity, storage and WAL on `longhorn-local-strict`, and the `barman-cloud.cloudnative-pg.io` plugin as `isWALArchiver`.
- **`ScheduledBackup`** for base backups.
- **Roles are declared, not created by hand**: `spec.managed.roles` lists each consumer with its own `passwordSecret`, one Secret per app. Each carries `cnpg.io/reload`: without it CNPG never sees a Secret it does not own change, and a rotated password never reaches Postgres.

Its cluster bootstraps from `recovery`, not `initdb` — `spec.bootstrap.recovery.source` names an `externalClusters` entry reading the object store, so a cluster recreated from scratch restores rather than starting empty. gotify declares a `Cluster` and nothing else: no `ObjectStore`, no WAL archiver plugin, no `ScheduledBackup`, and an `initdb` bootstrap — its database has no off-cluster copy at all. Its owner credentials are the operator-generated `gotify-cnpg-app`: the instance manager re-applies an application Secret's password whenever the Secret changes, so deleting it rotates the password.

## Rotating servarr's archive path

Two `serverName`s in `servarr.cue` decide a restore and they must never be equal: `_archiveTo` is where the live cluster archives, `_recoverFrom` is where the bootstrap reads. **Every restore rotates them** — the current `_archiveTo` value moves into `_recoverFrom`, and `_archiveTo` takes a name no prefix in the bucket uses yet. The trailing counter is a token, not arithmetic.

Rotating is not cosmetic. A recovery bootstrap runs `barman-cloud-check-wal-archive` against its own archive destination first and aborts with `Expected empty archive` if anything is there, so a restore aimed at the live path never starts. And if it did start, the `ObjectStore`'s 30d retention would prune after the new cluster's first successful base backup — deleting the backup the restore had just come from.

The operator latches the failure: `Cluster is unrecoverable and needs manual intervention` survives a corrected manifest. Delete the `<cluster>-1-full-recovery` Job and the instance PVCs (`<cluster>-1`, `<cluster>-1-wal`), then let Flux recreate the `Cluster`.

Postgres images come from upstream: `cue/infrastructure/cnpg-config` syncs the `image-catalogs/` directory of `github.com/cloudnative-pg/artifacts` through its own `GitRepository`, and clusters reference `ClusterImageCatalog` `postgresql-standard-trixie` by major version rather than pinning an image tag.

# Traps

- restic's cache grows with the file count, not the data size. A volume of many small files outgrows the 1Gi default, and the mover then fails with `no space left on device` under `/cache` — jellyfin's metadata did. volsync re-applies `cacheCapacity` to the existing cache claim, so raising it expands the volume in place.
- A mover that dies mid-run can leave its restic lock behind. Later runs then save their snapshot and fail in `forget` on `repository is already locked`. Setting `spec.restic.unlock` on the `ReplicationSource` to a new value makes the next run `restic unlock` first, which removes locks older than 30 minutes; a live patch is enough, since nothing reverts it before it has run.
- The `ObjectStore` sets `AWS_REQUEST_CHECKSUM_CALCULATION` and `AWS_RESPONSE_CHECKSUM_VALIDATION` to `when_required` in `instanceSidecarConfiguration`. This is a compatibility workaround for non-AWS S3 ([plugin-barman-cloud#541](https://github.com/cloudnative-pg/plugin-barman-cloud/issues/541)); removing it breaks Storj.
- A `ScheduledBackup` can fail for months while the `Cluster` stays `Ready`: base backups and WAL archiving fail independently, and only the archive's own base-backup list shows which stopped. Abandoned generation prefixes are never pruned either, because nothing archives to them any more.
- Mover scheduling is placed by `moverAffinity` and — since chart 0.17.0 — `moverTolerations` on the `ReplicationSource`; the chart's own `tolerations` reach only the operator Deployment. `#VolsyncRestic` declares neither, so a mover still cannot land on a `NoSchedule` node. That bounds jellyfin, whose volume lives on the reserved [`mother`](/platform/cluster-nyx.md), and is now a gap in the schema rather than in the API.
- volsync and CNPG are independent. An app with both a PVC and a database needs both restored, and neither system knows about the other's point in time.
