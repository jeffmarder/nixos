# Trait: a battery-powered machine.
{
  nixos.modules.laptop = {
    services.power-profiles-daemon.enable = true; # AMD's recommended choice (not TLP)
    services.upower.enable = true;
    services.logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = "suspend";
      HandleLidSwitchDocked = "ignore";
    };
  };
}
