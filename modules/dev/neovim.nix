# Neovim + LazyVim. Nix provides Neovim and the tools LazyVim shells out to;
# the Lua config stays Lua, in ./config/nvim, writable (lazy-lock.json updates).
#
# Mason-installed LSPs are prebuilt binaries; they run thanks to nix-ld
# (modules/dev/nix-ld.nix). Moving to nixvim later is possible, not required.
{
  homeManager.modules.dev =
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
