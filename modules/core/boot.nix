# Bootloader, kernel, initrd. Secure Boot is a separate feature (features/system/secure-boot.nix).
{
  flake.modules.nixos.core =
    { lib, pkgs, ... }:
    {
      boot = {
        loader = {
          systemd-boot = {
            enable = lib.mkDefault true;
            configurationLimit = 15;
          };
          efi.canTouchEfiVariables = true;
        };
        # New AMD hardware (Strix Point / Strix Halo, MT7925 Wi-Fi) wants recent kernels.
        kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
      };

      zramSwap = {
        enable = true;
        memoryPercent = 50;
        algorithm = "zstd";
      };
    };
}
