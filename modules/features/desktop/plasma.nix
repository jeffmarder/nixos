# KDE Plasma 6 on Wayland + the KDE apps I use.
#
# plasma-manager writes KDE's config files on each activation instead of
# replacing them with read-only links, so System Settings still works. What's
# declared here wins on the next switch; everything else stays yours to click.
# To pull current settings into Nix:  nix run github:nix-community/plasma-manager -- rc2nix
{ config, inputs, ... }:
let
  top = config;
in
{
  flake.modules.nixos.plasma =
    { pkgs, ... }:
    {
      services.desktopManager.plasma6.enable = true;
      services.displayManager.sddm = {
        enable = true;
        wayland.enable = true;
      };

      programs.partition-manager.enable = true;
      programs.kdeconnect.enable = false;
      programs.kde-pim.enable = false; # Akonadi/KMail/Kontact: on by default, unused

      environment.systemPackages = with pkgs.kdePackages; [
        kcalc
        kcolorchooser
        filelight
        isoimagewriter
        krdc
        yakuake
        ksystemlog
        kfind
        kdialog
        kwalletmanager
        ffmpegthumbs
        kdegraphics-thumbnailers
        pkgs.btrfs-assistant
        pkgs.mission-center
      ];

      home-manager.sharedModules = [ top.aspects.homeManager.plasma ];
    };

  flake.modules.homeManager.plasma = {
    imports = [ inputs.plasma-manager.homeModules.plasma-manager ];

    programs.plasma = {
      enable = true;
      workspace.lookAndFeel = "org.kde.breezetwilight.desktop";

      configFile = {
        kdeglobals.General.BrowserApplication = "vivaldi-stable.desktop";

        # from ~/.dotfiles/krunner
        krunnerrc = {
          General = {
            FreeFloating = true;
            RetainPriorSearch = false;
            historyBehavior = "Disabled";
          };
          Plugins = {
            baloosearchEnabled = true;
            browserhistoryEnabled = false;
            browsertabsEnabled = false;
            krunner_appstreamEnabled = false;
            krunner_bookmarksrunnerEnabled = false;
            krunner_katesessionsEnabled = false;
            krunner_konsoleprofilesEnabled = false;
            krunner_recentdocumentsEnabled = false;
            krunner_webshortcutsEnabled = false;
            "org.kde.activities2Enabled" = false;
          };
          "Plugins/Favorites".plugins =
            "krunner_sessions,krunner_powerdevil,krunner_services,krunner_systemsettings";
        };
      };
    };
  };
}
