{
  nixos.modules.core =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        haruna
        vlc
      ];
    };

  homeManager.modules.core.programs.mpv.enable = true;
}
