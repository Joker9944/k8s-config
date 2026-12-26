---
type: Decision
title: volsync stays; Longhorn's successor is open
description: PVC backups stay on volsync/restic rather than Longhorn's own backups; whether Longhorn v1 is replaced, and by what, is undecided — the shortlist and the facts that decide it.
tags: [longhorn, volsync, linstor, drbd, zfs, csi, decision]
status: draft
generated: { by: claude-code/opus-5, at: 2026-12-10T21:00:00Z }
---

# Decided: backups stay on volsync

Longhorn's backup target is rejected in favour of [volsync/restic](/platform/backup-and-restore.md):

- restic encrypts client-side; a Longhorn backup is the volume's blocks, encrypted only if the volume is LUKS.
- volsync restores declaratively through `dataSourceRef`; Longhorn's restore goes through a per-volume `fromBackup` StorageClass or a Volume CR with a static PV.
- One RecurringJob carries one retain count, against restic's 7 daily / 4 weekly.
- volsync is CSI-agnostic, so a driver change keeps the backups — and a `ReplicationDestination` on the new class is the migration path, one volume at a time.

# Open: the block storage driver

Longhorn v1 replicates in a userspace engine and has no CoW: a CSI clone or restore-from-snapshot is a full copy, which is what the [`longhorn-local-lax`](/platform/storage.md) clone target and the snapshot-reclaim jobs exist around. Its fit is that it needs only a directory.

Constraints the choice is made under:

- The hosts are owned ([nix-config](/platform/cluster-nyx.md)), so the Longhorn partition's filesystem is not fixed — it can become LVM-thin or a zpool. Dedicated disks are not a prerequisite.
- The hosts stay on the LTS kernel (`linuxPackages`), which both ZFS and DRBD build against — ZFS is marked broken on `linuxPackages_latest` — so ZFS's kernel coupling costs nothing, and one zpool can back LINSTOR and ZFS-LocalPV alike.
- Node-to-node links are 1 GbE at worst, which bounds synchronous replication.
- HA for single-instance app volumes is preferred, not required; node loss has been frequent enough to matter.
- `sqlite` is in nearly every config volume, which rules out any network or FUSE filesystem underneath.
- Ceph is out on resource overhead.

| Candidate                | Failover                        | Per-node cost                | Clones/snapshots     |
| ------------------------ | ------------------------------- | ---------------------------- | -------------------- |
| Piraeus/LINSTOR (DRBD 9) | automatic, synchronous          | kernel module, satellite pod | CoW on LVM-thin/ZFS  |
| ZFS-LocalPV + zrepl      | manual, loses the send interval | none beyond ZFS              | CoW, native          |
| Longhorn v2 (SPDK)       | automatic, synchronous          | a polling core, hugepages    | CoW via linked-clone |

A local-PV's node affinity is immutable, so ZFS failover means recreating the PV on the node holding the replica. Data that already replicates itself — the [`longhorn-local-strict`](/platform/storage.md) tier — is a candidate for a local CoW driver independently of the rest.

## Piraeus/LINSTOR

Three layers, each managing the one below:

- **DRBD** — a kernel block device, `/dev/drbdN`, over a local LV or zvol, mirroring each write to its peers before completing it (protocol C). One Primary at a time, promoted by opening the device for write (auto-promote). Quorum makes a node cut off from the majority stop I/O rather than diverge; a _diskless_ peer votes as a tiebreaker or serves I/O over the network. A returning node resyncs only the blocks its bitmap marked.
- **LINSTOR** — a controller holding desired state (CRDs, in Kubernetes) and a satellite per node that creates the LVs and DRBD resources. Storage pools name the backing (LVM-thin or ZFS for snapshots); resource groups are placement templates the autoplacer fills.
- **Piraeus** — the operator packaging LINSTOR for Kubernetes: controller, privileged host-network satellites, linstor-csi, an HA controller that evicts a pod from a node that lost quorum instead of waiting out the node timeout, and an affinity controller keeping PV node affinity on the replicas. Its DRBD module loader is removed with a `LinstorSatelliteConfiguration` patch deleting the `drbd-module-loader` init container, after which the host must load `drbd` (with `usermode_helper=disabled`), `drbd_transport_tcp` and the `dm_*` targets of the layers in use itself.

Host and cluster split the work. The host ([nix-config](/platform/cluster-nyx.md)) owns the kernel side: the `drbd` module, `dm_thin_pool` or ZFS, and the storage pool itself on the former Longhorn partition. The cluster runs everything else: the operator, controller, satellites, linstor-csi and the HA and affinity controllers. Satellites carry their own `lvm`/`zfs`/`drbdsetup` (Debian trixie, `zfsutils-linux` from backports) and drive the host's devices with them, so module and userspace versions come from two sources and drift independently; the satellite's `lvm.conf` filters `/dev/drbd*`, and the host's must too. Running satellites on the host instead would mean packaging LINSTOR, which nixpkgs does not carry.

On nyx the shape would be two replicas plus a diskless tiebreaker, and a single-replica group for the `longhorn-local-strict` tier. RWX — gotify's volume, a Longhorn share-manager today — is an NFS-Ganesha export of an ordinary volume, served by a `linstor-csi-nfs-server` DaemonSet.

**Quorum trades availability for consistency.** Majority over three nodes tolerates one failure. With two down, the survivor freezes I/O (`suspend-io`, Piraeus's default) unless the others left gracefully — an outdated, cleanly shut-down peer is not counted, so a reboot sequence keeps the last node writable while two crashes do not. A fourth node does not change that; only a fifth does. Where Longhorn would keep serving from a last replica, DRBD stops. The HA controller is what turns quorum into failover: once a resource is promotable elsewhere, it deletes the pods still attached on the node that lost it and force-detaches their `VolumeAttachment`, in seconds rather than the ~5 minute node-eviction default; `drbd.linbit.com/ignore-fail-over` opts a pod out.

**Snapshots and clones are CoW on ZFS.** A restore from a snapshot — and so a volsync `Snapshot` mover's temporary PVC — is a `zfs clone`. Deleting a snapshot that still has clones renames it as deleted and removes it when the last clone goes, so nothing accumulates. A PVC-to-PVC clone picks a strategy: `zfs clone`, `zfs send|recv`, or a device copy. On LVM-thin a restore is a thin snapshot. Thin pools are admitted against oversubscription ratios (default 20× free and total capacity), and the autoplacer weighs actually allocated space.

Longhorn's userspace data path is its cost: on 2026-12-10, 54 volumes ran at ~0.7 cores and ~4.6 GiB across `longhorn-system`, ~3.3 GiB of it the four instance-managers. LINSTOR moves the data path into the kernel, leaving the JVM controller and satellites as the fixed cost.
