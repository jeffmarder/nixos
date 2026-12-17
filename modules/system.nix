{ config, lib, pkgs, ... }:

let
  system = config.my.system;
in
{
  options.my.system.printing.enable = lib.mkEnableOption "printing and printer discovery";

  config = {
    services.printing = lib.mkIf system.printing.enable {
      enable = true;
      drivers = [ pkgs.hplip ];
    };
    services.avahi = lib.mkIf system.printing.enable {
      enable = true;
      nssmdns4 = true;
    };
  };
}
