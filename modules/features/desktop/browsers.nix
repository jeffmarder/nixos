# Browsers own their profiles (sign in to Vivaldi/Brave sync, or restore
# ~/.config/vivaldi and ~/.config/BraveSoftware from backup). Nix installs
# them and sets a few Brave policies.
{
  flake.modules.nixos.browsers =
    { pkgs, ... }:
    {
      programs.firefox.enable = true;

      # Brave without the extras (enterprise policies; brave://policy lists them).
      environment.etc."brave/policies/managed/nixos.json".text = builtins.toJSON {
        BraveRewardsDisabled = true;
        BraveWalletDisabled = true;
        BraveVPNDisabled = true;
        BraveAIChatEnabled = false; # Leo
      };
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
