{ inputs, ... }:

{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
  ];

  my.device = {
    type = "desktop";
    display.resolution = "3840x2160";
    capabilities.vulkanInference = true;
  };
}
