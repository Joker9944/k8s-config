---
type: Playbook
title: Declared Secrets
description: How a Secret is declared in CUE without its values, and how secrets-apply resolves and applies it outside Flux.
tags: [secrets, 1password, cue, kubectl]
resource: pkgs/secrets-apply/secrets-apply.sh
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-08T19:00:00Z }
---

# Declaring

A `#Secret` (`cue/schema/schema.cue`) carries a name, optional labels and annotations, and `stringData`, never a value. Each key is one part or a list of parts joined in order:

| Part            | Meaning                                                               |
| --------------- | --------------------------------------------------------------------- |
| a string        | a literal                                                             |
| `{item, field}` | a field of an item in the `nyx` vault, set once as `#Manifests.vault` |

Every secret value lives in the vault; nothing is generated here. The one exception is a credential an operator generates and reconciles itself, such as CNPG's `<cluster>-app`, which is consumed straight from the cluster and never declared.

`field` is always written out: CUE cannot see an item's 1Password category, so no default would be right for both a Password item and an API Credential. Built-in fields are used where they mean what the Secret needs; anything else is a custom field labelled like the built-in ones, lowercase words separated by spaces (`access key id`). Labels with spaces resolve as written. 1Password drops a value's trailing newline, so a file that needs one appends it as a literal part (`[{item, field}, "\n"]`); `op read` prints a newline of its own, so it cannot show whether the stored value has one.

A bundle lists its Secrets in `secrets` and supplies its namespace; a `#ConfigBundle`'s Secrets name their own. `#VolsyncRestic` declares its credential Secret itself from `s3-backup`, its `resticItem` and its `repositoryPath`. `#Manifests.secrets` keys every Secret by `<namespace>/<name>`, so one declared twice with different content is a CUE conflict, and exports what the script reads: `cue export ./manifests -e manifests.secrets`. It holds references and literals only, and never enters the artifact.

# Applying

`secrets-apply` (dev shell) runs from the repository root; `--check` resolves everything and compares it with the live Secret — `new`, `same` or `differs` — without applying or printing a value.

- Every Secret is applied on every run with server-side apply and `--force-conflicts`, so no `last-applied-configuration` annotation keeps a plaintext copy.
- A Secret whose namespace does not exist yet is skipped. On a fresh cluster, run it again once Flux has created the namespaces; pods crash-loop until then.
- Nothing prunes: a Secret dropped from CUE is deleted by hand.
- Every Secret carries `app.kubernetes.io/managed-by: secrets-apply`, and per vault item it reads an annotation `secrets-apply.vonarx.online/<item>` holding the item's last edit in 1Password, so which revision is live is visible without comparing values. One `op item list` per run supplies them; an item title therefore has to be a valid annotation name, which `#Ref` enforces. Any edit to the item bumps it, not only the fields the Secret uses; `--check` stays the exact comparison.

References are resolved in one `op run`, so values reach `jq` through the environment and are never written to a file or passed in argv. `op` is not in the package: the desktop-app integration only accepts the setgid wrapper NixOS installs (`/run/wrappers/bin/op`), and a store binary fails to connect.

# Rotating

Put the new value in the vault and run `secrets-apply`. Consumers that read the Secret from env keep the old value until they restart.

# The guardrail

`pkgs/sops-pre-commit.nix` packages the upstream `sops-pre-commit` (`forbid_secrets`), wired into the hook suite against every `*.yaml`/`*.yml`. It fails the commit when a Kubernetes `Secret` manifest is committed unencrypted — and since nothing is encrypted any more, any `Secret` manifest at all. It is the one check standing between a careless `kubectl get secret -o yaml` and the public repository.

Why values are kept out of the repo at all is in [the decision](/decisions/secrets-out-of-repo.md).
