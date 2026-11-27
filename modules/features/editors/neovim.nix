# Neovim + LazyVim. Nix provides Neovim and the tools LazyVim shells out to;
# the Lua config stays Lua, in ./config/nvim, writable (lazy-lock.json updates).
#
# Mason-installed LSPs are prebuilt binaries; they run thanks to nix-ld
# (features/dev/nix-ld.nix). Moving to nixvim later is possible, not required.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.neovim.home-manager.sharedModules = [ top.aspects.homeManager.neovim ];

  flake.modules.homeManager.neovim =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        neovim
        # what LazyVim expects on PATH
        gcc
        gnumake
        tree-sitter
        nodejs
        unzip
        lua-language-server
        stylua
      ];
      my.mutableConfig.nvim = "config/nvim";
    };
}
