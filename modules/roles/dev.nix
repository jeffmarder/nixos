# Role: software development.
{ config, ... }:
{
  flake.modules.nixos.dev.imports = with config.aspects.nixos; [
    helix
    neovim
    gui-editors
    toolchains
    nix-ld
    containers
    virtualization
  ];
}
