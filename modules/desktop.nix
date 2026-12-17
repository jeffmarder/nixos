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
  systemd.services.flathub = {
    description = "Add Flathub to the system Flatpak installation";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    path = [ config.services.flatpak.package pkgs.gnugrep ];
    serviceConfig = {
      Type = "oneshot";
      Restart = "on-failure";
      RestartSec = "1min";
    };
    script = ''
      # Flatpak fetches the remote file even with --if-not-exists. Keep repeat boots offline.
      remotes=$(flatpak remotes --system --show-disabled --columns=name)
      if ! grep -Fxq flathub <<< "$remotes"; then
        flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
      fi
    '';
  };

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
