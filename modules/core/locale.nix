{ config, ... }:
let
  inherit (config) my;
in
{
  nixos.modules.core = {
    time.timeZone = my.timeZone;
    i18n.defaultLocale = my.locale;
    console.keyMap = "us";
    services.xserver.xkb.layout = "us";
  };
}
