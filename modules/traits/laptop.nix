# Trait: a battery-powered machine.
{
  flake.modules.nixos.laptop = {
    services.power-profiles-daemon.enable = true; # AMD's recommended choice (not TLP)
    services.upower.enable = true;
    services.logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = "suspend";
      HandleLidSwitchDocked = "ignore";
    };
  };
}
