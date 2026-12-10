# fw13: Framework Laptop 13, Ryzen AI 9 HX 370 (Strix Point). Daily driver.
{ config, inputs, ... }:
{
  imports = [
    ./hardware.nix
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series

    # What it is
    ../../roles/laptop.nix
    ../../roles/framework.nix
    # ../../roles/secure-boot.nix  # phase 2, after first boot

    # Who uses it
    ../../users/jsm

    # What it's for
    ../../roles/productivity.nix
    ../../roles/dev.nix
    ../../roles/gaming.nix
    ../../roles/ai.nix
    ../../roles/media.nix
  ];

  my.disk.device = "/dev/nvme0n1"; # one NVMe slot: always the installed SSD, whichever it is
  my.framework.chargeLimit = 80;
  services.fprintd.enable = true; # fingerprint reader

  # Fan control with fw-fanctrl's own default curve, and smoother speed
  # changes (patched: packages/fw-fanctrl.nix). Its built-in curves, quiet to
  # loud: laziest, lazy, medium, agile, very-agile. Switch any time:
  # `fw-fanctrl use medium`; `fw-fanctrl reset` goes back to the default.
  # `fw-fanctrl pause`/`resume` hands the fans to the firmware and back; if
  # the service stops, the firmware takes over too.
  hardware.fw-fanctrl.enable = true;

  # SSH in from my other machines, over NetBird only (sshd itself: base/network.nix).
  networking.firewall.interfaces.${config.services.netbird.clients.default.interface}.allowedTCPPorts =
    [ 22 ];

  # The NixOS release this machine was first installed with. It tells NixOS
  # how to treat data created back then (databases, state folders), so it
  # stays as it is when the system moves to a newer release.
  system.stateVersion = "26.11";
}
