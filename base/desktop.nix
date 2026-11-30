# The desktop: KDE Plasma 6 on Wayland, sound, Bluetooth, printing, fonts,
# Flatpak and AppImage support. Apps are in apps.nix.
#
# How Plasma looks and behaves is personal: each person's settings are in
# their user folder (mine: users/jsm/plasma.nix), via plasma-manager.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [ inputs.nix-flatpak.nixosModules.nix-flatpak ];

  # ---- Plasma ---------------------------------------------------------------

  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  # Not on NixOS: software comes from this repo, Flatpaks from nix-flatpak
  # (anything installed in Discover is removed on the next switch), firmware
  # from `fwupdmgr`.
  environment.plasma6.excludePackages = [ pkgs.kdePackages.discover ];
  programs.kdeconnect.enable = false;
  programs.kde-pim.enable = false; # Akonadi/KMail/Kontact: on by default, unused

  # New apps in the launcher's search without logging out. KDE notices new
  # apps by folder mtimes, which are always 1970 in /nix/store, so nixpkgs
  # deletes the app cache (ksycoca) on every switch instead. A running
  # plasmashell loses its file watch on the deleted cache and never sees the
  # rebuilt one: Kickoff search stays stale until the next login (KRunner
  # too, until it restarts). Rebuild it in place instead, as a normal distro
  # does after an install. The unwrapped binary, because the Nix wrapper adds
  # paths to XDG_DATA_DIRS and would write a cache under a different name
  # than the session uses. Caches of other (wrapped) apps, named after their
  # own paths, are still deleted. nixpkgs' rm-at-login
  # (nixos-rebuild-sycoca.service) is left alone.
  # It runs with the session's PATH: activation scripts get a near-empty
  # one, and KDE drops every app whose TryExec isn't on PATH (kitty: the
  # pinned launcher went generic and the running window split off from it).
  system.userActivationScripts.rebuildSycoca = lib.mkForce ''
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}"
    marker=$(mktemp "$cache/.sycoca-marker.XXXXXX")
    session_path=$(${config.systemd.package}/bin/systemctl --user show-environment | grep '^PATH=' | cut -d= -f2-)
    PATH="$session_path" ${pkgs.kdePackages.kservice}/bin/.kbuildsycoca6-wrapped --noincremental >/dev/null 2>&1 || true
    find "$cache" -maxdepth 1 -name 'ksycoca*' ! -newer "$marker" -print -delete
    rm -f "$marker"
  '';

  # NixOS no longer installs a setuid pkexec by default (26.11). Btrfs
  # Assistant (apps.nix) needs it to ask for the password and run as root.
  security.polkit.enablePkexecWrapper = true;

  # ---- Sound, Bluetooth, printing -------------------------------------------

  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # JACK apps: run them through `pw-jack` (global JACK support is deprecated).
    wireplumber.enable = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  # Network printers (e.g. the HP LaserJet P2035n) are found via mDNS
  # (network.nix). The Brother label printer is mine: users/jsm/label-printer.nix.
  services.printing = {
    enable = true;
    drivers = [ pkgs.hplip ];
  };

  # ---- Fonts ----------------------------------------------------------------

  fonts = {
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      jetbrains-mono
      nerd-fonts.jetbrains-mono
    ];
    fontconfig.defaultFonts.monospace = [ "JetBrains Mono" ];
  };

  # ---- Flatpak and AppImage -------------------------------------------------

  # Declarative Flatpaks, for apps nixpkgs doesn't have. Roles add their own
  # (services.flatpak.packages). The listed apps are the *only* ones:
  # something installed by hand is removed on the next switch.
  services.flatpak = {
    enable = true;
    uninstallUnmanaged = true;
    update.auto = {
      enable = true;
      onCalendar = "weekly";
    };
  };

  # Run AppImages directly (`./thing.AppImage`); Gear Lever (apps.nix) manages them.
  programs.appimage = {
    enable = true;
    binfmt = true;
  };
}
