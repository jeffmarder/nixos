{ config, ... }:

{
  my.terminal = {
    command = "kitty";
    desktopFile = "kitty.desktop";
  };

  home-manager.users.${config.my.identity.username} = {
    programs.kitty = {
      enable = true;
      settings = {
        font_size = config.my.terminal.font.size;
        cursor_blink_interval = 0;
        enable_audio_bell = false;
      };
      extraConfig = "include current-theme.conf";
    };
    xdg.configFile."kitty/current-theme.conf".source = ./kitty-theme.conf;
  };
}
