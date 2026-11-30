# What every account shares. People are in users/: a host gets an account by
# importing that person's file.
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
      message = "Host has no admin (a user in `wheel`): import one, e.g. users/jsm.";
    }
  ];
}
