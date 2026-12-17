{ config, lib, pkgs, ... }:

let
  optionalString = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
  };
  display = config.my.device.display // { inherit (config.my.display) scale; };
  enable = config.my.graphical.environment == "plasma" && display.scale != null;
  applyScale = pkgs.writeShellApplication {
    name = "apply-display-scale";
    runtimeInputs = [ pkgs.kdePackages.libkscreen pkgs.jq ];
    text = ''
      DISPLAY_RULE=${lib.escapeShellArg (builtins.toJSON display)}
      ${builtins.readFile ./display.sh}
    '';
  };
in
{
  options.my = {
    device.display = {
      connector = optionalString;
      resolution = optionalString;
    };
    display.scale = lib.mkOption {
      type = lib.types.nullOr (lib.types.addCheck lib.types.number (n: n > 0));
      default = null;
      description = "Wayland display scale factor, for example 1.7 for 170%.";
    };
  };

  config = {
    home-manager.users.${config.my.identity.username} = lib.mkIf enable {
      systemd.user.services.display-scale = {
        Unit = {
          Description = "Apply the device display scale";
          PartOf = [ "graphical-session.target" ];
          ConditionEnvironment = "WAYLAND_DISPLAY";
        };
        Service = {
          Type = "oneshot";
          ExecStart = lib.getExe applyScale;
          RemainAfterExit = true;
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
  };
}
