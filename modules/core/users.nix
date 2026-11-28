# What every account shares. Each person's file (modules/users/<name>) sets
# their own `users.users.<name>` (plain NixOS) and Home Manager config; a host
# gets an account by importing that person.
{
  nixos.modules.core =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      users.defaultUserShell = pkgs.zsh;
      security.sudo.wheelNeedsPassword = true;

      assertions = [
        {
          assertion = lib.any (u: u.isNormalUser && lib.elem "wheel" u.extraGroups) (
            lib.attrValues config.users.users
          );
          message = "Host has no admin (a user in `wheel`): import one, e.g. `jsm`.";
        }
      ];
    };
}
