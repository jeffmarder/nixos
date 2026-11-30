# Apps that are mine rather than any machine's: on every host I'm on
# (including the family PC), for me only.
{ pkgs, ... }:
{
  home-manager.users.jsm.home.packages = [ pkgs.bitwarden-desktop ];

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
