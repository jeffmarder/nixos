# GUI editors and IDEs. They manage their own settings, so Nix only installs them
# (Zed's settings live in ./config/zed via a writable symlink).
{
  nixos.modules.dev =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        zed-editor
        vscodium # replaces Arch's `code` (Code - OSS); same ~/.vscode-oss extensions dir
        kdePackages.kate
        # JetBrains IDEs straight from nixpkgs (no Toolbox): updated with the
        # system, settings/plugins in ~/.config/JetBrains/<IDE><version> as usual.
        jetbrains.idea
        jetbrains.pycharm
        jetbrains.datagrip
      ];
    };

  homeManager.modules.dev.my.mutableConfig.zed = "config/zed";
}
