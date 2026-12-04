# A battery-powered machine.
{
  services.power-profiles-daemon.enable = true; # AMD's recommended choice (not TLP)
  services.upower.enable = true;
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
    HandleLidSwitchDocked = "ignore";
  };

  # sched_ext CPU scheduler: LAVD, built for interactive use; --autopower
  # follows the power profile (saves power on battery, full speed on AC).
  # `scxctl get` shows what's running; `scxctl stop` falls back to the kernel's own.
  services.scx-loader = {
    enable = true;
    config = {
      default_sched = "scx_lavd";
      default_mode = "Auto";
      scheds.scx_lavd.auto_mode = [ "--autopower" ];
    };
  };
}
