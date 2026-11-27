# zsh + starship, for every user. No oh-my-zsh: Home Manager covers the parts
# that were used (completion, autosuggestions, syntax highlighting).
{ config, inputs, ... }:
let
  top = config;
in
{
  flake.modules.nixos.core = {
    programs.zsh.enable = true; # registers zsh as a login shell system-wide
    environment.pathsToLink = [ "/share/zsh" ]; # completions for system packages
    home-manager.sharedModules = [ top.aspects.homeManager.shell ];
  };

  flake.modules.homeManager.shell = {
    programs.zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion = {
        enable = true;
        strategy = [
          "history"
          "completion"
        ];
      };
      syntaxHighlighting.enable = true;
      history = {
        size = 50000;
        save = 50000;
        ignoreDups = true;
        share = true;
      };
      initContent = ''
        bindkey -e                        # emacs-style line editing (oh-my-zsh default)
        bindkey '^ ' autosuggest-accept   # Ctrl+Space accepts the suggestion
        zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
        zstyle ':completion:*' menu select

      '';
    };

    # Gruvbox powerline prompt, from ~/.dotfiles/starship. Edit _starship.toml
    # directly (it's starship's own format); Nix reads it at build time.
    programs.starship = {
      enable = true;
      enableZshIntegration = true;
      settings = builtins.fromTOML (builtins.readFile ./_starship.toml);
    };

    home.sessionPath = [ "$HOME/.local/bin" ];

    programs.direnv = {
      enable = true;
      nix-direnv.enable = true; # cached `use flake` in .envrc
    };

    # Replaces oh-my-zsh's command-not-found: tells you which package has a command.
    # `, cowsay` runs a program without installing it.
    imports = [ inputs.nix-index-database.homeModules.nix-index ];
    programs.nix-index.enable = true;
    programs.nix-index-database.comma.enable = true;
  };
}
