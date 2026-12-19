{ config, inputs, lib, pkgs, ... }:

let
  inherit (config.my) core identity;
  zsh = core.shell == "zsh";
in
{
  imports = [ inputs.nix-index-database.nixosModules.default ];

  options.my.core.shell = lib.mkOption { type = lib.types.enum [ "zsh" "bash" ]; };

  config = {
    programs.zsh.enable = zsh;
    users.users.${identity.username}.shell = if zsh then pkgs.zsh else pkgs.bashInteractive;

    environment.systemPackages = with pkgs; [
      bat eza fastfetch fd fzf htop jq neovim ripgrep tree zip unzip
    ];

    home-manager.users.${identity.username} = {
      home.sessionPath = [ "$HOME/.cargo/bin" "$HOME/.local/bin" ];
      programs.zsh = {
        enable = zsh;
        package = null;
        dotDir = config.users.users.${identity.username}.home;
        autosuggestion.enable = true;
        syntaxHighlighting.enable = true;
        oh-my-zsh = {
          enable = true;
          theme = "robbyrussell";
          plugins = [ "git" ];
        };
      };
      programs.bash = {
        enable = !zsh;
        package = null;
      };
      programs.helix = {
        enable = true;
        defaultEditor = true;
        settings = builtins.fromTOML (builtins.readFile ./helix.toml);
      };
      programs.git = {
        enable = true;
        settings = {
          init.defaultBranch = "main";
          user = { inherit (identity) name email; };
        };
      };
    };
  };
}
