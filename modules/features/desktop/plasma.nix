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
      # - As root, pkexec drops the session bus, so Qt autolaunched a root
      #   D-Bus session with portals, kwallet and AT-SPI that outlived the
      #   app (the root portal then logged "Failed to connect to PipeWire"
      #   every 5 s). Run it in its own session (setsid) on a private bus,
      #   and stop whatever is left in that session when it exits:
      #   xdg-desktop-portal-kde and ksecretd don't quit when the bus goes.
      # Same store path, so the polkit rule still matches. (Worth sending upstream.)
      # Sourced by the wrapper (so $0/"$@" are the wrapper's), root only.
      privateSession = pkgs.writeText "btrfs-assistant-private-session" ''
        if [ -z "''${BTRFS_ASSISTANT_PRIVATE_SESSION:-}" ]; then
          export BTRFS_ASSISTANT_PRIVATE_SESSION=1
          ${pkgs.util-linux}/bin/setsid ${pkgs.dbus}/bin/dbus-run-session \
            --config-file=/etc/dbus-1/session.conf -- "$0" "$@" &
          sid=$!
          rc=0
          wait "$sid" || rc=$?
          ${pkgs.procps}/bin/pkill -s "$sid" || true
          exit "$rc"
        fi
      '';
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
            --run 'source ${privateSession}' \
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

      # New apps in the launcher's search without logging out. KDE notices new
      # apps by folder mtimes, which are always 1970 in /nix/store, so nixpkgs
      # deletes the app cache (ksycoca) on every switch instead. A running
      # plasmashell loses its file watch on the deleted cache and never sees
      # the rebuilt one: Kickoff search stays stale until the next login
      # (KRunner too, until it restarts). Rebuild it in place instead, as a
      # normal distro does after an install. The unwrapped binary, because
      # the Nix wrapper adds paths to XDG_DATA_DIRS and would write a cache
      # under a different name than the session uses. Caches of other
      # (wrapped) apps, named after their own paths, are still deleted.
      # nixpkgs' rm-at-login (nixos-rebuild-sycoca.service) is left alone.
      system.userActivationScripts.rebuildSycoca = lib.mkForce ''
        cache="''${XDG_CACHE_HOME:-$HOME/.cache}"
        marker=$(mktemp "$cache/.sycoca-marker.XXXXXX")
        ${pkgs.kdePackages.kservice}/bin/.kbuildsycoca6-wrapped --noincremental >/dev/null 2>&1 || true
        find "$cache" -maxdepth 1 -name 'ksycoca*' ! -newer "$marker" -print -delete
        rm -f "$marker"
      '';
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
