# Role: media production.
{ config, ... }:
{
  flake.modules.nixos.media.imports = with config.aspects.nixos; [
    creative
  ];
}
