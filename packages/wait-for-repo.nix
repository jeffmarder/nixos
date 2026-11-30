# `wait-for-repo`: wait (up to 2 min) until a Borg repo is reachable, e.g.
# right after resume before Wi-Fi is up. Vorta's pre-backup command
# (roles/productivity.nix). SSH repos wait for the server, local paths
# (external drives) for the mount.
{
  writeShellApplication,
  coreutils,
  netcat-openbsd,
}:
writeShellApplication {
  name = "wait-for-repo";
  runtimeInputs = [
    coreutils
    netcat-openbsd
  ];
  text = builtins.readFile ./wait-for-repo.sh;
}
