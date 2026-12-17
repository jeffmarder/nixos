{ config, lib, pkgs, ... }:

{
  home-manager.users.${config.my.identity.username} = lib.mkIf (config.my.desktop.terminal == "ghostty") {
    home.packages = [ pkgs.ghostty ];
    xdg.configFile."ghostty/config".text = ''
      font-size = ${toString config.my.desktop.font.size}
    '';
  };
}
