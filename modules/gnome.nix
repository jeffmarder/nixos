{ config, lib, pkgs, ... }:

let
  inherit (config.my) device identity power touchpad;
  extensions = with pkgs.gnomeExtensions; [
    clipboard-indicator
    appindicator
    blur-my-shell
  ];
in
{
  services.desktopManager.gnome.enable = true;
  services.displayManager.gdm.enable = true;
  environment.sessionVariables.GNOME_SHELL_SLOWDOWN_FACTOR = "0.85";

  environment.systemPackages = extensions;

  home-manager.users.${identity.username} = {
    dconf.settings = {
      # Plasma's kde-gtk-config writes Breeze into these shared keys at login.
      "org/gnome/desktop/interface" = {
        cursor-theme = "Adwaita";
        icon-theme = "Adwaita";
      };
      "org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = map (extension: extension.extensionUuid) extensions;
      };
      "org/gnome/shell/extensions/clipboard-indicator".cache-only-favorites = true;
      "org/gnome/mutter".dynamic-workspaces = true;
    } // lib.optionalAttrs (device.touchpadId != null) {
      "org/gnome/desktop/peripherals/touchpad" = {
        click-method = { buttonAreas = "areas"; clickfinger = "fingers"; }.${touchpad.clickMethod};
        natural-scroll = touchpad.naturalScroll;
        tap-to-click = touchpad.tapToClick;
      };
    } // lib.optionalAttrs device.capabilities.battery {
      "org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type =
        if power.suspendOnAC then "suspend" else "nothing";
    };
  };
}
