{ config, inputs, lib, pkgs, ... }:

let
  chargeLimit = config.my.effective.chargeLimit;
in
{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series
  ];

  my.device = {
    type = "laptop";
    capabilities.vulkanInference = true;
    capabilities.chargeControl = true;
    display.connector = "eDP-1";
    touchpadId = "2362/628/PIXA3854:00 093A:0274 Touchpad";
    disk = "/dev/nvme0n1";
  };

  services.fprintd.enable = true;

  systemd.services.framework-charge-limit = lib.mkIf (chargeLimit != null) {
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe pkgs.framework-tool} --charge-limit ${toString chargeLimit}";
    };
  };
}
