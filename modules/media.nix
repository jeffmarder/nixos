# Video, image and vector editing.
{
  nixos.modules.media =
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
