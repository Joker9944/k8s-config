{
  writeShellApplication,
  kubectl,
  ...
}:
writeShellApplication {
  name = "garage";
  runtimeInputs = [ kubectl ];
  text = ''
    tty=()
    if [ -t 0 ] && [ -t 1 ]; then
      tty=(--tty)
    fi
    exec kubectl exec --stdin "''${tty[@]}" --namespace garage garage-0 -c garage -- ./garage "$@"
  '';
  meta.description = "Run the Garage CLI inside the garage-0 pod";
}
