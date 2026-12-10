# Steam and other game launchers.
{ lib, pkgs, ... }:
{
  programs.steam = {
    enable = true;
    # Streaming to other devices and copying games between PCs at home. A
    # laptop keeps these ports closed (roles/laptop.nix).
    remotePlay.openFirewall = lib.mkDefault true;
    localNetworkGameTransfers.openFirewall = lib.mkDefault true;
    # GE-Proton: community Proton with extra game fixes; pick it per game
    # (Properties > Compatibility).
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true;
  programs.gamescope.enable = true;
  hardware.graphics.enable32Bit = true;

  environment.systemPackages = with pkgs; [
    mangohud
    lutris
    bottles # was a Flatpak on Arch
    heroic # Epic / GOG / Amazon
    faugus-launcher # Windows games with UMU-Proton
  ];

  # Only published as a Flatpak.
  services.flatpak.packages = [ "com.nvidia.geforcenow" ];
}
