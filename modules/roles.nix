# The words a host uses to say what it is and what it's for.
#
# Each role is a NixOS module (`nixos.modules.<role>`) plus a Home Manager
# module for every user on the host (`homeManager.modules.<role>`). Any file
# can add to them; by convention a role's files are in modules/<role>
# (one file or a folder), and `core` is modules/core/.
#
# Adding a role: a line here, then files that write `nixos.modules.<role>`.
{ lib, config, ... }:
let
  roles = {
    core = "Every host, added automatically: Nix, boot, disk, users, network, shell, the Plasma desktop.";
    laptop = "Runs on battery: power profiles, lid switch.";
    framework = "Framework hardware: firmware updates, fan control, charge limit.";
    vm-guest = "Runs as a QEMU/KVM guest.";
    productivity = "Office, notes, backups.";
    dev = "Software development: editors, toolchains, containers, VMs.";
    gaming = "Steam and other game launchers.";
    ai = "AI assistants (CLIs and apps).";
    local-llm = "Run language models on this machine's GPU.";
    media = "Media production: audio, video, images.";
    secure-boot = "Secure Boot via lanzaboote (phase 2 of an install).";
  };
in
{
  options.nixos.modules = lib.mapAttrs (
    name: description:
    lib.mkOption {
      type = lib.types.deferredModule;
      default = { };
      inherit description;
      # Imported once per host even if listed twice.
      apply = module: {
        key = "nixos/${name}";
        imports = [ module ];
      };
    }
  ) roles;

  options.homeManager.modules = lib.mapAttrs (
    name: description:
    lib.mkOption {
      type = lib.types.deferredModule;
      default = { };
      description = "Every user's side of: ${description}";
      apply = module: {
        key = "homeManager/${name}";
        imports = [ module ];
      };
    }
  ) roles;

  # A role brings its Home Manager side along, for every user on the host.
  config.nixos.modules = lib.mapAttrs (name: _: {
    home-manager.sharedModules = [ config.homeManager.modules.${name} ];
  }) roles;
}
