# Apps every machine has: browsers, terminal, media players, KDE utilities.
# Roles add more (roles/*.nix); a person's own apps are in users/<name>.
{ pkgs, ... }:
{
  # Browsers own their profiles (sign in to Vivaldi/Brave sync, or restore
  # ~/.config/vivaldi and ~/.config/BraveSoftware from backup).
  programs.firefox.enable = true;
  # Brave without the extras (enterprise policies; brave://policy lists them).
  environment.etc."brave/policies/managed/nixos.json".text = builtins.toJSON {
    BraveRewardsDisabled = true;
    BraveWalletDisabled = true;
    BraveVPNDisabled = true;
    BraveAIChatEnabled = false; # Leo
  };

  programs.partition-manager.enable = true;

  environment.systemPackages = with pkgs; [
    # Browsers
    (vivaldi.override {
      proprietaryCodecs = true;
      enableWidevine = true;
    })
    brave
    chromium
    google-chrome
    ladybird

    # KDE utilities
    kdePackages.kcalc
    kdePackages.kcolorchooser
    kdePackages.filelight
    kdePackages.isoimagewriter
    kdePackages.krdc
    kdePackages.yakuake
    kdePackages.ksystemlog
    kdePackages.kfind
    kdePackages.kdialog
    kdePackages.kwalletmanager
    kdePackages.ffmpegthumbs
    kdePackages.kdegraphics-thumbnailers
    btrfs-assistant # fixed for NixOS: packages/btrfs-assistant.nix
    mission-center
    gearlever # AppImages: menu entries, updates

    # Players
    haruna
    vlc
  ];

  home-manager.sharedModules = [
    {
      # Colors come from theme.nix (Stylix).
      programs.kitty = {
        enable = true;
        settings = {
          cursor_blink_interval = 0;
          enable_audio_bell = false;
        };
      };
      programs.mpv.enable = true;
    }
  ];
}
