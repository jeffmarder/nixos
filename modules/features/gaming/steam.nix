{
  flake.modules.nixos.steam =
    { pkgs, ... }:
    {
      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        localNetworkGameTransfers.openFirewall = true;
      };
      programs.gamemode.enable = true;
      programs.gamescope.enable = true;
      hardware.graphics.enable32Bit = true;

      environment.systemPackages = with pkgs; [
        mangohud
        lutris
        bottles # was a Flatpak on Arch
      ];
    };
}
