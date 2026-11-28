# family: the shared family PC (currently Arch). Basic productivity + games.
#
# Everyone else is a non-admin user: they can use it, not break it, and any bad
# change rolls back from the boot menu. I'm the admin; NetBird lets me fix it remotely.
#
# TODO before install: hardware (run `fastfetch` there), disk device, real users.
{ config, ... }:
{
  configurations.nixos.family.channel = "stable"; # fixes only between releases: fewest surprises
  configurations.nixos.family.module = {
    imports =
      with config.aspects.nixos;
      [
        # what kind of machine
        core
        disk
        # who uses it (add people: copy modules/users/guest.nix)
        jsm
        guest
        # what it's for
        workstation
        office # just the office apps, not the whole productivity role
        gaming
      ]
      ++ [ ./_hardware.nix ];

    # ---- host-specific settings ----------------------------------------
    my.disk.device = "/dev/nvme0n1"; # TODO: real device (by-id)

    # Per-person, per-host tweaks go here too, e.g. don't run my syncthing here:
    home-manager.users.jsm.services.syncthing.enable = false;
  };
}
