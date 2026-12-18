{ config, pkgs, ... }:

{
  my.terminal = {
    command = "ghostty";
    desktopFile = "com.mitchellh.ghostty.desktop";
  };

  home-manager.users.${config.my.identity.username} = {
    home.packages = [ pkgs.ghostty ];
    xdg.configFile."ghostty/config".text = ''
      font-size = ${toString config.my.terminal.font.size}
    '';
  };
}
