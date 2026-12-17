{ config, lib, pkgs, ... }:

let
  waitForRepo = pkgs.writeShellApplication {
    name = "wait-for-repo";
    runtimeInputs = [ pkgs.coreutils pkgs.netcat-openbsd ];
    text = builtins.readFile ./wait-for-repo.sh;
  };
in
{
  home-manager.users.${config.my.identity.username} = lib.mkIf config.my.features.productivity.enable {
    home.packages = with pkgs; [ libreoffice-qt calibre libation obsidian vorta ];
    home.file.".local/bin/wait-for-repo".source = "${waitForRepo}/bin/wait-for-repo";
  };
}
