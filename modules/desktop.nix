{ config, lib, pkgs, ... }:

let
  desktop = config.my.desktop;
  browser = {
    vivaldi = "vivaldi-stable.desktop";
    firefox = "firefox.desktop";
  }.${desktop.browser};
in
{
  programs.firefox.enable = true;
  environment.systemPackages = with pkgs; [
    vivaldi brave google-chrome wl-clipboard vlc
  ];
  fonts.packages = with pkgs; [ noto-fonts noto-fonts-color-emoji jetbrains-mono hack-font ];
  services.flatpak.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  home-manager.users.${config.my.identity.username} = {
    programs.plasma.configFile.kdeglobals.General.BrowserApplication =
      lib.mkIf (desktop.environment == "plasma") browser;
    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "text/html" = browser;
        "x-scheme-handler/http" = browser;
        "x-scheme-handler/https" = browser;
      };
    };
  };
}
