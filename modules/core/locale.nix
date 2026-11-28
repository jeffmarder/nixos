# Time zone, language, keyboard. A host can override any of these.
{
  nixos.modules.core =
    { lib, ... }:
    {
      time.timeZone = lib.mkDefault "America/New_York";
      i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";
      console.keyMap = lib.mkDefault "us";
      services.xserver.xkb.layout = lib.mkDefault "us";
    };
}
