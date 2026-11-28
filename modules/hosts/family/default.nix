# family: the shared family PC (currently Arch). Basic productivity + games.
#
# Everyone else is a non-admin user: they can use it, not break it, and any bad
# change rolls back from the boot menu. I'm the admin; NetBird lets me fix it remotely.
#
# TODO before install: hardware (run `fastfetch` there), disk device, real users.
{ config, ... }:
{
  nixos.configurations.family.channel = "stable"; # fixes only between releases: fewest surprises
  nixos.configurations.family.module = {
    imports =
      with config.nixos.modules;
      [
        jsm # who uses it: me (admin), plus the family (add people: just new-user)
        guest
        productivity # what it's for
        gaming
      ]
      ++ [ ./_hardware.nix ];

    # ---- host-specific settings ----------------------------------------
    my.disk.device = "/dev/nvme0n1"; # TODO: real device (by-id)
  };
}
