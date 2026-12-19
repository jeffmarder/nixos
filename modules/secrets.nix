{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.age pkgs.sops ];

  # Only the requested command and its children should inherit these values.
  home-manager.users.${config.my.identity.username}.home.shellAliases.with-secrets =
    ''sops exec-env "$HOME/.config/personal/environment.enc.yaml"'';
}
