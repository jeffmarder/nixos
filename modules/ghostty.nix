{ config, ... }:

{
  my.terminal = {
    command = "ghostty";
    desktopFile = "com.mitchellh.ghostty.desktop";
  };

  home-manager.users.${config.my.identity.username}.programs.ghostty = {
    enable = true;
    # Launch Ghostty on demand, without a background instance from login.
    systemd.enable = false;
    settings.font-size = config.my.terminal.font.size;
  };
}
