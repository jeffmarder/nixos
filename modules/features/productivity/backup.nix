# Backups. Vorta (the Borg GUI) stays for now; its settings live in its own DB.
#
# Declarative alternative once secrets are set up: a systemd timer per job,
# visible in `just show`, identical on every machine.
#
#   services.borgbackup.jobs.home = {
#     paths = [ "/home/jsm" ];
#     exclude = [ "/home/jsm/.cache" "/home/jsm/.steam" "/home/jsm/.lmstudio" ];
#     repo = "ssh://borg@backup-host/./jsm-${config.networking.hostName}";
#     encryption = { mode = "repokey-blake2"; passCommand = "cat ${config.sops.secrets.borg-passphrase.path}"; };
#     environment.BORG_RSH = "ssh -i /etc/ssh/ssh_host_ed25519_key";
#     compression = "auto,zstd";
#     startAt = "daily";
#     prune.keep = { daily = 7; weekly = 4; monthly = 6; };
#   };
{
  flake.modules.nixos.backup =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.vorta ];
    };
}
