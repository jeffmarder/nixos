{ config, lib, pkgs, ... }:

let
  system = config.my.system;
in
{
  hardware.bluetooth.enable = system.bluetooth.enable;
  services.printing = lib.mkIf system.printing.enable {
    enable = true;
    drivers = [ pkgs.hplip ];
  };
  services.avahi = lib.mkIf system.printing.enable {
    enable = true;
    nssmdns4 = true;
  };
}
