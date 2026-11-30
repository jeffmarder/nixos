# family: the shared family PC (currently Arch). Basic productivity + games.
#
# Everyone else is a non-admin user: they can use it, not break it, and any
# bad change rolls back from the boot menu. I'm the admin; NetBird lets me
# fix it remotely.
#
# TODO before install: hardware (run `fastfetch` there), disk device, real users.
{ roles, users, ... }:
{
  imports = with roles; [
    ./hardware.nix

    users.jsm # admin
    users.guest # the family (add people: just new-user)

    productivity
    gaming
  ];

  my.disk.device = "/dev/nvme0n1"; # TODO: real device (by-id)

  # My Syncthing's web page has no password, and others log in here: they
  # could use it to share my folders to their own devices.
  home-manager.users.jsm.services.syncthing.enable = false;
}
