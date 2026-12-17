{ config, pkgs, ... }:

{
  home-manager.users.${config.my.identity.username} = {
    home.packages = [ pkgs.age pkgs.sops ];
    # Only the requested command and its children should inherit these values.
    home.shellAliases.with-secrets =
      ''sops exec-env "$HOME/.config/personal/environment.enc.yaml"'';
  };
}
