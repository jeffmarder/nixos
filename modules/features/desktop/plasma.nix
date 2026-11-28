# KDE Plasma 6 on Wayland + the KDE apps I use (system side only).
#
# How Plasma *looks and behaves* is personal: each person's settings live in
# their user files (mine: modules/users/jsm/plasma.nix), via plasma-manager,
# which every user has (modules/core/home-manager.nix).
{
  flake.modules.nixos.plasma =
    { lib, pkgs, ... }:
    let
      # btrfs-assistant must run as root; its launcher (what the app menu runs)
      # gets there through pkexec. Two fixes on top of nixpkgs:
      # - pkexec resets PATH to /usr/bin:/bin:..., empty on NixOS, so it
      #   couldn't find findmnt/btrfs and quit silently. Give it a real PATH.
      # - Started as a normal user (e.g. `btrfs-assistant` in a terminal), hand
      #   off to the launcher, so it asks for the password instead of refusing.
      # Same store path, so the polkit rule still matches. (Worth sending upstream.)
      btrfs-assistant = pkgs.btrfs-assistant.overrideAttrs (old: {
        # Call the setuid pkexec by its fixed NixOS path, not whatever `pkexec`
        # comes first on PATH (the store copy can't be setuid: "pkexec must be
        # setuid root").
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/btrfs-assistant-launcher \
            --replace-fail 'command="pkexec ' 'command="/run/wrappers/bin/pkexec '
        '';
        nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.makeWrapper ];
        postFixup = (old.postFixup or "") + ''
          wrapProgram $out/bin/btrfs-assistant \
            --run '[ "$(${pkgs.coreutils}/bin/id -u)" = 0 ] || exec '"$out"'/bin/btrfs-assistant-launcher "$@"' \
            --prefix PATH : ${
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
      # Not on NixOS: software comes from this repo, Flatpaks from nix-flatpak
      # (anything installed in Discover is removed on the next switch),
      # firmware from `fwupdmgr`.
      environment.plasma6.excludePackages = [ pkgs.kdePackages.discover ];
      services.displayManager.sddm = {
        enable = true;
        wayland.enable = true;
      };

      # NixOS no longer installs a setuid pkexec by default (26.11). Btrfs
      # Assistant's launcher needs it to ask for the password and run as root.
      security.polkit.enablePkexecWrapper = true;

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
