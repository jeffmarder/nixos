{ config, inputs, pkgs, ... }:

let
  packages = import ../packages { inherit inputs pkgs; };
in
{
  home-manager.users.${config.my.identity.username} = {
    home.packages = with pkgs; [ libreoffice-qt calibre libation obsidian vorta ];
    home.file.".local/bin/wait-for-repo".source = "${packages.wait-for-repo}/bin/wait-for-repo";
  };
}
