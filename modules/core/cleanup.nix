# Automatic housekeeping, so disks don't fill with leftovers. All of it, in one
# place (plus podman images in features/dev/containers.nix).
#
#   what                          how                                 when
#   old generations + Nix store   nh clean (keep >= 10, or 14 days)   weekly
#   duplicate store files         auto-optimise-store (core/nix.nix)  every build
#   boot menu entries             max 15 (core/boot.nix)              every switch
#   unused Flatpak runtimes       nix-flatpak uninstallUnused         every switch
#   old /home snapshots           snapper timeline cleanup            daily
#   system logs                   journald: max 1 GB / 1 month        continuous
#   /tmp                          emptied                             every boot
#   ~/.cache                      files untouched for 30 days         daily
{
  flake.modules.nixos.core = {
    # Deletes old system/user generations (keeping at least the last 10, and
    # anything newer than 14 days for rollback), then garbage-collects the store.
    programs.nh.clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 14d --keep 10";
    };

    services.journald.settings.Journal = {
      SystemMaxUse = "1G";
      MaxRetentionSec = "1month";
    };

    boot.tmp.cleanOnBoot = true;

    # Every user's ~/.cache (%C): delete what hasn't been modified in 30 days.
    # Caches rebuild themselves; the worst case is a re-download. Big
    # downloads that are slow to fetch again are kept.
    systemd.user.tmpfiles.rules = [
      "e %C - - - 30d"
      "x %C/huggingface"
    ];
  };
}
