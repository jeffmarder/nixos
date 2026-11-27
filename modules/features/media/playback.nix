{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.playback =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        haruna
        vlc
      ];
      home-manager.sharedModules = [ top.aspects.homeManager.playback ];
    };

  flake.modules.homeManager.playback.programs.mpv.enable = true;
}
