# zsh + starship and the command-line basics, for every user. No oh-my-zsh:
# Home Manager covers the parts that were used (completion, autosuggestions,
# syntax highlighting, command-not-found).
{ inputs, pkgs, ... }:
{
  programs.zsh.enable = true; # registers zsh as a login shell system-wide
  environment.pathsToLink = [ "/share/zsh" ]; # completions for system packages

  environment.systemPackages = with pkgs; [
    vim
    wget
    curl
    unzip
    zip
    pciutils
    usbutils
    tcpdump
    nmap
    dnsutils # dig
    whois
    lsof
    rsync
    file
    bc
    dos2unix
    smartmontools # smartctl: disk health
  ];

  home-manager.sharedModules = [
    {
      imports = [ inputs.nix-index-database.homeModules.nix-index ];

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

      # Powerline prompt, from ~/.dotfiles/starship. Edit starship.toml directly
      # (starship's own format); Nix reads it at build time. Colors: theme.nix.
      programs.starship = {
        enable = true;
        enableZshIntegration = true;
        settings = builtins.fromTOML (builtins.readFile ./starship.toml);
      };

      home.sessionPath = [ "$HOME/.local/bin" ];

      programs.direnv = {
        enable = true;
        nix-direnv.enable = true; # cached `use flake` in .envrc
      };

      # Which package has a command you don't have; `, cowsay` runs one without installing it.
      programs.nix-index.enable = true;
      programs.nix-index-database.comma.enable = true;

      home.packages = with pkgs; [
        fd
        ripgrep
        jq
        fastfetch
        tree
        just
        nvd # compare the running and previewed systems
        python3 # administrative recipes
      ];

      programs.bat.enable = true;
      programs.eza.enable = true;
      programs.fzf.enable = true;
      programs.htop.enable = true;
      programs.lazygit.enable = true;

      # Identity is per person (users/<name>).
      programs.git = {
        enable = true;
        settings = {
          init.defaultBranch = "main";
          pull.rebase = true;
        };
      };
    }
  ];
}
