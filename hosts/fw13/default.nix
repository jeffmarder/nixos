# fw13: Framework Laptop 13, Ryzen AI 9 HX 370 (Strix Point). Daily driver.
{
  inputs,
  roles,
  users,
  ...
}:
{
  imports = with roles; [
    ./hardware.nix
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series

    laptop
    framework
    # secure-boot  # phase 2, after first boot

    users.jsm

    productivity
    dev
    gaming
    ai
    media
  ];

  my.disk.device = "/dev/nvme0n1"; # one NVMe slot: always the installed SSD, whichever it is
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
}
