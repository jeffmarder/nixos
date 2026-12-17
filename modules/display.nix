{ config, lib, pkgs, ... }:

let
  display = config.my.device.display;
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
}
