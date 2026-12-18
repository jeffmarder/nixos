{ inputs, ... }:

{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
  ];

  my.device = {
    id = "fwdesktop";
    display.resolution = "3840x2160";
    capabilities.vulkanInference = true;
  };
}
