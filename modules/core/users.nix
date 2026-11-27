# User accounts. People are defined in modules/users/<name>.nix and added to a
# host by importing them (`jsm`, `guest`, ...), just like roles.
#
# Each user file sets `my.users.<name>` (account facts) and attaches that
# person's own Home Manager config. This module turns `my.users` into real
# accounts + Home Manager users.
#
# Features that need a group for their users (libvirtd, podman, ...) add it to
# `my.userGroups`; every user on that host gets it.
{
  flake.modules.nixos.core =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my;
    in
    {
      options.my = {
        users = lib.mkOption {
          description = "People with an account on this host.";
          default = { };
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                fullName = lib.mkOption { type = lib.types.str; };
                admin = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                  description = "Member of wheel: can sudo and change the system.";
                };
                extraGroups = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                };
                sshKeys = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                  description = "Public keys allowed to log in as this user over SSH.";
                };
                initialPassword = lib.mkOption {
                  type = lib.types.str;
                  default = "changeme";
                  description = "First-boot password only; change it with `passwd`.";
                };
              };
            }
          );
        };
        userGroups = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Groups every user on this host joins (added by features).";
        };
      };

      config = {
        users.users = lib.mapAttrs (_: u: {
          isNormalUser = true;
          description = u.fullName;
          extraGroups = [
            "networkmanager"
          ]
          ++ lib.optional u.admin "wheel"
          ++ cfg.userGroups
          ++ u.extraGroups;
          shell = pkgs.zsh;
          openssh.authorizedKeys.keys = u.sshKeys;
          # Later: hashedPasswordFile from sops + users.mutableUsers = false.
          inherit (u) initialPassword;
        }) cfg.users;

        # Every user gets a Home Manager config (features' shared modules apply).
        home-manager.users = lib.mapAttrs (_: _: { }) cfg.users;

        security.sudo.wheelNeedsPassword = true;

        assertions = [
          {
            assertion = lib.any (u: u.admin) (lib.attrValues cfg.users);
            message = "Host has no admin user: import one with `admin = true` (e.g. `jsm`).";
          }
        ];
      };
    };
}
