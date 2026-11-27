# A shared, non-admin account (e.g. for whoever uses the family machine).
#
# To add a person: copy this file to modules/users/<name>.nix, change `name`
# and `fullName`, and add `<name>` to a host's imports. Put things only they
# should have in their Home Manager section below (apps, Plasma tweaks, ...).
{ config, ... }:
let
  top = config;
  name = "guest";
in
{
  flake.modules.nixos.guest = {
    my.users.${name} = {
      fullName = "Guest";
    };
    home-manager.users.${name}.imports = [ top.aspects.homeManager.guest ];
  };

  flake.modules.homeManager.guest = {
    # e.g. home.packages = [ pkgs.tuxpaint ];
  };
}
