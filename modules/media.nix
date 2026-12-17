{ config, inputs, lib, pkgs, ... }:

let
  packages = import ../packages { inherit inputs pkgs; };
in
{
  home-manager.users.${config.my.identity.username} = lib.mkIf config.my.features.media.enable {
    home.packages = with pkgs; [ gimp inkscape kdePackages.kdenlive ffmpeg packages.dotwork ];
  };
}
