{ inputs, ... }:

{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
  ];

  my.device = {
    type = "desktop";
    display = {
      resolution = "3840x2160";
      scale = 2.0;
    };
    localInference.enable = true;
  };
}
