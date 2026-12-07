# How the system changes (README "Automatic updates", "Publish a change").
#
# Nightly (auto-upgrade): fetch the `published` branch from GitHub, build it
# with its own flake.lock as the unprivileged nixos-updater user, and make it
# the system for the *next boot*. A failed fetch or build changes nothing.
# Nothing here reads ~/nixos. Logs: journalctl -u auto-upgrade;
# /var/lib/auto-upgrade/changes.txt, warnings.txt: what the last update
# changed and what its build warned about.
#
# On demand (just try|switch|revert|rollback): you build ~/nixos as yourself
# (preview.sh), and these units only activate that finished store path as
# root (activate.sh). A polkit rule lets admins at the keyboard start exactly
# these units without a password. One lock keeps them and the nightly run
# from overlapping.
#
# Getting commits onto `published`: publish.sh (just publish, just refresh).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.autoUpgrade;
  hostEnv.HOST_NAME = config.networking.hostName;
  activate = pkgs.writeShellApplication {
    name = "nixos-activate";
    runtimeInputs = [
      pkgs.coreutils
      config.nix.package
    ];
    runtimeEnv = hostEnv;
    text = builtins.readFile ./activate.sh;
  };
  buildPublished = pkgs.writeShellApplication {
    name = "build-published";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gitMinimal
      pkgs.openssh
      config.nix.package
    ];
    runtimeEnv = hostEnv // {
      PUBLISHED_REPO = cfg.repository;
      GIT_TERMINAL_PROMPT = "0";
      GIT_SSH_COMMAND = "ssh -o BatchMode=yes -o StrictHostKeyChecking=yes";
    };
    text = builtins.readFile ./build-published.sh;
  };
  publisher = pkgs.writeShellApplication {
    name = "publish-intent";
    runtimeInputs = [
      config.nix.package
      pkgs.git
      pkgs.openssh
      pkgs.coreutils
      pkgs.gnugrep
    ];
    text = builtins.readFile ./publish.sh;
  };
  nightly = pkgs.writeShellApplication {
    name = "stage-published";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
      pkgs.nvd
      pkgs.gnugrep
      buildPublished
      activate
    ];
    text = builtins.readFile ./auto-upgrade.sh;
  };

  # flock owns the lock until the entire operation finishes. Keep the unit
  # alive across daemon-reload even if the new NixOS system removes the unit.
  lockedService = description: command: {
    inherit description;
    restartIfChanged = false;
    unitConfig.X-StopOnRemoval = false;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.util-linux}/bin/flock --close /run/nixos-activation/lock ${command}";
    };
  };
in
{
  options.my.autoUpgrade = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    publishInputs = lib.mkEnableOption "weekly validation and publication of lockfile updates as jsm";
    repository = lib.mkOption {
      type = lib.types.str;
      default = "https://github.com/jeffmarder/nixos.git";
      description = "Git remote containing refs/heads/published. Consumers need read access. The designated lockfile publisher needs write access.";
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
    (lib.mkIf cfg.publishInputs {
      systemd.user.services.nixos-publish-inputs = {
        description = "Refresh the published NixOS lockfile";
        unitConfig.ConditionUser = "jsm";
        environment = {
          GIT_TERMINAL_PROMPT = "0";
          GIT_SSH_COMMAND = "ssh -o BatchMode=yes -o StrictHostKeyChecking=yes";
          PUBLISHED_REPO = cfg.repository;
        };
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe publisher} refresh";
        };
      };
      systemd.user.timers.nixos-publish-inputs = {
        wantedBy = [ "timers.target" ];
        unitConfig.ConditionUser = "jsm";
        timerConfig = {
          OnCalendar = "weekly";
          Persistent = true;
          RandomizedDelaySec = "30min";
        };
      };
    })
    (lib.mkIf cfg.enable {
      users.groups.nixos-updater = { };
      users.users.nixos-updater = {
        isSystemUser = true;
        group = "nixos-updater";
        home = "/var/lib/nixos-updater";
        createHome = true;
      };
      systemd.services.auto-upgrade =
        lib.recursiveUpdate
          (lockedService "Build the published commit for the next boot" (lib.getExe nightly))
          {
            wants = [ "network-online.target" ];
            after = [ "network-online.target" ];
            unitConfig = lib.optionalAttrs (!cfg.onBattery) { ConditionACPower = true; };
            serviceConfig = {
              StateDirectory = "auto-upgrade";
              RuntimeDirectory = "nixos-published-build";
              Nice = 19;
              CPUSchedulingPolicy = "idle";
              IOSchedulingClass = "idle";
            };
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

    {
      systemd.tmpfiles.rules = [ "d /run/nixos-activation 0755 root root -" ];
      systemd.services = {
        "nixos-try@" = lockedService "Try previewed system %I" "${lib.getExe activate} test %I";
        "nixos-apply@" = lockedService "Switch to previewed system %I" "${lib.getExe activate} switch %I";
        nixos-revert = lockedService "Restore the system running before Try" "${lib.getExe activate} revert";
        nixos-rollback = lockedService "Roll back one system generation" "${lib.getExe activate} rollback";
      };

      security.polkit.extraConfig = ''
        polkit.addRule(function (action, subject) {
          var unit = action.lookup("unit") || "";
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              action.lookup("verb") == "start" &&
              (/^nixos-(try|apply)@[^/]+\.service$/.test(unit) ||
               ["nixos-revert.service", "nixos-rollback.service", "auto-upgrade.service"].indexOf(unit) >= 0) &&
              subject.local && subject.active && subject.isInGroup("wheel")) {
            return polkit.Result.YES;
          }
        });
      '';
    }
  ];
}
