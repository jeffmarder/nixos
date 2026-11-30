# How the system changes: nightly updates, and passwordless try/apply.
#
# Nightly (like a Chromebook): refresh flake.lock in ~/nixos (what `just
# update` does), build, and make the result the default for the *next boot*.
# Nothing changes under a running session; a notification says when a restart
# will finish updating. If the build fails, flake.lock is put back. Like
# `just switch`, it builds the files as they are, uncommitted edits included.
#   just update-status   last run, restart pending?, next run
#   /var/lib/auto-upgrade/changes.txt, warnings.txt: what the last update
#   changed, and what its build warned about (the NixOS version of Arch news)
#
# On demand (`just try|switch|revert|rollback`, and agents in ~/nixos):
#   systemctl start nixos-try       activate ~/nixos until the next reboot
#   systemctl start nixos-apply     make ~/nixos the system, now and on every boot
#   systemctl start nixos-revert    undo a try: back to the saved system
#   systemctl start nixos-rollback  back to the previous generation
# A polkit rule lets admins start exactly these units without a password,
# when logged in locally: "whoever can edit ~/nixos can change the system",
# but every change is a git diff, logged in the journal and undoable from
# the boot menu. Results: journalctl -u <unit>, /var/lib/nixos-apply/last.log;
# /var/lib/nixos-apply/tried holds the system being tried, if any.
#
# Root never builds ~/nixos (see nixos-from-repo.sh): it builds as the repo's
# owner and root only activates the finished system.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.autoUpgrade;
  repo = config.my.flakePath;

  nixos-from-repo = pkgs.writeShellApplication {
    name = "nixos-from-repo";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.getent
      pkgs.util-linux # setpriv
      config.nix.package
    ];
    runtimeEnv = {
      DEFAULT_REPO = repo;
      DEFAULT_HOST = config.networking.hostName;
    };
    text = builtins.readFile ./nixos-from-repo.sh;
  };

  # A unit that builds ~/nixos and activates it.
  rebuildService = description: script: {
    inherit description script;
    # These units run switch-to-configuration themselves: if a switch
    # restarted them (their unit text changes with every nixpkgs update),
    # it would kill itself halfway through.
    restartIfChanged = false;
    unitConfig.ConditionPathExists = "${repo}/flake.nix";
    path = [
      pkgs.coreutils
      config.nix.package
      nixos-from-repo
    ];
    environment.HOME = "/root";
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "nixos-apply";
    };
  };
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

  config = lib.mkMerge [
    # ---- Nightly ------------------------------------------------------------
    (lib.mkIf cfg.enable {
      systemd.services.auto-upgrade = {
        description = "Update flake.lock and build the system for the next boot";
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        unitConfig = {
          ConditionPathExists = "${repo}/flake.nix";
        }
        // lib.optionalAttrs (!cfg.onBattery) { ConditionACPower = true; };
        path = [
          pkgs.coreutils
          pkgs.getent
          pkgs.util-linux # setpriv
          pkgs.gnugrep
          pkgs.nvd # package changes between generations
          config.nix.package
          nixos-from-repo
        ];
        environment.REPO = repo;
        serviceConfig = {
          Type = "oneshot";
          StateDirectory = "auto-upgrade";
          # Stay out of the way of whatever you're doing.
          Nice = 19;
          CPUSchedulingPolicy = "idle";
          IOSchedulingClass = "idle";
        };
        script = builtins.readFile ./auto-upgrade.sh;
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
        script = builtins.readFile ./notify.sh;
        serviceConfig.Type = "oneshot";
      };
      systemd.user.timers.update-notifier = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnStartupSec = "2min";
          OnUnitActiveSec = "30min";
        };
      };
    })

    # ---- On demand ----------------------------------------------------------
    {
      systemd.services.nixos-try = rebuildService "Try ~/nixos until the next reboot" ''
        set -o pipefail
        nixos-from-repo test 2>&1 | tee "$STATE_DIRECTORY/last.log"
        readlink -f /run/current-system > "$STATE_DIRECTORY/tried"
      '';
      systemd.services.nixos-apply = rebuildService "Switch the system to ~/nixos" ''
        set -o pipefail
        nixos-from-repo switch 2>&1 | tee "$STATE_DIRECTORY/last.log"
        rm -f "$STATE_DIRECTORY/tried"
      '';
      systemd.services.nixos-revert = rebuildService "Undo a tried change (back to the saved system)" ''
        /nix/var/nix/profiles/system/bin/switch-to-configuration test
        rm -f "$STATE_DIRECTORY/tried"
      '';
      systemd.services.nixos-rollback = {
        description = "Switch the system back to the previous generation";
        path = [ config.nix.package ];
        restartIfChanged = false; # see rebuildService
        serviceConfig.Type = "oneshot";
        script = ''
          nix-env --profile /nix/var/nix/profiles/system --rollback
          /nix/var/nix/profiles/system/bin/switch-to-configuration switch
        '';
      };

      security.polkit.extraConfig = ''
        // `just try|switch|revert|rollback` and agents: admins start these units without a password.
        polkit.addRule(function (action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              ["nixos-try.service", "nixos-apply.service", "nixos-revert.service", "nixos-rollback.service"]
                .indexOf(action.lookup("unit")) >= 0 &&
              action.lookup("verb") == "start" &&
              subject.local && subject.active && subject.isInGroup("wheel")) {
            return polkit.Result.YES;
          }
        });
      '';
    }
  ];
}
