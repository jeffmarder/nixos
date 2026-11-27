# Video, image and vector editing.
{
  flake.modules.nixos.creative =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        kdePackages.kdenlive
        krita
        gimp
        inkscape
        ffmpeg
      ];
    };
}
