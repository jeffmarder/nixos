{ inputs, ... }:

{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series
  ];

  disko.devices.disk.main.device = "/dev/nvme0n1";

  my.device = {
    id = "fw13";
    capabilities.battery = true;
    capabilities.backlight = true;
    capabilities.vulkanInference = true;
    display.connector = "eDP-1";
    touchpadId = "2362/628/PIXA3854:00 093A:0274 Touchpad";
  };
}
