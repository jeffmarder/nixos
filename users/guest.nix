# A shared, non-admin account (e.g. for whoever uses the family PC).
#
# To add a person: `just new-user <name> "<Full Name>"` (or copy this file),
# then add `users.<name>` to a host's imports. Things only they should have
# go in their home-manager section below (apps, Plasma tweaks, ...).
{
  users.users.guest = {
    isNormalUser = true;
    description = "Guest";
    extraGroups = [ "networkmanager" ];
    initialPassword = "changeme"; # first boot only; then `passwd`
  };

  # Listing them here is what gives them the shared setup (shell, terminal, ...).
  home-manager.users.guest = {
    # e.g. home.packages = [ pkgs.tuxpaint ];
  };
}
