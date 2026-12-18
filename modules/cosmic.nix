{ config, lib, ... }:

{
  config = lib.mkIf (config.my.graphical.environment == "cosmic") {
    services.desktopManager.cosmic.enable = true;
    services.displayManager.cosmic-greeter.enable = true;
  };
}
