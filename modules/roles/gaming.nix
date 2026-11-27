# Role: games.
{ config, ... }:
{
  flake.modules.nixos.gaming.imports = with config.aspects.nixos; [
    steam
    game-launchers
  ];
}
