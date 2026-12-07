# My KDE Plasma setup, applied wherever I log in to Plasma.
#
# plasma-manager writes these into KDE's own config files on each switch, so
# System Settings keeps working: what's declared here wins on the next switch,
# everything else stays clickable. Exception: the panel layout below is owned
# by this file (a changed declaration rebuilds the panel).
#
# To find the name of a setting you changed in System Settings, diff the files
# in ~/.config before/after, or dump them all as Nix:
#   nix run github:nix-community/plasma-manager -- rc2nix
{ lib, pkgs, ... }:
let
  prefs = builtins.fromJSON (builtins.readFile ./plasma-preferences.json);
in
{
  home-manager.users.jsm.programs.plasma = {
    enable = true;

    workspace = {
      lookAndFeel = "org.kde.breezetwilight.desktop";
      cursor.cursorFeedback = "None"; # no bouncing/blinking cursor while apps start
    };

    # Noto Sans one size up from Plasma's default (10).
    fonts =
      let
        noto = size: {
          family = "Noto Sans";
          pointSize = size;
        };
      in
      {
        general = noto 11;
        menu = noto 11;
        toolbar = noto 11;
        windowTitle = noto 11;
        small = noto 9;
        fixedWidth = {
          family = "Hack";
          pointSize = 11;
        };
      };

    # The Framework 13's touchpad (same IDs on this laptop and fw13). Other
    # machines don't have it, so this does nothing there.
    input.touchpads = [
      {
        enable = true;
        name = "PIXA3854:00 093A:0274 Touchpad";
        vendorId = "093a";
        productId = "0274";
        naturalScroll = true;
        tapToClick = false;
        rightClickMethod = "twoFingers"; # click with two fingers = right click
      }
    ];

    # Tiling (Meta+T) needs nothing here: my 25/50/25 three-column layout is
    # KWin's built-in default for every desktop and screen.
    kwin.virtualDesktops = {
      number = 4;
      rows = 1;
    };

    # Plugged in: balanced, never sleep on its own. Battery: power saver.
    powerdevil = {
      AC = {
        powerProfile = "balanced";
        autoSuspend.action = "nothing";
      };
      battery.powerProfile = "powerSaving";
    };

    # Alt by itself toggles voice typing. Vocalinux (users/jsm/apps.nix) can't
    # grab keys on Wayland, so KDE calls its D-Bus toggle.
    hotkeys.commands.toggle-vocalinux = {
      name = "Toggle Vocalinux";
      key = "Alt";
      command = "${lib.getExe' pkgs.glib "gdbus"} call --session --dest com.vocalinux.Vocalinux --object-path /com/vocalinux/Vocalinux --method com.vocalinux.Vocalinux.Toggle";
    };

    krunner = {
      position = "center";
      historyBehavior = "disabled";
    };

    # The standard bottom panel, with my app menu and pinned apps.
    panels = [
      {
        location = "bottom";
        height = 46;
        floating = false;
        widgets = [
          {
            kickoff = {
              sortAlphabetically = true;
              showButtonsFor = "power"; # suspend, hibernate, restart, shut down
              settings.General.switchCategoryOnHover = true;
            };
          }
          "org.kde.plasma.pager"
          {
            iconTasks = {
              launchers = [
                "applications:kitty.desktop"
                "applications:org.kde.dolphin.desktop"
                "applications:vivaldi-stable.desktop"
                "applications:codium.desktop"
              ];
              behavior.grouping.clickAction = "showTooltips";
            };
          }
          "org.kde.plasma.marginsseparator"
          "org.kde.plasma.systemtray"
          "org.kde.plasma.digitalclock"
          "org.kde.plasma.showdesktop"
        ];
      }
    ];

    configFile = {
      kdeglobals.General = {
        BrowserApplication = "vivaldi-stable.desktop";
        # Default terminal (Dolphin's "Open Terminal", Kickoff's terminal apps).
        TerminalApplication = "kitty";
        TerminalService = "kitty.desktop";
      };

      # Background services (System Settings > Background Services).
      kded5rc = {
        "Module-device_automounter".autoload = false; # don't mount USB drives by itself
        "Module-browserintegrationreminder".autoload = false; # no "install browser integration" nag
      };

      dolphinrc.General.RememberOpenedTabs = prefs.RememberOpenedTabs; # Dolphin starts fresh

      spectaclerc.General.ocrLanguages = "eng"; # text recognition in screenshots

      # No hot corner: the mouse in the top-left corner doesn't open Overview
      # (9 = no screen edge). Meta+W still does.
      kwinrc."Effect-overview".BorderActivate = 9;

      # Per-app notification settings (System Settings > Notifications).
      # kitty: no popups, nothing kept in history, no badge on its icon.
      plasmanotifyrc."Applications/kitty" = {
        Seen = true;
        ShowPopups = false;
        ShowInHistory = false;
        ShowBadges = false;
      };

      krunnerrc = {
        General.RetainPriorSearch = prefs.RetainPriorSearch;
        # Search sources: files, apps, settings, power/session actions; no
        # browser history/tabs, bookmarks, recent docs, web shortcuts, store.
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
}
