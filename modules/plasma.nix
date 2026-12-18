{ config, inputs, lib, pkgs, ... }:

let
  inherit (config.my) device graphical identity terminal touchpad power;
  display = config.my.device.display // { inherit (config.my.display) scale; };
  applyScale = pkgs.writeShellApplication {
    name = "apply-display-scale";
    runtimeInputs = [ pkgs.kdePackages.libkscreen pkgs.jq ];
    text = ''
      DISPLAY_RULE=${lib.escapeShellArg (builtins.toJSON display)}
      ${builtins.readFile ./display.sh}
    '';
  };
  font = {
    family = "Noto Sans";
    pointSize = 11;
  };
  rendering = {
    antialiasing = true;
    hinting = "full";
    subpixelRendering = "rgb";
  };
in
{
  services.desktopManager.plasma6.enable = true;
  programs.kde-pim.enable = false;
  environment.plasma6.excludePackages = [ pkgs.kdePackages.discover ];

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };
  environment.systemPackages = with pkgs.kdePackages; [
    ark dolphin filelight gwenview kate kcalc kcolorchooser konsole
    krdc okular spectacle yakuake isoimagewriter
  ];

  home-manager.users.${identity.username} = {
    imports = [ inputs.plasma-manager.homeModules.plasma-manager ];
    fonts.fontconfig = rendering;

    systemd.user.services.display-scale = lib.mkIf (display.scale != null) {
      Unit = {
        Description = "Apply the device display scale";
        PartOf = [ "graphical-session.target" ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe applyScale;
        RemainAfterExit = true;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    programs.plasma = {
      enable = true;
      workspace = {
        lookAndFeel = "org.kde.breezetwilight.desktop";
        cursor.cursorFeedback = "None";
      };
      kwin.virtualDesktops = {
        number = 4;
        rows = 1;
      };
      fonts = {
        general = font;
        menu = font;
        toolbar = font;
        windowTitle = font;
        fixedWidth = font // { family = "Hack"; };
        small = font // { pointSize = 9; };
      };
      configFile = {
        # KWin's ElectricNone keeps Overview available without a hot corner.
        kwinrc."Effect-overview".BorderActivate = 9;
        kdeglobals.KDE.AnimationDurationFactor = 0.75;
        dolphinrc.General = {
          HomeUrl = config.users.users.${identity.username}.home;
          RememberOpenedTabs = false;
          GlobalViewProps = false;
          DynamicView = true;
        };
        kdeglobals.General = {
          XftAntialias = rendering.antialiasing;
          XftHintStyle = "hint${rendering.hinting}";
          XftSubPixel = rendering.subpixelRendering;
          BrowserApplication = graphical.browserDesktopFile;
          TerminalApplication = terminal.command;
          TerminalService = terminal.desktopFile;
        };
        plasmanotifyrc."Applications/org.kde.konsole" = {
          ShowBadges = false;
          ShowInHistory = false;
          ShowPopups = false;
        };
        kded5rc = {
          "Module-browserintegrationreminder".autoload = false;
          "Module-device_automounter".autoload = false;
        };
        krunnerrc = {
          General = {
            FreeFloating = true;
            RetainPriorSearch = false;
            historyBehavior = "Disabled";
          };
          PlasmaRunnerManager.migrated = true;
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
        kcminputrc = lib.optionalAttrs (device.touchpadId != null) {
          "Libinput/${device.touchpadId}" = {
            ClickMethod = { buttonAreas = 1; clickfinger = 2; }.${touchpad.clickMethod};
            NaturalScroll = touchpad.naturalScroll;
            TapToClick = touchpad.tapToClick;
          };
        };
      } // lib.optionalAttrs device.capabilities.battery {
        powerdevilrc = {
          "AC/Performance".PowerProfile = power.ac;
          "AC/SuspendAndShutdown".AutoSuspendAction = if power.suspendOnAC then 1 else 0;
          "Battery/Performance".PowerProfile = power.battery;
        };
      };
    };
  };
}
