# One color scheme (Dracula) for the terminal, Helix and CLI tools, via Stylix.
#
# Opt-in per app (`autoEnable = false`): Stylix only themes the targets listed
# below. Plasma, SDDM, GTK/Qt apps and the boot screen keep the look set in
# plasma.nix. Neovim isn't listed: LazyVim picks its colorscheme in Lua
# (config/nvim). The starship prompt gets the same colors below, mapped onto
# the names in core/_starship.toml (its gruvbox palette stays the fallback).
#
# Change the scheme: set `base16Scheme` to a file from tinted-theming/schemes,
# e.g. "${inputs.stylix.inputs.tinted-schemes}/base16/gruvbox-dark-medium.yaml"
# (Stylix's own copy, a plain source; pkgs.base16-schemes would make evaluation
# build a package first). Dracula is written out below because its file has an
# indented comment that Stylix's YAML parser chokes on.
# Theme another app: add `stylix.targets.<app>.enable = true` below (see
# `stylix.targets` in the Stylix docs for the list).
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.theme = {
    stylix = {
      enable = true;
      # tinted-theming/schemes base16/dracula.yaml
      base16Scheme = {
        system = "base16";
        name = "Dracula";
        author = "clach04 (https://github.com/clach04)";
        variant = "dark";
        palette = {
          base00 = "#282a36";
          base01 = "#21222c";
          base02 = "#44475A";
          base03 = "#6272a4";
          base04 = "#9ea8c7";
          base05 = "#f8f8f2";
          base06 = "#f8f8f2";
          base07 = "#ffffff";
          base08 = "#ff5555";
          base09 = "#FFB86C";
          base0A = "#f1fa8c";
          base0B = "#50fa7b";
          base0C = "#8be9fd";
          base0D = "#bd93f9";
          base0E = "#ff79c6";
          base0F = "#993333";
        };
      };
      polarity = "dark";
      autoEnable = false;
    };
    home-manager.sharedModules = [ top.aspects.homeManager.theme ];
  };

  flake.modules.homeManager.theme =
    { config, lib, ... }:
    {
      # Stylix's own starship target is left off: its palette uses different
      # names than _starship.toml. Dark text on the pastel segments, light
      # text on the dark ones.
      programs.starship.settings = {
        palette = lib.mkForce "stylix";
        palettes.stylix = with config.lib.stylix.colors.withHashtag; {
          color_fg0 = base05;
          color_text = base00;
          color_bg1 = base02;
          color_bg3 = base03;
          color_red = base08;
          color_orange = base09;
          color_yellow = base0A;
          color_green = base0B;
          color_aqua = base0C;
          color_blue = base0D;
          color_purple = base0E;
        };
      };

      stylix = {
        autoEnable = false;
        targets = {
          kitty = {
            enable = true;
            fonts.enable = false; # keep kitty's font (fontconfig: JetBrains Mono)
          };
          helix.enable = true;
          bat.enable = true;
          fzf.enable = true;
          lazygit.enable = true;
        };
      };
    };
}
