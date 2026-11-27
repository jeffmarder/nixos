# Facts shared by every module. People live in modules/users/.
{ lib, ... }:
{
  options.my = lib.mkOption {
    description = "Flake-wide facts (where the repo lives, locale).";
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
  };

  config.my = {
    # Where this repo is checked out on every machine. Used by `nh` and by
    # the mutable dotfiles in ./config (see modules/core/mutable-config.nix).
    flakePath = "/home/jsm/Work/nixos";

    timeZone = "America/New_York";
    locale = "en_US.UTF-8";
  };
}
