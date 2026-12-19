{ config, inputs, pkgs, ... }:

let
  packages = import ../packages { inherit inputs pkgs; };
in
{
  environment.systemPackages = with pkgs; [ libreoffice-qt calibre libation obsidian vorta ];

  home-manager.users.${config.my.identity.username}.home.file.".local/bin/wait-for-repo".source =
    "${packages.wait-for-repo}/bin/wait-for-repo";
}
