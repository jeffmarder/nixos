# Ported from ~/.dotfiles/kitty. Colors come from the `theme` feature (Stylix).
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.kitty.home-manager.sharedModules = [ top.aspects.homeManager.kitty ];

  flake.modules.homeManager.kitty.programs.kitty = {
    enable = true;
    settings = {
      cursor_blink_interval = 0;
      enable_audio_bell = false;
    };
  };
}
