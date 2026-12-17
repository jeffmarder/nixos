{ config, lib, ... }:

let
  inherit (config.my) device graphical identity;
  inherit (config.my.when.laptop) power touchpad;
in
{
  config = lib.mkIf (device.type == "laptop") {
    services.power-profiles-daemon.enable = true;
    services.upower.enable = true;

    home-manager.users.${identity.username}.programs.plasma.configFile =
      lib.mkIf (graphical.environment == "plasma") {
        kcminputrc = lib.optionalAttrs (device.touchpadId != null) {
          "Libinput/${device.touchpadId}" = {
            ClickMethod = { buttonAreas = 1; clickfinger = 2; }.${touchpad.clickMethod};
            NaturalScroll = touchpad.naturalScroll;
            TapToClick = touchpad.tapToClick;
          };
        };
        powerdevilrc = {
          "AC/Performance".PowerProfile = power.ac;
          "AC/SuspendAndShutdown".AutoSuspendAction = if power.suspendOnAC then 1 else 0;
          "Battery/Performance".PowerProfile = power.battery;
        };
      };
  };
}
