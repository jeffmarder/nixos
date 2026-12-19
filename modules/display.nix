{ lib, ... }:

{
  options.my.display.scale = lib.mkOption {
    type = lib.types.nullOr (lib.types.addCheck lib.types.number (n: n > 0));
    default = null;
    description = "Wayland display scale factor, for example 1.7 for 170%.";
  };
}
