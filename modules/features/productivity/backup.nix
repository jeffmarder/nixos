# Backups with Vorta (the Borg GUI). Everything around Vorta is declared here,
# so any host with this feature gets the same setup:
#
# - Vorta starts at login in the system tray (no main window).
# - `wait-for-repo` waits (up to 2 min) until the backup repo is reachable,
#   e.g. right after resume before Wi-Fi is up. Use it as the profile's
#   pre-backup command (Vorta > Profile > Shell Commands): just `wait-for-repo`.
#   It reads the repo from Vorta ($repo_url): SSH repos wait for the server,
#   local paths (external drives) wait for the mount.
#
# Vorta's own settings (repo, sources, schedule, passphrase in KWallet) stay
# in Vorta. On a new machine: set up the profile in the GUI, or import one
# exported from another machine (Vorta > Profile > Export/Import).
#
# Possible later: native `services.borgbackup.jobs` (declared jobs, runs
# without login) once secrets hold the passphrase and SSH key; Vorta would
# then stay for browsing and restoring.
{ config, ... }:
let
  top = config;
  # `wait-for-repo`, built from whichever pkgs asks (NixOS and Home Manager
  # share pkgs, so both get the same package).
  mkWaitForRepo =
    pkgs:
    pkgs.writeShellApplication {
      name = "wait-for-repo";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.netcat-openbsd
      ];
      text = ''
        # Usage: wait-for-repo [REPO]   (Vorta provides REPO as $repo_url)
        url="''${1:-''${repo_url:-}}"
        timeout="''${WAIT_FOR_REPO_TIMEOUT:-120}"
        if [ -z "$url" ]; then
          echo "wait-for-repo: no repo given (run it from Vorta, or pass the repo URL)" >&2
          exit 1
        fi

        host="" port=22 path=""
        case "$url" in
          ssh://*)
            rest="''${url#ssh://}"; rest="''${rest#*@}"; hostport="''${rest%%/*}"
            host="''${hostport%%:*}"
            if [ "$hostport" != "$host" ]; then port="''${hostport##*:}"; fi ;;
          /*) path="$url" ;;
          *:*) rest="''${url#*@}"; host="''${rest%%:*}" ;;
          *) exit 0 ;;
        esac

        end=$(( $(date +%s) + timeout ))
        while [ "$(date +%s)" -lt "$end" ]; do
          if [ -n "$path" ]; then
            [ -e "$path" ] && exit 0
          else
            nc -z -w 3 "$host" "$port" 2>/dev/null && exit 0
          fi
          sleep 3
        done
        echo "wait-for-repo: $url not reachable after ''${timeout}s" >&2
        exit 1
      '';
    };
in
{
  flake.modules.nixos.backup =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.vorta
        (mkWaitForRepo pkgs)
      ];
      home-manager.sharedModules = [ top.aspects.homeManager.backup ];
    };

  flake.modules.homeManager.backup =
    { pkgs, ... }:
    let
      vorta-tray = pkgs.makeDesktopItem {
        name = "vorta-tray";
        desktopName = "Vorta";
        exec = "vorta --daemonize"; # tray only, no main window
        icon = "com.borgbase.Vorta";
        comment = "Start Vorta in the system tray";
      };
    in
    {
      xdg.autostart = {
        enable = true;
        entries = [ "${vorta-tray}/share/applications/vorta-tray.desktop" ];
      };
      # Older Vorta profiles call this path; keep it working.
      home.file.".local/bin/wait-for-repo".source = "${mkWaitForRepo pkgs}/bin/wait-for-repo";
    };
}
