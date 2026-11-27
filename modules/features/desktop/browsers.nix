# Browsers are apps that own their profile: packages only, no managed config.
{
  flake.modules.nixos.browsers =
    { pkgs, ... }:
    {
      programs.firefox.enable = true;
      environment.systemPackages = with pkgs; [
        (vivaldi.override {
          proprietaryCodecs = true;
          enableWidevine = true;
        })
        brave
        chromium
        google-chrome
        ladybird
      ];
    };
}
