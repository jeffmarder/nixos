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
  security.sudo = {
    wheelNeedsPassword = true;
    execWheelOnly = true; # only admins can even run sudo
  };

  # Root has no password and can't log in anywhere; admins use sudo. (If the
  # system ever won't boot, pick an older generation in the boot menu.)
  users.users.root.hashedPassword = "!";

  assertions = [
    {
      assertion = lib.any (u: u.isNormalUser && lib.elem "wheel" u.extraGroups) (
        lib.attrValues config.users.users
      );
      message = "Host has no admin (a user in `wheel`): import one, e.g. users/jsm.";
    }
  ];
}
