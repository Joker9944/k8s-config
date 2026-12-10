---
type: Reference
title: Jellyfin's config
description: Where Jellyfin keeps its settings inside the config volume, how to read them, and what to watch for when changing a file directly.
tags: [jellyfin, config, kubectl]
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-10T15:30:00Z }
---

# Where it lives

All of it is in the `config` volume, mounted at `/config`.

| Path                                 | Holds                                                         |
| ------------------------------------ | ------------------------------------------------------------- |
| `/config/config/`                    | server settings, mostly XML — encoding, network, branding     |
| `/config/plugins/`                   | installed plugins, and their settings under `configurations/` |
| `/config/data/`                      | `jellyfin.db` — library, users, watch state                   |
| `/config/metadata/`, `/config/root/` | fetched artwork, library roots                                |
| `/config/log/`                       | Jellyfin's own rolling log files                              |

Per-library settings are not in `/config/config/` — each library has its own
`/config/root/default/<library>/options.xml`. In it, `<ImageFetchers>` and
`<MetadataFetchers>` are the _enabled_ sets while the matching `*Order` lists only
rank them, so a provider can sit in the order list and never run. `Screen Grabber`
is the ffmpeg frame grab that gives a video a poster when no fetcher supplies one,
and it has to appear in `ImageFetchers` to fire.

The log directory is Serilog's file sink. What reaches Loki is the console sink
off container stdout, by way of `files/jellyfin.alloy` — not these files.

Scratch is deliberately **not** here: transcodes and cache are bounded `emptyDir`s
mounted at `/transcodes` and `/cache`, outside the volume volsync copies. Two
settings have to agree with those mounts — `encoding.xml`'s `TranscodingTempPath`
and `system.xml`'s `CachePath` — and a path pointing back under `/config` would
put HLS segments on the backed-up volume.

# Reading it

The dashboard at `jellyfin.vonarx.online` is the interface. The volume is for
inspection:

```sh
kubectl -n jellyfin exec jellyfin-0 -- ls /config/config
kubectl -n jellyfin exec jellyfin-0 -- cat /config/config/system.xml
```

# What to expect

Some configs under `/config/plugins/configurations/` carry credentials in
plaintext — the [kanidm](/platform/identity-kanidm.md) client secret among them —
so they are not safe to paste into an issue or a chat.

Editing a file directly works, and is sometimes the only way to set something the
dashboard will not expose. It bypasses the dashboard's validation, so a malformed
or out-of-range value lands unchecked: restart the workload to pick the change up,
then confirm it took. Jellyfin holds `system.xml` in memory and writes the whole
file back whenever a dashboard setting is saved, so saving anything before that
restart reverts the edit.

`system.xml`'s `PluginRepositories` is one such edit — the dashboard adds and
removes repository entries but will not rewrite a URL in place. A plugin upgrade
is then staged rather than live: the installer writes
`/config/plugins/<name>_<version>/` beside the running copy and stamps the old
`meta.json` `Superseded`, and the new assembly loads on the next restart. Until
then the dashboard describes the superseded copy, listing its repository as
Unknown because that version no longer resolves against any configured manifest.
Startup deletes the superseded directory, so a copy taken before the restart is
the cheap way back. It matches versions by manifest `name`, not `guid`
(`PluginManager.DiscoverPlugins`), so an upgrade that renames the plugin leaves
the old directory in place and both assemblies load: SSO's 4.0.0.4 → 5.1.1, which
went from `SSO-Auth` to `SSO Authentication`, failed every `/sso/OID/start/`
request with an `AmbiguousMatchException` until the old directory was deleted. Which plugin serves SSO, and why, is
[its own decision](/decisions/jellyfin-sso-plugin.md).

`EnableMetrics` is `false` on purpose, and turning it on is the whole of what puts
`/metrics` on the HTTP port — [why it stays off](/decisions/jellyfin-metrics-not-scraped.md).

The volume itself is described in [storage](/platform/storage.md). Why none of
this is declared in the repo is
[its own decision](/decisions/jellyfin-config-not-declared.md).
