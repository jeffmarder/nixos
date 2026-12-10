# A battery-powered machine that also joins networks I don't control.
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

  # The nightly update (base/updates.nix) waits for AC power.
  systemd.services.nixos-upgrade.unitConfig.ConditionACPower = true;

  # On public Wi-Fi, don't offer Steam's streaming and game-transfer ports
  # (roles/gaming.nix opens them on machines that stay at home).
  programs.steam = {
    remotePlay.openFirewall = false;
    localNetworkGameTransfers.openFirewall = false;
  };
}
