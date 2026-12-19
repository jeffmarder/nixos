{ config, inputs, lib, pkgs, ... }:

let
  launchInfo = lib.mkOption {
    type = lib.types.nonEmptyStr;
    readOnly = true;
  };
in
{
  imports = [ inputs.nix-flatpak.nixosModules.nix-flatpak ];

  options.my = {
    graphical.browser = lib.mkOption { type = lib.types.enum [ "vivaldi" "firefox" ]; };
    graphical.browserDesktopFile = launchInfo;
    terminal = {
      font.size = lib.mkOption { type = lib.types.ints.positive; };
      command = launchInfo;
      desktopFile = launchInfo;
    };
  };

  config = {
    my.graphical.browserDesktopFile = {
      vivaldi = "vivaldi-stable.desktop";
      firefox = "firefox.desktop";
    }.${config.my.graphical.browser};

    environment.sessionVariables = {
      BROWSER = config.my.graphical.browser;
      TERMINAL = config.my.terminal.command;
    };

    programs.firefox.enable = true;
    environment.systemPackages = with pkgs; [
      vivaldi brave google-chrome wl-clipboard vlc
    ];
    fonts.packages = with pkgs; [ noto-fonts noto-fonts-color-emoji jetbrains-mono hack-font ];

    # nix-flatpak adds Flathub by default and installs the Flatpaks listed here.
    # Flatpaks installed by hand are left alone.
    services.flatpak = {
      enable = true;
      packages = [ ];
    };

    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    home-manager.users.${config.my.identity.username} = { lib, ... }: {
      # Applications register their own URL handlers in this file.
      home.activation.browserDefaults = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        for mime in text/html x-scheme-handler/http x-scheme-handler/https; do
          run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
            --file "$HOME/.config/mimeapps.list" --group 'Default Applications' \
            --key "$mime" ${lib.escapeShellArg config.my.graphical.browserDesktopFile}
        done
      '';
    };
  };
}
