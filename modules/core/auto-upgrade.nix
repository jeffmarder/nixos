# Chromebook-style updates. Every night the machine does what `just update`
# does in ~/nixos (refresh flake.lock to the latest nixpkgs, Home Manager,
# ...), builds the result, and makes it the default for the *next boot*.
# Nothing changes under a running session; a notification says when a
# restart will finish updating.
#
# The machine always runs what's in the local repo: after an update,
# `git status` shows flake.lock modified; commit it whenever you like. If the
# build fails, flake.lock is put back, so the files still match the system.
# Like `just switch`, it builds the files as they are, uncommitted edits included.
#
#   just update-status    when it last ran, restart pending?, next run
#   /var/lib/auto-upgrade/changes.txt, warnings.txt: what the last update
#   changed and what its build warned about
{ config, ... }:
let
  inherit (config.my) flakePath;
in
{
  flake.modules.nixos.core =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.autoUpgrade;
    in
    {
      options.my.autoUpgrade = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
        };
        dates = lib.mkOption {
          type = lib.types.str;
          default = "04:00";
          description = "When to update (systemd calendar). A missed run happens at the next boot/wake.";
        };
        onBattery = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Also update while on battery (by default laptops wait for AC power).";
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.services.auto-upgrade = {
          description = "Update flake.lock and build the system for the next boot";
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          unitConfig = {
            ConditionPathExists = "${flakePath}/flake.nix";
          }
          // lib.optionalAttrs (!cfg.onBattery) { ConditionACPower = true; };
          path = [
            pkgs.coreutils
            pkgs.getent
            pkgs.util-linux # setpriv
            pkgs.gnugrep
            pkgs.nvd # package changes between generations
            config.nix.package
            config.my.nixosFromRepo # builds as the repo's owner, activates as root
          ];
          serviceConfig = {
            Type = "oneshot";
            StateDirectory = "auto-upgrade";
            # Stay out of the way of whatever you're doing.
            Nice = 19;
            CPUSchedulingPolicy = "idle";
            IOSchedulingClass = "idle";
          };
          script = ''
            cd ${flakePath}

            # Update flake.lock as the repo's owner, so the file stays theirs.
            owner=$(stat -c %U .)
            home=$(getent passwd "$owner" | cut -d: -f6)
            as_owner() {
              setpriv --reuid="$owner" --regid="$(id -g "$owner")" --init-groups \
                env HOME="$home" "$@"
            }

            # The owner reads (root never opens files in the repo), root writes
            # into its own state directory (the owner can't).
            as_owner cat flake.lock > "$STATE_DIRECTORY/flake.lock.before"
            undo() {
              as_owner cp "$STATE_DIRECTORY/flake.lock.before" flake.lock
              echo "Update failed; flake.lock restored, nothing changed." >&2
              exit 1
            }

            as_owner nix flake update || undo
            set -o pipefail
            nixos-from-repo boot 2>&1 | tee "$STATE_DIRECTORY/last-build.log" || undo

            # For the record (and the AI sysadmin, if enabled): what changed in
            # this update, and what the build warned about (renamed/deprecated
            # options and packages: the NixOS equivalent of Arch news).
            nvd diff "$(readlink -f /run/current-system)" "$(readlink -f /nix/var/nix/profiles/system)" \
              > "$STATE_DIRECTORY/changes.txt" 2>&1 || true
            grep -iE 'warning|deprecat|obsolete|renamed' "$STATE_DIRECTORY/last-build.log" \
              | sort -u > "$STATE_DIRECTORY/warnings.txt" || true

            date --iso-8601=seconds > "$STATE_DIRECTORY/last-success"
          '';
        };

        systemd.timers.auto-upgrade = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = cfg.dates;
            Persistent = true; # catch up after the machine was off/asleep
            RandomizedDelaySec = "30min";
          };
        };

        # "Restart to finish updating" (everyone), "update failed" (admins only).
        systemd.user.services.update-notifier = {
          description = "Tell the user when an update is waiting for a restart";
          path = [
            pkgs.coreutils
            pkgs.libnotify
            pkgs.systemd
            pkgs.gnugrep
          ];
          script = ''
            state="''${XDG_STATE_HOME:-$HOME/.local/state}/update-notifier"
            mkdir -p "$state"

            current=$(readlink -f /run/current-system)
            next=$(readlink -f /nix/var/nix/profiles/system)
            tried=$(cat /var/lib/nixos-apply/tried 2>/dev/null || true) # a change being tried (Argus)
            if [ "$current" != "$next" ] && [ "$current" != "$tried" ] && [ "$(cat "$state/ready" 2>/dev/null)" != "$next" ]; then
              notify-send --app-name="System update" --icon=system-software-update \
                "Update ready" "Restart your computer to finish updating."
              echo "$next" > "$state/ready"
            fi

            if id -nG | grep -qw wheel && systemctl is-failed --quiet auto-upgrade.service; then
              when=$(systemctl show auto-upgrade.service -p ExecMainExitTimestamp --value)
              if [ "$(cat "$state/failed" 2>/dev/null)" != "$when" ]; then
                notify-send --app-name="System update" --icon=dialog-warning \
                  "Automatic update failed" "Nothing changed. Details: just update-status"
                echo "$when" > "$state/failed"
              fi
            fi
          '';
          serviceConfig.Type = "oneshot";
        };
        systemd.user.timers.update-notifier = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnStartupSec = "2min";
            OnUnitActiveSec = "30min";
          };
        };
      };
    };
}
