{ config, inputs, lib, pkgs, ... }:

{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series
    ./framework.nix
    ./storage.nix
  ];

  config = {
    services.fprintd.enable = config.my.device.fingerprint.enable;
    services.power-profiles-daemon.enable = true;
    services.upower.enable = true;

    systemd.services.framework-charge-limit = lib.mkIf (config.my.device.chargeLimit != null) {
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${lib.getExe pkgs.framework-tool} --charge-limit ${toString config.my.device.chargeLimit}";
      };
    };

    home-manager.users.${config.my.identity.username}.programs.plasma.configFile =
      lib.mkIf (config.my.desktop.environment == "plasma") {
        kcminputrc."Libinput/2362/628/PIXA3854:00 093A:0274 Touchpad" = {
          ClickMethod = 2;
          NaturalScroll = true;
          TapToClick = false;
        };
        powerdevilrc = {
          "AC/Performance".PowerProfile = "balanced";
          "AC/SuspendAndShutdown".AutoSuspendAction = 0;
          "Battery/Performance".PowerProfile = "power-saver";
        };
      };
  };
}
