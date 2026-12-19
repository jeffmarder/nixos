{ inputs, pkgs, ... }:

let
  packages = import ../packages { inherit inputs pkgs; };
in
{
  environment.systemPackages = with pkgs; [ gimp inkscape kdePackages.kdenlive ffmpeg packages.dotwork ];
}
