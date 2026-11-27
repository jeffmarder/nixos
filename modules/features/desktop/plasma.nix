# KDE Plasma 6 on Wayland + the KDE apps I use (system side only).
#
# How Plasma *looks and behaves* is personal: each person's settings live in
# their user files (mine: modules/users/jsm/plasma.nix), via plasma-manager,
# which every user has (modules/core/home-manager.nix).
{
  flake.modules.nixos.plasma =
    { lib, pkgs, ... }:
    let
      # From the app menu, btrfs-assistant runs through pkexec, which resets
      # PATH to /usr/bin:/bin:..., directories that are empty on NixOS. It then
      # can't find findmnt/btrfs and quits silently (sudo from a terminal
      # worked). Give its launcher a real PATH. Same store path, so the polkit
      # rule still matches. (Worth sending upstream to nixpkgs.)
      btrfs-assistant = pkgs.btrfs-assistant.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.makeWrapper ];
        postFixup = (old.postFixup or "") + ''
          wrapProgram $out/bin/btrfs-assistant --prefix PATH : ${
            lib.makeBinPath [
              pkgs.coreutils
              pkgs.diffutils
              pkgs.util-linux
              pkgs.btrfs-progs
            ]
          }
        '';
      });
    in
    {
      services.desktopManager.plasma6.enable = true;
      services.displayManager.sddm = {
        enable = true;
        wayland.enable = true;
      };

      programs.partition-manager.enable = true;
      programs.kdeconnect.enable = false;
      programs.kde-pim.enable = false; # Akonadi/KMail/Kontact: on by default, unused

      environment.systemPackages = with pkgs.kdePackages; [
        kcalc
        kcolorchooser
        filelight
        isoimagewriter
        krdc
        yakuake
        ksystemlog
        kfind
        kdialog
        kwalletmanager
        ffmpegthumbs
        kdegraphics-thumbnailers
        btrfs-assistant
        pkgs.mission-center
      ];
    };

}
