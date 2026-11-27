# Global dev tools. Per-project toolchains are better as a flake devShell +
# direnv (`use flake` in .envrc), but mise/uv keep working via nix-ld.
#
# Libraries/headers (the Fedora -devel packages: vulkan, spirv, portaudio,
# gobject-introspection, python3-devel) don't go here: on NixOS they belong in
# the devShell of the project that needs them.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.toolchains.home-manager.sharedModules = [ top.aspects.homeManager.toolchains ];

  flake.modules.homeManager.toolchains =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        uv
        pnpm
        clojure
        babashka
        godot
      ];
      # GitHub CLI. `gh auth login` once per machine; git then uses that login
      # for github.com over HTTPS (credential helper), so push/pull just work.
      programs.gh = {
        enable = true;
        gitCredentialHelper.enable = true;
        settings.git_protocol = "https";
      };

      programs.mise = {
        enable = true;
        enableZshIntegration = true;
      };
    };
}
