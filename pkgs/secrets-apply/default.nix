{
  writeShellApplication,
  coreutils,
  cue,
  jq,
  kubectl,
  ...
}:
# `op` is taken from the system PATH: the 1Password desktop-app integration only
# accepts the setgid wrapper NixOS installs, never a store binary.
writeShellApplication {
  name = "secrets-apply";
  runtimeInputs = [
    coreutils
    cue
    jq
    kubectl
  ];
  text = builtins.readFile ./secrets-apply.sh;
  meta.description = "Resolve the declared Secrets from 1Password and apply them";
}
