---
type: Decision
title: Secret values live in 1Password, not in the repo
description: Every Secret is declared in CUE without its values and applied from a local script; no ciphertext is committed, nothing in the cluster holds a vault credential, and nothing is generated.
tags: [secrets, 1password, sops, decision]
status: stable
generated: { by: claude-code/opus-5-5, at: 2026-12-08T00:30:00Z }
---

# Decision

Secret values live in the `nyx` 1Password vault. CUE declares each Secret's keys and where every value comes from; `secrets-apply`, run by hand, resolves them and applies the Secrets outside Flux. The mechanics are in [declared Secrets](/workflows/secrets.md).

# Why

The repository is public, so committed ciphertext is harvestable for as long as its key matters. age's move to post-quantum recipients forced a choice: re-encrypt everything and keep publishing ciphertext, or stop committing it. Without ciphertext in git there is no key to protect and no migration to repeat.

# Rejected

| Alternative                                            | Why not                                                                                                                                                                                                                                                                                    |
| ------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| SOPS with a post-quantum age key                       | Re-encrypting protects only future values; the repository keeps publishing ciphertext.                                                                                                                                                                                                     |
| External Secrets Operator                              | An operator, its CRDs and a capability nearly every bundle would depend on; a read-everything vault token in the cluster; and the Families plan's 1,000 service-account reads a day bounding every reconcile. For values that never change, continuous sync buys nothing.                  |
| A built artifact or Nix derivation holding the Secrets | Plaintext at rest — in a registry, or world-readable in the Nix store — unless encrypted, which brings SOPS back.                                                                                                                                                                          |
| Generating values in the cluster                       | A generated value must be kept once created, so the script has to know whether a Secret already exists and whether it is complete; and a rebuilt cluster gets fresh values its restored databases do not match. Holding every value in the vault makes each run a plain, idempotent apply. |

# Consequences

Nothing re-creates a Secret on its own: a rebuilt cluster or a recreated namespace needs `secrets-apply` again, and pods crash-loop until it runs. A Secret dropped from CUE is deleted by hand. The one exception to "every value is in the vault" is a credential an operator generates and reconciles itself, such as CNPG's `<cluster>-app`.
