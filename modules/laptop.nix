{ config, lib, ... }:

let
  omittable = type: lib.types.coercedTo type (value: { inherit value; }) (lib.types.submodule {
    options = {
      value = lib.mkOption { inherit type; };
      allowOmission = lib.mkOption { type = lib.types.bool; default = false; };
    };
  });
  chargePercent = lib.types.ints.between 50 100;
  powerProfile = lib.mkOption {
    type = lib.types.enum [ "power-saver" "balanced" "performance" ];
  };

  inherit (config.my) device graphical identity;
  inherit (config.my.when.laptop) power touchpad;
  laptop = device.type == "laptop";
  request = power.chargeLimit;
  unsupported = laptop && request != null && !device.capabilities.chargeControl;
  reason = "Requested a battery limit of ${toString request.value}%, but ${device.id} lacks charge control.";
in
{
  options.my = {
    device.touchpadId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    device.capabilities.chargeControl = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether the device implements a battery charge limit.";
    };

    when.laptop = {
      touchpad = {
        clickMethod = lib.mkOption { type = lib.types.enum [ "buttonAreas" "clickfinger" ]; };
        naturalScroll = lib.mkOption { type = lib.types.bool; };
        tapToClick = lib.mkOption { type = lib.types.bool; };
      };
      power = {
        ac = powerProfile;
        battery = powerProfile;
        suspendOnAC = lib.mkOption { type = lib.types.bool; };
        chargeLimit = lib.mkOption {
          type = lib.types.nullOr (omittable chargePercent);
          default = null;
          description = "Requested battery charge limit in percent, or null to leave it alone.";
        };
      };
    };

    effective.chargeLimit = lib.mkOption {
      type = lib.types.nullOr chargePercent;
      readOnly = true;
      description = "Charge limit to apply on this device, or null to leave it alone.";
    };
  };

  config = {
    my.effective.chargeLimit =
      if laptop && request != null && device.capabilities.chargeControl then request.value else null;

    warnings = lib.optional (unsupported && request.allowOmission) "${reason} Leaving the limit unchanged.";
    assertions = lib.optional unsupported
      {
        assertion = request.allowOmission;
        message = "${reason} Provide charge control, allow omission or set the limit to null.";
      };

    services = lib.mkIf laptop {
      power-profiles-daemon.enable = true;
      upower.enable = true;
    };

    home-manager.users.${identity.username}.programs.plasma.configFile =
      lib.mkIf (laptop && graphical.environment == "plasma") {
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
