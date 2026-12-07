# Steam and other game launchers.
{ pkgs, readPackages, ... }:
{
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
    # GE-Proton: community Proton with extra game fixes; pick it per game
    # (Properties > Compatibility).
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true;
  programs.gamescope.enable = true;
  hardware.graphics.enable32Bit = true;

  environment.systemPackages = readPackages pkgs ./gaming.packages;

  # Only published as a Flatpak.
  services.flatpak.packages = builtins.fromJSON (builtins.readFile ./gaming.flatpaks.json);
}
