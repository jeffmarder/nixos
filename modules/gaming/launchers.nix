# Game launchers beyond Steam.
{
  nixos.modules.gaming =
    { pkgs, ... }:
    {

      environment.systemPackages = with pkgs; [
        heroic # Epic / GOG / Amazon
        faugus-launcher # run Windows games with UMU-Proton
      ];

      # Only published as a Flatpak.
      services.flatpak.packages = [ "com.nvidia.geforcenow" ];
    };
}
