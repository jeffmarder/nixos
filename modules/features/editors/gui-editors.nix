# GUI editors and IDEs. They manage their own settings, so Nix only installs them
# (Zed's settings live in ./config/zed via a writable symlink).
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.gui-editors =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        zed-editor
        vscodium # replaces Arch's `code` (Code - OSS); same ~/.vscode-oss extensions dir
        kdePackages.kate
        jetbrains-toolbox # IDEs it installs run via nix-ld
      ];
      home-manager.sharedModules = [ top.aspects.homeManager.gui-editors ];
    };

  flake.modules.homeManager.gui-editors.my.mutableConfig.zed = "config/zed";
}
