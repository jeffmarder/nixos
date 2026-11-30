# Office, notes, mail, books, backups.
{ pkgs, ... }:
let
  vorta-tray = pkgs.makeDesktopItem {
    name = "vorta-tray";
    desktopName = "Vorta";
    exec = "vorta --daemonize"; # tray only, no main window
    icon = "com.borgbase.Vorta";
    comment = "Start Vorta in the system tray";
  };
in
{
  environment.systemPackages = with pkgs; [
    libreoffice-qt
    hunspell
    hunspellDicts.en_US
    calibre
    libation # Audible library manager
    thunderbird
    obsidian
    vorta
    wait-for-repo # packages/wait-for-repo.nix
  ];

  # Logseq: the Flatpak is Logseq's own build; nixpkgs' package depends on an
  # end-of-life Electron that nixpkgs refuses to build (marked insecure).
  services.flatpak.packages = [ "com.logseq.Logseq" ];

  # Backups: Vorta (the Borg GUI) starts at login in the system tray. Its own
  # settings (repo, sources, schedule, passphrase in KWallet) stay in Vorta:
  # set up the profile in the GUI, or import one exported from another
  # machine (Vorta > Profile > Export/Import). Use `wait-for-repo` as the
  # profile's pre-backup command (Profile > Shell Commands), so a backup
  # right after resume waits for Wi-Fi or the drive.
  #
  # Possible later: native `services.borgbackup.jobs` (declared jobs, runs
  # without login) once secrets hold the passphrase and SSH key; Vorta would
  # then stay for browsing and restoring.
  home-manager.sharedModules = [
    {
      xdg.autostart = {
        enable = true;
        entries = [ "${vorta-tray}/share/applications/vorta-tray.desktop" ];
      };
      # Older Vorta profiles call this path; keep it working.
      home.file.".local/bin/wait-for-repo".source = "${pkgs.wait-for-repo}/bin/wait-for-repo";
    }
  ];
}
