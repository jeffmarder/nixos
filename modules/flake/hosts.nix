# Turns `configurations.nixos.<host>.module` into `nixosConfigurations.<host>`.
#
# Host files (modules/hosts/*) only declare a module. This file does the
# `nixosSystem` call, so adding a host is just adding a directory.
{
  lib,
  config,
  inputs,
  ...
}:
{
  options.configurations.nixos = lib.mkOption {
    description = "NixOS hosts. Each value is a module composed from features, roles and traits.";
    default = { };
    type = lib.types.lazyAttrsOf (
      lib.types.submodule {
        options.module = lib.mkOption { type = lib.types.deferredModule; };
      }
    );
  };

  config.flake.nixosConfigurations = lib.mapAttrs (
    name: host:
    inputs.nixpkgs.lib.nixosSystem {
      modules = [
        host.module
        { networking.hostName = lib.mkDefault name; }
      ];
    }
  ) config.configurations.nixos;
}
