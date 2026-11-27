# Role: a graphical desktop. The base for any machine people sit in front of,
# mine or the family's. Nothing person-specific here (see `personal`).
{ config, ... }:
{
  flake.modules.nixos.workstation.imports = with config.aspects.nixos; [
    plasma
    audio
    fonts
    peripherals
    browsers
    flatpak
    appimage
    ghostty
    kitty
    playback
  ];
}
