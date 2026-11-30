# Video, image and vector editing.
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    kdePackages.kdenlive
    krita
    gimp
    inkscape
    ffmpeg
  ];
}
