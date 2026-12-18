{ lib, ... }:

let
  optionalString = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
  };
in
{
  options.my = {
    device.display = {
      connector = optionalString;
      resolution = optionalString;
    };
    display.scale = lib.mkOption {
      type = lib.types.nullOr (lib.types.addCheck lib.types.number (n: n > 0));
      default = null;
      description = "Wayland display scale factor, for example 1.7 for 170%.";
    };
  };
}
