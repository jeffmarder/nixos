# Nix itself: flakes, unfree packages, pkgs.unstable, `nh`, and where this repo lives.
{
  config,
  lib,
  inputs,
  ...
}:
{
  options.my.flakePath = lib.mkOption {
    type = lib.types.str;
    default = "/home/jsm/nixos";
    description = "Where this repo is checked out (nh and writable application settings).";
  };

  config = {
    nixpkgs = {
      hostPlatform = lib.mkDefault "x86_64-linux";
      config.allowUnfree = true;
      overlays = [
        (import ../packages) # pkgs.vocalinux, pkgs.wait-for-repo, ...
        # The system is stable (26.11); pkgs.unstable.<name> is the same
        # package from nixos-unstable, for the few that should be newer.
        (final: _: {
          unstable = import inputs.nixpkgs-unstable {
            inherit (final.stdenv.hostPlatform) system;
            config.allowUnfree = true;
          };
        })
      ];
    };

    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      # Only root is a trusted Nix user (the default). A trusted user can
      # make the daemon accept any store path, which is root in disguise.
      auto-optimise-store = true;
      warn-dirty = false;
    };

    # `nh os switch` = nixos-rebuild + a readable diff of what changed.
    # Its cleanup job is in cleanup.nix.
    programs.nh = {
      enable = true;
      flake = config.my.flakePath;
    };

    # Set at install time and never changed. It is NOT the NixOS version you run.
    system.stateVersion = lib.mkDefault "26.11";
  };
}
