# Reuse the evaluated normal desktop as the seed, including any device rules.
normal:
{ lib, pkgs, ... }:

let
  user = normal.my.identity.username;
  home = "/home/${user}";
  files = normal.home-manager.users.${user}.programs.plasma.configFile;
  id = normal.my.device.touchpadId;
  group = "Libinput/${toString id}";
  consumers = [ "home-manager-${user}.service" "display-manager.service" "systemd-user-sessions.service" ];
  subvolume = "/@home/.playground";
  spec = pkgs.writeText "playground.json" (builtins.toJSON {
    inherit id home;
    declared = {
      animation = files.kdeglobals.KDE.AnimationDurationFactor.value;
    } // lib.optionalAttrs (id != null) {
      scrolling = files.kcminputrc."${group}".NaturalScroll.value;
    };
    ed = "${pkgs.ed}/bin/ed";
  });
  experiment = pkgs.writeShellApplication {
    name = "experiment";
    runtimeInputs = [ pkgs.python3 pkgs.util-linux pkgs.kdePackages.kconfig ];
    text = ''
      export PLAYGROUND_SPEC=${spec}
      exec python3 ${./experiment.py} "$@"
    '';
  };
in
{
  environment.systemPackages = [ experiment ];
  # Mount before stage 2, including account creation. There is no normal home
  # or snapshot mount in this boot. A missing subvolume must fail the boot.
  fileSystems = lib.mkOverride 40 ((removeAttrs normal.fileSystems [ "/home" "/home/.snapshots" ]) // {
    "/home" = {
      device = (normal.fileSystems."/home" or normal.fileSystems."/").device;
      fsType = "btrfs";
      options = [ "subvol=${subvolume}" "noatime" ];
      neededForBoot = true;
    };
  });
  my.system.snapshots.enable = lib.mkForce false;
  my.network = {
    netbird.enable = lib.mkForce false;
    mullvad.enable = lib.mkForce false;
    ssh.enable = lib.mkForce false;
  };
  systemd.services.playground-home = {
    before = consumers;
    requiredBy = consumers;
    serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
    path = [ pkgs.util-linux pkgs.coreutils ];
    script = ''
      set -eu
      test "$(findmnt -n -M /home -o FSROOT)" = ${lib.escapeShellArg subvolume}
      test "$(stat -c '%i:%u:%a' /home)" = 256:0:755
      test "$(realpath -e ${lib.escapeShellArg home})" = ${lib.escapeShellArg home}
      test "$(findmnt -n -T ${lib.escapeShellArg home} -o TARGET)" = /home
      test "$(stat -c %u ${lib.escapeShellArg home})" = "$(id -u ${lib.escapeShellArg user})"
      for path in ${lib.escapeShellArg home}/.config{,/kdeglobals,/kcminputrc}; do
        test ! -L "$path"
        test ! -e "$path" || test "$(findmnt -n -T "$path" -o TARGET)" = /home
      done
    '';
  };

  home-manager.users.${user} = { lib, ... }: {
    home.sessionPath = [ "$HOME/.local/bin" ];
    systemd.user.services.playground-baseline = {
      Unit = {
        Description = "Record settled Playground values once";
        After = [ "plasma-plasmashell.service" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${experiment}/bin/experiment baseline";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
    programs.plasma.configFile = {
      kdeglobals.KDE.AnimationDurationFactor = lib.mkForce { persistent = true; };
    } // lib.optionalAttrs (id != null) {
      kcminputrc."${group}".NaturalScroll = lib.mkForce { persistent = true; };
    };
    home.activation.seedPlayground = lib.hm.dag.entryBetween [ "configure-plasma" ] [ "writeBoundary" ] ''
      test "$HOME" = ${lib.escapeShellArg home}
      test "''${XDG_CONFIG_HOME:-$HOME/.config}" = "$HOME/.config"
      for path in "$HOME/.config" "$HOME/.config/kdeglobals" "$HOME/.config/kcminputrc"; do
        test ! -L "$path" || exit 1
      done
      if [ ! -e "$HOME/.playground-seeded" ]; then
        run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kdeglobals --group KDE \
          --key AnimationDurationFactor ${builtins.toJSON files.kdeglobals.KDE.AnimationDurationFactor.value}
        ${lib.optionalString (id != null) ''
          run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kcminputrc \
            --group Libinput ${lib.concatMapStringsSep " " (part: "--group ${lib.escapeShellArg part}") (lib.splitString "/" id)} \
            --key NaturalScroll ${lib.boolToString files.kcminputrc."${group}".NaturalScroll.value}
        ''}
        run touch "$HOME/.playground-seeded"
      fi
    '';
  };
  systemd.services.display-manager = {
    requires = [ "home-manager-${user}.service" ];
    after = [ "home-manager-${user}.service" ];
  };
}
