# Nix itself: flakes, binary caches, garbage collection, `nh`, and where this
# repo lives.
{
  nixos.modules.core =
    { config, lib, ... }:
    {
      options.my.flakePath = lib.mkOption {
        type = lib.types.str;
        default = "/home/jsm/nixos";
        description = "Where this repo is checked out (nh, writable app configs, sys, Argus).";
      };

      config = {
        nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
        nixpkgs.config.allowUnfree = true;

        nix.settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          trusted-users = [
            "root"
            "@wheel"
          ];
          auto-optimise-store = true;
          warn-dirty = false;
        };

        # `nh os switch` = nixos-rebuild + a readable diff of what changed.
        # Its cleanup job (old generations, store GC) is set in core/cleanup.nix.
        programs.nh = {
          enable = true;
          flake = config.my.flakePath;
        };

        # Set at install time and never changed. It is NOT the NixOS version you run.
        system.stateVersion = lib.mkDefault "26.11";
      };
    };
}
