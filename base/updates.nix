# Automatic updates, with NixOS's own `system.autoUpgrade`.
#
# Every night each machine builds the `main` branch of this repo from GitHub
# (never the checkout in ~/nixos) and makes it the system for the *next
# boot*; nothing changes in a running session. A failed build changes
# nothing. So pushing to `main` is how a change reaches every machine.
#
#   systemctl status nixos-upgrade          last run
#   journalctl -u nixos-upgrade             its log
#   systemctl list-timers nixos-upgrade     next run
#   sudo systemctl start nixos-upgrade      run it now
#
# A host turns it off with `system.autoUpgrade.enable = false`. Laptops only
# update on AC power (roles/laptop.nix).
{ lib, ... }:
{
  system.autoUpgrade = {
    enable = lib.mkDefault true;
    flake = "github:jeffmarder/nixos";
    operation = "boot";
    dates = lib.mkDefault "04:00";
    randomizedDelaySec = "30min";
    persistent = true; # catch up after the machine was off or asleep
  };
}
