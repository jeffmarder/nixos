{ config, lib, ... }:

let
  powerProfile = lib.mkOption {
    type = lib.types.enum [ "power-saver" "balanced" "performance" ];
  };
in
{
  options.my.power = {
    ac = powerProfile;
    battery = powerProfile;
    suspendOnAC = lib.mkOption { type = lib.types.bool; };
  };

  config.services = lib.mkIf config.my.device.capabilities.battery {
    power-profiles-daemon.enable = true;
    upower.enable = true;
  };
}
