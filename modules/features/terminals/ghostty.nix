# Ported from ~/.dotfiles/ghostty. Immutable: Ghostty only reads its config.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.ghostty.home-manager.sharedModules = [ top.aspects.homeManager.ghostty ];

  flake.modules.homeManager.ghostty.programs.ghostty = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      font-family = "JetBrains Mono";
      font-size = 11;
      maximize = true;
      cursor-style-blink = false;
      mouse-hide-while-typing = true;
      confirm-close-surface = false;
      keybind = [ "f11=toggle_fullscreen" ];
    };
  };
}
