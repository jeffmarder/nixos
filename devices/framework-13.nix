{ config, inputs, lib, pkgs, ... }:

let
  chargeLimit = config.my.when.laptop.power.chargeLimit;
in
{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series
  ];

  my.device = {
    type = "laptop";
    display = {
      connector = "eDP-1";
      scale = 1.7;
    };
    touchpadId = "2362/628/PIXA3854:00 093A:0274 Touchpad";
    fingerprint.enable = true;
    disk = "/dev/nvme0n1";
  };

  services.fprintd.enable = config.my.device.fingerprint.enable;

  systemd.services.framework-charge-limit = lib.mkIf (config.my.device.type == "laptop" && chargeLimit != null) {
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe pkgs.framework-tool} --charge-limit ${toString chargeLimit}";
    };
  };
}
