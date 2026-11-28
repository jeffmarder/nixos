# fw13: Framework Laptop 13, Ryzen AI 9 HX 370 (Strix Point), daily driver.
{ config, inputs, ... }:
{
  configurations.nixos.fw13.channel = "unstable"; # newest everything; stable is the default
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

    # Quieter fans than the firmware's own curve. Built-in strategies, quiet to
    # loud: laziest, lazy, medium, agile, very-agile (also deaf, aeolus).
    # Switch any time: `fw-fanctrl use medium`; `fw-fanctrl reset` goes back to
    # the default below. `fw-fanctrl pause`/`resume` hands the fans to the
    # firmware and back; if the service stops, the firmware takes over too.
    hardware.fw-fanctrl = {
      enable = true;
      settings = {
        defaultStrategy = "lazy";
        strategyOnDischarging = "laziest"; # on battery: fan stays off longest
      };
    };
  };
}
