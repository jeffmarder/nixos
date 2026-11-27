# fw13: Framework Laptop 13, Ryzen AI 9 HX 370 (Strix Point), daily driver.
{ config, inputs, ... }:
{
  configurations.nixos.fw13.module = {
    imports =
      with config.aspects.nixos;
      [
        # what kind of machine
        core
        disk
        laptop
        framework
        # who uses it
        jsm
        # what I do on it
        workstation
        personal
        productivity
        dev
        gaming
        ai
        media
        # secure-boot   # phase 2, after first boot (see features/system/secure-boot.nix)
      ]
      ++ [
        inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series
        ./_hardware.nix
      ];

    # ---- host-specific settings ----------------------------------------
    my.disk.device = "/dev/nvme0n1"; # TODO: use the /dev/disk/by-id/nvme-... path
    my.framework.chargeLimit = 80;
    services.fprintd.enable = true; # fingerprint reader
  };
}
