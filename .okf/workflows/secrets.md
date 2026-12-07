---
type: Playbook
title: Declared Secrets
description: How a Secret is declared in CUE without its values, and how secrets-apply resolves and applies it outside Flux.
tags: [secrets, 1password, cue, kubectl]
resource: pkgs/secrets-apply/secrets-apply.sh
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-07T23:00:00Z }
---

# Declaring

A `#Secret` (`cue/schema/schema.cue`) carries a name, optional annotations and `stringData`, never a value. Each key is one part or a list of parts joined in order:

| Part            | Meaning                                                               |
| --------------- | --------------------------------------------------------------------- |
| a string        | a literal                                                             |
| `{item, field}` | a field of an item in the `nyx` vault, set once as `#Manifests.vault` |

Every secret value lives in the vault; nothing is generated here. The one exception is a credential an operator generates and reconciles itself, such as CNPG's `<cluster>-app`, which is consumed straight from the cluster and never declared.

`field` is always written out: CUE cannot see an item's 1Password category, so no default would be right for both a Password item and an API Credential. Built-in fields are used where they mean what the Secret needs; anything else is a custom field labelled like the built-in ones, lowercase words separated by spaces (`access key id`). Labels with spaces resolve as written. 1Password drops a value's trailing newline, so a file that needs one appends it as a literal part (`[{item, field}, "\n"]`); `op read` prints a newline of its own, so it cannot show whether the stored value has one.

A bundle lists its Secrets in `secrets` and supplies its namespace; a `#ConfigBundle`'s Secrets name their own. `#VolsyncRestic` declares its credential Secret itself from `s3-backup`, its `resticItem` and the `<app>/<vol>` path, unless `secretFile` still points at a [SOPS file](/workflows/secrets-sops.md). `#Manifests.secrets` keys every Secret by `<namespace>/<name>`, so one declared twice with different content is a CUE conflict, and exports what the script reads: `cue export ./manifests -e manifests.secrets`. It holds references and literals only, and never enters the artifact.

# Applying

`secrets-apply` (dev shell) runs from the repository root; `--check` resolves everything and compares it with the live Secret — `new`, `same` or `differs` — without applying or printing a value.

- Every Secret is applied on every run with server-side apply and `--force-conflicts`, so no `last-applied-configuration` annotation keeps a plaintext copy, and fields Flux once owned are taken over.
- A Secret whose namespace does not exist yet is skipped. On a fresh cluster, run it again once Flux has created the namespaces; pods crash-loop until then.
- Nothing prunes: a Secret dropped from CUE is deleted by hand.
- Every Secret carries `app.kubernetes.io/managed-by: secrets-apply`, and per vault item it reads an annotation `secrets-apply.vonarx.online/<item>` holding the item's last edit in 1Password, so which revision is live is visible without comparing values. One `op item list` per run supplies them; an item title therefore has to be a valid annotation name, which `#Ref` enforces. Any edit to the item bumps it, not only the fields the Secret uses; `--check` stays the exact comparison.

References are resolved in one `op run`, so values reach `jq` through the environment and are never written to a file or passed in argv. `op` is not in the package: the desktop-app integration only accepts the setgid wrapper NixOS installs (`/run/wrappers/bin/op`), and a store binary fails to connect.

# Rotating

Put the new value in the vault and run `secrets-apply`. Consumers that read the Secret from env keep the old value until they restart.

# Moving a Secret off SOPS

`secrets-apply --check` must report it `same`. Then `kubectl annotate secret <name> kustomize.toolkit.fluxcd.io/prune=disabled --field-manager=secrets-apply`, commit the declaration with the SOPS document removed, let Flux reconcile, run `secrets-apply`. The annotation keeps Flux from pruning the Secret it no longer ships, so it never disappears. Finally drop what Flux leaves behind. It removes nothing of its own when it stops tracking an object, and `secrets-apply` only owns what it sends: the first apply sends the same values, so kustomize-controller keeps co-owning every data key, and a key later dropped from the declaration would survive.

```
set ns <ns>
set name <name>
kubectl label secret -n "$ns" "$name" kustomize.toolkit.fluxcd.io/name- kustomize.toolkit.fluxcd.io/namespace-
kubectl annotate secret -n "$ns" "$name" kustomize.toolkit.fluxcd.io/prune-
kubectl get secret -n "$ns" "$name" --show-managed-fields -o json \
  | jq -c '{metadata: {managedFields: [.metadata.managedFields[] | select(.manager != "kustomize-controller")]}}' \
  | kubectl patch secret -n "$ns" "$name" --type=merge --patch-file=/dev/stdin
```

Afterwards `secrets-apply` is the Secret's only field manager.

**The field manager is load-bearing.** On every apply kustomize-controller takes over fields owned by any `Update` manager whose name starts with `kubectl`, so a plain `kubectl annotate` (manager `kubectl-annotate`) loses the annotation at the next reconcile of the old revision, and garbage collection then deletes the Secret.

The annotation is for the move only and is never set by `secrets-apply`: Flux has to stay free to prune what is decommissioned.
