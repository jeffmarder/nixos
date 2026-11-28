# Turns `nixos.configurations.<host>` into `nixosConfigurations.<host>`.
#
# Host files (modules/hosts/*) only declare a module and pick a channel. This
# file does the `nixosSystem` call and adds `core` to every host, so adding a
# host is just adding a directory.
{
  lib,
  config,
  inputs,
  ...
}:
let
  # Each channel is a matching nixpkgs + Home Manager + Stylix set (see flake.nix).
  channels = {
    stable = {
      nixpkgs = inputs.nixpkgs-stable;
      home-manager = inputs.home-manager-stable;
      stylix = inputs.stylix-stable;
    };
    unstable = {
      inherit (inputs) nixpkgs home-manager stylix;
    };
  };
in
{
  options.nixos.configurations = lib.mkOption {
    description = "NixOS hosts: the roles and users each one imports, plus its own settings.";
    default = { };
    type = lib.types.lazyAttrsOf (
      lib.types.submodule {
        options.module = lib.mkOption { type = lib.types.deferredModule; };
        options.channel = lib.mkOption {
          type = lib.types.enum (lib.attrNames channels);
          default = "stable";
          description = ''
            Which nixpkgs this host runs. stable: the current NixOS release,
            security and bug fixes only, settings change twice a year.
            unstable: rolling, newest versions, updates more often break the
            build (the old system keeps running).
          '';
        };
      }
    );
  };

  config.flake.nixosConfigurations = lib.mapAttrs (
    name: host:
    let
      ch = channels.${host.channel};
    in
    ch.nixpkgs.lib.nixosSystem {
      modules = [
        ch.home-manager.nixosModules.home-manager
        # Inert until a host enables it (the `theme` feature). It's added here,
        # not in that feature, because it has to match the host's channel.
        ch.stylix.nixosModules.stylix
        config.nixos.modules.core
        host.module
        {
          options.my.channel = lib.mkOption {
            type = lib.types.str;
            readOnly = true;
            description = "The channel this host was built from (set in its host file).";
          };
          config = {
            my.channel = host.channel;
            networking.hostName = lib.mkDefault name;
          };
        }
      ];
    }
  ) config.nixos.configurations;
}
