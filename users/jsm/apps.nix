# Apps that are mine rather than any machine's: on every host I'm on
# (including the family PC), for me only.
{ pkgs, ... }:
{
  home-manager.users.jsm = {
    home.packages = [ pkgs.bitwarden-desktop ];

    # My herdr settings (the app comes with roles/ai.nix). herdr also writes
    # its config.toml itself, so these are merged into that file at each
    # switch (mine win) instead of replacing it.
    programs.herdr = {
      mutableSettings = true;
      settings = {
        onboarding = false;
        terminal.default_shell = "zsh";
        keys.prefix = "ctrl+a";
        ui.sound.enabled = false;
        experimental.pane_history = false;
      };
    };

    # My VSCodium settings (the app comes with roles/dev.nix), merged into
    # its settings.json the same way, so the Settings screen still saves.
    programs.vscodium.profiles.default = {
      mutableUserSettings = true;
      userSettings = {
        "editor.cursorBlinking" = "solid"; # no blinking
        "editor.cursorStyle" = "block";
      };
    };
  };

  # Voice typing: Vocalinux (packages/vocalinux.nix), and the typing and
  # clipboard tools it and scripts use.
  programs.ydotool.enable = true; # runs ydotoold; members of `ydotool` can use it
  users.users.jsm.extraGroups = [ "ydotool" ];
  environment.systemPackages = with pkgs; [
    vocalinux
    wtype
    wl-clipboard
    xclip
  ];
}
