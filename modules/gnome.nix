{ config, lib, pkgs, ... }:

let
  inherit (config.my) device graphical identity;
  inherit (config.my.when.laptop) power touchpad;
  extensions = with pkgs.gnomeExtensions; [
    clipboard-indicator
    appindicator
    blur-my-shell
  ];
in
{
  config = lib.mkIf (graphical.environment == "gnome") {
    services.desktopManager.gnome.enable = true;
    services.displayManager.gdm.enable = true;
    environment.sessionVariables.GNOME_SHELL_SLOWDOWN_FACTOR = "0.85";

    home-manager.users.${identity.username} = {
      home.packages = extensions;
      dconf.settings = {
        "org/gnome/shell" = {
          disable-user-extensions = false;
          enabled-extensions = map (extension: extension.extensionUuid) extensions;
        };
        "org/gnome/shell/extensions/clipboard-indicator".cache-only-favorites = true;
        "org/gnome/mutter".dynamic-workspaces = true;
      } // lib.optionalAttrs (device.type == "laptop") {
        "org/gnome/desktop/peripherals/touchpad" = {
          click-method = { buttonAreas = "areas"; clickfinger = "fingers"; }.${touchpad.clickMethod};
          natural-scroll = touchpad.naturalScroll;
          tap-to-click = touchpad.tapToClick;
        };
        "org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type =
          if power.suspendOnAC then "suspend" else "nothing";
      };
    };
  };
}
