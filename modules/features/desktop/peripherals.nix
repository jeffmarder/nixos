# Bluetooth and printing.
{
  flake.modules.nixos.peripherals =
    { pkgs, ... }:
    {
      hardware.bluetooth = {
        enable = true;
        powerOnBoot = true;
      };

      services.printing = {
        enable = true;
        drivers = [ pkgs.hplip ];
      };
      # Network printers (e.g. the HP LaserJet P2035n) are found via mDNS (core avahi).
      # The Brother label printer is its own feature: label-printer.nix.
    };
}
