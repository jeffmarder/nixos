# A shared, non-admin account (e.g. for whoever uses the family machine).
#
# To add a person: `just new-user <name> "<Full Name>"` (or copy this file),
# then add `<name>` to a host's imports. Put things only they should have in
# their Home Manager section below (apps, Plasma tweaks, ...).
{ lib, config, ... }:
let
  name = "guest";
in
{
  options.nixos.modules.${name} = lib.mkOption {
    type = lib.types.deferredModule;
    description = "Guest: a shared non-admin account.";
  };
  options.homeManager.modules.${name} = lib.mkOption {
    type = lib.types.deferredModule;
    default = { };
    description = "Guest's Home Manager config.";
  };

  config.nixos.modules.${name} = {
    users.users.${name} = {
      isNormalUser = true;
      description = "Guest";
      extraGroups = [ "networkmanager" ];
      initialPassword = "changeme"; # first boot only; then `passwd`
    };
    home-manager.users.${name}.imports = [ config.homeManager.modules.${name} ];
  };

  config.homeManager.modules.${name} = {
    # e.g. home.packages = [ pkgs.tuxpaint ];
  };
}
