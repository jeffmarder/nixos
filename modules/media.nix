{ config, inputs, pkgs, ... }:

let
  packages = import ../packages { inherit inputs pkgs; };
in
{
  home-manager.users.${config.my.identity.username} = {
    home.packages = with pkgs; [ gimp inkscape kdePackages.kdenlive ffmpeg packages.dotwork ];
  };
}
