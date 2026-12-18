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

  inherit (config.my) device;
  inherit (device.capabilities) battery chargeControl;
  request = config.my.power.chargeLimit;
  unsupported = battery && request != null && !chargeControl;
  reason = "Requested a battery limit of ${toString request.value}%, but ${device.id} lacks charge control.";
in
{
  options.my = {
    device.capabilities.battery = lib.mkEnableOption "battery power management";
    device.capabilities.chargeControl = lib.mkEnableOption "battery charge control";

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

    effective.chargeLimit = lib.mkOption {
      type = lib.types.nullOr chargePercent;
      readOnly = true;
      description = "Charge limit to apply on this device, or null to leave it alone.";
    };
  };

  config = {
    my.effective.chargeLimit =
      if battery && request != null && chargeControl then request.value else null;

    warnings = lib.optional (unsupported && request.allowOmission) "${reason} Leaving the limit unchanged.";
    assertions = lib.optional unsupported
      {
        assertion = request.allowOmission;
        message = "${reason} Provide charge control, allow omission or set the limit to null.";
      };

    services = lib.mkIf battery {
      power-profiles-daemon.enable = true;
      upower.enable = true;
    };
  };
}
