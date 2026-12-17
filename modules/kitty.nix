{ config, lib, pkgs, ... }:

{
  home-manager.users.${config.my.identity.username} = lib.mkIf (config.my.graphical.terminal == "kitty") {
    home.packages = [ pkgs.kitty ];
    xdg.configFile = {
      "kitty/kitty.conf".text = ''
        font_size ${toString config.my.graphical.font.size}
        cursor_blink_interval 0
        enable_audio_bell no
        include current-theme.conf
      '';
      "kitty/current-theme.conf".source = ./kitty-theme.conf;
    };
  };
}
