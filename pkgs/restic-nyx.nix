{
  writeShellApplication,
  restic,
  ...
}:
# `op` is taken from the system PATH, as in secrets-apply.
writeShellApplication {
  name = "restic-nyx";
  runtimeInputs = [ restic ];
  text = ''
    if [ $# -lt 2 ]; then
      echo "usage: restic-nyx <app> <repository-path> [restic args...], e.g. restic-nyx kanidm kanidm-cluster/data snapshots" >&2
      echo "       without restic args, opens a shell for that repository" >&2
      exit 2
    fi
    app=$1 path=$2
    shift 2

    AWS_ACCESS_KEY_ID=$(op read --no-newline "op://nyx/s3-backup/access key id")
    AWS_SECRET_ACCESS_KEY=$(op read --no-newline op://nyx/s3-backup/credential)
    RESTIC_REPOSITORY="s3:$(op read --no-newline op://nyx/s3-backup/hostname)/k8s-pvc-backup/$path"
    RESTIC_PASSWORD_COMMAND="op read --no-newline op://nyx/restic-$app/password"
    export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY RESTIC_REPOSITORY RESTIC_PASSWORD_COMMAND

    if [ $# -eq 0 ]; then
      echo "restic-nyx: $RESTIC_REPOSITORY; exit to leave" >&2
      exec "''${SHELL:-bash}"
    fi
    exec restic "$@"
  '';
  meta.description = "Run restic against a backup repository with its credentials from 1Password";
}
