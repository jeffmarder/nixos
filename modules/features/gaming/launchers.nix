# Game launchers beyond Steam.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.game-launchers =
    { pkgs, ... }:
    {
      imports = [ top.aspects.nixos.flatpak ];

      environment.systemPackages = with pkgs; [
        heroic # Epic / GOG / Amazon
        faugus-launcher # run Windows games with UMU-Proton
      ];

      # Only published as a Flatpak.
      services.flatpak.packages = [ "com.nvidia.geforcenow" ];
    };
}
