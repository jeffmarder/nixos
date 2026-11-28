# Root builds ~/nixos (auto-upgrade; Argus's nixos-try/apply/revert), but
# the repo belongs to its user. Nix reads it with libgit2, which refuses a
# repository owned by someone else ("not owned by current user") unless git's
# safe.directory allows it. Trust exactly the flake repo, system-wide.
{ config, ... }:
let
  inherit (config.my) flakePath;
in
{
  flake.modules.nixos.core = {
    programs.git = {
      enable = true;
      config.safe.directory = flakePath;
    };
  };
}
