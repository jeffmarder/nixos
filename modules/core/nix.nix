# Nix itself: flakes, binary caches, garbage collection, `nh`.
{ config, ... }:
let
  inherit (config) my;
in
{
  flake.modules.nixos.core =
    { lib, ... }:
    {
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
      # It also replaces nix.gc with smarter cleanup that keeps recent generations.
      programs.nh = {
        enable = true;
        flake = my.flakePath;
        clean = {
          enable = true;
          extraArgs = "--keep-since 14d --keep 10";
        };
      };

      # Set at install time and never changed. It is NOT the NixOS version you run.
      system.stateVersion = lib.mkDefault "26.11";
    };
}
