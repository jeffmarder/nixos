{ config, lib, ... }:
{
  # The copied disk was seeded by the normal login.
  home-manager.users.${config.my.identity.username}.programs.plasma.configFile.kdeglobals.KDE.AnimationDurationFactor =
    lib.mkForce { persistent = true; };
}
