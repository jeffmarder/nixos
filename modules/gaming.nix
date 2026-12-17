{ config, lib, pkgs, ... }:

{
  config = lib.mkIf config.my.features.gaming.enable {
    programs.steam.enable = true;
    programs.gamemode.enable = true;
    hardware.graphics.enable32Bit = true;
    home-manager.users.${config.my.identity.username}.home.packages = [ pkgs.mangohud ];
  };
}
