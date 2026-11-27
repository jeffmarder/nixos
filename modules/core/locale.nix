{ config, ... }:
let
  inherit (config) my;
in
{
  flake.modules.nixos.core = {
    time.timeZone = my.timeZone;
    i18n.defaultLocale = my.locale;
    console.keyMap = "us";
    services.xserver.xkb.layout = "us";
  };
}
