# A shared, non-admin account (e.g. for whoever uses the family PC).
#
# To add a person: copy this file to users/<name>.nix, change the names,
# then add `../../users/<name>.nix` to a host's imports. Things only they should have
# go in their home-manager section below (apps, Plasma tweaks, ...).
{
  users.users.guest = {
    isNormalUser = true;
    description = "Guest";
    extraGroups = [ "networkmanager" ];
  };

  # Listing them here is what gives them the shared setup (shell, terminal, ...).
  home-manager.users.guest = {
    # e.g. home.packages = [ pkgs.tuxpaint ];
  };
}
