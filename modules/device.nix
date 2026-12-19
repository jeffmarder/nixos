# Everything a device file can declare about its hardware.
{ lib, ... }:

let
  optionalString = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
  };
in
{
  options.my.device = {
    id = lib.mkOption {
      type = lib.types.nonEmptyStr;
      readOnly = true;
      description = "Stable device identifier shared by all environments on this device.";
    };
    touchpadId = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = null;
      description = "libinput identifier of the built-in touchpad, or null without one.";
    };
    display = {
      connector = optionalString;
      resolution = optionalString;
    };
    capabilities = {
      battery = lib.mkEnableOption "battery power management";
      backlight = lib.mkEnableOption "display backlight control";
      vulkanInference = lib.mkEnableOption "the Vulkan inference backend";
    };
  };
}
